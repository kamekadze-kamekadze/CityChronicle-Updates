extends SceneTree
## A synthetic cell producer tests lifecycle invariants without scene import.
## This is not a world benchmark. Actual imported café is tested separately.
const Stream=preload("res://new_city_050/world_stream.gd")
class Art extends RefCounted:
	var count:=0
	func build_cell(id:String,_level:int)->Node3D:
		count+=1
		var cell:=Node3D.new()
		cell.name="cell_"+id.replace(":","_")
		var part:=MeshInstance3D.new()
		part.mesh=BoxMesh.new()
		if id=="2:1":part.set_meta("district_050_cafe_shell",true)
		cell.add_child(part)
		return cell
	func build_horizon()->Node3D:
		var horizon:=Node3D.new()
		var landmark:=MeshInstance3D.new()
		landmark.mesh=BoxMesh.new()
		landmark.set_meta("far_cell_050","2:1")
		horizon.add_child(landmark)
		return horizon

var faults:=0
func test(ok:bool,reason:String):
	if not ok:
		faults+=1
		printerr("FAIL ",reason)
func _initialize():run.call_deferred()
func run():
	var centers:={}
	for x in 6:
		for z in 5:centers["%d:%d"%[x,z]]=Vector3(-60+x*24,0,-36+z*24)
	var art:=Art.new()
	var s:=Stream.new()
	root.add_child(s)
	s.configure(art,centers)
	var poses:=[Vector3(0,0,10),Vector3(65,0,47),Vector3(-18,0,-9)]
	for pos:Vector3 in poses:
		for i in 80:
			var before:=art.count
			s.update_focus(pos,Vector3.ZERO)
			test(art.count-before<=1,"at most one geometry build per call")
			test(s.stats().loaded<=s.MAX_CELLS,"cap per operation")
			test(s.get_child_count()==1+s.stats().loaded,"one attached root per cell plus horizon")
			for id in s._far:
				for n in s._far[id]:
					test(not (n.visible and s._resident.has(id)),"no duplicate far/in-cell landmark")
		test(s.stats().queued==0,"queue drained")
		var before:=art.count
		for i in 10:s.update_focus(pos+Vector3(.4,0,0),Vector3.ZERO)
		test(before==art.count,"small movements do not churn cells")
	var near_before=s.stats().loaded
	test(s._resident.has("2:1"),"exterior café cell loaded")
	s.set_interior(true)
	test(not s._resident["2:1"].node.get_child(0).visible,"hide exterior shell immediately")
	for i in 80:s.update_focus(poses[2])
	test(s.stats().loaded<near_before,"interior removes unrelated exterior geometry")
	test(s.stats().loaded>0,"nearby street remains through real glazing")
	s.set_interior(false)
	test(s._resident["2:1"].node.get_child(0).visible,"restore exterior immediately")
	for i in 80:s.update_focus(Vector3(1000,0,1000))
	test(s.stats().loaded==0,"far outside releases all near/medium geometry")
	test(s.stats().far_landmarks_visible==1,"far fallback restored")
	print("DISTRICT_STREAM_INVARIANTS ",JSON.stringify({"errors":faults,"synthetic":true,"final":s.stats()}))
	s.free()
	quit(0 if faults==0 else 1)
