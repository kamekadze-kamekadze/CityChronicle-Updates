import copy
import unittest
from run_qualification import check_suite, MODES


class QualificationTests(unittest.TestCase):
    def setUp(self):
        self.rev = "a"*40
        self.session = "b"*32
        self.marker = dict(sessionId=self.session, sourceRevision=self.rev,
                           result="completed", buildGuid="build", runIds=[str(i) for i in range(7)])
        metrics = dict(averageFps=59.85, p95Ms=16.71, framesOver100Ms=0)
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
