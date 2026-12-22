extends SceneTree
## Real main world candidate, synthetic profile. Verify actual property
## address/porch endpoints, imported generation-483 derived topology, and
## absence of duplicate primitive shells.
const Housing=preload("res://housing.gd")
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func triangles(node:Node3D)->int:
	var count:=0
	for n in node.find_children("*","MeshInstance3D",true,false):
		if n.mesh==null:continue
		for i in n.mesh.get_surface_count():count+=n.mesh.surface_get_array_index_len(i)/3
	return count
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(2);return
	var street=game.original_street_049
	check(street.active,"original first actual street")
	check(street.residential.size()==14,"8 resident buildings + 6 adjacent shells")
	check(game.landscape.original_north_houses.size()==8,"all eight actual north addresses")
	var seen:Dictionary={}
	for model in street.residential:
		var floors:int=model.get_meta("original_049_storeys")
		var address:int=model.get_meta("original_049_address")
		var n:=triangles(model)
		check(n==(63160 if floors==3 else 39400),"authored complete floor module geometry")
		if address>0:
			check(not seen.has(address),"unique address")
			seen[address]=true
			check(model.find_children("*","Label3D",true,false).size()==2,"two address signs")
			var p:Dictionary={}
			check(Housing.porch(p,address)==Housing.address(address),"actual address/porch contract")
			var pt:=Vector2(float(p.tx)/4,float(p.tz)/4)
			var nearest:Vector2i=game.roads.nearest(pt)
			var route:Array=game.roads.route(Vector3(0,.1,.9),nearest)
			check(not route.is_empty(),"reachable main-world property "+str(address))
			print("RESIDENTIAL_ADDR ",address," triangles=",n," target=",pt," nearest=",nearest," route_points=",route.size())
	for old in game.landscape.original_north_houses:
		check(not old.visible,"duplicate north primitive hidden")
	game.landscape.clear_view(Vector3.ZERO,Vector3(0,3,4))
	for old in game.landscape.original_north_houses:check(not old.visible,"camera does not restore primitive")
	for row in game.boulevard.residential_blocks:
		for child in row.legacy:
			check(is_instance_valid(child) and not child.visible,"duplicate adjacent primitive hidden")
	check(game.landscape.north_tree_anchors.size()==40,"40 preserved north plant anchors")
	check(street.street_trees.size()>=40,"exact modular professional trees")
	for tree in street.street_trees:check(triangles(tree)==7708,"full original tree geometry")
	for old in game.landscape.north_tree_legacy:check(not old.visible,"duplicate north trees hidden")
	var outside:=0
	for at in game.landscape.north_tree_anchors:
		var cell:=Vector2i(roundi(at.x*4),roundi(at.z*4))
		if game.roads.grid.region.has_point(cell):check(game.roads.grid.is_point_solid(cell),"tree trunk remains blocked")
		else:outside+=1
	print("TREE_NAV outside_authoritative_grid=",outside)
	# Match actual profile knobs in named and custom modes. Medium is the
	# approved lab exactly for material tier, details and fixture budget.
	for mode in game.graphics_settings.PRESETS:
		game.graphics_settings.choose(mode)
		var named:Dictionary=street.main_quality(game.graphics_settings.values)
		game.graphics_settings.choose("custom")
		check(street.main_quality(game.graphics_settings.values)==named,"named/custom equivalent "+str(mode))
	game.graphics_settings.choose("medium")
	check(street.main_quality(game.graphics_settings.values)=={"textures":1024,"texture_tier":1,"detail":1,"lights":4},"approved Medium settings")
	game.camera.position=Vector3(-5,3,-20)
	street.update(game,1320,"",1.)
	var visible_lights:int=0
	for light in street.lamps:
		if light.visible:visible_lights+=1
	check(visible_lights==4,"four real Medium night fixtures")
	check(street.last_lighting_focus==game.camera.global_position,"north lighting selected")
	game.camera.position=Vector3(22,3,-20)
	street.update(game,1320,"",1.)
	check(street.last_lighting_focus==game.camera.global_position,"night update after travel")
	for old in game.landscape.original_north_houses:
		var model:Node3D=game.landscape.original_north_houses[old]
		if int(model.get_meta("original_049_address"))==7:
			model.hide()
			street.residential_visibility_changed()
			street.update(game,1320,"",1.)
			for light in model.find_children("*","Light3D",true,false):
				check(not light.visible,"cutaway does not occupy night budget")
			model.show()
	game.open_world(false)
	check(game.running and game.host_server.world.npc_047.agents.size()==176,"all 176 residents")
	print("RESIDENTIAL_DONE count=",street.residential.size()," addresses=",seen.size()," trees=",street.street_trees.size()," nav_revision=",game.roads.revision," failures=",failures)
	quit(4 if failures else 0)
