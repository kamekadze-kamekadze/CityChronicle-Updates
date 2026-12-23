extends SceneTree
## Rebuild only from imported original GLBs with the pinned target Godot.
const Pro=preload("res://professional_character_049.gd")
const Appearance=preload("res://character_appearance.gd")
const Template=preload("res://character_hair_template_0496.gd")
const OUTPUT:="res://assets/city_original_049/characters/prepared_hair_0496.res"
func _initialize():run.call_deferred()
func run():
	if DisplayServer.get_name()!="headless" or Engine.get_version_info().string!="4.7.2-stable (official)":
		printerr("Use pinned 4.7.2 and headless mode");quit(2);return
	var catalog:=Template.new()
	var count:=0
	for sex in [0,1]:
		for age in [11,32,69]:
			for lod in [0,1]:
				for style in [1,2]:
					var look:=Appearance.decode(0,[sex,1,0,0,0,0,0,0],Appearance.DEFAULT_PALETTE,age)
					look.hair_shape=style;look.hat=0
					var base:=Pro._resource(lod,look).instantiate() as Node3D
					var rig:=base.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
					var data:=Pro._build_hair_template(rig,lod,look)
					if data.is_empty():printerr("Invalid hair ",look);quit(3);return
					# Keep only the exact prevalidated metadata and remapped Skin.
					# The production reader takes mesh resources from the original
					# PackedScene state; do not duplicate geometry in the APK.
					var state:=Pro._hair_pack(lod,look).get_state()
					for row in data.meshes:
						var found:=false
						for i in state.get_node_count():
							for j in state.get_node_property_count(i):
								if state.get_node_property_name(i,j)==&"mesh" and state.get_node_property_value(i,j)==row.mesh:
									row.path=str(state.get_node_path(i))
									row.mesh_name=row.mesh.resource_name
									row.surface_count=row.mesh.get_surface_count()
									found=true
									break
							if found:break
						if not found:printerr("Mesh state missing ",row.name);quit(5);return
						row.erase("mesh")
					var key:=Pro.variant_key(look)+"_"+str(style)+"_"+str(lod)
					catalog.template[key]=data
					base.free();count+=1
	if ResourceSaver.save(catalog,OUTPUT,ResourceSaver.FLAG_COMPRESS)!=OK:quit(4);return
	print("BAKED_HAIR_0496 ",count)
	quit()
