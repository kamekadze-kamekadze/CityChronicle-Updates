extends SceneTree
## Approximate interpolation of an observed POCO route, with actual authored
## cells. Isolated main-thread cell workload, not GPU or game FPS.
const Stream=preload("res://new_city_050/world_stream.gd")
const Plan=preload("res://new_city_050/district_plan.gd")
const Art=preload("res://new_city_050/district_art.gd")
var faults:=0
func check(ok:bool,reason:String):
	if not ok:faults+=1;printerr("FAIL ",reason)
func _initialize():run.call_deferred()
func point(row:Dictionary)->Vector3:
	return Vector3(row.position[0],row.position[1],row.position[2])
func quiesce(s, pos:Vector3, seconds:float)->void:
	var end:=Time.get_ticks_msec()+10000
	for i in 2000:
		s.update_focus(pos,Vector3.ZERO,seconds/2000.0)
		if s.stats().queued==0 and i>100:break
		if Time.get_ticks_msec()>end:break
		await process_frame
func verify(s)->void:
	check(s.stats().loaded<=Stream.MAX_CELLS,"cap includes masked held cells")
	check(s.stats().build_errors==0,"no asset errors")
	for id in s._far:
		for n:Node3D in s._far[id]:check(not(n.visible and s._resident.has(id)),"no duplicate far landmark")
	if s.stats().interior:
		for id in s._resident:
			check(s._resident[id].node.visible==s._in_window_region(s._centers[id]),"same interior mask")
func memory_kib()->Dictionary:
	var output:={}
	var file:=FileAccess.open("/proc/self/smaps_rollup",FileAccess.READ)
	if file==null:return output
	# proc pseudo-files do not have a conventional byte length.
	for i in 80:
		var line:=file.get_line()
		for key in ["Pss","Rss"]:
			if line.begins_with(key+":"):
				var value:=line.get_slice(":",1).strip_edges().get_slice(" ",0)
				output[key.to_lower()]=int(value)
		if output.size()==2 or file.eof_reached():break
	return output
func report(events:Array)->Dictionary:
	var times:Array[int]=[]
	var by:={}
	var per_cell:={}
	for e:Dictionary in events:
		times.append(e.duration_us)
		var r:Dictionary=by.get(e.operation,{"count":0,"total_us":0,"max_us":0})
		r.count+=1;r.total_us+=e.duration_us;r.max_us=maxi(r.max_us,e.duration_us);by[e.operation]=r
		if e.cell!="":
			var cell:Dictionary=per_cell.get(e.cell,{"count":0,"total_us":0,"max_us":0})
			cell.count+=1;cell.total_us+=e.duration_us;cell.max_us=maxi(cell.max_us,e.duration_us);per_cell[e.cell]=cell
	times.sort()
	return {"count":times.size(),"total_us":times.reduce(func(a,b):return a+b,0),"p95_us":times[mini(times.size()-1,ceili(times.size()*.95)-1)] if not times.is_empty() else 0,"p99_us":times[mini(times.size()-1,ceili(times.size()*.99)-1)] if not times.is_empty() else 0,"max_us":times[-1] if not times.is_empty() else 0,"by_operation":by,"per_cell":per_cell}
func run()->void:
	var path:=OS.get_environment("CITY050_ROUTE")
	if path.is_empty():printerr("CITY050_ROUTE is required");quit(2);return
	var fixture=JSON.parse_string(FileAccess.get_file_as_string(path))
	var rows:Array=fixture.samples
	var candidate:bool="--stream-candidate" in OS.get_cmdline_user_args()
	var s:=Stream.new()
	var art:=Art.new()
	root.add_child(s);s.configure(art,Plan.cells(),candidate)
	var result:=[]
	for loop in 2:
		var events:=[]
		var peak_memory:={}
		var pos:=point(rows[0])
		s.set_interior(rows[0].inside)
		await quiesce(s,pos,0.)
		events.append_array(s.drain_events())
		for i in range(1,rows.size()):
			var previous:Dictionary=rows[i-1];var row:Dictionary=rows[i]
			s.set_interior(row.inside)
			var seconds:float=maxf(0.01,row.t-previous.t)
			var count:=ceili(seconds*30.)
			var start:=point(previous);var end:=point(row)
			var vel:=(end-start)/seconds
			if previous.inside!=row.inside:vel=Vector3.ZERO;start=end
			for j in count:
				pos=start.lerp(end,float(j+1)/count)
				s.update_focus(pos,vel,seconds/count)
				events.append_array(s.drain_events())
				verify(s)
				# Give the resource-loader thread time without waiting on it.
				if s.stats().queued>0:await process_frame
			var mem:=memory_kib()
			for key in mem:peak_memory[key]=maxi(int(peak_memory.get(key,0)),int(mem[key]))
		await quiesce(s,pos,0.)
		events.append_array(s.drain_events())
		verify(s)
		result.append({"loop":loop,"events":report(events),"stats":s.stats(),"sampled_peak_linux_kib":peak_memory,"end_linux_kib":memory_kib()})
	s.set_interior(true)
	for i in 300:
		s.update_focus(Plan.CAFE,Vector3.ZERO,.1)
		await process_frame
	verify(s)
	check(s.stats().interior_lease_remaining_sec==0,"short lease expires")
	print("DISTRICT_STREAM_REPLAY ",JSON.stringify({"errors":faults,"candidate":candidate,"route":fixture.provenance,"loops":result}))
	s.free()
	quit(0 if faults==0 else 1)
