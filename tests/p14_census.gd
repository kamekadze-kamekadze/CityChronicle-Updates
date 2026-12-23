extends RefCounted
# Scratch-only loop counters; never combined with clean or scoped timing.
static var counts: Dictionary = {}
static func add(key: String, delta: int = 1) -> void:
	counts[key] = int(counts.get(key,0)) + delta
