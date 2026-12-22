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
	game.delay=1000.0
	var crowd=game.boulevard.crowd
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
	var gate = game.get("original_entry_gate_049")
	check(gate != null and gate.active,"first accepted world snapshot immediately covers old visual lane")
	if gate == null:quit(4);return
	game.tracking=false
	game.focus=Vector3(0,.1,4.)
	var covered_pending:=0
	var first_ready:=false
	var max_create:=0
	for i in 24:
		game._process(.04)
		max_create=maxi(max_create,2-crowd.create_budget)
		if crowd.professional_pending>0:
			covered_pending+=1
			check(gate.active and game.world_modal_active(),"pending crowd is covered and input blocked")
		if not gate.active:
			check(crowd.professional_visible==crowd.visible_ids.size() and crowd.professional_pending==0,"entry only exposed after professional models ready")
			first_ready=true
			break
		await process_frame
	check(first_ready and covered_pending>0,"bounded entry gate observed genuine pending frames before release")
	check(crowd.visible_ids.size()>=18,"visible population is not reduced")
	check(not gate.active and game.performance_context().phase=="play","loading classification returns to gameplay")
	# Sudden manual pan into a new group, well beyond the prewarm ring.
	var replacement:Dictionary={}
	for i in range(28,40):
		var r:Dictionary=actual[str(i)]
		var pos:=Vector2(51.0+float(i%4)*.6,46.0+float(i%3)*.7)
		var point:Vector2i=game.roads.nearest(pos)
		var p:Vector3=game.roads.point(point)
		replacement[str(i)]=["square","Ожидание","square",.4,[p.x,p.z],false,false,[p.x,p.z],0.,r.name,r.look,r.style,r.age,"",[]]
	game.latest.npc_047=replacement
	game.focus=Vector3(51,.1,46)
	game._process(.04)
	check(gate.active and crowd.professional_pending>0,"abrupt camera relocation opens bounded transition")
	check(game.performance_context().phase=="transition" and game.performance_context().npc_registry==176 and game.performance_context().npc_visible>=10,"transition preserves counters and separate category")
	for i in 24:
		await process_frame
		game._process(.04)
		if not gate.active:break
	check(not gate.active and crowd.professional_pending==0 and crowd.professional_visible==crowd.visible_ids.size(),"relocation gate reveals only ready models")
	check(crowd.visible_ids.size()>=10,"arrival does not omit residents")
	check(actual.size()==176,"registry unchanged")
	check(max_create<=2,"model creation budget unchanged")
	# No infinite waiting when an incompatible model/import fails to complete.
	gate.begin(game,"transition")
	gate.start_ms=Time.get_ticks_msec()-gate.MAX_WALL_MS
	gate.observe(game)
	check(not gate.active and gate.result=="timeout" and not game.message.text.is_empty(),"failed preparation reports timeout and unblocks safely")
	gate.begin(game,"loading")
	game.running=false
	gate.observe(game)
	check(not gate.active and gate.result=="cancelled","session shutdown closes overlay")
	game.running=true
	print("ENTRY_GATE covered_pending=",covered_pending," arrival=",crowd.visible_ids.size()," registry=",actual.size()," failures=",failures)
	quit(4 if failures else 0)
