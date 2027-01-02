import copy
import unittest
from run_qualification import check_suite, MODES, resolve_launcher, sample_after_completion


class ScreenTests(unittest.TestCase):
    def test_waits_until_awake_and_unlocked(self):
        from run_qualification import wait_for_unlock
        replies = iter(["mWakefulness=Asleep", "", "mWakefulness=Awake",
                        "KeyguardServiceDelegate:\n  showing=true", "mWakefulness=Awake",
                        "mShowingLockscreen=false"])
        delays = []
        wait_for_unlock(lambda *_, **kw: next(replies), sleep=delays.append)
        self.assertEqual(delays, [2, 2])

    def test_unlock_after_three_minutes_does_not_time_out_in_toddler_profile(self):
        from run_qualification import wait_for_unlock
        delays = []
        def device(*args, **kwargs):
            return "mWakefulness=Asleep" if sum(delays)<180 else "mWakefulness=Awake"
        wait_for_unlock(device, sleep=delays.append, clock=lambda: sum(delays), timeout=600)
        self.assertEqual(sum(delays), 180)

    def test_wait_is_bounded_and_unknown_status_does_not_block(self):
        from run_qualification import wait_for_unlock, screen_blocked
        self.assertFalse(screen_blocked("", ""))
        with self.assertRaisesRegex(RuntimeError, "Phone locked"):
            delays = []
            wait_for_unlock(lambda *_, **kw: "mWakefulness=Dozing", sleep=delays.append,
                            clock=lambda: sum(delays))
        self.assertEqual(sum(delays), 120)


class LauncherTests(unittest.TestCase):
    def test_game_activity(self):
        output = ("priority=0 preferredOrder=0 match=0x108000 specificIndex=-1 isDefault=false\n"
                  "org.everlife.game/com.unity3d.player.UnityPlayerGameActivity\n")
        self.assertEqual(resolve_launcher(output),
                         "org.everlife.game/com.unity3d.player.UnityPlayerGameActivity")

    def test_relative_activity(self):
        self.assertEqual(resolve_launcher("org.everlife.game/.MainActivity"),
                         "org.everlife.game/.MainActivity")

    def test_no_activity(self):
        with self.assertRaises(RuntimeError):
            resolve_launcher("No activity found")

    def test_wrong_package(self):
        with self.assertRaises(RuntimeError):
            resolve_launcher("org.other.game/.MainActivity")


class FinalSamplingTests(unittest.TestCase):
    def test_samples_on_both_sides_of_wait(self):
        events = []
        sample_after_completion(lambda: events.append("sample"),
                                lambda seconds: events.append(seconds))
        self.assertEqual(events, ["sample", 10, "sample"])


class AttachTests(unittest.TestCase):
    def test_existing_suite_never_restarts(self):
        import json
        import tempfile
        from unittest.mock import patch
        from subprocess import CompletedProcess
        from run_qualification import main

        session = "c" * 32
        revision = "a" * 40
        commands = []
        def adb(command, **kwargs):
            commands.append(command)
            if command[-1] == "devices":
                stdout = "List of devices attached\n123 device\n"
            elif "pidof" in command:
                stdout = "1234\n"
            elif "cat" in command:
                stdout = json.dumps(dict(sessionId=session, sourceRevision=revision,
                                         result="completed", runIds=[]))
            else:
                stdout = ""
            return CompletedProcess(command, 0, stdout, "")

        with tempfile.TemporaryDirectory() as output:
            argv = ["run_qualification.py", "--adb", "adb", "--revision", revision,
                    "--attach-session", session, "--output", output]
            with patch("sys.argv", argv), patch("run_qualification.subprocess.run", adb), \
                 patch("run_qualification.time.sleep"), patch("run_qualification.audit", return_value={"runs": []}):
                self.assertEqual(main(), 1)  # No frame evidence, so cannot qualify.
        self.assertFalse(any("am" in cmd and "start" in cmd for cmd in commands))
        self.assertTrue(any("cat" in cmd and session in cmd[-1] for cmd in commands))


