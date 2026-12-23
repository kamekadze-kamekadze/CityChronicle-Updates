extends SceneTree
## Developer-only isolated rendering audit. Changes one factor, restores it,
## writes actual source data and rendered screenshots. Never run inside game.
var dest: String
var game: Node
var profile := "ultra"
var samples := 36
var warm := 24
var minute := 1320
var selected: PackedStringArray
var passes := [Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_TYPE_CANVAS]
var pass_names := ["visible","shadow","canvas"]
var repeat_sky:=false
var deterministic:=false
var ready_population:Dictionary={}
var camera_case:="center"
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if DisplayServer.get_name()=="headless" or not dest.is_absolute_path() or FileAccess.file_exists("user://quarter.json"):
		quit(2);return
	profile=OS.get_environment("CC049_PROFILE") if not OS.get_environment("CC049_PROFILE").is_empty() else "ultra"
	if not OS.get_environment("CC049_SAMPLES").is_empty(): samples=clampi(int(OS.get_environment("CC049_SAMPLES")),3,1200)
	if not OS.get_environment("CC049_WARMUP").is_empty(): warm=clampi(int(OS.get_environment("CC049_WARMUP")),2,600)
	if not OS.get_environment("CC049_MINUTE").is_empty(): minute=int(OS.get_environment("CC049_MINUTE"))
	selected=OS.get_environment("CC049_AB_CASES").split(",",false)
	if OS.get_environment("CC496_CAMERA")=="forest":camera_case="forest"
	repeat_sky=OS.get_environment("CC049_REPEAT_SKY")=="1"
	deterministic=OS.get_environment("CC049_DETERMINISTIC")=="1"
	run.call_deferred()

func rss() -> Dictionary:
	var r={"rss_kib":null,"pss_kib":null}
	for pair in [["/proc/self/status","VmRSS:","rss_kib"],["/proc/self/smaps_rollup","Pss:","pss_kib"]]:
		var proc:=FileAccess.open(pair[0],FileAccess.READ)
		if proc==null:continue
		for _line in range(256):
			var line:=proc.get_line()
			if line.is_empty() and proc.eof_reached():break
			if line.begins_with(pair[1]):
				var parts:=line.replace("\t"," ").split(" ",false)
				if parts.size()>1: r[pair[2]]=int(parts[1])
				break
	return r

