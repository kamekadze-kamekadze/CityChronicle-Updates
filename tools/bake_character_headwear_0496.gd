extends SceneTree
const Pro=preload("res://professional_character_049.gd")
const D=preload("res://professional_details_049.gd")
const A=preload("res://character_appearance.gd")
const Catalog=preload("res://character_geometry_catalog_0496.gd")
func _initialize():
	if DisplayServer.get_name()!="headless" or Engine.get_version_info().string!="4.7.2-stable (official)":quit(1);return
	var catalogs:Dictionary={}
	for key in ["glasses","hat_1","hat_2","hat_3"]:catalogs[key]=Catalog.new()
	for sex in [0,1]:
		for age in [11,32,69]:
			var look:=A.decode(0,[sex,0,0,0,0,0,0,0],A.DEFAULT_PALETTE,age)
			for lod in [0,1]:
				var m:=Pro._resource(lod,look).instantiate() as Node3D
				var rig:=m.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
				var prefix:=Pro.variant_key(look)+":"+str(lod)
				for style in [1,2,3]:catalogs["hat_"+str(style)].template[prefix+":hat:"+str(style)]=D.hat_mesh(m,rig,style)
				catalogs["glasses"].template[prefix+":glasses"]=D.glasses(rig)
				m.free()
	for key in catalogs:
		var c:Resource=catalogs[key]
		var error:=ResourceSaver.save(c,"res://assets/city_original_049/characters/prepared_headwear_0496_"+key+".res",ResourceSaver.FLAG_COMPRESS)
		print("BAKED_HEADWEAR_0496 ",key," ",c.template.size()," error=",error)
		if error!=OK:quit(2);return
	quit()
