extends SceneTree
## Driver-independent unit contract; no access to game saves or production scenes.
class FixtureHost extends "res://host.gd":
	func save(_path=PATH):
		dirty=false
		return true

var problems: Array[String] = []
func expect(condition:bool, reason:String) -> void:
	if not condition: problems.append(reason)

func _initialize():
	run.call_deferred()

func run() -> void:
	var path:="res://diagnostics/deep/shadow_probe.gd"
	if not ResourceLoader.exists(path):
		printerr("FAIL missing reversible shadow probe")
		quit(1);return
	var script:Script=load(path)
	if not script or not script.can_instantiate():
		printerr("FAIL shadow probe not instantiable");quit(1);return
	var game:=Node3D.new();root.add_child(game)
	var camera:=Camera3D.new();game.add_child(camera);camera.current=true
	var sun:=DirectionalLight3D.new();sun.name="Sun";game.add_child(sun);sun.shadow_enabled=true;sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS;sun.directional_shadow_max_distance=47.0
	var tree:=MeshInstance3D.new();tree.mesh=BoxMesh.new();tree.set_meta("original_049_tree",true);game.add_child(tree)
	var shadow_only:=MeshInstance3D.new();shadow_only.mesh=BoxMesh.new();shadow_only.set_meta("original_049_tree",true);shadow_only.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY;game.add_child(shadow_only)
	var home:=MeshInstance3D.new();home.mesh=BoxMesh.new();home.set_meta("original_049_residential",true);game.add_child(home)
	var paving:=MeshInstance3D.new();paving.mesh=BoxMesh.new();paving.set_meta("original_049_garden_asset","garden_planter_rect_049");game.add_child(paving)
	var inactive:=MeshInstance3D.new();inactive.mesh=BoxMesh.new();inactive.visible=false;inactive.set_meta("original_049_tree",true);game.add_child(inactive)
	var p=script.new()
	for key in ["sun_off","vegetation_hidden","vegetation_hidden_sun_off","vegetation_shadows_off","buildings_shadows_off","sun_one_cascade","sun_two_cascades"]:
		p.factor=key
		var d:Dictionary=p.prepare(game)
		expect(d.ready and d.affected>0,"ready/"+key)
		var ok:bool=p.set_enabled(true);expect(ok,"enable/"+key)
		if key in ["sun_one_cascade","sun_two_cascades"]:
			expect(sun.directional_shadow_mode==(DirectionalLight3D.SHADOW_ORTHOGONAL if key=="sun_one_cascade" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS) and is_equal_approx(sun.directional_shadow_max_distance,47.0),"isolated cascade mode")
		expect(sun.visible and (sun.shadow_enabled==(key not in ["sun_off","vegetation_hidden_sun_off"])),"sun/"+key)
		expect(tree.visible==(key not in ["vegetation_hidden","vegetation_hidden_sun_off"]),"tree color/"+key)
		expect((tree.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)==(key=="vegetation_shadows_off"),"tree cast/"+key)
		expect(shadow_only.visible==(key not in ["vegetation_shadows_off","vegetation_hidden","vegetation_hidden_sun_off"]),"shadow-only never becomes color geometry/"+key)
		expect(paving.visible and paving.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"planter outside vegetation")
		expect((home.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)==(key=="buildings_shadows_off"),"house/"+key)
		expect(p.set_enabled(true) and p.set_enabled(false) and p.set_enabled(false),"idempotent and restored/"+key)
		expect(tree.visible and shadow_only.visible and shadow_only.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and tree.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not inactive.visible and sun.shadow_enabled and home.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"exact restore/"+key)
		expect(sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_max_distance==47.0,"exact cascade restore")
		p.dispose()
	p.factor="npc_shadows_off"
	expect(not p.prepare(game).ready and not p.set_enabled(true),"empty factor cannot pass")
	# x<=0 plane; box outside positive-x, shadows project toward or away from the frustum.
	var planes:Array[Plane]=[Plane(Vector3.RIGHT,0)]
	var outside:=AABB(Vector3(4,0,0),Vector3.ONE)
	expect(script.bound_relation(outside,planes,Vector3.LEFT)=="off_camera_possible","possible off-camera caster")
	expect(script.bound_relation(outside,planes,Vector3.RIGHT)=="off_camera_ray_misses","away from receivers")
	expect(script.bound_relation(outside,planes,Vector3.FORWARD)=="off_camera_ray_misses","parallel")
	expect(script.bound_relation(AABB(Vector3(-1,0,0),Vector3.ONE),planes,Vector3.RIGHT)=="in_or_crosses_frustum","grazing padded bounds")
	p.dispose();game.free()
	if "--deep-shadow-real-city" in OS.get_cmdline_user_args():await real_city(script)
	print("DEEP_SHADOWS_UNIT ",JSON.stringify(problems))
	quit(0 if problems.is_empty() else 1)

