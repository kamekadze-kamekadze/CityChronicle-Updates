extends RefCounted
## Slice-local zoning & interaction data. Coordinates are world metres; +Z is south.
## None of these IDs refer to user save slots, economic accounts or legacy NPC IDs.
const BOUNDS := Rect2(-72, -48, 144, 104)
const CELL := 24
const ROAD_HALF := 3.65
const CAFE := Vector3(-18,0,-12)
const APARTMENT := Vector3(-48,0,-18)
const COTTAGES := [Vector3(17,0,-17),Vector3(36,0,-23),Vector3(54,0,-17)]
const LAMPS := [Vector3(-57,0,4.55), Vector3(-29,0,-4.55), Vector3(-13,0,4.55),
	Vector3(5,0,-4.55),Vector3(25,0,4.55),Vector3(49,0,-4.55),
	Vector3(-24,0,32.25),Vector3(2,0,32.25),Vector3(30,0,32.25)]
static func anchors() -> Dictionary:
	return {"apartment":Vector3(-48.615,0,-12),"cafe":Vector3(-17.17,0,-6.45),
	"house1":Vector3(17,0,-12),"house2":Vector3(36,0,-18),"house3":Vector3(54,0,-12),
	"spawn":Vector3(0,0,10),"stop":Vector3(-15,0,5),"park":Vector3(29,0,20),"waterfront":Vector3(0,0,34)}
static func obstacles() -> Array[Rect2]:
	# Hard exterior walls, not sidewalk terraces. Streaming doesn't own collision.
	var out:Array[Rect2]=[Rect2(-53.95,-21.6,11.9,7.35),Rect2(-23.45,-16.41,10.9,8.65)]
	for c:Vector3 in COTTAGES:
		out.append(Rect2(c.x-2.99,c.z-2.56,7.96,6.4))
	return out
static func cell_id(p:Vector3)->String:
	return "%d:%d" % [clampi(floori((p.x+72)/CELL),0,5),clampi(floori((p.z+48)/CELL),0,4)]
static func rect(id:String)->Rect2:
	var ij:=id.split(":")
	if ij.size()!=2 or not ij[0].is_valid_int() or not ij[1].is_valid_int():return Rect2()
	var c:=int(ij[0]);var r:=int(ij[1])
	if c<0 or c>5 or r<0 or r>4:return Rect2()
	return Rect2(-72+c*CELL,-48+r*CELL,CELL,mini(CELL,104-r*CELL))
static func cells()->Dictionary:
	var result:Dictionary={}
	for r in 5:
		for c in 6:
			var id:="%d:%d"%[c,r]
			var mid:=rect(id).get_center()
			result[id]=Vector3(mid.x,0,mid.y)
	return result
static func near_bank(x:float)->float:return 38.4+sin(x*.074)*.47+sin(x*.18)*.22
static func far_bank(x:float)->float:return 51.+sin(x*.06)*1.5+sin(x*.15)*.37
