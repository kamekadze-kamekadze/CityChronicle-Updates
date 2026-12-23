extends RefCounted
## Diagnostic candidate only. Inset a small set of actual opaque wall triangles
## present in EVERY imported LOD. No visibility, mesh, shadow, material, light
## or LOD setting on original geometry is changed. A hole is never filled.
const WALLS:=["Geometry_brick","Geometry_cream","Geometry_plaster","Geometry_concrete","Geometry_stone"]
const CAP:=1500
const AREA_M2:=0.45
var _nodes:Array[OccluderInstance3D]=[]
var _view:Viewport
var _prior:=false
var _enabled:=false
var _triangles:=0
var _tested:=0
var _reason:=""
var _elapsed:=0
func _key(a:int,b:int,c:int)->Vector3i:
	# Reordered or reversed windings cover the same triangle; source must be
	# double-sided. Indices, not quantized positions, preserve thin openings.
	var lo:=mini(a,mini(b,c));var hi:=maxi(a,maxi(b,c))
	return Vector3i(lo,a+b+c-lo-hi,hi)
func _shape(n:MeshInstance3D, remaining:int, camera_mask:int)->ArrayOccluder3D:
	if not String(n.name) in WALLS or remaining<=0:return null
	var mesh:=n.mesh as ArrayMesh
	if mesh==null or mesh.get_surface_count()!=1 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return null
	if mesh.get_blend_shape_count()!=0 or n.skin!=null or n.transparency!=0.0 or n.material_overlay!=null:return null
	if n.layers!=1 or not (n.layers&camera_mask) or n.visibility_parent!=NodePath("") or n.visibility_range_begin!=0.0 or n.visibility_range_end!=0.0 or n.get_meta("lod_detail",0)!=0 or n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:return null
	var mat:=n.get_active_material(0) as StandardMaterial3D
	if mat==null or mat.cull_mode!=BaseMaterial3D.CULL_DISABLED or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.next_pass!=null or mat.fixed_size or mat.use_z_clip_scale or mat.depth_draw_mode==BaseMaterial3D.DEPTH_DRAW_DISABLED or mat.no_depth_test or mat.grow or mat.heightmap_enabled or mat.refraction_enabled or mat.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED or mat.proximity_fade_enabled or mat.distance_fade_mode!=BaseMaterial3D.DISTANCE_FADE_DISABLED or mat.use_point_size or mat.use_particle_trails:return null
	var arr:=mesh.surface_get_arrays(0)
	if arr.size()!=Mesh.ARRAY_MAX or not arr[Mesh.ARRAY_INDEX] is PackedInt32Array or arr[Mesh.ARRAY_BONES]!=null:return null
	var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var surface:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	if v.is_empty() or idx.is_empty() or idx.size()%3!=0 or int(surface.get("vertex_count",0))!=v.size():return null
	# Missing optional 'lods' is Godot's serialization of an empty LOD list.
	var proof:Dictionary={}
	var vertices:=PackedVector3Array();var indices:=PackedInt32Array()
	for i in range(0,idx.size(),3):
		var a:=v[idx[i]];var b:=v[idx[i+1]];var c:=v[idx[i+2]]
		var normal:Vector3=(n.global_basis*(b-a)).cross(n.global_basis*(c-a))
		if normal.length()<AREA_M2*2.0 or absf(normal.normalized().y)>0.14:continue
		proof[_key(idx[i],idx[i+1],idx[i+2])]=i
	if proof.is_empty():return null
	var width:=2 if v.size()<=65536 else 4
	for lod in surface.get("lods",[]):
		var data:PackedByteArray=lod.get("index_data",PackedByteArray())
		if data.is_empty() or data.size()%(3*width)!=0:return null
		var keep:Dictionary={}
		for off in range(0,data.size(),3*width):
			var a:=data.decode_u16(off) if width==2 else data.decode_u32(off)
			var b:=data.decode_u16(off+width) if width==2 else data.decode_u32(off+width)
			var c:=data.decode_u16(off+2*width) if width==2 else data.decode_u32(off+2*width)
			var key:=_key(a,b,c)
			if proof.has(key):keep[key]=proof[key]
		proof=keep
		if proof.is_empty():return null
	for i in proof.values():
		var a:=v[idx[i]];var b:=v[idx[i+1]];var c:=v[idx[i+2]]
		var center:Vector3=(a+b+c)/3.0
		var start:=vertices.size()
		vertices.append_array(PackedVector3Array([a.lerp(center,.025),b.lerp(center,.025),c.lerp(center,.025)]))
		indices.append_array(PackedInt32Array([start,start+1,start+2]))
		if indices.size()>=remaining*3:break
	var result:=ArrayOccluder3D.new();result.set_arrays(vertices,indices);return result
func prepare(game:Node)->Dictionary:
	dispose()
	var start:=Time.get_ticks_usec()
	var street=game.get("original_street_049")
	if street==null or not street.active or game.get_viewport()==null:
		_reason="no active professional street/viewport";return diagnostics()
	_view=game.get_viewport();_prior=_view.use_occlusion_culling
	var camera:=game.get("camera") as Camera3D
	# Other occluders would contaminate this isolated A/B if currently disabled.
	if camera==null or camera.get_viewport()!=_view or camera.get_world_3d()!=_view.find_world_3d() or (not _prior and not game.get_tree().root.find_children("*","OccluderInstance3D",true,false).is_empty()):
		_reason="unverified camera or unrelated occluders";return diagnostics()
	var roots:Array=[street.house,street.cafe]
	roots.append_array(street.residential);roots.append_array(street.commercial_shops.values())
	if street.landscape_art!=null:roots.append_array(street.landscape_art.buildings)
	for root in roots:
		if not is_instance_valid(root):continue
		for n in root.find_children("*","MeshInstance3D",true,false):
			if _triangles>=CAP:break
			if not String(n.name) in WALLS:continue
			_tested+=1
			var shape:=_shape(n,CAP-_triangles,camera.cull_mask)
			if shape==null:continue
			var occ:=OccluderInstance3D.new();occ.name="DiagnosticExactWall";occ.visible=false;occ.occluder=shape
			n.add_child(occ);_nodes.append(occ);_triangles+=shape.indices.size()/3
	_elapsed=Time.get_ticks_usec()-start
	if _nodes.is_empty():_reason="no double-sided opaque wall triangles common to all imported LODs"
	return diagnostics()
func set_enabled(on:bool)->bool:
	if _nodes.is_empty() or not is_instance_valid(_view):return not on
	if on==_enabled:return true
	if on:
		for n in _nodes:
			if not is_instance_valid(n):return false
	for n in _nodes:
		if is_instance_valid(n):n.visible=on
	_view.use_occlusion_culling=true if on else _prior
	_enabled=on
	return true
func diagnostics()->Dictionary:
	return {"ready":not _nodes.is_empty(),"affected":_nodes.size(),"enabled":_enabled,"wall_surfaces_tested":_tested,"occluder_triangles":_triangles,"prepare_us":_elapsed,"reason":_reason,"method":"opaque wall occlusion, common to all imported LODs"}
func dispose()->void:
	if _enabled and is_instance_valid(_view):_view.use_occlusion_culling=_prior
	for n in _nodes:
		if is_instance_valid(n):n.free()
	_nodes.clear();_view=null;_enabled=false;_triangles=0;_tested=0;_reason="";_elapsed=0
