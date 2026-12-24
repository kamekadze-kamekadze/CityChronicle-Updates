extends SceneTree
const SCRIPT := "res://diagnostics/deep/night_probe.gd"
class Street extends RefCounted:
	var commercial_shops:Dictionary={}
	var setting:=Node3D.new()
	var lamps:Array=[]
	var street_modules:Array=[]
class City extends Node3D:
	var original_street_049:=Street.new()
var failures:=0
func ck(v:bool,msg:String):
	if not v:failures+=1;printerr("FAIL ",msg)
func _initialize():
	test.call_deferred()
func test():
	if not ResourceLoader.exists(SCRIPT) or not load(SCRIPT).can_instantiate():printerr("FAIL no night probe");quit(1);return
	var city:=City.new()
	root.add_child(city)
	var street=city.original_street_049
	var bank:=Node3D.new()
	bank.name="Original483_Commercial_bank"
	street.commercial_shops["bank"]=bank
	city.add_child(bank)
	city.add_child(street.setting)
	var lanterns:Array=[]
	for i in 8:
		var l:=OmniLight3D.new()
		l.name=["CommercialPendant","CommercialPendant2","CommercialPendant3","CommercialEntry","CommercialEntry2","StreetLantern","StreetLantern2","StreetLantern3"][i]
		l.omni_range=2
		l.position=Vector3(i,1,0)
		(bank if i<5 else street.setting).add_child(l)
		street.lamps.append(l)
		lanterns.append(l)
	var surface:=MeshInstance3D.new()
	surface.mesh=BoxMesh.new()
	surface.name="asphalt"
	street.setting.add_child(surface)
	for f in ["bank_off","street_off","all_off"]:
		var p=load(SCRIPT).new()
		p.factor=f
		var d:Dictionary=p.prepare(city)
		ck(d.get("ready",false),"prepare "+str(d))
		ck(d.get("affected",0)=={"bank_off":5,"street_off":3,"all_off":8}[f],"affected "+f)
		ck(p.set_enabled(true) and p.set_enabled(true),"enable "+f)
		for i in 8:
			ck(lanterns[i].visible==not (f=="all_off" or ((i<5)==(f=="bank_off"))),"group "+f+str(i))
		ck(p.set_enabled(false),"restore")
		ck(p.set_enabled(true),"reenable");p.dispose()
		for l in lanterns:ck(l.visible and l.omni_range==2,"dispose restores original")
	var p=load(SCRIPT).new()
	ck(p.sphere_hits_aabb(Vector3(0,0,0),1,AABB(Vector3(1,0,0),Vector3.ONE)),"closed tangent")
	ck(not p.sphere_hits_aabb(Vector3(0,0,0),1,AABB(Vector3(.9,.9,0),Vector3.ONE)),"corner outside although bounding cubes cross")
	p.factor="bank_off";lanterns[0].hide()
	ck(not p.prepare(city).get("ready",false),"incomplete group rejected")
	lanterns[0].show()
	var unknown:=OmniLight3D.new();city.add_child(unknown)
	ck(not p.prepare(city).get("ready",false),"unowned active light rejected")
	unknown.free();p.dispose();city.free()
	if "--real-night" in OS.get_cmdline_user_args():await real_night()
	print("DEEP_NIGHT_SYNTHETIC ", "PASS" if not failures else "FAIL")
	quit(1 if failures else 0)

func real_night():
	if OS.get_environment("XDG_DATA_HOME").get_file()!="citychronicle-graphics-diagnostic" or FileAccess.file_exists("user://quarter.json") or not "--city-graphics-candidate-049" in OS.get_cmdline_user_args():
		ck(false,"fresh isolated XDG required");return
	var lab=load("res://diagnostics/graphics_diagnostic.gd").new()
	seed(lab.FIXTURE_SEED)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	var limit:=Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<limit:await process_frame
	if not game.boot_ready:ck(false,"main scene boot");lab.free();return
	game.process_mode=Node.PROCESS_MODE_DISABLED
	seed(lab.FIXTURE_SEED)
	var h=lab.FixtureHost.new(game.roads)
	h.owner=lab.OWNER;h.world.estate={};h.prepare_living_city()
	game.host_server=h;game.running=true;game.tutorial=false
	game.show_world(h.request({"key":lab.OWNER,"name":"Диагностика","start":h.prices.start[0],"look":0,"npc_view_047":true}))
	lab.root_view=root;lab.game=game;lab.host=h
	root.add_child(lab)
	lab.current_minute=1320
	for m in range(int(h.world.npc_047.minute)+5,1321,5):
		h.world.seconds=(m-480)/0.8
		h.living_city_step(m)
	game.show_world(h.request({"key":lab.OWNER,"npc_view_047":true}))
	await lab.configure_extreme()
	ck(lab.abort_reason.is_empty(),"Extreme fixture "+lab.abort_reason)
	var baseline:=JSON.stringify(h.world.npc_047).sha256_text()
	for f in ["bank_off","street_off","all_off","night_receiver_candidate"]:
		var probe=load(SCRIPT).new()
		probe.factor=f
		var d:Dictionary=probe.prepare(game)
		ck(d.get("ready",false) and d.get("affected",0)>0, "production "+f+" "+str(d.get("reason","")))
		if f=="bank_off":print("NIGHT_BASE_AUDIT ",JSON.stringify(d))
		if d.get("ready",false):
			var count_before:=0
			for row in d.lights:
				if game.get_node(row.path).is_visible_in_tree():count_before+=1
			ck(count_before==8,"original eight sources")
			ck(probe.set_enabled(true),"enable "+f)
			var kept:=0
			for row in d.lights:
				if game.get_node(row.path).is_visible_in_tree():kept+=1
			ck(kept=={"bank_off":3,"street_off":5,"all_off":0,"night_receiver_candidate":8}[f],"group selectivity "+f)
			ck(probe.set_enabled(false),"restore "+f)
		probe.dispose()
		for row in d.get("lights",[]):ck(game.get_node(row.path).is_visible_in_tree(),"unchanged path+enabled")
		print("NIGHT_REAL_FACTOR ", f, " ready=",d.get("ready")," affected=",d.get("affected"))
	ck(baseline==JSON.stringify(h.world.npc_047).sha256_text() and h.world.npc_047.agents.size()==176 and not FileAccess.file_exists("user://quarter.json"),"no state mutation or saves")
	lab.free()
