extends SceneTree
## Run against an *imported* lab project. No fake actors, no dummy meshes.
## Headless can prove rig structure and counters, not GPU cost or visual parity.
const Population=preload("res://new_city_050/population.gd")
const Plan=preload("res://new_city_050/district_plan.gd")
func _initialize()->void:
	call_deferred("_verify")
func _verify()->void:
	var p:=Population.new();root.add_child(p);p.setup(Plan)
	var camera:=Camera3D.new();root.add_child(camera);camera.make_current()
	for m in range(725,781,5):p.tick(.05,m)
	var focus:=Vector3.INF
	for a in p.profiles.values():
		var q:=p._position(a)
		if q.is_finite() and absf(q.x)<65:
			focus=q;break
	if not focus.is_finite():
		printerr("No genuine resident to observe");quit(1);return
	camera.position=focus+Vector3(0,1.65,3.8);camera.look_at(focus+Vector3.UP)
	var deadline:=Time.get_ticks_msec()+30000
	var chosen:Dictionary={}
	while Time.get_ticks_msec()<deadline and chosen.is_empty():
		await process_frame
		p.tick(.016,780);p.presentation_update(focus)
		for id in p.active:
			var v=p.active[id].vis
			if not v.professional_active or not v.animation or not v.model or not v.model.visible:continue
			if v.animation.has_animation("idle") and v.animation.has_animation("walk") and v.model.find_children("*","Skeleton3D",true,false).size()==1:
				chosen={"id":id,"name":p.active[id].actor.get_meta("person_name"),"lod":v.lod,"signature":v.model.get_meta("professional_049_variant",""),"bones":v.interaction.rig.get_bone_count(),"mesh_nodes":v.model.find_children("*","MeshInstance3D",true,false).size()};break
		if not p.resources.failed.is_empty():break
	var summary:=p.stats();summary.genuine_rig=chosen;summary.asset_failures=p.resources.failed;summary.gpu_benchmark=false
	print(JSON.stringify(summary))
	var passed:bool=not chosen.is_empty() and summary.failed_rigs==0 and p.resources.failed.is_empty() and chosen.get("bones",0)>0
	# Do not abandon worker reads on this deliberately abrupt smoke shutdown.
	deadline=Time.get_ticks_msec()+3000
	p.resources.queue.clear()
	while not p.resources.pending.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
		p.resources.poll()
	p.queue_free();camera.queue_free()
	await process_frame
	await process_frame
	quit(0 if passed else 1)
