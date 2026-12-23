extends SceneTree
const Pro=preload("res://professional_character_049.gd")
const Appearance=preload("res://character_appearance.gd")
const Details=preload("res://professional_details_049.gd")
const Pack=preload("res://professional_crowd_pack_049.gd")
func _initialize():run.call_deferred()
func _time()->int:return Time.get_ticks_usec()
func run():
	if DisplayServer.get_name()!="headless" or FileAccess.file_exists("user://quarter.json"):
		quit(2);return
	var rows:Array=[]
	for sex in [0,1]:
		for age in [11,32,69]:
			for lod in [0,2]:
				var look:=Appearance.decode(0,[sex,1,0,0,0,0,0,0],Appearance.DEFAULT_PALETTE,age)
				look.hair_shape=1;look.shoe_shape=2;look.hat=0;look.face=1;look.top_shape=2
				Pro.hair_templates.clear();Pro.footwear_meshes.clear()
				Pack.meshes.clear();Pack.materials.clear();Pack.rejected.clear()
				Details.mesh_cache.clear()
				var result:Dictionary={"variant":Pro.variant_key(look),"lod":lod}
				var t:=_time();var resource:=Pro._resource(lod,look);var lib:=Pro._motion_for(look);result.load_us=_time()-t
				if resource==null or lib==null:quit(3);return
				t=_time();var model:=resource.instantiate() as Node3D;result.instantiate_us=_time()-t
				var rig:=model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
				t=_time();var hair_ok:=Pro.replace_hair(model,rig,lod,look);result.hair_us=_time()-t
				if not hair_ok:quit(4);return
				t=_time();Pro.shape_footwear(model,rig,look);result.shoes_us=_time()-t
				t=_time();Pro.paint(model,look,lod<2);result.paint_us=_time()-t
				t=_time();if lod==2:Pack.pack(model,rig,Pro.variant_key(look),false)
				result.pack_us=_time()-t
				t=_time();Details.attach(model,rig,look,lod);Details.attach_clothing(model,rig,look);result.details_us=_time()-t
				result.meshes=model.find_children("*","MeshInstance3D",true,false).size()
				model.free();rows.append(result)
	print("COLD_SCOPE_0496 ",JSON.stringify(rows))
	quit()
