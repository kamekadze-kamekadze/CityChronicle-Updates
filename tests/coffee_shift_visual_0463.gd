extends SceneTree

func _initialize() -> void:
	finish.call_deferred()

func finish() -> void:
	var visual_script := load("res://coffee_shift_visual_0463.gd")
	if visual_script == null:
		push_error("FAIL coffee shift presentation missing")
		quit(1)
		return
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(-5.75, 2, 4.8)
	camera.make_current()
	var worker = visual_script.new()
	worker.sync(stage, "square", {"id":1,"name":"Мила Орлова","stage":"serving"}, null)
	if not check(worker.actor == null, "do not instantiate employee outside café"): return
	worker.sync(stage, "cafe", {"id":1,"name":"Мила Орлова","stage":"waiting"}, null)
	if not check(is_instance_valid(worker.actor) and worker.visual.look.uniform == "barista", "use existing uniform and unified character"): return
	var actor_id: int = worker.actor.get_instance_id()
	worker.tick(0.2)
	worker.visual.refresh_now()
	if not check(worker.visual.has_modern_model(), "working employee has real animated rig"): return
	worker.sync(stage, "cafe", {"id":1,"name":"Мила Орлова","stage":"serving"}, null)
	worker.tick(0.32)
	worker.visual.set_pose_now(0.32)
	if not check(worker.actor.get_instance_id() == actor_id and worker.cup.visible and worker.actor.has_meta("character_right_target") and worker.visual.active_pose == "prop", "serving reuses the actor and retargets actual rig"): return
	var first: Vector3 = worker.cup.position
	worker.tick(0.35)
	if not check(worker.cup.position.distance_to(first) > 0.02, "serving animates the real hand target and cup"): return
	worker.sync(stage, "cafe", {"id":1,"name":"Мила Орлова","stage":"waiting"}, null)
	if not check(not worker.cup.visible and not worker.actor.has_meta("character_right_target"), "waiting clears the prop without replacing actor"): return
	worker.sync(stage, "cafe", {}, null)
	if not check(worker.actor == null, "closed or ended shift removes worker"): return
	await process_frame
	if not check(stage.get_child_count() == 1, "employee and prop cleaned up together"): return
	print("PASS coffee shift visual authority, uniform, real rig and cleanup")
	quit(0)

func check(condition: bool, label: String) -> bool:
	if not condition:
		push_error("FAIL " + label)
		quit(1)
	return condition
