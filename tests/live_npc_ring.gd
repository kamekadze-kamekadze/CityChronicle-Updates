extends SceneTree
## Production crowd path in main.tscn using a controlled public snapshot
## of twenty actual persistent residents. No duplicate/new resident authority.
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,s:String):
	if not ok:failures+=1;printerr("FAIL ",s)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var end:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<end:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false;game.open_world(false);game.set_process(false)
	game.graphics_settings.choose("ultra")
	var crowd=game.boulevard.crowd
	crowd.configure_live_probe(true)
	crowd.age=3.0
	var actual:Dictionary=game.host_server.world.npc_047.agents
	var public:Dictionary={}
	for i in range(8,28):
		var r:Dictionary=actual[str(i)]
		var index:=i-8
		var x:float=-5.0+float(index%5)*2.4
		var z:float=2.4+float(index/5)*1.1
		var point:Vector2i=game.roads.nearest(Vector2(x,z))
		var goal:Vector2i=game.roads.nearest(Vector2(x+.65,z))
		var p:Vector3=game.roads.point(point)
		var q:Vector3=game.roads.point(goal)
		public[str(i)]=["square","В пути","square",.4,[p.x,p.z],true,false,[q.x,q.z],1.,r.name,r.look,r.style,r.age,"",[[q.x,q.z,1.0]]]
	game.latest.npc_047=public
	var focus:=Vector3(0,.1,4.)
	# Eight actual residents waiting beyond the current 25 m visual ring.
	# Keep the immediate residents stationary and far enough from the next focus.
	for i in range(12,28):public.erase(str(i))
	for i in range(12,20):
		var r:Dictionary=actual[str(i)]
		var point:Vector2i=game.roads.nearest(Vector2(28.0+(i-12)*.4,4.0))
		var p:Vector3=game.roads.point(point)
		public[str(i)]=["square","Ожидание","square",.4,[p.x,p.z],false,false,[p.x,p.z],0.,r.name,r.look,r.style,r.age,"",[]]
	# Use a new dictionary so the production snapshot identity guard refreshes.
	var x39:Vector2i=game.roads.nearest(Vector2(0.,-34.))
	var p39:Vector3=game.roads.point(x39)
	var ar:Dictionary=actual["27"]
	public["27"]=["square","Ожидание","square",.4,[p39.x,p39.z],false,false,[p39.x,p39.z],0.,ar.name,ar.look,ar.style,ar.age,"",[]]
	game.latest.npc_047=public.duplicate(true)
	var peak:int=0
	for tick in 18:
		crowd.tick(game,.04,focus)
		peak=maxi(peak,2-crowd.create_budget)
		await process_frame
	check(crowd.professional_pending==0,"initial visible professional rigs ready")
	var initial:Array=crowd.visible_ids.duplicate()
	var warmed := 0
	for id in range(4,12):
		if crowd.retained.has(id):
			var item:Dictionary=crowd.retained[id]
			if item.visual.professional_active and not item.actor.visible:warmed+=1
	check(warmed==8,"near-future actual resident models exist hidden before approach")
	# Move within the new group's visibility range: previously warm residents
	# should appear immediately using professional visuals, using same ids.
	var next_focus:=Vector3(19,0.1,4)
	crowd.tick(game,.04,next_focus)
	await process_frame
	check(crowd.professional_pending==0,"no legacy lane during controlled approach")
	check(crowd.professional_visible==crowd.visible_ids.size(),"all visible residents professional immediately")
	check(crowd.lane_count==0,"no legacy lane after approach")
	check(crowd.prewarm_hits>=8,"all eight arrivals reuse their own prepared rigs")
	check(crowd.retained.size()<=crowd.RETAIN_LIMIT,"retained pool bounded")
	var report:Dictionary=crowd.snapshot_live_probe()
	check(report.events.any(func(r):return r.reason=="prewarm"),"prewarm timed")
	check(report.events.any(func(r):return r.reason=="retained_reactivated" and r.retained_hit),"retained hit")
	check(report.prefetch.pending_peak<=2 and report.prefetch.held<=8,"prefetch cap")
	check(report.prefetch.requests>0 or not crowd.rig_prefetch.covered.is_empty(),"real ring")
	print("LIVE_RING ",JSON.stringify(report.prefetch)," total ",report.total_events)
	# Session teardown frees every hidden and visible rig without affecting
	# the authoritative world registry.
	game.running=false
	crowd.tick(game,.04,next_focus)
	check(crowd.retained.is_empty() and crowd.modern.is_empty(),"session teardown cleans prepared actors")
	game.running=true
	check(peak<=2,"shared model creation budget")
	check(actual.size()==176,"permanent registry preserved")
	print("CROWD_PREWARM initial=",initial.size()," warmed=",warmed," warmed_arrivals=8 visible_after_teardown=",crowd.visible_ids.size()," pending=",crowd.professional_pending," peak_create=",peak," registry=",actual.size()," failures=",failures)
	quit(4 if failures else 0)
