extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const NpcLife=preload("res://npc_life_047.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize():run.call_deferred()
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("cc494-save-scale") and not FileAccess.file_exists(Host.PATH))
	var h:=Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[2],"look":0})
	var meta:Dictionary=Save.metadata(h.world,{"version":Save.SCHEMA,"_save":h.committed_meta},int(Time.get_unix_time_from_system()))
	var rows:Array=[]
	var data:Dictionary=h.world.duplicate(true)
	var agents:Dictionary=data.npc_047.agents
	for count in [176,200,352,880,1760,4400,8800,10000]:
		for i in range(agents.size(),count):
			# Real persistent NPC record shape, but extra population is synthetic
			# and current format deliberately rejects IDs beyond production max.
			var actor:Dictionary=agents[str(i % 176)].duplicate(true)
			actor.id=i
			actor.erase("home_kind")
			agents[str(i)]=actor
		var raw_times:Array=[]
		var copy_times:Array=[]
		var valid_times:Array=[]
		var bytes:=0
		var encoded_size:=0
		for j in 3:
			var t:=Time.get_ticks_usec()
			var duplicate:Dictionary=data.duplicate(true)
			copy_times.append(Time.get_ticks_usec()-t)
			t=Time.get_ticks_usec()
			var encoded:PackedByteArray=Save.encode(duplicate,meta)
			valid_times.append(Time.get_ticks_usec()-t)
			encoded_size=encoded.size()
			t=Time.get_ticks_usec()
			var raw:=JSON.stringify(duplicate,"",true,true).to_utf8_buffer()
			raw_times.append(Time.get_ticks_usec()-t)
			bytes=raw.size()
		copy_times.sort();valid_times.sort();raw_times.sort()
		rows.append({"population":count,"valid_production_save":encoded_size>0,"validated_size":encoded_size,"synthetic_json_bytes":bytes,"copy_median_us":copy_times[1],"encode_median_us":valid_times[1],"synthetic_json_median_us":raw_times[1]})
		if count==176:assert(encoded_size>0)
		if count>NpcLife.MAX_AGENTS:assert(encoded_size==0)
		assert(h.world.npc_047.agents.size()==176)
	print("SCALE_SAVE0494 ",JSON.stringify(rows))
	quit()