func capture(key:String,count:int):
	for _i in range(warm):
		if repeat_sky:game.landscape.update()
		await process_frame
	var frames:Array[float]=[]
	var cpu:Array=[]
	var gpu:Array=[]
	var metrics:Dictionary={}
	for n in pass_names: metrics[n]={"draw_calls":[],"primitives":[],"objects":[]}
	var rid:=root.get_viewport_rid()
	var t:=Time.get_ticks_usec()
	for _i in range(samples):
		if repeat_sky:game.landscape.update()
		await process_frame
		var now:=Time.get_ticks_usec()
		frames.append(float(now-t)/1000.0);t=now
		var c:=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var g:=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu.append(c if c>0.0 else null)
		gpu.append(g if g>0.0 else null)
		for i in passes.size():
			var m:Dictionary=metrics[pass_names[i]]
			m.draw_calls.append(root.get_render_info(passes[i],Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
			m.primitives.append(root.get_render_info(passes[i],Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			m.objects.append(root.get_render_info(passes[i],Viewport.RENDER_INFO_OBJECTS_IN_FRAME))
	var img:=root.get_texture().get_image()
	if img==null or img.save_png(dest.path_join(key+".png"))!=OK: printerr("FAIL screenshot ",key);quit(6);return
	var out:=FileAccess.open(dest.path_join(key+".json"),FileAccess.WRITE)
	if out==null: quit(7);return
	out.store_string(JSON.stringify({"case":key,"changed_count":count,"frame_ms":frames,"render_cpu_ms_latest":cpu,"render_gpu_ms_latest":gpu,"pass_metrics":metrics,"host_memory":rss(),"engine_gpu_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"profile":profile,"settings":game.graphics_settings.values.duplicate(),"resolution":str(root.size),"minute":minute,"camera":str(game.camera.global_transform),"fov":game.camera.fov,"weather":game.district.weather,"population":ready_population,"camera_case":camera_case,"game_process_disabled":true,"repeat_sky_update":repeat_sky,"deterministic_owner_and_seed":deterministic,"monitor_active":true,"monitor_panel_hidden":true,"warm":warm,"samples":samples,"fps_cap":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode()}))
	out.close()
	print("AUDIT ",key," changes=",count)

func active_materials(node:GeometryInstance3D)->Array:
	if node.material_override!=null:return [node.material_override]
	var mesh:Mesh=null
	if node is MeshInstance3D: mesh=node.mesh
	elif node is MultiMeshInstance3D and node.multimesh:mesh=node.multimesh.mesh
	var out:Array=[]
	if mesh==null:return out
	for i in mesh.get_surface_count():
		var mat:Material=node.get_surface_override_material(i) if node is MeshInstance3D else null
		if mat==null: mat=mesh.surface_get_material(i)
		if mat!=null: out.append(mat)
	return out

func changes(key:String,materials:Dictionary,geometry:Array)->Array:
	var rows:Array=[]
	match key:
		"lamps":
			for n in game.find_children("*","Light3D",true,false):
				if not n is DirectionalLight3D and n.is_visible_in_tree() and n.light_energy>0:
					rows.append([n,"visible",n.visible,false])
		"shadows":
			for n in game.find_children("*","Light3D",true,false):
				if n.is_visible_in_tree() and n.shadow_enabled:rows.append([n,"shadow_enabled",true,false])
		"pine_shadows":
			for n in geometry:
				if n.has_meta("original_049_pine_lod") and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
					rows.append([n,"cast_shadow",n.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_OFF])
		"emission":
			for mat in game.district.glow:
				if mat is StandardMaterial3D and mat.emission_enabled:rows.append([mat,"emission_enabled",true,false])
		"normal":
			for mat in materials.values():
				if mat.normal_enabled:rows.append([mat,"normal_enabled",true,false])
		"roughness":
			for mat in materials.values():
				if mat.roughness_texture!=null:rows.append([mat,"roughness_texture",mat.roughness_texture,null])
		"fog":
			var env:Environment=game.camera.environment
			if env and env.fog_enabled:rows.append([env,"fog_enabled",true,false])
		"glow":
			var env:Environment=game.camera.environment
			if env and env.glow_enabled:rows.append([env,"glow_enabled",true,false])
		"transparent":
			for n in geometry:
				var mats:=active_materials(n)
				if mats.is_empty():continue
				var all_blend:=true
				for m in mats:
					if not m is StandardMaterial3D or m.transparency not in [BaseMaterial3D.TRANSPARENCY_ALPHA,BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
						all_blend=false;break
				if all_blend:rows.append([n,"visible",true,false])
		"house","tree","traffic","furniture":
			for n in game.find_children("*","Node3D",true,false):
				if not n.is_visible_in_tree():continue
				var art:String=str(n.get_meta("city_art_049",""))
				if (key=="house" and art=="house") or (key=="tree" and str(n.name).begins_with("CityArt049Tree_")) or (key=="traffic" and art in ["taxi","bus"]) or (key=="furniture" and art in ["bench","espresso"]):
					rows.append([n,"visible",true,false])
	return rows

func run():
	DirAccess.make_dir_recursive_absolute(dest)
	RenderingServer.render_loop_enabled=false
	if deterministic:seed(490049)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	if not game.boot_ready:quit(3);return
	if deterministic:
		seed(490049)
		game.profile.set_value("local","owner","004900490049004900490049004900490049004900490049")
	game.tutorial=false;game.open_world(false)
	if not game.running:quit(4);return
	# Advance the actual host through the requested time of day before
	# freezing the render fixture. Fresh worlds start with almost everyone
	# indoors. Never fabricate residents or replace their schedules.
	game.set_process(false)
	game.graphics_settings.choose(profile)
	var host=game.host_server
	if host==null:quit(4);return
	for m in range(int(host.world.npc_047.minute)+5,minute+1,5):
		host.world.seconds=(m-480)/0.8
		host.living_city_step(m)
	game.show_world(host.request({"key":host.owner,"npc_view_047":true}))
	var gate=game.original_entry_gate_049
	var crowd=game.boulevard.crowd
	var focus:=Vector3.ZERO
	for i in 40:
		crowd.tick(game,0.04,focus)
		game.boulevard.sync_walkers(0.04,focus)
		gate.observe(game)
		await process_frame
	if gate.active or root.disable_3d or not game.original_street_049.active or host.world.npc_047.agents.size()!=176:
		printerr("FAIL production world/crowd gate not ready");quit(8);return
	ready_population={"permanent":host.world.npc_047.agents.size(),"visible":crowd.visible_ids.size(),"professional":crowd.professional_visible,"gate":gate.result}
	if int(ready_population.visible)<=0 or int(ready_population.professional)!=int(ready_population.visible):
		printerr("FAIL populated professional scene ",ready_population);quit(9);return
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game.ui.hide()
	var monitor:=root.get_node_or_null("PerformanceMonitor")
	if monitor and "_panel" in monitor and is_instance_valid(monitor._panel):monitor._panel.set_mode("hidden")
	game.camera.position=Vector3(10,9,13);game.camera.look_at(Vector3(0,1,0))
	if camera_case=="forest":
		game.camera.position=Vector3(-33,23,-48);game.camera.look_at(Vector3(-45,12,-58))
	game.original_street_049.skyline_lod.update(game.camera.global_position)
	game.district.update(game,minute,"")
	if deterministic:game.landscape.update()
	var geometry:Array=[]
	var materials:Dictionary={}
	for n in game.find_children("*","GeometryInstance3D",true,false):
		if not n.is_visible_in_tree(): continue
		geometry.append(n)
		for m in active_materials(n):
			if m is StandardMaterial3D:materials[m.get_instance_id()]=m
	var inventory:={"visible_geometry_nodes":geometry.size(),"unique_standard_materials":materials.size(),"active_lamps":changes("lamps",materials,geometry).size(),"active_shadow_lights":changes("shadows",materials,geometry).size(),"normal_materials":changes("normal",materials,geometry).size(),"roughness_maps":changes("roughness",materials,geometry).size(),"dynamic_glow_records":changes("emission",materials,geometry).size(),"transparent_nodes_all_blend":changes("transparent",materials,geometry).size(),"fog":game.camera.environment.fog_enabled,"glow":game.camera.environment.glow_enabled}
	var f:=FileAccess.open(dest.path_join("inventory.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(inventory));f.close()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	RenderingServer.render_loop_enabled=true
	if OS.get_environment("CC049_MATRIX")=="1":
		for name in ["minimum","low","medium","high","ultra","extreme"]:
			if not name in game.graphics_settings.PRESETS:continue
			profile=name
			game.graphics_settings.choose(profile)
			Engine.max_fps=0
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			for time in [720,1320]:
				minute=time
				game.district.clock=-1
				game.district.update(game,minute,"")
				if deterministic:game.landscape.update()
				await capture(profile+"_"+str(minute),0)
		quit();return
	await capture("intact_start",0)
	for key in selected:
		if key=="pine_shadow_proxy":
			await pine_shadow_proxy(geometry)
			continue
		var rows:=changes(key,materials,geometry)
		if rows.is_empty():print("AUDIT SKIP ",key," no active target");continue
		for row in rows:row[0].set(row[1],row[3])
		await capture("without_"+key,rows.size())
		for row in rows:row[0].set(row[1],row[2])
		await capture("restored_"+key,0)
	quit()

# A rendering-only experiment: reuse the identical MultiMesh and its AABB
# for shadow-only instances, selecting an earlier imported LOD. All colour
# geometry and quality remain unchanged. Never exported as a production flag.
func pine_shadow_proxy(geometry:Array):
	var proxies:Array=[]
	var sources:Array=[]
	for n in geometry:
		if not n is MultiMeshInstance3D or not n.has_meta("original_049_pine_lod") or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:continue
		var proxy:=MultiMeshInstance3D.new()
		proxy.multimesh=n.multimesh
		proxy.material_override=n.material_override
		proxy.transform=n.transform
		proxy.layers=n.layers
		proxy.custom_aabb=n.custom_aabb
		proxy.extra_cull_margin=n.extra_cull_margin
		proxy.visibility_range_begin=n.visibility_range_begin
		proxy.visibility_range_end=n.visibility_range_end
		proxy.visibility_range_begin_margin=n.visibility_range_begin_margin
		proxy.visibility_range_end_margin=n.visibility_range_end_margin
		proxy.visibility_range_fade_mode=n.visibility_range_fade_mode
		proxy.lod_bias=n.lod_bias*.25
		proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		proxy.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		n.get_parent().add_child(proxy)
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		proxies.append(proxy);sources.append(n)
	if not proxies.is_empty():
		await capture("pine_shadow_proxy",proxies.size())
		for i in proxies.size():
			proxies[i].queue_free()
			sources[i].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		await capture("restored_pine_shadow_proxy",0)
