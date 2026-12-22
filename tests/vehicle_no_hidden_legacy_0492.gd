extends SceneTree
const Boulevard=preload("res://boulevard.gd")
const Original=preload("res://original_street_049.gd")
const CityArt=preload("res://city_art_049.gd")
class FailedArt extends RefCounted:
	func enabled()->bool:return true
	func original_vehicle(_parent:Node3D,_bus:bool,_taxi:bool,_color:Color)->bool:return false
class TestGame extends Node3D:
	var original_street_049=Original.new()
	var box_geometry:=BoxMesh.new()
	var cylinder_geometry:=CylinderMesh.new()
	func block(parent,pos,size3,color,round_shape=false,shared_material:Material=null):
		var obj=MeshInstance3D.new()
		obj.mesh=cylinder_geometry if round_shape else box_geometry
		obj.scale=size3 * Vector3(1,0.5 if round_shape else 1,1)
		obj.position=pos
		if shared_material:obj.material_override=shared_material
		else:
			var mat=StandardMaterial3D.new()
			mat.albedo_color=Color(color)
			obj.material_override=mat
		parent.add_child(obj)
		return obj
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,message:String):
	if not ok:failures+=1;printerr("FAIL ",message)
func baseline_box(game,parent,x,y,z,w,h,d,c,round_shape=false):
	return game.block(parent,Vector3(x,y,z),Vector3(w,h,d),c,round_shape)
# Reference copied from 0.4.9.1 original construction path, independent
# of the factored production primitive fallback below.
func baseline_create(game,i:int)->Node3D:
	var car = Node3D.new()
	car.set_meta("mobile", true)
	game.add_child(car)
	var c = ["ba4e3a", "f0b34a", "317485", "b5cace"][i % 4]
	baseline_box(game,car, 0, 0.51, 0, 2.9, 0.67, 1.28, c)
	baseline_box(game,car, - 0.12, 1, 0, 1.75, 0.57, 1.14, "364e60")
	baseline_box(game,car, - 0.12, 1.32, 0, 1.86, 0.1, 1.22, c)
	for s in [-1, 1]:
		baseline_box(game,car, 1.47, 0.56, 0.4 * s, 0.08, 0.22, 0.35, "fff3b4")
		baseline_box(game,car, -1.47, 0.58, 0.4 * s, 0.08, 0.22, 0.35, "ad282a")
		for t in [-1, 1]: baseline_box(game,car, t * 0.89, 0.33, s * 0.63, 0.62, 0.18, 0.62, "252e36", true).rotation.x = PI / 2
	var bus = i in [0, 3, 4, 7, 8]
	if bus:
		baseline_box(game,car, 0, 1.18, 0, 3.08, 1.52, 1.35, "e7b447")
		baseline_box(game,car, 0, 1.44, 0, 3.11, 0.69, 1.38, "2e5163")
		baseline_box(game,car, 0, 1.97, 0, 3.15, 0.14, 1.42, "fff2cb")
		for x in [-1.46, - 0.68, 0.14, 0.93, 1.46]:
			baseline_box(game,car, x, 1.44, 0, 0.085, 0.76, 1.4, "e4ac40")
		baseline_box(game,car, 0, 0.83, 0, 3.09, 0.13, 1.39, "fff2cb")
		car.scale.x = 1.65
		car.set_meta("wait", 0.0)
		car.set_meta("last_stop", INF)
	else:
		baseline_box(game,car, 0.08, 1, 0, 0.11, 0.57, 1.18, c)
		baseline_box(game,car, 1.47, 0.43, 0, 0.1, 0.16, 0.58, "25333a")
		baseline_box(game,car, -1.47, 0.45, 0, 0.09, 0.17, 0.44, "f5edcb")
		if i in [1, 2, 6, 9]:
			car.set_meta("taxi", true)
			baseline_box(game,car, 0, 1.45, 0, 0.52, 0.19, 0.32, "ffc15b")
		elif i % 3 == 0:
			baseline_box(game,car, - 0.93, 1, 0, 0.62, 0.57, 1.15, "364e60")
			baseline_box(game,car, - 0.93, 1.32, 0, 0.73, 0.1, 1.22, c)
	for x in [ - 0.89, 0.89]:
		baseline_box(game,car, x, 0.33, 0, 0.33, 1.49, 0.33, "b9c5c4", true).rotation.x = PI / 2
	if game.original_street_049.enabled():
		game.original_street_049.original_vehicle(car,bus,car.has_meta("taxi"),Color(c))
	else: CityArt.vehicle(car,bus,car.has_meta("taxi"),Color(c))
	car.rotation.y = PI if i % 2 else 0
	car.position = Vector3(i * 18 - 83, 0, 7.65 if i % 2 else 9.8)
	return car

