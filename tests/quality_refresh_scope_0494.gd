extends SceneTree
var game
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:errors+=1;printerr("FAIL ",msg)
func mat_state(m:Material)->Array:
	if not m is StandardMaterial3D:return []
	var v:Array=[m.get_instance_id(),m.albedo_color,m.roughness,m.metallic,m.normal_enabled,m.normal_scale,m.texture_filter,m.emission_enabled,m.emission,m.emission_energy_multiplier]
	for t in [m.albedo_texture,m.normal_texture,m.roughness_texture]:
		v.append(t.resource_path if t else "")
	return v
func signature()->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for n in game.find_children("*","GeometryInstance3D",true,false):
		h.update(var_to_bytes([n.get_instance_id(),n.visible,n.cast_shadow]))
		h.update(var_to_bytes(mat_state(n.material_override)))
		if n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count():h.update(var_to_bytes(mat_state(n.get_active_material(i))))
	for n in game.original_street_049.lamps:
		h.update(var_to_bytes([n.get_instance_id(),n.visible,n.shadow_enabled]))
	return h.finish().hex_encode()
func configure(v:Dictionary):
	game.graphics_settings.values=v.duplicate()
	game.graphics_settings.mode="custom"
func benchmark(force:bool,inputs:Array)->Dictionary:
	var street=game.original_street_049
	configure(game.graphics_settings.PRESETS.medium)
	street.previous_geometry_quality=Vector2i(-1,-1)
	street.previous_settings=Vector3i(-1,-1,-1)
	street.update(game,1260,"",1.)
	var initial:int=street.quality_refreshes_0494
	var micros:Array=[]
	var signatures:Array=[]
	for v in inputs:
		configure(v)
		if force:
			# Force exact previous full-refresh path, retaining all material
			# work and lighting selection triggered by changed full settings.
			street.previous_geometry_quality=Vector2i(-1,-1)
			street.previous_settings=Vector3i(-1,-1,-1)
		var started:=Time.get_ticks_usec()
		street.update(game,1260,"",1.)
		micros.append(Time.get_ticks_usec()-started)
		signatures.append(signature())
	return {"refreshes":street.quality_refreshes_0494-initial,"us":micros,"signature":signatures}
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed;game=current_scene
	while not game.boot_ready:await process_frame
	game.set_process(false)
	var v:Dictionary=game.graphics_settings.PRESETS.medium.duplicate()
	var inputs:Array=[]
	for entry in [["fps",30],["msaa",1],["shadow_distance",65],["shadows",2],["lighting",2],["textures",2],["decor",0],["fps",60],["distance",165],["lighting",0],["scale",100]]:
		v=v.duplicate();v[entry[0]]=entry[1];inputs.append(v)
	var a:=benchmark(true,inputs)
	var b:=benchmark(false,inputs)
	check(a.signature==b.signature,"all professional material and light states identical")
	check(a.refreshes==inputs.size() and b.refreshes==2,"only two actual geometry-affecting changes refresh")
	print("QUALITY_SCOPE_0494 baseline_refresh=",a.refreshes," optimized_refresh=",b.refreshes," baseline_us=",a.us," optimized_us=",b.us," errors=",errors)
	quit(0 if errors==0 else 4)
