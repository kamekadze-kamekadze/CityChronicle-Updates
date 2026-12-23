extends SceneTree
## Production Host, actual indexed city navigation, real schedule/housing/social/
## employment callbacks, isolated synthetic state for non-public scale scenarios.
## No synthetic residents are inserted into the player's save.
const Life=preload("res://npc_life_047.gd")
const Routes=preload("res://npc_routes_047.gd")
const Save=preload("res://world_save.gd")
const Worker=preload("res://autosave_worker_0485.gd")
const Host=preload("res://host.gd")
class TimedRoutes extends Routes:
	var route_usec:=0
	var calls:=0
	var geometry_misses:=0
	func duration(from:String,target:String,roads,id:=0,from_room:=0,to_room:=0,from_slot:=-1,to_slot:=-1)->int:
		var t:=Time.get_ticks_usec()
		var result:int=super.duration(from,target,roads,id,from_room,to_room,from_slot,to_slot)
		route_usec+=Time.get_ticks_usec()-t;calls+=1
		return result
	func _route_cells(a:Vector2i,b:Vector2i)->Dictionary:
		if not cache.has(Vector4i(a.x,a.y,b.x,b.y)):geometry_misses+=1
		return super._route_cells(a,b)
func _initialize():run.call_deferred()
func run():
	if DisplayServer.get_name()!="headless" or not OS.get_environment("XDG_DATA_HOME").contains("cc496-host-scale") or FileAccess.file_exists(Host.PATH):
		printerr("Use isolated headless data directory");quit(7);return
	seed(496)
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.open_world(false);game.set_process(false)
	var h=game.host_server
	if h==null or h.world.npc_047.agents.size()!=176:quit(2);return
	var seed_world:Dictionary=h.world.duplicate(true)
	var rows:Array=[]
	for count in [176,200,352,880,1760,4400,8800,10000]:
		for repeat in 3:
			var world:Dictionary=seed_world.duplicate(true)
			for id in range(176,count):world.npc_047.agents[str(id)]=Life.profile(id,world,480,true)
			h.world=world
			var timed:=TimedRoutes.new();h.npc_routes=timed
			var ticks:Array=[]
			var route_usec:Array=[]
			var route_calls:Array=[]
			var memory_before:=OS.get_static_memory_usage()
			for minute in [485,490,495,500,505,510]:
				h.world.seconds=(minute-480)/0.8
				timed.calls=0;timed.route_usec=0
				var t:=Time.get_ticks_usec()
				h.living_city_step(minute)
				ticks.append(Time.get_ticks_usec()-t)
				route_usec.append(timed.route_usec)
				route_calls.append(timed.calls)
			if h.world.npc_047.agents.size()!=count:printerr("FAIL count changing");quit(3);return
			for key in h.world.npc_047.agents:
				if str(h.world.npc_047.agents[key].id)!=key:quit(4);return
			var meta:Dictionary=Save.metadata(h.world,{},int(Time.get_unix_time_from_system()))
			var started:=Time.get_ticks_usec()
			var blob:PackedByteArray=Save.encode(h.world,meta)
			var encode_us:=Time.get_ticks_usec()-started
			var decoded:=false
			var write_us:=0
			var load_us:=0
			if not blob.is_empty():
				var path:="user://scale-%d-%d.json" % [count,repeat]
				started=Time.get_ticks_usec()
				var status:=Worker.replace(ProjectSettings.globalize_path(path),blob,{})
				write_us=Time.get_ticks_usec()-started
				started=Time.get_ticks_usec()
				var check:Dictionary=Save.read(path)
				load_us=Time.get_ticks_usec()-started
				decoded=status==1 and check.status=="ok" and check.world.npc_047.agents.size()==count
				if not decoded:printerr("FAIL real save/read");quit(5);return
			elif count<=Life.MAX_AGENTS:printerr("FAIL accepted-size save ",count);quit(6);return
			var projection:Array=[]
			var actor:Dictionary=h.world.players.values()[0]
			for focus in ["square","park","quay"]:
				var p:Dictionary=actor.duplicate(true)
				p.place=focus;p.erase("tx");p.erase("tz");p.room=0
				started=Time.get_ticks_usec()
				var view:Dictionary=timed.snapshot(h.world,p,510.0,h.roads)
				projection.append({"place":focus,"usec":Time.get_ticks_usec()-started,"rows":view.size()})
			var row={"count":count,"repeat":repeat,"host_step_us":ticks,"route_us":route_usec,"route_calls":route_calls,"geometry_misses":timed.geometry_misses,"catalog_hits":timed.catalog_hits,"memory_before":memory_before,"memory_after":OS.get_static_memory_usage(),"projection":projection,"valid_save":not blob.is_empty(),"save_bytes":blob.size(),"encode_us":encode_us,"write_us":write_us,"load_us":load_us,"actual_disk_roundtrip":decoded}
			print("HOST_SCALE_0496 ",JSON.stringify(row));rows.append(row)
	h.world=seed_world
	print("HOST_SCALE_0496_COMPLETE count=",rows.size()," production saved population remains 176; >200 synthetic in-memory only")
	quit()
