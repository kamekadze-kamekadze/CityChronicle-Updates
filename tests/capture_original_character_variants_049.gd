extends SceneTree
## Images from the REAL main-world player created by show_world; synthetic
## host updates style/age in its isolated QA save. Not a separate lab scene.
var dest:String
var game:Node
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if not dest.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func shot(name:String,actor:Node3D,face:bool)->bool:
	var visual=actor.get_node("CharacterVisual")
	var h:float=actor.scale.y*visual.scale.y
	var target:=actor.position+Vector3(0,1.61*h if face else .87*h,0)
	game.camera.size=(.39 if face else 2.10)*h
	game.camera.position=target+Vector3(.045*h if face else .12*h,.016*h if face else .12*h,(.42 if face else 2.25)*h)
	game.camera.look_at(target)
	for i in 12:await process_frame
	var image:=root.get_texture().get_image()
	return image!=null and image.save_png(dest.path_join(name+".png"))==OK
func run():
	DirAccess.make_dir_recursive_absolute(dest)
	seed(490049)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	var deadline:=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false;game.open_world(false)
	var host=game.host_server
	var p:Dictionary=host.world.players[host.owner]
	game.set_process(false);game.ui.hide()
	game.graphics_settings.choose("medium")
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mon:=root.get_node_or_null("PerformanceMonitor")
	if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
	RenderingServer.render_loop_enabled=true
	var cases=[
		["boy",0,8,[0,0,0,0,0,0,0,0]],
		["man_cap",0,24,[0,0,2,1,0,1,0,3|(2<<2)|(3<<4)|(1<<6)]],
		["older_man",0,65,[0,2,1,2,0,0,0,2|(2<<2)|(2<<4)]],
		["girl",1,8,[1,1,3,0,0,0,0,1|(1<<4)]],
		["woman_glasses",1,24,[1,1,0,1,0,1,0,1|(1<<2)|(1<<4)]],
		["older_woman",1,65,[1,2,2,3,0,2,0,2|(3<<2)|(2<<4)]],
		["panama",1,24,[1,2,1,2,0,0,0,3<<6]],
		["beanie",0,24,[0,1,1,1,0,0,0,2<<6]],
	]
	for row in cases:
			if OS.get_environment("CC049_CAPTURE_SHORT")=="1" and row[0] not in ["boy","man_cap","woman_glasses","older_woman"]:continue
			var years:int=row[2]
			p.age=years;p.since=int(game.latest.minutes)
			p.style=row[3].duplicate()
			p.look=years%3
			game.show_world(host.request({"key":host.owner}))
			var actor:Node3D=game.people[p.id]
			var cell:Vector2i=game.roads.nearest(Vector2(1.8,3.2))
			actor.position=game.roads.point(cell)
			# Hide only name labels, not actual scenery/characters.
			for label in game.find_children("*","Label3D",true,false):
				if label.get_parent().has_meta("mobile"):label.hide()
			actor.rotation.y=0.
			var v=actor.get_node("CharacterVisual")
			v.override_level=0;v.refresh_now();v.set_process(false)
			if not v.professional_active:printerr("FAIL variant");quit(4);return
			game.district.clock=-1;game.district.update(game,720,"square")
			var name:String=row[0]
			if not await shot(name+"_full",actor,false) or not await shot(name+"_face",actor,true):quit(5);return
			print("ACTUAL_VARIANT_CAPTURE ",name," actor_id=",p.id," renderer=",RenderingServer.get_current_rendering_method())
		# Actual career shift changes the saved player's visible uniform.
	p.age=24;p.since=int(game.latest.minutes);p.style=[1,1,0,1,0,1,0,0]
	for action in ["career:hire:barista","cafe","career:start"]:
		game.show_world(host.request({"key":host.owner,"seq":int(p.seq)+1,"action":action}))
		await process_frame
	var worker:Node3D=game.people[p.id]
	var v=worker.get_node("CharacterVisual")
	v.override_level=0;v.refresh_now();v.set_process(false)
	if not v.professional_active or v.model.get_node_or_null("ProfessionalUniform")==null:
		printerr("FAIL actual host shift uniform ",game.me.get("work_uniform",""));quit(6);return
	worker.position=Vector3(-6,.1,-1.0);worker.rotation.y=0
	game.district.clock=-1;game.district.update(game,720,"cafe")
	if not await shot("barista_full",worker,false):quit(7);return
	print("ACTUAL_SHIFT ",game.me.get("work_uniform","")," source=main.tscn")
	var row:Dictionary=host.world.npc_047.agents["1"]
	game.coffee_employee.sync(game,"cafe",{"id":2,"stage":"waiting","name":row.name,"age":row.age,"style":row.style,"look":row.look},game.graphics_settings)
	var employee:Node3D=game.coffee_employee.actor
	var ev=employee.get_node("CharacterVisual")
	ev.override_level=0;ev.refresh_now();ev.set_process(false)
	if not ev.professional_active or ev.model.get_node_or_null("ProfessionalUniform")==null:printerr("FAIL actual coffee employee");quit(8);return
	employee.position=Vector3(-4.5,.1,.2);employee.rotation.y=0.
	if not await shot("employee_full",employee,false):quit(9);return
	print("ACTUAL_COFFEE_EMPLOYEE profile=registered id=1 synthetic worker snapshot")
	print("ACTUAL_VARIANTS_DONE npc=",host.world.npc_047.agents.size())
	quit(0)
