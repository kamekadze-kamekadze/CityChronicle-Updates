extends SceneTree
const Pro=preload("res://professional_character_049.gd")
const Appearance=preload("res://character_appearance.gd")
func _initialize():run.call_deferred()
func fail(message:String):
	printerr("FAIL prepared hair: ",message);quit(1)
func run():
	var count:=0
	for sex in [0,1]:
		for age in [11,32,69]:
			for lod in [0,1]:
				for style in [1,2]:
					var look:=Appearance.decode(0,[sex,1,0,0,0,0,0,0],Appearance.DEFAULT_PALETTE,age)
					look.hair_shape=style;look.hat=0
					var key:=Pro.variant_key(look)+":"+str(style)+":"+str(lod)
					var path:=Pro.HAIR_PREPARED_PATH
					if not ResourceLoader.exists(path):fail("missing "+key);return
					var raw:=ResourceLoader.load(path)
					if raw==null or not raw.get("template") is Dictionary:fail("invalid "+key);return
					var base:=Pro._resource(lod,look).instantiate() as Node3D
					var rig:=base.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
					Pro.hair_templates.clear()
					var reference:=Pro._build_hair_template(rig,lod,look)
					var prepared:Dictionary=Pro._load_prepared_hair(rig,lod,look)
					if reference.is_empty() or prepared.is_empty() or reference.rest!=prepared.rest or reference.meshes.size()!=prepared.meshes.size():fail("signature "+key);return
					for i in reference.meshes.size():
						var a:Dictionary=reference.meshes[i];var b:Dictionary=prepared.meshes[i]
						if a.name!=b.name or a.transform!=b.transform or a.mesh.get_surface_count()!=b.mesh.get_surface_count() or a.skin.get_bind_count()!=b.skin.get_bind_count():fail("shape "+key);return
						for j in a.skin.get_bind_count():
							if a.skin.get_bind_name(j)!=b.skin.get_bind_name(j) or a.skin.get_bind_bone(j)!=b.skin.get_bind_bone(j) or a.skin.get_bind_pose(j)!=b.skin.get_bind_pose(j):fail("skin "+key);return
						for si in a.mesh.get_surface_count():
							var aa:Dictionary=RenderingServer.mesh_get_surface(a.mesh.get_rid(),si)
							var bb:Dictionary=RenderingServer.mesh_get_surface(b.mesh.get_rid(),si)
							aa.erase("material");bb.erase("material")
							if a.mesh.surface_get_arrays(si)!=b.mesh.surface_get_arrays(si) or a.mesh.surface_get_material(si).resource_name!=b.mesh.surface_get_material(si).resource_name or aa!=bb:
								print("arrays=",a.mesh.surface_get_arrays(si)==b.mesh.surface_get_arrays(si)," material=",a.mesh.surface_get_material(si).resource_name==b.mesh.surface_get_material(si).resource_name," keys=",aa.keys())
								for k in aa:
									if aa.get(k)!=bb.get(k):print("surface difference ",k)
								base.free();fail("surface "+key);return
					base.free();count+=1
	print("PREPARED_HAIR_0496 checked=",count)
	quit(0)
