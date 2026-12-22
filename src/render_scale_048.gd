extends RefCounted
## Downshift after 2 seconds of sustained slowness, upshift after 5 stable seconds.
var scale := 1.0
var ceiling := 1.0
var floor_scale := 0.60
var frame_budget := 1.0 / 30.0
var slow := 0.0
var fast := 0.0
var settle := 0.0
var reason := "fixed"
var changes := 0

func configure(maximum: float, fps: int, minimum: float):
	ceiling = maximum
	floor_scale = minf(minimum, maximum)
	scale = ceiling
	# Adapt only on explicit opt-in, using the selected frame budget.
	frame_budget = 1.0 / clampi(fps, 30, 120)
	reason = "configured"
	changes = 0
	slow = 0.0
	fast = 0.0
	settle = 0.8

func observe(delta: float) -> float:
	return observe_metrics(delta, null, null, null, false)

func observe_metrics(delta: float, gpu_ms: Variant, cpu_ms: Variant, thermal: Variant, memory_pressure: bool) -> float:
	# Menu loads, app resume and debugger pauses are not GPU samples.
	if delta <= 0.0 or delta > 0.20:
		slow = 0.0
		fast = 0.0
		return scale
	settle -= delta
	if settle > 0.0: return scale
	var budget_ms := frame_budget * 1000.0
	var gpu_known := gpu_ms != null and float(gpu_ms) > 0.0
	var cpu_known := cpu_ms != null and float(cpu_ms) > 0.0
	var cpu_limited := cpu_known and float(cpu_ms) >= budget_ms and (not gpu_known or float(cpu_ms) >= float(gpu_ms) * 1.1)
	var gpu_limited := gpu_known and float(gpu_ms) > budget_ms * 1.1 and (not cpu_known or float(gpu_ms) > float(cpu_ms) * 1.2)
	var pressure := memory_pressure or (thermal != null and int(thermal) >= 3)
	if cpu_limited:
		slow = 0.0
		fast = 0.0
		reason = "cpu_limited"
		return scale
	if delta > frame_budget * 1.18 and (gpu_limited or not gpu_known):
		slow += delta
		fast = 0.0
	elif delta <= frame_budget * 1.08 and not pressure and (not gpu_known or float(gpu_ms) < budget_ms * 0.85):
		fast += delta
		slow = 0.0
	else:
		slow = 0.0
		fast = 0.0
	if slow >= 2.0 and scale > floor_scale:
		scale = maxf(floor_scale, scale - 0.05)
		reason = "gpu_limited" if gpu_limited else "frame_only_unconfirmed"
		changes += 1
		settle = 1.0
	elif fast >= 5.0 and scale < ceiling:
		scale = minf(ceiling, scale + 0.05)
		reason = "recovered"
		changes += 1
		settle = 1.0
	else:
		return scale
	slow = 0.0
	fast = 0.0
	return scale
