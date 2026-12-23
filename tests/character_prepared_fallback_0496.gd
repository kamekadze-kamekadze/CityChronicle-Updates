extends SceneTree
const D=preload("res://professional_details_049.gd")
const P=preload("res://professional_character_049.gd")
const A=preload("res://character_appearance.gd")
const H=preload("res://character_hair_template_0496.gd")
const C=preload("res://character_geometry_catalog_0496.gd")
func _initialize():
	var reference:=BoxMesh.new()
	var resource:=C.new()
	var fallback:=func():return reference
	var key:="female_young:0:glasses"
	resource.template[key]=reference
	D.prepared_headwear["glasses"]=resource
	if D._headwear(key,fallback)!=reference:quit(1);return
	resource.template[key]=[reference,null]
	if D._headwear(key,fallback)!=reference:quit(2);return
	var parts:=[reference,reference]
	resource.template[key]=parts
	if D._headwear(key,fallback)!=parts:quit(3);return
	key="female_young:0:hat:1"
	resource.template[key]=parts
	D.prepared_headwear["hat_1"]=resource
	if D._headwear(key,fallback)!=reference:quit(4);return
	resource.template[key]=ArrayMesh.new()
	if D._headwear(key,fallback)!=reference:quit(5);return
	D.prepared_garments=resource
	if D._garment_mesh(key,fallback)!=reference:quit(6);return
	var look:=A.decode(0,[0,1,0,0,0,0,0,0],A.DEFAULT_PALETTE,32)
	look.hair_shape=1;look.hat=0
	var model:=P._resource(0,look).instantiate() as Node3D
	var rig:=model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var hair:=H.new()
	hair.template[P.variant_key(look)+"_1_0"]=reference
	P.prepared_hair_catalog=hair
	if not P._load_prepared_hair(rig,0,look).is_empty():model.free();quit(7);return
	if P._hair_template(rig,0,look).is_empty():model.free();quit(8);return
	model.free()
	print("PASS malformed prepared resource falls back by shape and role")
	quit()
