extends SceneTree
# Actual route projection + production crowd on main scene (headless can check
# nodes/animations, not pixels). No synthetic residents or artificial positions.
const Life=preload("res://npc_life_047.gd")
const Routes=preload("res://npc_routes_047.gd")
const City=preload("res://city.gd")
var failures:=0
func check(ok:bool, message:String):
	if not ok:
		failures+=1
		print("FAIL ",message)
func _initialize():
	run.call_deferred()
func run():
	if FileAccess.file_exists("user://quarter.json"): quit(2); return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	if not game.boot_ready: quit(3); return
	game.set_process(false)
	game.running=true
	var routes:=Routes.new()
	var world:Dictionary={}
	Life.ensure(world,480,176,true)
	var ctx:Dictionary={
		"route_capacity":func(f,t,id,r0,r1,s0,s1):return routes.duration(f,t,game.roads,id,r0,r1,s0,s1),
		"route_minutes_for":func(f,t,id,r0,r1,s0,s1):return routes.duration(f,t,game.roads,id,r0,r1,s0,s1)}
	var crowd=game.boulevard.crowd
	var clock:=480
	for target_minute in [900,1620]:
		for m in range(clock+5,target_minute+1,5): Life.step(world,m,ctx)
		clock=target_minute
		var found:Dictionary={}
		var focus:=Vector3.ZERO
		# Use an actual generated travelling resident position as camera focus,
		# never change the population or fabricate its route.
		for token in world.npc_047.agents:
			var a:Dictionary=world.npc_047.agents[token]
			if int(token)<8 or a.phase!="travel": continue
			var p:Vector2=routes.position(a,target_minute,game.roads)
			if not p.is_finite(): continue
			var view:Dictionary=routes.snapshot(world,{"place":"square","tx":p.x*4,"tz":p.y*4},target_minute,game.roads)
			if view.has(token):
				found=view
				focus=Vector3(p.x,0.1,p.y)
				break
		check(not found.is_empty(),"actual moving resident available for %d"%target_minute)
		if found.is_empty(): continue
		for mode in ["minimum","low","medium","high","ultra","extreme"]:
			game.graphics_settings.choose(mode)
			for speed in [false,true]:
				game.latest={"minutes":target_minute,"npc_047":found,"fast":speed}
				var max_create:=0
				for i in range(18):
					crowd.tick(game,0.04,focus)
					game.boulevard.sync_walkers(0.04,focus)
					max_create=maxi(max_create,2-crowd.create_budget)
					await process_frame
				var shown:int=crowd.visible_ids.size()
				check(shown>0,"%d %s x%s near NPC remains visible"%[target_minute,mode,3 if speed else 1])
				check(max_create<=2 and crowd.retained.size()<=crowd.RETAIN_LIMIT and shown<=crowd.LIMIT,"bounded visual work")
				for id in crowd.visible_ids:
					check(found.has(str(int(id)+8)),"no phantom rendered resident")
				check(crowd.professional_pending==0 and crowd.professional_visible==shown,"professional models appear rather than permanent pending lane")
				print("NPC_VISUAL ",JSON.stringify({"minute":target_minute,"profile":mode,"speed":3 if speed else 1,"public_rows":found.size(),"visible":shown,"professional":crowd.professional_visible,"max_new_per_tick":max_create,"pool":crowd.retained.size()}))
		# Public snapshot can disappear legitimately during travel or an interior.
		game.latest={"minutes":target_minute,"npc_047":{}}
		crowd.tick(game,0.1,focus)
		check(crowd.visible_ids.is_empty() and crowd.modern.size()==0,"withdrawn projection no ghosts")
		game.latest={"minutes":target_minute,"npc_047":found}
		for i in 18:
			crowd.tick(game,0.04,focus)
			await process_frame
		check(not crowd.visible_ids.is_empty(),"restored same resident after projection loss")
	check(world.npc_047.agents.size()==176,"unchanged authoritative registry")
	if failures==0: print("PASS actual night and day route projections on six production profiles, x1/x3 visual lifecycle")
	quit(failures)

