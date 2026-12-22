extends SceneTree
const P=preload("res://professional_character_049.gd")
func _initialize():
	var p:=load(P.LOD) as PackedScene
	var model:=p.instantiate() as Node3D
	var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	for n in model.find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		var m:StandardMaterial3D=mi.mesh.surface_get_material(0)
		var a:=mi.mesh.surface_get_arrays(0)
		print("PROF_MESH ",mi.name," material=",m.resource_name," skin=",mi.skin.get_instance_id()," binds=",mi.skin.get_bind_count()," path=",mi.skeleton," transform=",mi.transform," vertices=",a[Mesh.ARRAY_VERTEX].size()," bones=",a[Mesh.ARRAY_BONES].size()," tangents=",a[Mesh.ARRAY_TANGENT].size() if a[Mesh.ARRAY_TANGENT]!=null else 0," uv=",a[Mesh.ARRAY_TEX_UV].size() if a[Mesh.ARRAY_TEX_UV]!=null else 0," normal=",m.normal_enabled," scale=",m.normal_scale," alpha=",m.transparency, " albedo=",m.albedo_color)
	model.free();quit()
