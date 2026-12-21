extends SceneTree
## Local authoring QA, rendering the real Lab world on the selected display driver.
const Actor = preload("res://benchmark/character_483.gd")
var lab: Node
var out: String
func _initialize():
	out = OS.get_environment("CC483_CHARACTER_CAP")
	if not out.is_absolute_path() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	run.call_deferred()

func run():
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://benchmark/benchmark_481.tscn")
	await process_frame
	await process_frame
	lab = current_scene
	lab.set_process(false)
	lab.ui.hide()
	lab.animation = false
	lab._time(2)
	lab._set_preset(2)
	for label in ["face","face_hair","actor_hand","actor"]:
		lab.set_target(label)
		if not await shot(label+"-482"):
			quit(1); return
	# Leave fixed pose, lighting and other street assets unmodified for comparison.
	lab.actor_full.queue_free()
	lab.actor_low.queue_free()
	lab.actor_full = Actor.build(true)
	lab.actor_low = Actor.build(false)
	lab.assets.actor = lab.actor_full
	lab.mode_flags.actor = Actor
	lab.add_child(lab.actor_full)
	lab.add_child(lab.actor_low)
	lab.actor_low.position = lab.originals.actor
	for p in range(6):
		lab._set_preset(p)
		lab.set_target("face")
		if not await shot("eye-tier%d-483" % p):
			quit(1); return
	lab._set_preset(2)
	for label in ["face","face_side","face_hair","actor_hand","actor"]:
		lab.set_target(label)
		if not await shot(label+"-483"):
			quit(1); return
	lab.set_target("face_hair")
	for data in [["rear", Vector3(0.10,0.09,-0.48)], ["top", Vector3(0.03,0.48,0.13)]]:
		lab.camera.position = lab.target + data[1]
		lab.camera.look_at(lab.target)
		if not await shot("hair-"+data[0]+"-483"):
			quit(1); return
	quit(0)

func shot(name: String) -> bool:
	lab._animate(0.0,0.0)
	for i in range(4):
		await process_frame
	var im := root.get_texture().get_image()
	var ok := im != null and im.save_png(out.path_join(lab.renderer+"-"+name+".png")) == OK
	print("PASS" if ok else "FAIL", " render ", lab.renderer, " ", name, " ", lab.camera.transform)
	return ok
