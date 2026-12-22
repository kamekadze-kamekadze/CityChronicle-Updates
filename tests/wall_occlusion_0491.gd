extends SceneTree
func _initialize():run.call_deferred()
func run():
	var impl=load("res://original_wall_occlusion_0491.gd")
	if impl==null:printerr("FAIL no source-only wall occluder");quit(1);return
	var n:=MeshInstance3D.new()
	n.name="Geometry_brick"
	var a:=[];a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(0,0,0),Vector3(4,0,0),Vector3(0,4,0),Vector3(0,0,1),Vector3(.1,0,1),Vector3(0,.1,1)])
	a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,3,4,5])
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var mat:=StandardMaterial3D.new();mesh.surface_set_material(0,mat)
	n.mesh=mesh;root.add_child(n)
	var tri:Dictionary=impl.source_triangles(n,100)
	if tri.size()==0 or tri.indices.size()!=3 or tri.vertices.size()!=3:
		printerr("FAIL wall triangle budget/area");quit(2);return
	for v in tri.vertices:
		if v.z!=0 or v.x<0 or v.y<0 or v.x+v.y>4:
			printerr("FAIL invented/outside geometry");quit(3);return
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	if not impl.source_triangles(n,100).is_empty():printerr("FAIL transparency occluder");quit(4);return
	mat.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
	n.name="FrontGlazing_brick"
	if not impl.source_triangles(n,100).is_empty():printerr("FAIL movable cutaway occluder");quit(5);return
	n.free();print("PASS opaque source-only large triangle validation")
	quit()
