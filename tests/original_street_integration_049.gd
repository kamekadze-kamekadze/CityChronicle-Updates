extends SceneTree
var failures:=0
func _initialize(): run.call_deferred()
func check(ok:bool,s:String):
	if not ok:failures+=1;printerr("FAIL ",s)
func count_triangles(node:Node3D)->int:
	var n:=0
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh is ArrayMesh:
			for i in mesh.mesh.get_surface_count():
				n+=mesh.mesh.surface_get_array_index_len(i)/3
	return n
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	var stop:=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<stop:await process_frame
	if not game.boot_ready:printerr("FAIL init");quit(2);return
	var orig=game.original_street_049
	check(orig.enabled(),"candidate flag")
	check(is_instance_valid(orig.house) and is_instance_valid(orig.cafe) and is_instance_valid(orig.setting),"actual main world original resources")
	if not is_instance_valid(orig.setting):quit(3);return
	print("ORIGINAL_STATIC_TRIANGLES house=",count_triangles(orig.house)," cafe=",count_triangles(orig.cafe)," street=",count_triangles(orig.setting))
	check(count_triangles(orig.house)==72588,"full original house triangles")
	check(count_triangles(orig.cafe)==47282,"full original cafe triangles")
	check(count_triangles(orig.setting)==90240,"full original street triangles")
	var originals:=0
	for i in range(game.boulevard.cars.size()):
		var car=game.boulevard.cars[i]
		if car.has_meta("original_483_vehicle"):
			originals+=1
			var m: Node3D=car.get_meta("original_483_vehicle")
			check(m.get_meta("wheels",[]).size()>=4 and not m.get_meta("doors",[]).is_empty(),"original wheels and doors "+str(i))
			var len_m:float=car.get_meta("original_483_length",0.0)
			var width_m:float=car.get_meta("original_483_width",0.0)
			check(width_m<=2.05 and is_equal_approx(car.scale.x*3.2,len_m),"existing traffic separation matches hull width/length")
			print("VEHICLE_ENVELOPE ",i," ",len_m," x ",width_m)
		check(car.has_meta("mobile"),"traffic route authority unchanged")
	check(originals==10,"original five buses/four taxis and sedan variant")
	var revision: int = game.roads.revision
	game.open_world(false)
	check(game.running and game.host_server.world.npc_047.agents.size()==176,"all residents")
	check(game.roads.revision==revision,"no navigation rebuild from art")
	print("ORIGINAL_WORLD revision=",revision," NPC=",game.host_server.world.npc_047.agents.size()," vehicles=",originals," failures=",failures)
	quit(0 if failures==0 else 4)
