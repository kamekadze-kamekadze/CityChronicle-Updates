extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize():run.call_deferred()
func percentile(v:Array,p:float)->float:
	var a:=v.duplicate()
	a.sort()
	return a[maxi(0,ceili(a.size()*p)-1)]
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("cc492-snapshot") and not FileAccess.file_exists(Host.PATH))
	var h:=Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	var now:=int(Time.get_unix_time_from_system())
	var meta:Dictionary=Save.metadata(h.world,{},now)
	var original:PackedByteArray=Save.encode(h.world,meta)
	var times_copy:Array=[]
	var times_packed:Array=[]
	var times_decode:Array=[]
	var sizes:Array=[]
	for i in 43:
		var t:=Time.get_ticks_usec()
		var d:Dictionary=h.world.duplicate(true)
		var copy_cost:=Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		var bytes:=var_to_bytes(h.world)
		var packed_cost:=Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		var value:Variant=bytes_to_var(bytes)
		var decode_cost:=Time.get_ticks_usec()-t
		assert(value is Dictionary and Save.encode(d,meta)==original and Save.encode(value,meta)==original)
		if i>=3:
			times_copy.append(copy_cost);times_packed.append(packed_cost);times_decode.append(decode_cost);sizes.append(bytes.size())
	print("492_SNAPSHOT ",JSON.stringify({"samples":times_copy.size(),"duplicate_p50_us":percentile(times_copy,.5),"duplicate_p95_us":percentile(times_copy,.95),"packed_p50_us":percentile(times_packed,.5),"packed_p95_us":percentile(times_packed,.95),"decode_p95_us":percentile(times_decode,.95),"packed_size":sizes[0],"json_size":original.size()}))
	quit()
