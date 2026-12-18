extends RefCounted
## Guest session state only. The host owns all world data and command ordering.
const MAX_BACKOFF_MS = 8000
const MAX_BODY_BYTES = 2 * 1024 * 1024
var mode = ""
var endpoint = ""
var room = ""
var attempts = 0
var retry_at = 0
var sent_at = -1
var latency_ms = -1
var reason = ""

func begin(kind, address, invite = ""):
	stop()
	mode = kind
	endpoint = address
	room = invite

func stop():
	mode = ""
	endpoint = ""
	room = ""
	attempts = 0
	retry_at = 0
	sent_at = -1
	latency_ms = -1
	reason = ""

func active():
	return mode != ""

func ready(now):
	return active() and now >= retry_at

func retry(now, message = "Нет ответа"):
	var wait_ms = mini(MAX_BACKOFF_MS, 1000 << attempts)
	attempts = mini(attempts + 1, 3)
	retry_at = now + wait_ms
	sent_at = -1
	latency_ms = -1
	reason = message
	return wait_ms

func sent(now):
	sent_at = now

func accept(now):
	if sent_at >= 0: latency_ms = maxi(0, now - sent_at)
	sent_at = -1
	attempts = 0
	retry_at = 0
	reason = ""

static func is_number(value):
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value)

static func valid_snapshot(data):
	if not data is Dictionary: return false
	if not data.get("me") is Dictionary or not data.get("players") is Array: return false
	if data.players.is_empty() or data.players.size() > 5: return false
	if not is_number(data.get("minutes")) or data.minutes < 0 or data.minutes > 100000000000.0: return false
	if not data.get("prices") is Dictionary: return false
	for p in [data.me] + data.players:
		if not p is Dictionary or not p.get("name") is String or not p.get("place") is String or not p.get("msg") is String:
			return false
		if not is_number(p.get("id")) or not is_number(p.get("room")): return false
	return is_number(data.me.get("seq")) and is_number(data.me.get("cash"))

static func acknowledgement(pending, data):
	if not pending.has("seq"): return ""
	if data.get("rejected_seq") == pending.seq: return "rejected"
	if data.me.seq >= pending.seq: return "confirmed"
	if data.me.seq < pending.seq - 1: return "gap"
	return ""
