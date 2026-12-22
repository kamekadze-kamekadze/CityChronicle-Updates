extends SceneTree
const Landscape=preload("res://landscape.gd")
var errors:=0
func check(ok:bool,label:String):
	if not ok:errors+=1;printerr("FAIL ",label)
func _initialize():
	var center:=Vector3(0,0,0)
	check(Landscape.touches_street_lamp(AABB(Vector3(-1,-1,-1),Vector3(2,2,2)),center,6.0),"inside sphere")
	check(Landscape.touches_street_lamp(AABB(Vector3(6,-1,-1),Vector3(2,2,2)),center,6.0),"boundary remains lit")
	check(not Landscape.touches_street_lamp(AABB(Vector3(6.1,-1,-1),Vector3(2,2,2)),center,6.0),"safe outside")
	check(not Landscape.touches_street_lamp(AABB(Vector3(5,5,0),Vector3(1,1,1)),center,6.0),"corner sphere rejection")
	check(Landscape.touches_street_lamp(AABB(Vector3(4.2,4.2,0),Vector3(1,1,1)),center,6.0),"corner intersects sphere")
	print("STREET_LAMP_PARTITION failures=",errors)
	quit(errors)
