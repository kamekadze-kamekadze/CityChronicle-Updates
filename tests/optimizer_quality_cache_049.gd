extends SceneTree
const Arch=preload("res://benchmark/architecture_483.gd")
var errors:=0
func _initialize():run.call_deferred()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	game.open_world(false);game.set_process(false)
	var active:bool="--optimizer-quality-cache-049" in OS.get_cmdline_user_args()
	var rows:Array=[]
	for cycle in 4:
		for mode in ["minimum","low","medium","high","ultra","extreme"]:
			var started:=Time.get_ticks_usec()
			game.graphics_settings.choose(mode)
			var us:=Time.get_ticks_usec()-started
			var stats:Dictionary=game.original_street_049.get("optimizer_quality_batch_stats") if game.original_street_049.get("optimizer_quality_batch_stats")!=null else {}
			if stats.is_empty():
				printerr("FAIL no scoped quality stats");quit(4);return
			if not stats.get("released",false):errors+=1
			if active and int(stats.get("requests",0))>0 and int(stats.get("loads",0))>=int(stats.get("requests",0)):errors+=1
			var q:Dictionary=game.original_street_049.main_quality(game.graphics_settings.values)
			for building in game.original_street_049.residential:
				for node in building.find_children("*","MeshInstance3D",true,false):
					for i in node.mesh.get_surface_count():
						var mat:=node.get_surface_override_material(i) as StandardMaterial3D
						if mat==null or not Arch.TEXTURED.has(mat.resource_name):continue
						if mat.normal_enabled!=(int(q.texture_tier)>=2):errors+=1
						if (mat.albedo_texture!=null)!=(int(q.texture_tier)>0):errors+=1
						var texture_id:String=Arch.TEXTURED[mat.resource_name]
						var directory:String=Arch.PRIOR_TEXTURES if texture_id in ["boucle","terrazzo"] else Arch.LEGACY_MAPS
						var dim:int=Arch.DETAIL_SIZES[texture_id] if int(q.textures)>=1024 else 512
						if mat.albedo_texture!=null and mat.albedo_texture.resource_path!=directory+"%s_base_%s.jpg"%[texture_id,dim]:errors+=1
						if mat.normal_texture!=null and mat.normal_texture.resource_path!=directory+texture_id+"_normal.png":errors+=1
						if mat.roughness_texture!=null and mat.roughness_texture.resource_path!=directory+texture_id+"_rough.jpg":errors+=1
			rows.append({"cycle":cycle,"mode":mode,"switch_us":us,"batch":stats.duplicate()})
	if game.host_server.world.npc_047.agents.size()!=176 or game.roads.revision!=4484:errors+=1
	var f:=FileAccess.open(OS.get_environment("CC049_CAPTURE"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"active":active,"rows":rows,"errors":errors}));f.close()
	print("OPTIMIZER_QUALITY_CACHE ",active," rows=",rows.size()," errors=",errors)
	quit(4 if errors else 0)
