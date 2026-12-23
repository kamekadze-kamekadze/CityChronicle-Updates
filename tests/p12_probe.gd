extends RefCounted
# Scratch-only, strict LIFO on the synchronous host step; record inclusive and child time.
static var active := false
static var totals := {}
static var frames := []
static func reset():
	totals = {}; frames = []; active = true
static func enter(label: String):
	if active: frames.append([label,Time.get_ticks_usec(),0])
static func leave():
	if not active: return
	var f: Array = frames.pop_back()
	var elapsed := Time.get_ticks_usec()-int(f[1])
	var total: Array = totals.get(f[0],[0,0,0])
	total[0] += 1; total[1] += elapsed; total[2] += elapsed-int(f[2])
	totals[f[0]] = total
	if not frames.is_empty(): frames[-1][2] += elapsed
static func readout() -> Dictionary:
	assert(frames.is_empty())
	return totals
