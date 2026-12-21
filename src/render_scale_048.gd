extends RefCounted
## Downshift after 2 seconds of sustained slowness, upshift after 5 stable seconds.
var scale := 1.0
var ceiling := 1.0
var floor_scale := 0.60
var frame_budget := 1.0 / 30.0
var slow := 0.0
var fast := 0.0
var settle := 0.0

func configure(maximum: float, fps: int, minimum: float):
	ceiling = maximum
	floor_scale = minf(minimum, maximum)
	scale = ceiling
	# The adaptive floor targets 30 rather than forcing high refresh at low quality.
	frame_budget = 1.0 / mini(fps, 30)
	slow = 0.0
	fast = 0.0
	settle = 0.8

func observe(delta: float) -> float:
	# Menu loads, app resume and debugger pauses are not GPU samples.
	if delta <= 0.0 or delta > 0.20:
		slow = 0.0
		fast = 0.0
		return scale
	settle -= delta
	if settle > 0.0: return scale
	if delta > frame_budget * 1.22:
		slow += delta
		fast = 0.0
	elif delta <= frame_budget * 1.08:
		fast += delta
		slow = 0.0
	else:
		slow = 0.0
		fast = 0.0
	if slow >= 2.0 and scale > floor_scale:
		scale = maxf(floor_scale, scale - 0.05)
		settle = 1.0
	elif fast >= 5.0 and scale < ceiling:
		scale = minf(ceiling, scale + 0.05)
		settle = 1.0
	else:
		return scale
	slow = 0.0
	fast = 0.0
	return scale
