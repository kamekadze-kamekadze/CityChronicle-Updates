extends SceneTree
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:printerr("FAIL ",label);errors+=1
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var street=game.original_street_049
	var lod=street.skyline_lod
	check(lod.active,"opt preflight actual main")
	check(street.skyline_count==65,"all original anchors")
	check(street.skyline_templates.size()==(6 if lod.baked_requested() else 12),"source template mode with baked shared materials")
	check(lod.far_triangles<1000000,"author source far geometry materially smaller")
	var seen:Dictionary={}
	for tile in lod.cells:
		var cell:Dictionary=lod.cells[tile]
		for a in cell.anchors:seen[a]=true
		check(cell.near.visible!=cell.far.visible,"one and only one selected lane")
		for mesh in cell.far.get_children():
			check(mesh.mesh.get_surface_count()==1,"material grouped")
			check(cell.bounds.grow(.02).encloses(mesh.mesh.get_aabb()),"far actual bounds within cell")
		var a:Vector3=cell.anchors[0]
		lod.update(a)
		check(cell.near.visible and not cell.far.visible,"near always original")
		lod.update(Vector3(1000,0,1000))
		check(cell.far.visible and not cell.near.visible,"far only after teleport")
		lod.update(a)
		check(cell.near.visible and not cell.far.visible,"near returns")
	check(seen.size()==65,"no lost anchors")
	check(not lod.is_far(43.,false) and lod.is_far(43.,true),"hysteresis inside band")
	check(lod.is_far(47.,false) and not lod.is_far(37.,true),"hysteresis outside band")
	game.graphics_settings.choose("medium")
	street.update(game,1320,"street",1.)
	var lit:=0
	for node in lod.far_batches:
		if node.material_override.resource_name=="lightglass" and node.material_override.emission_enabled:lit+=1
	check(lit>0,"lit far window material")
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"176 residents")
	print("SKYLINE_LOD_DONE cells=",lod.cells.size()," far_batches=",lod.far_batches.size()," far_tris=",lod.far_triangles," lit=",lit," nav_revision=",game.roads.revision," errors=",errors)
	quit(4 if errors else 0)
