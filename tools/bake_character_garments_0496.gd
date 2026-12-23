extends SceneTree
const D=preload("res://professional_details_049.gd")
const Catalog=preload("res://character_geometry_catalog_0496.gd")
func _initialize():
	if DisplayServer.get_name()!="headless" or Engine.get_version_info().string!="4.7.2-stable (official)":
		quit(1);return
	var c:=Catalog.new()
	for sex in ["male","female"]:
		for style in [1,2]:c.template[sex+":top:"+str(style)]=D.torso_overlay(style,sex+"_young")
	for category in ["male","female_child","female_adult"]:
		var variant:String=category if category=="female_child" else category.get_slice("_",0)+"_young"
		for side in [-1,1]:c.template[category+":cargo:"+str(side)]=D.cargo_mesh(float(side),variant)
	var error:=ResourceSaver.save(c,"res://assets/city_original_049/characters/prepared_garments_0496.res",ResourceSaver.FLAG_COMPRESS)
	print("BAKED_GARMENTS_0496 ",c.template.size()," error=",error)
	quit(int(error!=OK))
