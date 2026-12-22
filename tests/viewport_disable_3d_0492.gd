extends SceneTree
const Lease=preload("res://viewport_disable_3d_0492.gd")
var failures=0
func _initialize():run.call_deferred()
func check(value:bool,label:String):
	if not value:failures+=1;printerr("FAIL ",label)
func run():
	var initial:=root.disable_3d
	for preexisting in [false,true]:
		root.disable_3d=preexisting
		Lease.acquire(root,1)
		Lease.acquire(root,2)
		Lease.acquire(root,2)
		check(root.disable_3d,"both overlays suppress root city")
		Lease.release(root,1)
		check(root.disable_3d,"apartment exit retains loading overlay")
		Lease.release(root,1)
		check(root.disable_3d,"duplicate release safe")
		Lease.release(root,2)
		check(root.disable_3d==preexisting and not root.has_meta(Lease.META),"last release restores exact original state")
		Lease.acquire(root,2)
		Lease.acquire(root,1)
		Lease.release(root,2)
		check(root.disable_3d,"loading entering apartment retains apartment guard")
		Lease.release(root,1)
		check(root.disable_3d==preexisting and not root.has_meta(Lease.META),"reverse order restores exact original state")
	root.disable_3d=initial
	var isolated:=SubViewport.new()
	root.add_child(isolated)
	Lease.acquire(root,3)
	check(not isolated.disable_3d,"own-world viewport unaffected")
	Lease.release(root,3)
	isolated.free()
	print("VIEWPORT_LEASE_0492 failures=",failures)
	quit(1 if failures else 0)