class QualificationTests(unittest.TestCase):
    def setUp(self):
        self.rev = "a"*40
        self.session = "b"*32
        self.marker = dict(sessionId=self.session, sourceRevision=self.rev,
                           result="completed", buildGuid="build", runIds=[str(i) for i in range(7)])
        metrics = dict(averageFps=59.85, onePercentLowFps=59.80, p95Ms=16.71, framesOver100Ms=0)
        self.runs = [
            dict(runId=str(i), suiteId=self.session, suiteStep=i+1, mode=mode,
                 requestedSeconds=1800 if i == 6 else 90, sourceRevision=self.rev,
                 buildGuid="build", appVersion="0.0.2",
                 configuration=dict(graphicsApi="Vulkan", targetFps=60),
                 thermal=dict(covered=True, startTempC=34, usbPower=["true"], maxThermalStatus=0),
                 shortAThresholdsPassed=True if mode=="A" and i<6 else None,
                 analysis=dict(validForComparison=True, overall=copy.deepcopy(metrics),
                               firstFiveMinutes=copy.deepcopy(metrics), lastFiveMinutes=copy.deepcopy(metrics)))
            for i, mode in enumerate(MODES)
        ]

    def check(self):
        return check_suite(self.marker, self.runs, self.session, self.rev)

    def test_complete(self):
        self.assertEqual(self.check()["result"], "automated_checks_passed")

    def test_residential_profile(self):
        for r in self.runs:
            r["appVersion"] = "0.0.3"
            r["configuration"].update(workload="residential-v1", materialBatches=18, geometryTriangles=5000)
        self.assertEqual(check_suite(self.marker, self.runs, self.session, self.rev, "residential")["result"],
                         "automated_checks_passed")
        self.runs[0]["configuration"]["workload"] = "technical-v1"
        self.assertEqual(check_suite(self.marker, self.runs, self.session, self.rev, "residential")["result"],
                         "review_required")

    def test_interaction_smoke(self):
        self.runs = self.runs[:1]
        self.marker["runIds"] = ["0"]
        self.runs[0]["appVersion"] = "0.0.4"
        self.runs[0]["configuration"].update(workload="residential-v2-interior", materialBatches=35, geometryTriangles=8500)
        check = lambda: check_suite(self.marker, self.runs, self.session, self.rev, "interaction")
        self.assertEqual(check()["result"], "automated_checks_passed")
        self.runs[0]["analysis"]["overall"]["framesOver100Ms"] = 1
        self.assertEqual(check()["result"], "review_required")
        self.runs[0]["analysis"]["overall"]["framesOver100Ms"] = 0
        self.runs[0]["requestedSeconds"] = 1800
        self.assertEqual(check()["result"], "review_required")

    def test_resident_smoke_requires_actual_patrol(self):
        self.runs = self.runs[:1]
        self.marker["runIds"] = ["0"]
        r = self.runs[0]
        r["appVersion"] = "0.0.5"
        r["configuration"].update(workload="residential-v3-resident", materialBatches=44, geometryTriangles=8654)
        r.update(residentDistance=125.0, residentArrivals=12)
        check = lambda: check_suite(self.marker, self.runs, self.session, self.rev, "resident")
        self.assertEqual(check()["result"], "automated_checks_passed")
        r["residentDistance"] = 0
        self.assertEqual(check()["result"], "review_required")
        r["residentDistance"] = 125.0
        r["residentArrivals"] = 0
        self.assertEqual(check()["result"], "review_required")
        r["residentArrivals"] = 12
        r["analysis"]["overall"]["framesOver100Ms"] = 1
        self.assertEqual(check()["result"], "review_required")

    def test_life_requires_all_six_actions_travel_and_clock(self):
        self.runs = self.runs[:1]
        self.marker["runIds"] = ["0"]
        r = self.runs[0]
        r["appVersion"] = "0.0.6"
        r["configuration"].update(workload="residential-v4-life", materialBatches=44, geometryTriangles=8690)
        r.update(residentDistance=39.0, residentArrivals=7, lifeActions=7, lifeMask=63, lifeMinutes=450.0)
        def result():
            return check_suite(self.marker, self.runs, self.session, self.rev, "life")["result"]
        self.assertEqual(result(), "automated_checks_passed")
        for field, value in [("residentDistance", 0), ("residentArrivals", 4), ("lifeActions", 5),
                             ("lifeMinutes", 90), ("lifeMinutes", 500), ("lifeMask", 31),
                             ("lifeMask", None), ("lifeActions", None), ("lifeMinutes", None),
                             ("appVersion", "0.0.5")]:
            with self.subTest(field=field, value=value):
                original = r[field]
                r[field] = value
                self.assertEqual(result(), "review_required")
                r[field] = original
        r["configuration"]["workload"] = "residential-v3-resident"
        self.assertEqual(result(), "review_required")

    def test_autonomy_requires_actual_decisions_and_route_evidence(self):
        self.marker["runIds"] = ["0"]
        r = self.runs[0]
        r["configuration"].update(workload="residential-v5-autonomy", materialBatches=44, geometryTriangles=8726)
        r.update(appVersion="0.0.7", residentDistance=48.0, residentArrivals=9, lifeActions=11,
                 lifeMask=63, lifeMinutes=450.0, autoCompleted=11, autoImproved=63, routeFailures=0)
        def result():
            return check_suite(self.marker, [r], self.session, self.rev, "autonomy")["result"]
        self.assertEqual(result(), "automated_checks_passed")
        for field, value in [("autoCompleted", 10), ("autoCompleted", None), ("autoImproved", 62),
                             ("autoImproved", None), ("routeFailures", 1), ("routeFailures", None),
                             ("lifeMinutes", 90), ("lifeMask", 31), ("residentArrivals", 0),
                             ("residentDistance", 0), ("appVersion", "0.0.6")]:
            with self.subTest(field=field, value=value):
                original = r[field]
                r[field] = value
                self.assertEqual(result(), "review_required")
                r[field] = original
        r["configuration"]["workload"] = "residential-v4-life"
        self.assertEqual(result(), "review_required")

    def test_emotions_requires_changes_recovery_and_current_version(self):
        self.marker["runIds"] = ["0"]
        r = self.runs[0]
        r["configuration"].update(workload="residential-v6-emotions", materialBatches=44, geometryTriangles=8726)
        r.update(appVersion="0.0.8", residentDistance=48.0, residentArrivals=9, lifeActions=11,
                 lifeMask=63, lifeMinutes=450.0, autoCompleted=11, autoImproved=63, routeFailures=0,
                 moodMask=49, lowestHealth=99.3, finalHealth=100, odorCleared=True)
        def result():
            return check_suite(self.marker, [r], self.session, self.rev, "emotions")["result"]
        self.assertEqual(result(), "automated_checks_passed")
        for field, value in [("moodMask", None), ("moodMask", 48), ("moodMask", 7), ("moodMask", 511),
                             ("lowestHealth", 100), ("lowestHealth", None), ("finalHealth", 99),
                             ("finalHealth", float("nan")), ("odorCleared", False), ("odorCleared", None),
                             ("autoImproved", 61), ("routeFailures", 1), ("appVersion", "0.0.7")]:
            with self.subTest(field=field, value=value):
                original = r[field]
                r[field] = value
                self.assertEqual(result(), "review_required")
                r[field] = original

    def test_household_requires_both_people_handoff_talk_and_shared_clock(self):
        self.marker["runIds"] = ["0"]
        r = self.runs[0]
        r["configuration"].update(workload="residential-v7-household", materialBatches=59, geometryTriangles=8726)
        r.update(appVersion="0.0.9", residentDistance=48.0, residentArrivals=9, lifeActions=11,
                 lifeMask=63, lifeMinutes=450.0, autoCompleted=11, autoImproved=63, routeFailures=0,
                 moodMask=49, lowestHealth=99.3, finalHealth=100, odorCleared=True,
                 secondDistance=22.0, secondArrivals=3, secondCompleted=2, secondImproved=1,
                 reservationWaits=1, handoffs=1, memberSwitches=2, conversations=1, clockDrift=0)
        def result():
            return check_suite(self.marker, [r], self.session, self.rev, "household")["result"]
        self.assertEqual(result(), "automated_checks_passed")
        for field, value in [("secondDistance", 0), ("secondArrivals", 1), ("secondCompleted", 0),
                             ("secondImproved", 2), ("reservationWaits", 0), ("handoffs", 0), ("handoffs", 2),
                             ("memberSwitches", 1), ("conversations", 0), ("clockDrift", .01), ("clockDrift", None),
                             ("moodMask", None), ("moodMask", 48), ("moodMask", 7), ("moodMask", 511),
                             ("lowestHealth", 100), ("lowestHealth", None), ("finalHealth", 99),
                             ("finalHealth", float("nan")), ("odorCleared", False), ("odorCleared", None),
                             ("autoImproved", 61), ("routeFailures", 1), ("appVersion", "0.0.7")]:
            with self.subTest(field=field, value=value):
                original = r[field]
                r[field] = value
                self.assertEqual(result(), "review_required")
                r[field] = original

    def test_relationships_requires_each_direction_and_reconciliation(self):
        self.marker["runIds"] = ["0"]
        r = self.runs[0]
        r["configuration"].update(workload="residential-v8-relationships", materialBatches=59, geometryTriangles=8726)
        r.update(appVersion="0.0.10", residentDistance=48.0, residentArrivals=9, lifeActions=11,
                 lifeMask=63, lifeMinutes=450.0, autoCompleted=11, autoImproved=63, routeFailures=0,
                 moodMask=49, lowestHealth=99.3, finalHealth=100, odorCleared=True,
                 secondDistance=22.0, secondArrivals=3, secondCompleted=2, secondImproved=1,
                 reservationWaits=1, handoffs=1, memberSwitches=2, conversations=4, clockDrift=0,
                 socialMask=58, socialRefusals=1, friendshipA=6, friendshipB=-3,
                 romanceA=-2, romanceB=-5, conflictResolved=True)
        def result():
            return check_suite(self.marker, [r], self.session, self.rev, "relationships")["result"]
        self.assertEqual(result(), "automated_checks_passed")
        for field, value in [("friendshipA", -3), ("friendshipB", 6), ("romanceA", 0),
                             ("romanceB", None), ("conflictResolved", False), ("socialMask", 26),
                             ("socialRefusals", True), ("socialRefusals", 0), ("secondDistance", 0), ("secondArrivals", 1), ("secondCompleted", 0),
                             ("secondImproved", 2), ("reservationWaits", 0), ("handoffs", 0), ("handoffs", 2),
                             ("memberSwitches", 1), ("conversations", 0), ("clockDrift", .01), ("clockDrift", None),
                             ("moodMask", None), ("moodMask", 48), ("moodMask", 7), ("moodMask", 511),
                             ("lowestHealth", 100), ("lowestHealth", None), ("finalHealth", 99),
                             ("finalHealth", float("nan")), ("odorCleared", False), ("odorCleared", None),
                             ("autoImproved", 61), ("routeFailures", 1), ("appVersion", "0.0.7")]:
            with self.subTest(field=field, value=value):
                original = r[field]
                r[field] = value
                self.assertEqual(result(), "review_required")
                r[field] = original

    def test_family_requires_both_stages_in_one_run(self):
        self.marker["runIds"] = ["0"]
        r = self.runs[0]
        r["configuration"].update(workload="residential-v9-family", materialBatches=59, geometryTriangles=8726)
        r.update(appVersion="0.0.12", residentDistance=48.0, residentArrivals=9, lifeActions=11,
                 lifeMask=63, lifeMinutes=450.0, autoCompleted=11, autoImproved=63, routeFailures=0,
                 moodMask=49, lowestHealth=99.3, finalHealth=100, odorCleared=True,
                 secondDistance=22.0, secondArrivals=3, secondCompleted=2, secondImproved=1,
                 reservationWaits=1, handoffs=1, memberSwitches=2, conversations=7, clockDrift=0,
                 socialMask=3386, socialRefusals=1, friendshipA=45, friendshipB=31,
                 romanceA=0, romanceB=0, conflictResolved=True, weddings=1, divorces=1, familyCount=5,
                 engagementPassed=True, marriagePassed=True, familyRestored=True, kinshipGuard=True)
        def result():
            return check_suite(self.marker, [r], self.session, self.rev, "family")["result"]
        self.assertEqual(result(), "automated_checks_passed")
        for field, value in [("friendshipA", -3), ("friendshipB", 6), ("romanceA", -1),
                             ("appVersion", "0.0.10"), ("socialMask", 58), ("familyCount", 4), ("divorces", 0),
                             ("weddings", True), ("engagementPassed", 1), ("marriagePassed", False),
                             ("familyRestored", None), ("kinshipGuard", False), ("conversations", 6),
                             ("romanceB", None), ("conflictResolved", False), ("socialMask", 26),
                             ("socialRefusals", True), ("socialRefusals", 0), ("secondDistance", 0), ("secondArrivals", 1), ("secondCompleted", 0),
                             ("secondImproved", 2), ("reservationWaits", 0), ("handoffs", 0), ("handoffs", 2),
                             ("memberSwitches", 1), ("conversations", 0), ("clockDrift", .01), ("clockDrift", None),
                             ("moodMask", None), ("moodMask", 48), ("moodMask", 7), ("moodMask", 511),
                             ("lowestHealth", 100), ("lowestHealth", None), ("finalHealth", 99),
                             ("finalHealth", float("nan")), ("odorCleared", False), ("odorCleared", None),
                             ("autoImproved", 61), ("routeFailures", 1), ("appVersion", "0.0.7")]:
            with self.subTest(field=field, value=value):
                original = r[field]
                r[field] = value
                self.assertEqual(result(), "review_required")
                r[field] = original

        r["configuration"]["workload"] = "residential-v10-alice"
        r["appVersion"] = "0.0.13"
        def alice_result():
            return check_suite(self.marker, [r], self.session, self.rev, "alice")["result"]
        self.assertEqual(alice_result(), "automated_checks_passed")
        self.assertEqual(result(), "review_required")
        for field, value in [("familyRestored", False), ("kinshipGuard", False),
                             ("appVersion", "0.0.12"), ("familyCount", 4), ("routeFailures", 1)]:
            with self.subTest(alice=field):
                original = r[field]
                r[field] = value
                self.assertEqual(alice_result(), "review_required")
                r[field] = original
        r["configuration"]["workload"] = "residential-v9-family"
        self.assertEqual(alice_result(), "review_required")

        r["configuration"]["workload"] = "residential-v11-nursery"
        r.update(appVersion="0.0.15", familyCount=6, pregnancyPassed=True, births=1,
                 careCount=5, careMask=31, nurseryRestored=True, sleepRecovered=True)
        def nursery_result():
            return check_suite(self.marker, [r], self.session, self.rev, "nursery")["result"]
        self.assertEqual(nursery_result(), "automated_checks_passed")
        self.assertEqual(alice_result(), "review_required")
        for field, value in [("pregnancyPassed", False), ("sleepRecovered", False), ("nurseryRestored", None),
                             ("births", 2), ("births", True), ("careCount", 4), ("careMask", 30),
                             ("familyCount", 5), ("appVersion", "0.0.13"), ("kinshipGuard", False),
                             ("familyRestored", False), ("routeFailures", 1), ("autoImproved", 61)]:
            with self.subTest(nursery=field):
                original = r[field]
                r[field] = value
                self.assertEqual(nursery_result(), "review_required")
                r[field] = original

        r["configuration"].update(workload="residential-v12-toddler", materialBatches=64)
        r.update(appVersion="0.0.17", birthdays=1, walking=3, building=3, stepsObserved=True,
                 blocksObserved=True, toddlerRestored=True)

        def toddler_result():
            return check_suite(self.marker, [r], self.session, self.rev, "toddler")["result"]
        self.assertEqual(toddler_result(), "automated_checks_passed")
        self.assertEqual(nursery_result(), "review_required")
        for field, value in [("birthdays", True), ("birthdays", 2), ("walking", 2), ("building", 4),
                             ("stepsObserved", False), ("blocksObserved", None), ("toddlerRestored", 1),
                             ("careMask", 15), ("births", 0), ("routeFailures", 1), ("sleepRecovered", False),
                             ("nurseryRestored", False), ("appVersion", "0.0.15")]:
            with self.subTest(toddler=field):
                original = r.pop(field)
                self.assertEqual(toddler_result(), "review_required")
                r[field] = value
                self.assertEqual(toddler_result(), "review_required")
                r[field] = original
        r["configuration"]["materialBatches"] = 65
        self.assertEqual(toddler_result(), "review_required")

    def test_interruption(self):
        self.marker["result"] = "interrupted_background"
        self.runs.pop()
        self.assertEqual(self.check()["result"], "review_required")

    def test_wrong_version(self):
        self.runs[0]["appVersion"]="0.0.1"
        self.assertEqual(self.check()["result"], "review_required")

    def test_thermal(self):
        self.runs[1]["thermal"]["startTempC"]=36
        self.assertTrue(any("temperature mismatch" in e for e in self.check()["issues"]))

    def test_outlier(self):
        self.runs[6]["analysis"]["overall"]["framesOver100Ms"]=1
        self.assertTrue(any("outlier" in e for e in self.check()["issues"]))

    def test_overhead(self):
        self.runs[1]["analysis"]["overall"]["averageFps"]=55
        self.assertTrue(any("observer overhead" in e for e in self.check()["issues"]))

    def test_long_degradation(self):
        self.runs[6]["analysis"]["lastFiveMinutes"]["averageFps"]=50
        self.assertTrue(any("degradation" in e for e in self.check()["issues"]))

    def test_other_session_ignored(self):
        other=copy.deepcopy(self.runs[0]); other["suiteId"]="different"
        self.runs.append(other)
        self.assertEqual(self.check()["runCount"], 7)


if __name__ == "__main__":
    unittest.main()
