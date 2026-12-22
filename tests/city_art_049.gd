extends SceneTree
var failures:=0
func _initialize(): run.call_deferred()
func check(ok:bool,label:String):
	if not ok: failures+=1;printerr("FAIL ",label)
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	for i in range(100):
		if game.boot_ready: break
		await process_frame
	check(game.boot_ready,"main initialized")
	if not game.boot_ready: quit(2);return
	check(game.boulevard.cars.size()==10,"traffic roots unchanged")
	for car in game.boulevard.cars:
		check(car.has_meta("mobile"),"traffic nav exclusion retained")
		check(car.find_children("CityArt049_*","Node3D",false,false).size()==1,"new vehicle presentation installed")
	var roof:Node3D=game.district.roofs.home
	check(roof.has_node("CityArt049_house"),"lab house upper installed")
	check(not roof.find_children("*","Node3D",true,false).is_empty(),"roof group")
	var art=load("res://city_art_049.gd")
	var stage:=Node3D.new();root.add_child(stage)
	check(art.furniture(stage,"bed",Vector3(3,1.58,2.75)),"bed fits original footprint")
	check(stage.get_child_count()>0,"bed has rendered geometry")
	for n in stage.get_children():
		check(n is MeshInstance3D and n.material_override!=null,"existing furniture tint/finish interface")
	var s:Dictionary=game.graphics_settings.values
	game.graphics_settings.choose("high")
	var library=load("res://surface_library_048.gd")
	var material=library.surface("brick",Color.WHITE,"brick")
	check(material.normal_enabled and material.normal_texture!=null,"lab normal map high quality")
	game.graphics_settings.choose("low")
	check(not material.normal_enabled and material.albedo_texture!=null,"low keeps material color texture")
	game.graphics_settings.choose("medium")
	game.open_world(false)
	check(game.running and game.host_server.world.npc_047.agents.size()==176,"same 176 permanent citizens")
	print("NAV_REVISION ",game.roads.revision," world NPC ",game.host_server.world.npc_047.agents.size())
	print("PASS city art invariants" if failures==0 else "FAIL city art")
	quit(1 if failures else 0)
