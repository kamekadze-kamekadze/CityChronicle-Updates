extends SceneTree
const Surfaces=preload("res://surface_library_048.gd")
var failures:=0
func check(ok:bool,label:String):
	if not ok:failures+=1;printerr("FAIL ",label)
func _initialize():run.call_deferred()
func run():
	var original:=Surfaces.surface("concrete",Color("b2aca0"),"concrete")
	Surfaces.quality(2)
	var clone:=Surfaces.planar_variant(original)
	check(clone!=null and clone.albedo_texture==original.albedo_texture and clone.normal_texture==original.normal_texture and clone.roughness_texture==original.roughness_texture,"all PBR texture resources retained")
	check(clone.normal_enabled==original.normal_enabled and not clone.uv1_triplanar and clone.uv1_scale==Vector3.ONE and clone.uv1_offset==Vector3.ZERO,"exact planar flags")
	var box:=BoxMesh.new()
	var t:=Transform3D(Basis.IDENTITY.scaled_local(Vector3(23,0.1,12)),Vector3(0,-0.06,0))
	var mesh:=Surfaces.bake_world_plane(box,t,original)
	check(mesh!=null,"axis-aligned conversion")
	if mesh:
		var a:=box.surface_get_arrays(0);var b:=mesh.surface_get_arrays(0)
		check(a[Mesh.ARRAY_VERTEX]==b[Mesh.ARRAY_VERTEX] and a[Mesh.ARRAY_INDEX]==b[Mesh.ARRAY_INDEX],"positions and topology unchanged")
		var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var coords:PackedVector2Array=b[Mesh.ARRAY_TEX_UV]
		var tangent:PackedFloat32Array=b[Mesh.ARRAY_TANGENT]
		for i in coords.size():
			var p:Vector3=t*a[Mesh.ARRAY_VERTEX][i]*original.uv1_scale+original.uv1_offset
			p.y=-p.y
			var n:Vector3=normals[i]
			var axis:=n.abs().max_axis_index()
			var expected:=Vector2(-p.z,p.y) if axis==0 else Vector2(p.x,p.z) if axis==1 else Vector2(p.x,p.y)
			check(coords[i].is_equal_approx(expected),"exact world projected UV")
			var lt:=Vector3(tangent[i*4],tangent[i*4+1],tangent[i*4+2])
			var lb:=n.cross(lt)*tangent[i*4+3]
			var world_b:Vector3=normal_axis_binormal(axis)
			check(lb.distance_to(world_b)<0.00015,"normal map binormal orientation preserved")
	check(Surfaces.bake_world_plane(box,Transform3D(Basis(Vector3.UP,0.3),Vector3.ZERO),original)==null,"nonaxis mesh rejected")
	for tier in [0,1,3,2]:
		Surfaces.quality(tier)
		check(clone.albedo_texture==original.albedo_texture and clone.normal_enabled==original.normal_enabled and clone.roughness_texture==original.roughness_texture and clone.texture_filter==original.texture_filter,"profile synchronization")
	print("PLANAR_UV failures=",failures)
	quit(failures)
func normal_axis_binormal(axis:int)->Vector3:
	return Vector3(0,0,-1) if axis==1 else Vector3.UP
