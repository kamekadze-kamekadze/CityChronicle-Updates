extends SceneTree
const Stream=preload("res://new_city_050/world_stream.gd")
class Art extends RefCounted:
	func build_cell(id:String,level:int)->Node3D:
		var cell:=Node3D.new();cell.name=id.replace(":","_")
		var part:=MeshInstance3D.new();part.mesh=BoxMesh.new()
		if id=="2:1":part.set_meta("district_050_cafe_shell",true)
		cell.add_child(part)
		var detail:=MeshInstance3D.new();detail.mesh=BoxMesh.new();detail.visible=level==0
		cell.add_child(detail)
		return cell
	func retier_cell(node:Node3D,_id:String,detail:int)->bool:
		node.get_child(1).visible=detail==0
		return true
var failures:=0
func check(ok:bool,why:String):
	if not ok: failures+=1;printerr("FAIL ",why)
func _initialize():run.call_deferred()
func run():
	var centers:={}
	for c in 6:
		for r in 5:centers["%d:%d"%[c,r]]=Vector3(-60+c*24,0,-36+r*24)
	var stock=Stream.new();var candidate=Stream.new()
	root.add_child(stock);root.add_child(candidate)
	stock.configure(Art.new(),centers,false);candidate.configure(Art.new(),centers,true)
	var pos:=Vector3(-17.17,0,-6.45)
	for s in [stock,candidate]:
		for i in 80:s.update_focus(pos)
		s.drain_events()
		s.set_interior(true)
		for i in 80:s.update_focus(pos,Vector3.ZERO,.025)
	var n:int=candidate.stats().loaded
	check(n<=Stream.MAX_CELLS and n>stock.stats().loaded,"short lease bounded")
	check(candidate.stats().visible_cells==stock.stats().visible_cells,"same visible cells inside")
	for id in candidate._resident:
		var cell:Node3D=candidate._resident[id].node
		if not candidate._in_window_region(centers[id]):check(not cell.visible,"unrelated geometry not visible")
	for s in [stock,candidate]:
		s.set_interior(false)
		for i in 80:s.update_focus(pos)
	var short_saving:=int(stock.stats().builds)-int(candidate.stats().builds)
	check(short_saving>0,"short visit avoids full rebuild")
	candidate.set_interior(true)
	for i in 95:candidate.update_focus(pos,Vector3.ZERO,.1)
	# Grace period expires; normal residency and queue drain.
	for i in 70:candidate.update_focus(pos)
	check(candidate.stats().loaded==candidate.stats().visible_cells,"lease expires")
	var events:Array=candidate.drain_events()
	var last:=0
	for e in events:
		check(e.seq>last and e.end_ticks_us>=e.ticks_us,"monotonic valid operation trace")
		last=e.seq
	print("DISTRICT_LEASE_CONTRACT ",JSON.stringify({"failures":failures,"short_visit_builds_saved":short_saving,"peak":candidate.stats().peak_loaded,"long_visit_cells":candidate.stats().loaded}))
	stock.free();candidate.free();quit(0 if failures==0 else 1)
