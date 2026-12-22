extends SceneTree
## Sample every low triangle centroid on actual visible solid shell surfaces.
## No mutating the grid. Reports existing gaps rather than assuming fit.
var failures:=0
func _initialize():run.call_deferred()
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var roads=game.roads
	for model in game.original_street_049.residential:
		var open:Dictionary={}
		var total:Dictionary={}
		for node in model.find_children("*","MeshInstance3D",true,false):
			# Transparent glass, foliage and brass trim are not structural
			# obstacles themselves; adjacent body/planter faces are tested.
			if not str(node.name).begins_with("Geometry_"):continue
			if not str(node.name).split("_")[-1] in ["brick","concrete","cream","stone","graphite","ceramic","terrazzo"]:continue
			for si in node.mesh.get_surface_count():
				var a:Array=node.mesh.surface_get_arrays(si)
				var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
				var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
				for j in range(0,idx.size(),3):
					var p:Vector3=node.to_global((v[idx[j]]+v[idx[j+1]]+v[idx[j+2]])/3.)
					var ground:float=roads.floor_y(p.z,p.x)
					if p.y<=ground+.14 or p.y>=ground+1.94:continue
					var cell:=Vector2i(roundi(p.x*4),roundi(p.z*4))
					if not roads.grid.region.has_point(cell):continue
					total[cell]=true
					if not roads.grid.is_point_solid(cell):open[cell]=true
		print("STRUCTURAL_FOOTPRINT ",model.name," total_cells=",total.size()," open=",open.size()," cells=",open.keys())
		if not open.is_empty():failures+=1
	print("STRUCTURAL_FOOTPRINT_DONE open_models=",failures)
	quit(4 if failures else 0)
