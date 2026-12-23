extends SceneTree
const Pro=preload("res://professional_character_049.gd")
const D=preload("res://professional_details_049.gd")
func _initialize():run.call_deferred()
func equal_mesh(a:Mesh,b:Mesh)->bool:
	if a==null or b==null or a.get_surface_count()!=b.get_surface_count():return false
	for i in a.get_surface_count():
		if a.surface_get_arrays(i)!=b.surface_get_arrays(i):return false
	return a.get_aabb().is_equal_approx(b.get_aabb())
func run():
	var cat_path:="res://assets/city_original_049/characters/prepared_garments_0496.res"
	if not ResourceLoader.exists(cat_path):
		printerr("FAIL missing garment catalog");quit(1);return
	var catalog:=load(cat_path)
	var count:=0
	for sex in ["male","female"]:
		for age in ["child","young","old"]:
			var variant:String=sex+"_"+age
			for top in [1,2]:
				var a:=D.torso_overlay(top,variant)
				var b:Mesh=catalog.get("template").get(sex+":top:"+str(top))
				if not equal_mesh(a,b):printerr("FAIL top ",variant," ",top);quit(2);return
				count+=1
			for side in [-1,1]:
				var a:=D.cargo_mesh(float(side),variant)
				var category:String=sex if sex=="male" else ("female_child" if age=="child" else "female_adult")
				var b:Mesh=catalog.get("template").get(category+":cargo:"+str(side))
				if not equal_mesh(a,b):printerr("FAIL cargo ",variant," ",side);quit(3);return
				count+=1
	print("PREPARED_GARMENTS_0496 ",count)
	quit()
