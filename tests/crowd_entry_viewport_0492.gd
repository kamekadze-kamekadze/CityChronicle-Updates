extends SceneTree
const Gate=preload("res://original_crowd_entry_049.gd")
const Lease=preload("res://viewport_disable_3d_0492.gd")
class TestGame extends Node3D:
	var original_street_049={"active":true}
	var boulevard={"crowd":{"visual_sequence":0,"visible_ids":[1],"authoritative":true,"professional_pending":1,"professional_visible":0,"professional_upgrade_pending":0}}
	var running=true
	var me={"id":1}
	var home_view=null
	func clear_world_touch():pass
var failures:=0
func _initialize():run.call_deferred()
func check(value:bool,label:String):
	if not value:failures+=1;printerr("FAIL ",label)
func run():
	root.disable_3d=false
	var game:=TestGame.new()
	root.add_child(game)
	var gate:=Gate.new()
	gate.begin(game,"loading")
	await process_frame
	check(gate.active and root.disable_3d,"opaque loading layer suppresses 3D")
	gate.backdrop.modulate.a=0.5
	gate.observe(game)
	check(not root.disable_3d,"translucent layer restores city")
	gate.backdrop.modulate.a=1.0
	gate.observe(game)
	check(root.disable_3d,"opaque restoration reacquires guard")
	gate.backdrop.offset_left=32
	gate.observe(game)
	check(not root.disable_3d,"partial layer restores city")
	gate.backdrop.offset_left=0
	gate.observe(game)
	check(root.disable_3d,"restored bounds reacquire guard")
	Lease.acquire(root,2345)
	gate.finish("interior")
	check(root.disable_3d,"loading releases but overlapping apartment retains lease")
	Lease.release(root,2345)
	check(not root.disable_3d,"apartment exit restores city")
	await process_frame
	Lease.acquire(root,2345)
	gate.begin(game,"transition")
	await process_frame
	Lease.release(root,2345)
	check(root.disable_3d,"apartment exit leaves loading lease active")
	game.boulevard.crowd.professional_pending=0
	game.boulevard.crowd.professional_visible=1
	game.boulevard.crowd.visual_sequence+=1
	gate.observe(game)
	check(gate.active and gate.render_warming and not root.disable_3d,"first ready tick renders under still-visible overlay")
	game.boulevard.crowd.visual_sequence+=1
	gate.observe(game)
	check(not gate.active and gate.result=="ready" and not root.disable_3d,"second ready tick restores playable display")
	await process_frame
	gate.begin(game,"loading")
	await process_frame
	gate.finish("cancelled")
	gate.begin(game,"loading")
	await process_frame
	check(root.disable_3d and gate.active,"queued old layer exit cannot release same-frame new lease")
	game.running=false
	gate.observe(game)
	check(not root.disable_3d and not gate.active,"cancel restores rendering")
	await process_frame
	game.running=true
	gate.begin(game,"loading")
	await process_frame
	check(root.disable_3d,"scene exit precondition")
	game.queue_free()
	await process_frame
	await process_frame
	check(not root.disable_3d and not root.has_meta(Lease.META),"scene exit releases guard even without finish")
	print("CROWD_ENTRY_VIEWPORT_0492 failures=",failures)
	quit(1 if failures else 0)
