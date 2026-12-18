extends SceneTree
var failures = 0

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize():
	var script = load("res://network_session.gd")
	if not script:
		print("FAIL: policy missing")
		quit(1)
		return
	var session = script.new()
	session.begin("lan", "127.0.0.1:8787")
	check(session.ready(0), "initial connection is immediate")
	var first = session.retry(100)
	check(first == 1000 and not session.ready(1099) and session.ready(1100), "first retry has a real deadline")
	for i in range(7): session.retry(200)
	check(session.retry(200) == 8000 and not session.ready(8199) and session.ready(8200), "bounded backoff")
	session.sent(8100)
	session.accept(8220)
	check(session.latency_ms == 120 and session.retry_at == 0 and session.attempts == 0, "first valid snapshot clears retry and records round trip")
	check(session.valid_snapshot({"me": {}, "players": []}) == false, "incomplete snapshot ignored")
	check(session.acknowledgement({"seq": 7}, {"me": {"seq": 7}}) == "confirmed", "lost acknowledgement can be recovered")
	check(session.acknowledgement({"seq": 7}, {"me": {"seq": 6}}) == "", "original command awaits same sequence")
	check(session.acknowledgement({"seq": 7}, {"me": {"seq": 5}}) == "gap", "do not renumber a pending transaction after a rollback")
	check(session.acknowledgement({"seq": 7}, {"me": {"seq": 6}, "rejected_seq": 7}) == "rejected", "explicit rejection")
	session.stop()
	check(not session.active() and not session.ready(99999), "cancellation disables retries")
	if failures == 0: print("PASS network policy 0.3.9")
	quit(int(failures != 0))
