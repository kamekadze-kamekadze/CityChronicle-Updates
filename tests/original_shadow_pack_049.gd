extends SceneTree
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,s:String):
	if not ok:errors+=1;printerr("FAIL ",s)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var pack=game.original_street_049.shadow_pack
	check(pack.active,"shadow pack active on actual main")
	check(pack.groups.size()>0 and pack.source_count>1,"meaningful grouped casters")
	var count:=0
	var instanced:=0
	for g in pack.groups:
		var proxy:GeometryInstance3D=g.proxy
		var members:Array=g.members
		var mesh:Mesh=proxy.mesh if proxy is MeshInstance3D else proxy.multimesh.mesh
		var col:=0
		for n in members:
			var original:Mesh=n.mesh if n is MeshInstance3D else n.multimesh.mesh
			col+=original.surface_get_array_index_len(0)
			check(n.get_meta("original_shadow_source_049",false),"source retained")
			if pack.strict_requested():check(pack.no_import_lod(original),"auto LOD untouched")
			check(n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if proxy.visible else not n.visible or n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"no duplicated shadow")
		check(mesh.surface_get_array_index_len(0)==col,"exact source triangle counts in shadow proxy")
		check(proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"proxy never color rendered")
		if proxy is MultiMeshInstance3D:
			instanced+=1
			check(proxy.multimesh.instance_count==members[0].multimesh.instance_count and proxy.multimesh.custom_aabb==members[0].multimesh.custom_aabb,"pine count and AABB")
			check(proxy.visibility_range_end==members[0].visibility_range_end and proxy.visibility_range_end_margin==members[0].visibility_range_end_margin,"paired range exact")
		var values:Array=members.map(func(n):return n.visible)
		# mixed local vis => exact individual casting fallback, restoring
		# visibility reenables only one proxy.
		for n in members:n.visible=true
		check(proxy.visible,"all visible proxy")
		members[0].visible=false
		check(not proxy.visible and members[1].cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"mixed visibility restores original caster")
		for i in members.size():members[i].visible=values[i]
		count+=1
	for preset in ["minimum","low","medium","high","ultra","extreme"]:
		game.graphics_settings.choose(preset)
		var profile:Dictionary=game.graphics_settings.values
		for g in pack.groups:
			var v:=0
			for n in g.members:
				if n.visible:v+=1
			check(g.proxy.visible==(v==g.members.size()),"proxy source visibility in "+preset)
			for n in g.members:
				if n.visible:check(n.cast_shadow==(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if g.proxy.visible else GeometryInstance3D.SHADOW_CASTING_SETTING_ON),"cast parity "+preset)
		check(profile==game.graphics_settings.values,"profile settings untouched")
		print("SHADOW_PROFILE ",preset," shadow_distance=",profile.shadow_distance," shadows=",profile.shadows)
	game.graphics_settings.choose("medium")
	game.original_street_049.cafe_cutaway(true)
	for g in pack.groups:
		if game.original_street_049.cafe.is_ancestor_of(g.proxy):
			var any_visible:=false
			for n in g.members:any_visible=any_visible or n.visible
			if not any_visible:check(not g.proxy.visible,"cafe cutaway hides associated shadow")
	game.original_street_049.cafe_cutaway(false)
	game.graphics_settings.choose("ultra")
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"176 registry")
	print("SHADOW_PACK_DONE groups=",count," pine_groups=",instanced," source_meshes=",pack.source_count," caches=",pack.cache.size()," triangles=",pack.cached_triangles," nav_revision=",game.roads.revision," errors=",errors)
	quit(4 if errors else 0)
