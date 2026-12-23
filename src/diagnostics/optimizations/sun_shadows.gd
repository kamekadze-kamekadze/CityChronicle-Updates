extends RefCounted
## Fused position-only native depth/shadow vertex stream for remapped CentralStreet
## material batches. The color mesh, caster RID, culling bounds, triangles,
## lights and cascade setup do not change. This is not the old C3/C4 merger.
## Scope: frozen isolated diagnostic world, no process or save integration.
const MAX_MESHES := 192
const MAX_VERTICES_PER_MESH := 65536
const MAX_TOTAL_VERTICES := 1500000
var entries:Array[Dictionary]=[]
var enabled:=false
var source_vertices:=0
var fused_vertices:=0
var triangles:=0
var compact_bytes:=0

func diagnostics()->Dictionary:
	return {"ready":not entries.is_empty(),"enabled":enabled,"affected":entries.size() if enabled else 0,"candidate_count":entries.size(),"source_vertices":source_vertices,"shadow_vertices":fused_vertices,"indexed_triangles_unchanged":triangles,"estimated_extra_geometry_bytes":compact_bytes,"method":"Exact remapped central-street shadow vertices; no LOD, triangle, cascade or color changes."}

static func eligible(n:MeshInstance3D)->bool:
	var parent:=n.get_parent()
	if parent==null or parent.name!=&"Original483_CentralStreet" or parent.get_meta("architecture_482","")!="street":return false
	if not n.mesh or not n.mesh.resource_path.is_empty() or n.skin!=null or n.material_overlay!=null or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:return false
	if n.transparency!=0.0 or n.mesh==null or n.mesh.get_surface_count()!=1:return false
	var mat:=n.get_active_material(0) as StandardMaterial3D
	if mat==null or mat.get_script()!=null or mat.next_pass!=null:return false
	return mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.grow and not mat.heightmap_enabled and not mat.refraction_enabled and mat.billboard_mode==BaseMaterial3D.BILLBOARD_DISABLED and not mat.proximity_fade_enabled and mat.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_DISABLED and not mat.use_point_size and not mat.use_particle_trails and not mat.no_depth_test and not mat.fixed_size

static func fused(mesh:ArrayMesh)->ArrayMesh:
	if mesh.shadow_mesh!=null or mesh.get_blend_shape_count()!=0 or mesh.get_surface_count()!=1 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES or mesh.custom_aabb!=AABB():return null
	# Do not reconstruct an imported LOD chain or reinterpret compressed positions.
	var surface:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	if not surface.has("vertex_count") or not surface.get("lods",[]).is_empty():return null
	var fmt:=mesh.surface_get_format(0)
	if fmt&(Mesh.ARRAY_FORMAT_WEIGHTS|Mesh.ARRAY_FORMAT_BONES|Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES|Mesh.ARRAY_FLAG_USE_2D_VERTICES|Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE):return null
	var a:=mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	if indices.is_empty() or indices.size()%3!=0 or vertices.is_empty() or vertices.size()>MAX_VERTICES_PER_MESH:return null
	var ids:Dictionary={}
	var compact:=PackedVector3Array()
	var map:=PackedInt32Array()
	map.resize(vertices.size())
	for i in vertices.size():
		var p:=vertices[i]
		if not p.is_finite():return null
		var id:int=ids.get(p,-1)
		if id<0:
			id=compact.size()
			compact.append(p);ids[p]=id
		map[i]=id
	if compact.size()>=vertices.size():return null
	# GDScript packed arrays share data between references. Duplicate indices
	# explicitly; color surface readback must stay byte-for-byte unchanged.
	var welded:=indices.duplicate()
	for i in welded.size():
		if indices[i]<0 or indices[i]>=map.size():return null
		welded[i]=map[indices[i]]
	var out:=ArrayMesh.new()
	var array:=[];array.resize(Mesh.ARRAY_MAX)
	array[Mesh.ARRAY_VERTEX]=compact;array[Mesh.ARRAY_INDEX]=welded
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,array)
	if out.get_surface_count()!=1 or out.surface_get_array_index_len(0)!=indices.size() or out.get_aabb()!=mesh.get_aabb():return null
	return out

func prepare(game:Node)->Dictionary:
	dispose()
	if not is_instance_valid(game):return diagnostics()
	# Refuse a resource shared with a different class of visible mesh/caster.
	var candidates:Dictionary={}
	var skip:Dictionary={}
	for n:MeshInstance3D in game.find_children("*","MeshInstance3D",true,false):
		var m:=n.mesh as ArrayMesh
		if m==null:continue
		if eligible(n):
			candidates[m]=true
		else:skip[m]=true
	for n:MultiMeshInstance3D in game.find_children("*","MultiMeshInstance3D",true,false):
		if n.multimesh!=null and n.multimesh.mesh!=null:skip[n.multimesh.mesh]=true
	for m:ArrayMesh in candidates:
		if skip.has(m) or entries.size()>=MAX_MESHES:continue
		var count:=m.surface_get_array_len(0)
		if count>MAX_VERTICES_PER_MESH or source_vertices+count>MAX_TOTAL_VERTICES:continue
		var packed:=fused(m)
		if packed==null:continue
		var unique:=packed.surface_get_array_len(0)
		var index_count:=packed.surface_get_array_index_len(0)
		entries.append({"mesh":m,"shadow":packed})
		source_vertices+=count;fused_vertices+=unique;triangles+=index_count/3
		compact_bytes+=unique*12+index_count*(2 if unique<=65536 else 4)
	var prepared:=diagnostics()
	prepared["affected"]=entries.size() # prepared candidates; baseline has zero applied
	return prepared

func set_enabled(on:bool)->bool:
	if on==enabled:return not on or not entries.is_empty()
	if on:
		if entries.is_empty():return false
		# Preflight all entries before the first mutation; never displace a
		# shadow mesh installed by another candidate.
		for e in entries:
			if e.mesh.shadow_mesh!=null:return false
		for e in entries:e.mesh.shadow_mesh=e.shadow
		enabled=true
		return true
	var restored:=true
	for e in entries:
		if e.mesh.shadow_mesh==e.shadow:e.mesh.shadow_mesh=null
		else:restored=false # Unexpected ownership change: keep third-party resource.
	enabled=false
	return restored

func dispose()->void:
	set_enabled(false)
	entries.clear();source_vertices=0;fused_vertices=0;triangles=0;compact_bytes=0
