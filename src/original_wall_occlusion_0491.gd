extends RefCounted
## Opt-in Mobile experiment only. Every occluding triangle is an inward
## subset of a real opaque wall triangle; no bounding-box occluders.
const LIMIT:=4000
const MIN_AREA:=0.45
var nodes:Array[OccluderInstance3D]=[]
var triangles:=0
static func requested()->bool:
	return "--wall-occlusion-0491" in OS.get_cmdline_user_args()
static func source_triangles(n:MeshInstance3D,limit:int)->Dictionary:
	if limit<=0 or n.mesh==null or n.skin!=null or n.mesh.get_surface_count()!=1:return {}
	if not str(n.name) in ["Geometry_brick","Geometry_cream","Geometry_plaster","Geometry_concrete","Geometry_stone"]:return {}
	if n.material_overlay!=null or n.visibility_range_begin!=0. or n.visibility_range_end!=0. or n.get_meta("lod_detail",0)!=0:return {}
	var m:=n.get_active_material(0) as StandardMaterial3D
	if m==null or m.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or m.grow or m.heightmap_enabled or m.refraction_enabled or m.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED:return {}
	if n.mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return {}
	var arr:=n.mesh.surface_get_arrays(0)
	var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	if indices.is_empty() or indices.size()%3!=0:return {}
	var points:=PackedVector3Array()
	var ids:=PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a:=v[indices[i]];var b:=v[indices[i+1]];var c:=v[indices[i+2]]
		# reject ground/ceilings and small wall detail; only vertical walls
		var normal:Vector3=(n.global_basis*(b-a)).cross(n.global_basis*(c-a))
		if normal.length()<MIN_AREA*2. or absf(normal.normalized().y)>.14:continue
		var center:Vector3=(a+b+c)/3.
		# Marginal inset avoids numerical culling at exact geometry edges.
		var k:=points.size()
		points.append_array(PackedVector3Array([a.lerp(center,.025),b.lerp(center,.025),c.lerp(center,.025)]))
		ids.append_array(PackedInt32Array([k,k+1,k+2]))
		if ids.size()/3>=limit:break
	return {} if ids.is_empty() else {"vertices":points,"indices":ids}
func install(roots:Array) -> void:
	for building in roots:
		if not is_instance_valid(building):continue
		for n in building.find_children("*","MeshInstance3D",true,false):
			var source:=source_triangles(n,LIMIT-triangles)
			if source.is_empty():continue
			var data:=ArrayOccluder3D.new()
			data.set_arrays(source.vertices,source.indices)
			var inst:=OccluderInstance3D.new()
			inst.name="WallOccluder0491"
			inst.occluder=data
			n.add_child(inst,true)
			nodes.append(inst)
			triangles+=source.indices.size()/3
	print("OCCLUDER candidates=",nodes.size()," source_subset_triangles=",triangles)
