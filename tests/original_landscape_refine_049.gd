extends SceneTree
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:errors+=1;printerr("FAIL ",label)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var art=game.original_street_049.landscape_art
	var landscape=game.landscape
	check(art.counts.get("north_pavement",0)==11,"eleven original north paving slabs receive textured finish")
	check(art.counts.get("north_road",0)==3,"three original north asphalt slabs receive textured finish")
	check(art.counts.get("lilac_benches",0)==4,"four original park benches now full mesh")
	check(art.counts.get("lilac_lamps",0)==2,"two original lilac lamp anchors now real lighting")
	var lamps:Array=[]
	for light in game.original_street_049.lamps:
		if light.has_meta("original_049_lilac_light"):lamps.append(light)
	check(lamps.size()==2,"both lights included in existing lighting budget")
	for mode in ["minimum","low","medium","high","ultra","extreme"]:
		game.graphics_settings.choose(mode)
		game.original_street_049.update(game,720,"street",0.0)
		var q:Dictionary=game.original_street_049.main_quality(game.graphics_settings.values)
		var pavement:StandardMaterial3D=art.surface_finishes.north_pavement
		var road:StandardMaterial3D=art.surface_finishes.north_road
		check(pavement.albedo_texture!=null and pavement.albedo_texture.get_width()==mini(int(q.textures),2048),"paver resolution "+mode)
		check(road.albedo_texture!=null and road.albedo_texture.get_width()==int(q.textures),"north road resolution "+mode)
		check(pavement.normal_enabled==(int(q.detail)>0),"normal quality "+mode)
	game.graphics_settings.choose("ultra")
	game.camera.position=Vector3(0,4,-33)
	game.camera.look_at(Vector3(0,1,-36))
	game.original_street_049.update(game,1320,"street",1.0)
	var lit:=0
	for light in lamps:
		if light.visible:lit+=1
	check(lit==2,"both nearest lilac lights are active at night")
	game.original_street_049.update(game,720,"street",0.0)
	for light in lamps:check(not light.visible,"day light transition")
	check(game.roads.revision==4484,"navigation revisions unchanged")
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"registry unchanged")
	print("LANDSCAPE_REFINE counts=",art.counts," lit=",lit," nav=",game.roads.revision," errors=",errors)
	quit(4 if errors else 0)