func snapshot(game:Node)->Array:
	var state:Array=[]
	for node:GeometryInstance3D in game.find_children("*","GeometryInstance3D",true,false):
		state.append([node.get_instance_id(),node.visible,node.cast_shadow,node.layers])
	var sun:DirectionalLight3D=game.get_node("Sun")
	state.append([sun.shadow_enabled,sun.directional_shadow_mode,sun.directional_shadow_max_distance,sun.directional_shadow_split_1,sun.directional_shadow_split_2,sun.directional_shadow_split_3,sun.light_energy])
	return state

func real_city(script:Script)->void:
	if FileAccess.file_exists("user://quarter.json"):
		expect(false,"refuse pre-existing user save");return
	seed(496735)
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:expect(false,"city boot timeout");return
	game.process_mode=Node.PROCESS_MODE_DISABLED
	var host=FixtureHost.new(game.roads);host.owner="004900490049004900490049004900490049004900490049";host.world.estate={};host.prepare_living_city()
	game.host_server=host;game.running=true;game.tutorial=false
	game.show_world(host.request({"key":host.owner,"name":"Тени","start":host.prices.start[0],"look":0,"npc_view_047":true}))
	for minute in range(int(host.world.npc_047.minute)+5,781,5):
		host.world.seconds=(minute-480)/0.8;host.living_city_step(minute)
	game.show_world(host.request({"key":host.owner,"npc_view_047":true}))
	game.graphics_settings.mode="extreme";game.graphics_settings.values=game.graphics_settings.PRESETS.extreme.duplicate(true);game.apply_graphics()
	game.camera.position=Vector3(0,6.2,11);game.camera.look_at(Vector3(0,1.2,-4));game.camera.current=true
	for i in 48:
		game.boulevard.crowd.tick(game,1./60,Vector3.ZERO)
		game.boulevard.sync_walkers(1./60,Vector3.ZERO);game.original_entry_gate_049.observe(game)
	game.district.clock=-1;game.district.update(game,780,str(game.me.get("place","square")))
	var before:=snapshot(game)
	var residents_digest:=JSON.stringify(host.world.npc_047).sha256_text()
	expect(game.original_street_049.active and host.world.npc_047.agents.size()==176 and not game.boulevard.crowd.visible_ids.is_empty(),"populated original production city")
	for key in script.FACTORS:
		var p=script.new();p.factor=key;var d:Dictionary=p.prepare(game)
		if key=="sun_off":print("DEEP_DAY_INVENTORY ",JSON.stringify(d))
		expect(d.ready and d.affected>0 and snapshot(game)==before,"ready and no prepare mutation/"+key+":"+str(d.get("reason","")))
		if d.ready:
			expect(p.set_enabled(true) and snapshot(game)!=before,"real city changed/"+key)
			expect(p.set_enabled(false) and snapshot(game)==before,"real city restored/"+key)
			expect(p.set_enabled(true),"re-arm/"+key)
			p.dispose()
			expect(snapshot(game)==before,"real city disposed/restored/"+key)
		print("DEEP_DAY_GROUP ",key," ",d.affected)
	expect(JSON.stringify(host.world.npc_047).sha256_text()==residents_digest,"world resident data unchanged")
	expect(not FileAccess.file_exists("user://quarter.json"),"no fixture world written")
