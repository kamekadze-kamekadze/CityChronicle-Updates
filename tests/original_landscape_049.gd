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
	var art=game.original_street_049.landscape_art
	var l=game.landscape
	check(game.original_street_049.active,"actual candidate")
	check(art.counts.get("named",0)==2,"named yard and atelier")
	check(art.counts.get("garden_houses",0)==2,"two south existing houses")
	check(art.counts.get("garden_pines",0)==6,"six south former cone trees")
	check(art.counts.get("trail_pines",0)==l.trail_pine_anchors.size(),"all trail anchors")
	check(art.counts.get("forest_pines",0)==l.forest_pine_anchors.size(),"all original random forest anchors")
	check(art.counts.get("north_lamps",0)==8,"eight exact original north lamps")
	check(art.buildings.size()==4,"four full architecture GLBs")
	for n in art.buildings:check(n.find_children("*","MeshInstance3D",true,false).size()>8,"authored detailed modules")
	check(art.retired_visual_batches>0 and art.retired_visual_instances>3200,"verified legacy batches actually released")
	print("RETIRED_LANDSCAPE batches=",art.retired_visual_batches," instances=",art.retired_visual_instances)
	for key in l.refinement_legacy:
		for old in l.refinement_legacy[key]:
			check(not old.visible,"retired old batch "+key)
	for root_node in [art.garden,art.trail,art.forest]:
		var groups:Dictionary={}
		for batch in root_node.find_children("*","MultiMeshInstance3D",true,false):
			if not batch.has_meta("original_049_pine_lod"):continue
			var key:Node3D=batch.get_parent()
			var level:int=batch.get_meta("original_049_pine_lod")
			var multi:MultiMesh=batch.multimesh
			if not groups.has(key):groups[key]={}
			if not groups[key].has(level):groups[key][level]={"count":multi.instance_count,"bounds":multi.custom_aabb,"parts":0}
			var entry:Dictionary=groups[key][level]
			check(entry.count==multi.instance_count and entry.bounds==multi.custom_aabb,"same pine cell all materials")
			entry.parts+=1
			for i in multi.instance_count:
				var transform:Transform3D=batch.get_meta("original_049_pine_transforms")[i]
				if DisplayServer.get_name()!="headless":check(multi.get_instance_transform(i).is_equal_approx(transform),"actual renderer transform")
				var box:AABB=transform*multi.mesh.get_aabb()
				check(multi.custom_aabb.encloses(box),"actual instance within conservative cell AABB")
		var count:=0
		for cell in groups:
			var g:Dictionary=groups[cell]
			count+=int(g[0].count)
			if root_node!=art.garden:
				check(g.has(1) and g[0].bounds==g[1].bounds and g[0].count==g[1].count,"paired near/far bounds and instance count")
				for n in cell.get_children():
					if n.get_meta("original_049_pine_lod")==0:check(is_equal_approx(n.visibility_range_end,24.) and is_equal_approx(n.visibility_range_end_margin,3.),"near range")
					else:check(is_equal_approx(n.visibility_range_begin,24.) and is_equal_approx(n.visibility_range_begin_margin,3.),"far range")
		print("PINE_GROUPS ",root_node.name," count=",count," cells=",groups.size())
		if root_node==art.garden:check(count==l.garden_pine_anchors.size(),"garden actual multimesh count")
		elif root_node==art.trail:check(count==l.trail_pine_anchors.size(),"trail actual multimesh count")
		else:check(count==l.forest_pine_anchors.size(),"forest actual multimesh count")
	l.clear_view(Vector3(0,1,55),Vector3(0,4,80))
	check(not art.garden.visible,"cutaway hides original garden together")
	l.clear_view(Vector3(0,1,55),Vector3(0,8,50))
	check(art.garden.visible,"garden returns when camera is clear")
	for key in ["garden_house_stone","garden_pine_stone","garden_pine_wood"]:
		for batch in l.refinement_legacy[key]:check(not batch.visible,"old batch never reappears")
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"registry")
	print("LANDSCAPE_DONE ",art.counts," revision=",game.roads.revision," errors=",errors)
	quit(4 if errors else 0)
