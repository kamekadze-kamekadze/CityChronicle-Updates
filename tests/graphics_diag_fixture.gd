extends SceneTree
const Lab=preload("res://diagnostics/graphics_diagnostic.gd")
class HeadlessHarness extends Lab:
	func _ready():pass
var lab=HeadlessHarness.new()
func _initialize():
	if OS.get_environment("XDG_DATA_HOME").get_file()!="citychronicle-graphics-diagnostic":
		printerr("FAIL isolated XDG required");quit(2);return
	run.call_deferred()
func run():
	seed(Lab.FIXTURE_SEED)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	while not game.boot_ready:await process_frame
	game.process_mode=Node.PROCESS_MODE_DISABLED
	var host=Lab.FixtureHost.new(game.roads)
	host.owner=Lab.OWNER
	host.world.estate={}
	host.prepare_living_city()
	game.host_server=host;game.running=true;game.tutorial=false
	var initial=host.request({"key":Lab.OWNER,"name":"Диагностика","start":host.prices.start[0],"look":0,"npc_view_047":true})
	if initial.has("error"):printerr("FAIL initial ",initial.error);quit(2);return
	game.show_world(initial)
	root.add_child(lab)
	lab.root_view=root
	lab.game=game;lab.host=host
	for minute in [780,1320]:
		lab.current_minute=minute
		for m in range(int(host.world.npc_047.minute)+5,minute+1,5):
			host.world.seconds=(m-480)/0.8
			host.living_city_step(m)
		game.show_world(host.request({"key":Lab.OWNER,"npc_view_047":true}))
		var hash_before=JSON.stringify(host.world.npc_047).sha256_text()
		var rosters:={}
		for preset in ["minimum","minimum_matched","ultra","extreme"]:
			# A packed Mobile configuration must still skip the dummy headless probe.
			await lab.configure(preset)
			if not lab.abort_reason.is_empty():printerr("FAIL ",lab.abort_reason," ",minute," ",preset);quit(2);return
			if DisplayServer.get_name()=="headless" and lab.expected_resolution!=Vector2i.ZERO:printerr("FAIL falsely measured headless size");quit(2);return
			rosters[preset]=lab.population.visible_ids.duplicate()
			print("PRESET ",minute,"/",preset," population=",lab.population," weather=",game.district.weather," clips=",lab.clips.size())
		if rosters.minimum!=rosters.minimum_matched or rosters.ultra!=rosters.extreme:printerr("FAIL visual replay history");quit(2);return
		var counts:={}
		for key in Lab.FACTORS:
			var rows=lab.effects(key)
			counts[key]=rows.size()
			for row in rows:row[0].set(row[1],row[3])
			for row in rows:
				if not lab.equal_value(row[0].get(row[1]),row[3]):printerr("FAIL apply ",key);quit(2);return
			for row in rows:row[0].set(row[1],row[2])
			for row in rows:
				if not lab.equal_value(row[0].get(row[1]),row[2]):printerr("FAIL restore ",key);quit(2);return
		if JSON.stringify(host.world.npc_047).sha256_text()!=hash_before or FileAccess.file_exists("user://quarter.json"):printerr("FAIL world changed / saved");quit(2);return
		if counts.vegetation<1 or counts.buildings<1 or counts.npc_geometry<1 or counts.npc_animation_playback<1:printerr("FAIL missing expected geometry/animation ",counts);quit(2);return
		print("EFFECTS ",minute,": ",counts)
	print("PASS real game production-asset fixture, both weather/time lanes, 176 host residents, reversible graphic interventions; no rendered performance measured")
	lab.free();quit()
