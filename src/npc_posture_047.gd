extends RefCounted
## Presentation-only bridge into the original rig. No new meshes, clips or
## gameplay actions are created here. Off-screen/instanced interiors never call it.
const MODES := ["idle","sit","talk","food","work"]
const BENCH_HEIGHT := 0.505 # Park seat top above the actor's existing ground origin.

static func choose(task: String, place: String, is_seated: bool) -> String:
	match task:
		"social": return "talk"
		"eat","eat_cafe": return "food"
		"work": return "work" if place == "cafe" else "idle"
		"rest": return "sit" if is_seated else "idle"
	return "idle"

static func park_seat(slot: int, y: float) -> Vector3:
	var x := -5.57 if posmod(slot,2)==0 else 5.57
	var z := 15.55 if posmod(slot,4)<2 else 16.45
	return Vector3(x,y,z)

static func park_approach(slot: int) -> Vector2:
	var p := park_seat(slot,0.0)
	# These are the nearest distinct cells that survive indexing actual park furniture.
	return Vector2(signf(p.x)*4.5,15.5 if posmod(slot,4)<2 else 16.5)

static func seat_heading(slot: int) -> float:
	return PI*0.5 if posmod(slot,2)==0 else -PI*0.5

static func apply(actor: Node3D, visual, mode: String, pace: float, seconds: float, talking: bool) -> void:
	var motion := "idle"
	var pose := ""
	var action := ""
	var grip := Vector3.INF
	if talking:
		motion = "talk"
	elif pace > 0.12:
		motion = "run" if pace >= 4.9 else "walk"
	else:
		match mode:
			"talk":
				motion = "talk"
			"sit":
				pose = "sit"
				action = "bench"
			"food":
				pose = "domestic"
				action = "food"
				var lift := 0.5-0.5*cos(seconds*2.7)
				grip = actor.to_global(Vector3(0.27,1.05,0.43).lerp(Vector3(0.045,1.48,0.23),lift))
			"work":
				pose = "prop"
				action = "shift"
				var prep := sin(seconds*2.75)
				grip = actor.to_global(Vector3(0.23+0.09*prep,1.0+0.08*cos(seconds*2.75),0.44))
	if str(actor.get_meta("character_pose","")) != pose: actor.set_meta("character_pose",pose)
	if str(actor.get_meta("character_action","")) != action: actor.set_meta("character_action",action)
	if pose == "sit":
		if not actor.has_meta("character_seat_height"): actor.set_meta("character_seat_height",BENCH_HEIGHT)
	elif actor.has_meta("character_seat_height"): actor.remove_meta("character_seat_height")
	if grip.is_finite(): actor.set_meta("character_right_target",grip)
	elif actor.has_meta("character_right_target"): actor.remove_meta("character_right_target")
	visual.explicit_motion = motion
	visual.explicit_speed = maxf(0.0,pace)
