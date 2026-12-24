extends SceneTree
## Isolated input + route protocol, real district footprints and transport. The
## door lifecycle is a port fixture (actual GLB has a separate cafe_lifecycle test).
const Play=preload("res://new_city_050/district_play.gd")
const Plan=preload("res://new_city_050/district_plan.gd")
class DoorPort extends RefCounted:
	var active:=false
	var warm:=false
	func doorway()->Vector3:return Plan.anchors().cafe
	func preload_near(_p):warm=true
	func ready_for_entry()->bool:return warm
	func enter()->Vector3:active=true;return Plan.CAFE+Vector3(.83,.23,3)
	func exit_to_street()->Vector3:active=false;return doorway()
	func contains_walk_point(p:Vector3)->bool:return Rect2(-22,-12,8,4).has_point(Vector2(p.x,p.z))
class StreamPort extends RefCounted:
	var inside:=false
	func set_interior(s:bool):inside=s
class WorldPort extends Node3D:
	var cafe:=DoorPort.new()
	var stream:=StreamPort.new()
	var night:=true

var failures:=0
func check(v:bool,label:String):
	if not v:
		failures+=1
		printerr("PLAY FAIL ",label)
func _initialize():run.call_deferred()
func run():
	var w:=WorldPort.new()
	root.add_child(w)
	var p=Play.new()
	w.add_child(p)
	p.setup(w,false)
	p.configure_probe(true)
	p.set_physics_process(false)
	var shape:=Plan.obstacles()[0]
	check(not p._allowed(Vector3(shape.get_center().x,0,shape.get_center().y)),"permanent tower footprint")
	check(not p._allowed(Vector3(0,0,39)),"shore boundary")
	check(p.get_camera().current and p._pad.is_inside_tree(),"real active camera + input pad")
	var e:=InputEventScreenTouch.new()
	e.index=2
	e.pressed=true
	e.position=p._pad.get_global_transform_with_canvas()*(p._pad.size*.5+Vector2(35,0))
	p._unhandled_input(e)
	var start:Vector3=p.get_focus()
	for i in 15:p._physics_process(.05)
	check(p.get_focus().distance_to(start)>.5,"touch stick moves physical focus")
	e.pressed=false;p._input(e)
	check(p._stick==Vector2.ZERO,"multi-touch release cleared")
	p._run_button.pressed.emit()
	check(p.running,"visible run button toggles")
	p._toggle_phone()
	check(p._phone.visible,"actual route/ordering UI opened")
	p._toggle_phone()
	p.set_auto_route(true)
	for i in 8000:
		p._physics_process(.05)
		if p.route_loops>=2:break
	var data:Dictionary=p.diagnostics()
	var probe:Dictionary=p.probe_snapshot()
	var trace:Array[Dictionary]=p.drain_events()
	var seq:Dictionary={}
	for ev:Dictionary in trace:
		check(ev.end_us>=ev.start_us and ev.duration_us>=0,"monotonic within traced span")
		if ev.kind in ["board","alight","payment"]:
			var label:String=ev.kind
			seq[label]=int(seq.get(label,0))+1
	check(seq.get("board")==4 and seq.get("alight")==4 and seq.get("payment")==4,"trace 4 board/pay/alight")
	check(probe.dropped==0 and probe.transport.trace_dropped==0 and p.drain_events().is_empty(),"bounded trace drains")
	print("DISTRICT_PLAY ",JSON.stringify(data))
	print("DISTRICT_PLAY_TRACE ",JSON.stringify({"probe":probe,"counts":seq,"events":trace.size()}))
	check(p.route_loops>=2,"two analytic-traversal circuits")
	check(data.route_complete_sample and data.visits.size()==6,"six genuine phase visits")
	check(p.transport.completed==4 and p.transport.payments==4 and p.transport.fare_total==110,"rides consumed exactly once")
	check(p.cafe_count==2 and not w.cafe.active and not w.stream.inside,"cafe cycles balanced")
	check(p.travelled>150 and data.route_error=="","walking distance and no stall")
	p.set_auto_route(false)
	check(not p.auto_route and p.get_snapshot().route_complete_sample,"stop retains evidence")
	w.free()
	quit(1 if failures else 0)