func signature(car:Node3D)->String:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(var_to_bytes([car.transform,car.has_meta("taxi"),car.get_meta("wait",-1),car.get_meta("last_stop",-1)]))
	var nodes=car.find_children("*","MeshInstance3D",true,false)
	for n:MeshInstance3D in nodes:
		if not n.is_visible_in_tree():continue
		hash.update(var_to_bytes([n.transform,n.cast_shadow,n.mesh.get_surface_count()]))
		if n.material_override is StandardMaterial3D:
			hash.update(var_to_bytes([n.material_override.albedo_color,n.material_override.roughness,n.material_override.metallic]))
		for surface in n.mesh.get_surface_count():
			var mat:=n.get_active_material(surface)
			if mat is StandardMaterial3D:
				hash.update(var_to_bytes([mat.albedo_color,mat.roughness,mat.metallic,mat.transparency,mat.cull_mode]))
			var arrays=n.mesh.surface_get_arrays(surface)
			for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
				hash.update(var_to_bytes(arrays[key]))
	return hash.finish().hex_encode()

func run():
	var old:=TestGame.new();var new:=TestGame.new()
	root.add_child(old);root.add_child(new)
	var builder= Boulevard.new();builder.game=new
	var old_ms:Array=[];var new_ms:Array=[]
	var old_hidden:=0;var new_hidden:=0
	for iteration in 4:
		var before:=Time.get_ticks_usec()
		var a:Array=[]
		for i in 10:a.append(baseline_create(old,i))
		old_ms.append((Time.get_ticks_usec()-before)/1000.)
		before=Time.get_ticks_usec()
		var b:Array=[]
		for i in 10:b.append(builder._create_car(i))
		new_ms.append((Time.get_ticks_usec()-before)/1000.)
		if iteration==0:
			for i in 10:
				check(a[i].has_meta("original_483_vehicle") and b[i].has_meta("original_483_vehicle"),"real professional model present %d"%i)
				check(signature(a[i])==signature(b[i]),"identical visible geometry/transforms/materials %d"%i)
				for child in a[i].get_children():
					if child is MeshInstance3D and not child.visible:old_hidden+=1
				for child in b[i].get_children():
					if child is MeshInstance3D and not child.visible:new_hidden+=1
		for car in a+b:car.free()
		await process_frame
	var failold=FailedArt.new();old.original_street_049=failold
	var failnew=FailedArt.new();new.original_street_049=failnew
	for i in 10:
		var a:=baseline_create(old,i);var b:Node3D=builder._create_car(i)
		check(not b.has_meta("original_483_vehicle") and b.get_child_count()==a.get_child_count() and signature(a)==signature(b),"exact visible primitive fallback %d"%i)
		a.free();b.free()
	check(old_hidden>0 and new_hidden==0,"do not allocate hidden duplicate car primitives")
	print("VEHICLE_NO_LEGACY_0492 failures=",failures," hidden_old=",old_hidden," hidden_new=",new_hidden," old_ms=",old_ms," new_ms=",new_ms)
	quit(1 if failures else 0)
