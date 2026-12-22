extends SceneTree
var failures:=0
var game
func _initialize():run.call_deferred()
func check(cond:bool, msg:String):
	if not cond:
		failures+=1
		printerr("FAIL ",msg)
func census()->Dictionary:
	var nodes:Array=game.find_children("*","Node",true,false)
	var materials:Dictionary={}
	var meshes:=0
	for n in game.find_children("*","MeshInstance3D",true,false):
		meshes+=1
		if n.material_override:materials[n.material_override]=true
		if n.mesh:
			for i in n.mesh.get_surface_count():
				var m=n.get_active_material(i)
				if m:materials[m]=true
	for n in game.find_children("*","MultiMeshInstance3D",true,false):
		if n.material_override:materials[n.material_override]=true
	return {"nodes":nodes.size(),"mesh_instances":meshes,"materials":materials.size(),"glow":game.district.glow.size()}
func signature()->String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	# Same live scene, identical instance ids imply identical assets and
	# topology. Include relevant mutable state, transforms and visible lights.
	for n in game.find_children("*","GeometryInstance3D",true,false):
		if not n.is_visible_in_tree():continue
		h.update(var_to_bytes([n.get_instance_id(),n.global_transform,n.cast_shadow,n.layers,n.visibility_range_begin,n.visibility_range_end,n.lod_bias]))
		var material=n.material_override
		if material is StandardMaterial3D:
			h.update(var_to_bytes([material.get_instance_id(),material.albedo_color,material.emission_enabled,material.emission,material.emission_energy_multiplier,material.texture_filter]))
		if n is MeshInstance3D and n.mesh:
			h.update(var_to_bytes([n.mesh.get_instance_id()]))
			for i in n.mesh.get_surface_count():
				var m=n.get_active_material(i)
				if m is StandardMaterial3D:
					h.update(var_to_bytes([m.get_instance_id(),m.albedo_color,m.emission_enabled,m.emission,m.texture_filter]))
		elif n is MultiMeshInstance3D and n.multimesh:
			h.update(var_to_bytes([n.multimesh.get_instance_id(),n.multimesh.instance_count]))
	for n in game.find_children("*","Light3D",true,false):
		if n.is_visible_in_tree():
			h.update(var_to_bytes([n.get_instance_id(),n.global_transform,n.light_energy,n.shadow_enabled,n.light_color]))
	return h.finish().hex_encode()
func cases()->Array:
	var results:Array=[]
	for profile in ["minimum","low","medium","high","ultra","extreme"]:
		game.graphics_settings.choose(profile)
		for state in [[480,"",Vector3(4,8,20)],[720,"home",Vector3(6,5,1)],[1080,"cafe",Vector3(-6,5,1)],[0,"bank",Vector3(-20,6,20)],[180,"market",Vector3(0,9,23)],[1320,"clinic",Vector3(25,7,23)],[1380,"bakery",Vector3(30,7,24)]]:
			game.camera.position=state[2]
			game.camera.look_at(Vector3(0,1,4))
			game.district.clock=-1
			game.district.update(game,state[0],state[1])
			game.landscape.clear_view(Vector3.ZERO,game.camera.position)
			results.append(signature())
	return results
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	game=current_scene
	while not game.boot_ready:await process_frame
	game.set_process(false)
	check(game.original_street_049.active,"production original scene active")
	var nav_revision:int=game.roads.revision
	var before:=census()
	var pre:=cases()
	var result:Dictionary=game.original_street_049.retire_permanent_legacy_visuals(game)
	var after:=census()
	var post:=cases()
	check(pre==post,"visible node/material/light signatures unchanged across 42 cases")
	if pre!=post:
		for i in pre.size():
			if pre[i]!=post[i]:printerr("SIGNATURE_DIFF ",i)
	check(nav_revision==game.roads.revision,"unchanged navigation")
	check(result.visuals>0 and before.mesh_instances-after.mesh_instances==result.visuals,"actual mesh nodes released")
	check(result.glow_materials>0 and before.glow-after.glow==result.glow_materials,"actual stale glow references released")
	check(game.district.roofs.home!=null and game.district.roofs.cafe!=null,"roof control nodes retained")
	for id in game.boulevard.fronts:check(is_instance_valid(game.boulevard.fronts[id]) and is_instance_valid(game.boulevard.names[id]),"commercial controls retained "+id)
	var second:Dictionary=game.original_street_049.retire_permanent_legacy_visuals(game)
	check(second==result,"idempotent")
	print("LEGACY_0494 before=",before," after=",after," retired=",result," signatures=",pre.size()," errors=",failures)
	quit(0 if failures==0 else 4)
