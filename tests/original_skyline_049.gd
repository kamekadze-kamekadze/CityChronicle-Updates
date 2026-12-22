extends SceneTree
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:errors+=1;printerr("FAIL ",msg)
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var candidate=game.original_street_049
	var count:int=game.landscape.tower_anchors.size()
	check(count>40,"legacy tower anchor coverage")
	check(candidate.skyline_count==count,"all original towers")
	check(candidate.skyline_templates.size()==6,"all six original skyline floor modules")
	for old in game.landscape.tower_legacy:check(not old.visible,"old procedural tower batch hidden")
	var unique:Dictionary={}
	var total_geometry:=0
	for batch in candidate.skyline_batches:
		check(batch.multimesh.instance_count>0,"nonempty batch")
		check(batch.multimesh.mesh.get_surface_count()==1,"retained material surface")
		var mesh:Mesh=batch.multimesh.mesh
		total_geometry+=mesh.surface_get_array_index_len(0)/3*batch.multimesh.instance_count
		for i in batch.multimesh.instance_count:
			var at:Vector3=batch.get_meta("original_049_tower_anchors")[i]
			unique[at]=true
			if DisplayServer.get_name()!="headless":
				var t:Transform3D=batch.multimesh.get_instance_transform(i)
				var expected:Transform3D=Transform3D(Basis.IDENTITY,at)*batch.get_meta("original_049_mesh_transform")
				check(t.is_equal_approx(expected),"render backend preserves source transform")
	print("TRANSFORMS unique=",unique.size()," backend=",DisplayServer.get_name())
	check(unique.size()==count,"exact original anchor transforms, no missing/extra towers")
	for row in game.landscape.tower_anchors:
		check(unique.has(row.position),"source tower position")
		var p:Vector3=row.position
		var v:=Vector2i(roundi(p.x*4),roundi(p.z*4))
		if game.roads.grid.region.has_point(v) and row.position.y<game.roads.floor_y(p.z,p.x)+1.94:
			check(game.roads.grid.is_point_solid(v),"source navigational obstacle")
	game.graphics_settings.choose("medium")
	candidate.update(game,1320,"street",1.)
	var lit:=0
	for batch in candidate.skyline_batches:
		if batch.material_override.resource_name=="lightglass" and batch.material_override.emission_enabled:lit+=1
	check(lit>0,"night windows in actual shared material")
	game.graphics_settings.choose("ultra")
	candidate.update(game,720,"street",0.)
	check(candidate.skyline_count==count,"profile switch preserves instances")
	print("SKYLINE_DONE towers=",count," batches=",candidate.skyline_batches.size()," triangles_source_instances=",total_geometry," night_lit_batches=",lit," nav_revision=",game.roads.revision," failures=",errors)
	quit(4 if errors else 0)
