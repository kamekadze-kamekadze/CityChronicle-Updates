extends RefCounted
## Read-only adapter between established Host place IDs and this district.
## Off-district endpoints remain logical; a resident never appears at an imaginary workplace.
var anchors: Dictionary
var cafe_staff:Array[int]=[]
const WEST:=Vector3(-75,0,5.25)
const EAST:=Vector3(75,0,5.25)
const SOUTH:=5.25

func setup(plan) -> void:
	anchors = plan.anchors() if not plan is Dictionary else plan

static func address(id:int) -> String:
	if id<30: return "apartment_a"
	if id<60: return "apartment_b"
	return "house%d"%(1+floori(float(id-60)/4.0))

func anchor_for(a:Dictionary, place:String, slot:int) -> Vector3:
	var id:=int(a.id)
	if place==str(a.home):
		var home:=address(id)
		if home=="apartment_a":return anchors.apartment
		if anchors.has(home):return anchors[home]
		return EAST
	var pad:=posmod(id*37,100) # permutation: distinct stopping positions on the promenade
	match place:
		"cafe":
			# This district contains one small café; other staff at logical shops commute beyond its edge.
			if slot>=24 and id not in cafe_staff:return EAST
			return anchors.cafe
		"quay","marina","vista":return anchors.waterfront + Vector3(-10.0+float(pad%25)*0.82,0,-.95+float(pad/25)*.62)
		"park","roses","orchard","pines","court","lilac","square":
			return anchors.park + Vector3(-10.0+float(pad%25)*.82,0,-.95+float(pad/25)*.62)
	return WEST if id%2==0 else EAST

func is_door(p:Vector3) -> bool:
	return p.z < 0.0

func _append(points:PackedVector3Array, p:Vector3) -> void:
	if points.is_empty() or not p.is_equal_approx(points[-1]): points.append(p)

func _exit_to_walkway(p:Vector3) -> PackedVector3Array:
	var points:=PackedVector3Array([p])
	if p.z>10.0:
		var walkway:=34.0 if p.z>28.0 else 20.0
		_append(points,Vector3(p.x,0,walkway))
		_append(points,Vector3(8,0,walkway))
		_append(points,Vector3(8,0,SOUTH))
	else:
		_append(points,Vector3(p.x,0,-SOUTH if is_door(p) else SOUTH))
	return points

func path(start:Vector3,end:Vector3) -> PackedVector3Array:
	if start.is_equal_approx(end):return PackedVector3Array([start])
	var points:=_exit_to_walkway(start)
	var exit:=_exit_to_walkway(end)
	var a:=points[-1]
	var b:=exit[-1]
	if signf(a.z)!=signf(b.z):
		var cross_x:float=-32 if absf(a.x+32)+absf(b.x+32)<absf(a.x-8)+absf(b.x-8) else 8
		_append(points,Vector3(cross_x,0,a.z))
		_append(points,Vector3(cross_x,0,b.z))
	for i in range(exit.size()-1,-1,-1): _append(points,exit[i])
	return points

static func length_m(points:PackedVector3Array) -> float:
	var d:=0.0
	for i in range(1,points.size()):d+=points[i-1].distance_to(points[i])
	return d

static func sample(points:PackedVector3Array, d:float) -> Vector3:
	for i in range(1,points.size()):
		var segment:=points[i-1].distance_to(points[i])
		if d<=segment:return points[i-1].lerp(points[i],clampf(d/maxf(.000001,segment),0.0,1.0))
		d-=segment
	return points[-1]
