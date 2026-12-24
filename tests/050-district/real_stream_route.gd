extends SceneTree
## Actual district asset residency along a fixed route, independent of GPU/FPS.
const Stream=preload("res://new_city_050/world_stream.gd")
const Plan=preload("res://new_city_050/district_plan.gd")
const Art=preload("res://new_city_050/district_art.gd")
var faults:=0
func test(ok:bool,reason:String)->void:
	if not ok: faults+=1;printerr("FAIL ",reason)
func _initialize():run.call_deferred()
func run()->void:
	var stream:=Stream.new()
	root.add_child(stream)
	stream.configure(Art.new(),Plan.cells())
	var snapshots:=[]
	for target:Vector3 in [Plan.anchors().spawn,Plan.anchors().cafe,Plan.anchors().waterfront,Plan.anchors().house3,Plan.anchors().cafe]:
		var until:=Time.get_ticks_msec()+15000
		while true:
			stream.update_focus(target)
			test(stream.stats().loaded<=Stream.MAX_CELLS,"bounded residency")
			if stream.stats().queued==0 or Time.get_ticks_msec()>until:break
			await process_frame
		var status:=stream.stats()
		test(status.queued==0 and status.build_errors==0,"real geometry loaded")
		test(status.horizon_loaded and status.full>0 and status.medium>0 and status.unloaded>0,"actual near / medium / far")
		for id in stream._far:
			for n:Node3D in stream._far[id]:
				test(n.visible!=stream._resident.has(id),"one representation per landmark")
		snapshots.append({"at":str(target),"cells":status.loaded,"full":status.full,"medium":status.medium,"far_nodes":status.far_landmarks_visible})
	var cafe_id:=Plan.cell_id(Plan.CAFE)
	var cell:Node3D=stream._resident[cafe_id].node
	var shells:Array=cell.get_meta("cafe_shells_050",[])
	test(shells.size()==1,"real café shell tagged exactly once")
	stream.set_interior(true)
	var timeout:=Time.get_ticks_msec()+15000
	while true:
		stream.update_focus(Plan.anchors().cafe)
		if stream.stats().queued==0 or Time.get_ticks_msec()>timeout:break
		await process_frame
	test(shells.size()==1 and not shells[0].is_visible_in_tree(),"shell hidden during café view")
	var inside:=stream.stats()
	test(inside.loaded<snapshots[-1].cells and inside.visible_cells>0,"window view retains limited real street")
	stream.set_interior(false)
	test(shells.size()==1 and shells[0].is_visible_in_tree(),"real exterior restored upon exit")
	print("DISTRICT_REAL_STREAM ",JSON.stringify({"errors":faults,"route":snapshots,"interior":inside}))
	stream.free()
	quit(0 if faults==0 else 1)
