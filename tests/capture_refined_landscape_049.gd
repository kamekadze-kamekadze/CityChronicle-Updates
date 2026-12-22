extends SceneTree
const City=preload("res://city.gd")
var dest:String
var game:Node
var failures:=0
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if not dest.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func capture(id:String,pos:Vector3,target:Vector3,minute:int,place:String):
	game.camera.position=pos
	game.camera.look_at(target)
	game.district.clock=-1
	game.district.update(game,minute,place)
	for i in 3:await process_frame
	var image:=root.get_texture().get_image()
	if image.save_png(dest.path_join(id+".png"))!=OK:failures+=1
	print("ACTUAL_COMMERCIAL_CAPTURE ",id," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func run():
	DirAccess.make_dir_recursive_absolute(dest)
	seed(490049)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.nickname.text="QA stores";game.capital.select(2);game.open_world(false)
	if not game.running:quit(3);return
	var h=game.host_server
	game.graphics_settings.choose("medium")
	var art=game.original_street_049.landscape_art
	for tree_root in [art.garden,art.trail,art.forest]:
		for batch in tree_root.find_children("*","MultiMeshInstance3D",true,false):
			if not batch.has_meta("original_049_pine_transforms"):continue
			for i in batch.multimesh.instance_count:
				if not batch.multimesh.get_instance_transform(i).is_equal_approx(batch.get_meta("original_049_pine_transforms")[i]):failures+=1
	print("RENDER_PINE_TRANSFORMS failures=",failures)
	game.set_process(false);game.ui.hide()
	var mon:=root.get_node_or_null("PerformanceMonitor")
	if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=true
	game.graphics_settings.choose("ultra")
	await capture("lilac_day",Vector3(1.5,4.6,-29.5),Vector3(0,.9,-36.5),720,"street")
	await capture("lilac_night",Vector3(1.5,4.6,-29.5),Vector3(0,.9,-36.5),1320,"street")
	await capture("north_paving",Vector3(-4,3.5,-20.1),Vector3(0,.6,-28.5),720,"street")
	print("LANDSCAPE_CAPTURES_DONE ",art.counts," failures=",failures)
	quit(4 if failures else 0)
