extends SceneTree
## Two real circuits through the packed game. --fixed-fps controls simulation
## time ONLY for this functional check. Do not use its frame times as device FPS.
func die(msg:String, world=null)->void:
	if is_instance_valid(world):printerr("Route state: ",JSON.stringify(world.district_stats()))
	printerr(msg);quit(8)

# A 0.5-second wall-clock sample can span an entire *accelerated* cafe
# visit on a fast runner. Wait at the normal start stop while all residents,
# clocks, streaming, transport and telemetry keep running. Do not reset the
# route controller, mutate game clocks to catch up, or remove a single frame.
func await_calendar(world, target:int, night:bool)->bool:
	world.play.auto_route=false # pause only the test driver's walking input
	var start:=Time.get_ticks_msec()
	var frame_start:=int(world.report.total_frames)
	var expected:="street_night" if night else "street_day"
	while Time.get_ticks_msec()-start<45000:
		await process_frame
		if not world.report.active:return false
		var actual:Dictionary=world.population.stats()
		var sampled:Dictionary=world._last_stats.get("population",{})
		if int(actual.get("minute",-10000)) < target-4 or int(actual.get("backlog_minutes",999))>=5:continue
		if int(sampled.get("minute",-10000)) < target-4 or int(sampled.get("backlog_minutes",999))>=5:continue
		if world.phase!=expected or world.night!=night:continue
		print("CALENDAR_SETTLED target=",target," minute=",actual.minute," sampled=",sampled.minute," observed_phase=",world.phase," recorded_wait_frames=",int(world.report.total_frames)-frame_start)
		world.play.auto_route=true
		return true
	return false

# Visual representation, loader, simulation, inputs and monitoring remain live.
# Only accelerated CI uses explicit draw pacing: intervals are functional ticks,
# never a real-room FPS/P95 and never hardware acceptance.
var explicit_draws:=false
var draw_count:=0
func draw_probe()->void:
	if explicit_draws:
		RenderingServer.force_draw(false)
		draw_count+=1

func _initialize()->void:run.call_deferred()
func run()->void:
	explicit_draws="--district-functional-draws" in OS.get_cmdline_user_args()
	if explicit_draws and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):
		die("Functional rendering must use the actual Mobile Vulkan server");return
	if change_scene_to_file("res://new_city_050/district.tscn") != OK:die("Cannot load real district");return
	for i in 180:
		await process_frame
		if current_scene!=null and current_scene.get("ready_for_play"):break
	var world=current_scene
	if not is_instance_valid(world) or not world.get("ready_for_play"):die("District not active");return
	world.start_test(1200.0,"auto_functional_ci")
	for i in 180:
		draw_probe()
		await process_frame
		if world.report.active:break
	if not world.report.active or not world.play.auto_route:die("Real route/recorder did not start",world);return
	if not await await_calendar(world,int(world.minute),false):die("Day calendar did not settle while recording",world);return
	var night_started:=false
	var by_phase:Dictionary={}
	var peak_people:=0
	var deadline:=Time.get_ticks_msec()+240000
	var last_step:=-1
	var ticks:=0
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not world.report.active or not world.play.route_error.is_empty():die("Circuit stopped unexpectedly",world);return
		by_phase[world.phase]=true
		ticks+=1
		if ticks%180==0 or world.play.route_step!=last_step:draw_probe()
		if world.play.route_step!=last_step:
			last_step=world.play.route_step
			print("DISTRICT_STEP ",last_step," ",world.phase," loop=",world.play.route_loops," elapsed_wall_ms=",Time.get_ticks_msec()+240000-deadline)
		peak_people=maxi(peak_people,world.population.stats().visible)
		if world.play.route_loops>=1 and not night_started:
			world.minute=1320.0;world.scheduled_night=true;world.update_light();night_started=true
			if not await await_calendar(world,1320,true):die("Night calendar did not settle while recording",world);return
		if night_started and world.play.route_loops>=2:break
	for loc in ["street","park","waterfront","cafe","bus","taxi"]:
		if not by_phase.has(loc+"_day") or not by_phase.has(loc+"_night"):die("Missing actual day/night visit: "+loc,world);return
	var play:Dictionary=world.play.diagnostics()
	var pop:Dictionary=world.population.stats()
	var room:Dictionary=world.cafe.stats()
	if not play.route_complete_sample or play.route_loops<2 or play.cafe_entries<2 or play.rides_completed!=4 or play.payments!=4 or play.fare_total!=110 or room.active or room.error!="" or pop.logical!=100 or pop.failed_rigs!=0 or pop.asset_errors!=0 or peak_people==0:
		die("Traversal, population or transaction gate failed",world);return
	world.finish_test("ci_two_circuits")
	for i in 18000:
		if i<8:draw_probe()
		await process_frame
		if not world.report.result.is_empty():break
	var out:Dictionary=world.report.result
	if out.get("path","")=="" or not out.get("error","").is_empty() or not FileAccess.file_exists(out.path):die("No completed report",world);return
	print("PASS real two-circuit district ",JSON.stringify({"explicit_draws":draw_count,"loops":play.route_loops,"visits":by_phase,"receipts":play.payments,"fare":play.fare_total,"cafe_entries":play.cafe_entries,"peak_people":peak_people,"population":pop.logical,"report":out.path}))
	quit()
