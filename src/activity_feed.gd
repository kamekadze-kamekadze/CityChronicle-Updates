extends RefCounted
## Local presentation only; events never execute an action or mutate the world.
const LIMIT := 40
var entries: Array[Dictionary] = []

func push(kind: String, message: String, now := -1):
	if message.strip_edges().is_empty(): return
	if now < 0: now = Time.get_ticks_msec()
	if kind == "Сеть" and not entries.is_empty():
		var last: Dictionary = entries.back()
		if last.kind == kind and last.message == message and now - last.time <= 15000:
			last.count += 1
			last.time = now
			return
	entries.append({"kind": kind, "message": message.left(380), "time": now, "count": 1})
	if entries.size() > LIMIT: entries.pop_front()
