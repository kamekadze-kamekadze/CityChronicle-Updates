extends SceneTree
## Zoom in on the real far LOD inside the real city specifically to audit
## material equivalence and preserved wardrobe; no synthetic image generation.
var game:Node
var dest:String
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if not dest.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func run():
	seed(490049)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.open_world(false);game.set_process(false);game.ui.hide()
	game.graphics_settings.choose("medium")
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mon:=root.get_node_or_null("PerformanceMonitor")
	if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
	var cases=[["polo",[1,1,0,1,0,1,0,1]],["jacket",[0,0,2,2,0,0,2,0]],["uniform",[1,0,1,2,0,0,0,0]]]
	for row in cases:
		var actor:Node3D=game.person("",1,row[1],24,"barista" if row[0]=="uniform" else "")
		actor.position=game.roads.point(game.roads.nearest(Vector2(1.8,3.2)))
		actor.rotation.y=0.
		for label in game.find_children("*","Label3D",true,false):
			if label.get_parent().has_meta("mobile"):label.hide()
		var v=actor.get_node("CharacterVisual")
		v.override_level=2;v.set_process(false)
		var target:=actor.position+Vector3(0,.87,0)
		game.camera.size=2.10;game.camera.position=target+Vector3(.12,.12,2.25)
		game.camera.look_at(target)
		game.district.clock=-1;game.district.update(game,720,"square")
		RenderingServer.render_loop_enabled=true
		for packed in [false,true]:
			actor.set_meta("professional_far_049",packed)
			v.refresh_now()
			if not v.professional_active or v.model.get_meta("professional_049_packed",false)!=packed:printerr("PACK_CLOSE_FAILED ",row[0]," ",packed);quit(4);return
			v._play("idle",0.,.31,0.)
			v.animation.advance(0.)
			for i in 5:await process_frame
			var frame:=root.get_texture().get_image()
			if frame.save_png(dest.path_join(row[0]+("_packed" if packed else "_source")+".png"))!=OK:quit(5);return
			print("PACK_CLOSE_CAPTURE ",row[0]," packed=",packed," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		actor.free()
	print("PACK_CLOSE_DONE registry=",game.host_server.world.npc_047.agents.size())
	quit()
