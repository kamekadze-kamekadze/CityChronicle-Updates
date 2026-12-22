extends SceneTree
## Actual main host opens a rented apartment and captures its live
## FlatView SubViewport. Synthetic furnishings only, no owner saves.
var dest:String
var game:Node
var flat:Node
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if not dest.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func shot(id:String,focus:Vector3,eye:Vector3,size:float,minute:int,lamps:bool)->bool:
	game.latest.minutes=minute
	game.me.light=lamps
	game.me.dim=false
	flat.refresh_room_state()
	flat.camera.size=size
	flat.camera.position=eye
	flat.camera.look_at(focus)
	flat.reveal(false,.42)
	for i in 8:await process_frame
	var frame:Image=flat.view.get_texture().get_image()
	if frame==null or frame.save_png(dest.path_join(id+".png"))!=OK:return false
	print("ACTUAL_FLAT_CAPTURE ",id," ",frame.get_size()," minute=",minute," lamp=",lamps," original=",game.original_street_049.active)
	return true
func run():
	DirAccess.make_dir_recursive_absolute(dest)
	seed(490049)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	var deadline:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(2);return
	game.tutorial=false
	game.capital.select(2)
	game.open_world(false)
	var host=game.host_server
	var owner:String=host.owner
	var p:Dictionary=host.world.players[owner]
	p.style=[1,0,0,1,0,0,0,0];p.look=0
	host.request({"key":owner,"seq":int(p.seq)+1,"action":"test_cash_30"})
	game.show_world(host.request({"key":owner,"seq":int(p.seq)+1,"action":"estate:rent:4"}))
	p=host.world.players[owner]
	p.layouts={"4":{"lamp":[11.0,-3.15,0],"chair@1":[15.2,.1,0],"plant":[15.35,2.8,0],"washer":[1.9,1.35,0],"basin":[.63,1.35,0],
		"coffee":[3.25,.10,0],"micro":[6.2,-.75,0],"hood":[6.2,1.65,0],"counter":[3.35,1.7,0],"drawer@2":[5.0,1.65,0],
		"tv":[13,2.5,2],"night":[6.92,-3.1,0],"chest@3":[9.0,2.2,0],"office@2":[17,.15,0],"shelf":[19.,-.6,0]}}
	game.show_world(host.request({"key":owner}))
	for i in 6: await process_frame
	if not is_instance_valid(game.home_view) or not is_instance_valid(game.home_view.flat):quit(3);return
	flat=game.home_view.flat
	var garden:Node3D=flat.stage.find_child("OriginalGarden049",true,false)
	if garden==null:printerr("FAIL actual flat exterior garden missing");quit(5);return
	print("ACTUAL_FLAT_GARDEN ",garden.get_meta("original_049_plant_counts",{}))
	game.set_process(false);game.home_view.set_process(false);flat.set_process(false)
	game.graphics_settings.choose("medium")
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=true
	var actor:Node3D=flat.actor
	actor.position=Vector3(10.1,.1,.4)
	var visual=actor.get_node_or_null("CharacterVisual")
	if visual:
		visual.override_level=0;visual.refresh_now()
		print("ACTUAL_FLAT_MODEL professional=",visual.professional_active," room=",game.me.room)
	var shots=[
		["overview",Vector3(9.5,.5,0),Vector3(18,15,15),22.,720,false],
		["kitchen",Vector3(4.75,1.15,-1.2),Vector3(7.0,5.0,4.5),8.1,720,false],
		["workspace",Vector3(17,1.15,-1.4),Vector3(19.2,5.2,4.2),8.1,720,false],
		["living",Vector3(13,1.02,-2),Vector3(15.9,5.1,3.8),9.2,720,false],
		["bed",Vector3(9,.7,-2.0),Vector3(10.5,4.5,2.7),6.0,720,false],
		["bath",Vector3(1.2,.7,-1),Vector3(2.2,5.0,4.7),5.8,720,false],
		["garden",Vector3(-1.0,.7,.8),Vector3(-7.0,5.2,5.9),8.6,720,false],
		["living_night",Vector3(13,1.02,-2),Vector3(15.9,5.1,3.8),9.2,0,true],
	]
	for row in shots:
		if not await shot(row[0],row[1],row[2],row[3],row[4],row[5]):quit(4);return
	# Luxury SKU fixture in the same actual apartment: retain existing
	# saved item identity and remove base bed for the synthetic comparison.
	if flat.models.has("bed"):
		flat.models.bed.hide()
		flat.furniture("bed@4",[9,-2.25,0])
		if not await shot("luxury_bed",Vector3(9,1.25,-2.0),Vector3(10.5,5.5,3.3),8.6,720,false):quit(4);return
	print("ACTUAL_FLAT_DONE room=",game.me.room," models=",flat.models.size()," npc=",host.world.npc_047.agents.size())
	quit(0)
