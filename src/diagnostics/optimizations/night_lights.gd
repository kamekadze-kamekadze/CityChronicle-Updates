extends RefCounted
## Diagnostic-only branch of the receiving side of local lighting. Never changes
## lamp membership/energy/radius/attenuation. Forward Mobile can reject lights
## against *individual receiver* bounds rather than the 626m terrain bounds.
## All triangles and authored corner payloads (including shared edge normals)
## are reused. No generated normals, UV changes, LOD or shadow simplification.
const GRID := 107
const INDEX_COUNT := 106*106*6
const TERRAIN_SPAN := 626.
const CUTS := [-24.,-12.,0.,12.,24.,36.]
const MAX_LOCAL := 8
var _source:MeshInstance3D
var _pieces:Array[MeshInstance3D]=[]
var _on:=false
var _report:Dictionary={}

func _reject(reason:String)->Dictionary:
	dispose()
	_report={"ready":false,"affected":0,"reason":reason}
	return diagnostics()

func _axis(value:float)->int:
	for i in CUTS.size():
		if value<CUTS[i]:return i
	return CUTS.size()

func _recognize(n:MeshInstance3D)->bool:
	var m:=n.mesh as ArrayMesh
	var mat:=n.material_override as StandardMaterial3D
	if m==null or mat==null or not mat.vertex_color_use_as_albedo or mat.cull_mode!=BaseMaterial3D.CULL_DISABLED:return false
	if m.get_surface_count()!=1 or m.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES or m.surface_get_array_index_len(0)!=INDEX_COUNT:return false
	# No animated, externally LOD-managed, mirrored, custom-bounds or shader
	# geometry. The production terrain is an identity transform direct child.
	if n.transform!=Transform3D.IDENTITY or n.top_level or not n.visible or n.get_child_count()!=0 or n.get_script()!=null:return false
	if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON or n.visibility_range_begin!=0. or n.visibility_range_end!=0. or n.custom_aabb!=AABB() or n.extra_cull_margin!=0. or n.material_overlay!=null:return false
	# The verified receiver has no passes that depend on receiver origin,
	# transparency sort, or per-instance shader overrides. Material render
	# priority/lit material state is shared by reference, including cull mode.
	if mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.next_pass!=null or n.transparency!=0. or n.visibility_parent!=NodePath(""):return false
	for p in n.get_property_list():
		if str(p.name).begins_with("instance_shader_parameters/"):return false
	if n.skeleton!=NodePath("") and n.get_node_or_null(n.skeleton) is Skeleton3D:return false
	if m.shadow_mesh!=null or m.get_blend_shape_count()!=0:return false
	if not is_equal_approx(m.get_aabb().size.x,TERRAIN_SPAN) or not is_equal_approx(m.get_aabb().size.z,TERRAIN_SPAN):return false
	var info:=RenderingServer.mesh_get_surface(m.get_rid(),0)
	if not info.get("lods",[]).is_empty():return false
	return true

func _count_pairs(bounds:AABB,lights:Array[AABB])->int:
	var count:=0
	for light_bounds in lights:
		if bounds.grow(.001).intersects(light_bounds):count+=1
	return count

func prepare(game:Node)->Dictionary:
	dispose()
	if not is_instance_valid(game) or not game.is_inside_tree():return _reject("no live fixture")
	for n in game.get_children():
		if n is MeshInstance3D and n.is_visible_in_tree() and _recognize(n):
			if _source!=null:return _reject("ambiguous terrain")
			_source=n
	if _source==null:return _reject("supported production terrain not found")
	var light_bounds:Array[AABB]=[]
	var light_ids:Array=[]
	for node in game.find_children("*","Light3D",true,false):
		if not (node is OmniLight3D or node is SpotLight3D) or not node.is_visible_in_tree():continue
		if node.get_world_3d()!=_source.get_world_3d() or not (node.light_cull_mask & _source.layers):continue
		light_ids.append(str(game.get_path_to(node)))
		light_bounds.append(node.global_transform*node.get_aabb())
	# If the renderer might select different lights due to its per-object cap,
	# refuse instead of lighting tiles with sources the baseline did not use.
	if light_ids.size()<1 or light_ids.size()>MAX_LOCAL:return _reject("local light count outside [1,8]: %d"%light_ids.size())
	for probe in game.find_children("*","ReflectionProbe",true,false):
		if probe.is_visible_in_tree() and probe.get_world_3d()==_source.get_world_3d():return _reject("reflection probe selection not proven equivalent")
	var mesh:=_source.mesh as ArrayMesh
	var a:=mesh.surface_get_arrays(0)
	if a.size()!=Mesh.ARRAY_MAX:return _reject("terrain vertex data inaccessible")
	for i in a.size():
		if a[i]!=null and i not in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:return _reject("additional vertex attribute not supported: %d"%i)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normal:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var tangent:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
	var color:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	if indices.size()!=INDEX_COUNT or v.size()!=GRID*GRID or normal.size()!=v.size() or color.size()!=v.size() or tangent.size()!=v.size()*4:return _reject("terrain topology not recognized")
	var raw:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	var fmt:=int(raw.get("format",0))
	# The original 0496 terrain has uncompressed positions, packed normal +
	# tangent and vertex colors. Unknown/compressed AABB-relative formats require
	# a different transfer routine and are deliberately left on baseline.
	var stride_v:=RenderingServer.mesh_surface_get_format_vertex_stride(fmt,v.size())
	var stride_n:=RenderingServer.mesh_surface_get_format_normal_tangent_stride(fmt,v.size())
	var stride_a:=RenderingServer.mesh_surface_get_format_attribute_stride(fmt,v.size())
	if stride_v!=12 or stride_n!=8 or stride_a!=4 or raw.get("vertex_data",PackedByteArray()).size()!=v.size()*(stride_v+stride_n) or raw.get("attribute_data",PackedByteArray()).size()!=v.size()*stride_a:return _reject("unsupported renderer vertex layout")
	var bins:Dictionary={}
	for i in range(0,indices.size(),3):
		var x:=indices[i];var y:=indices[i+1];var z:=indices[i+2]
		var center:Vector3=(v[x]+v[y]+v[z])/3.
		var key:=Vector2i(_axis(center.x),_axis(center.z))
		if not bins.has(key):bins[key]=[]
		var bin:Array=bins[key]
		bin.append(x);bin.append(y);bin.append(z)
	var estimate_before:=indices.size()/3*_count_pairs(_source.global_transform*mesh.get_aabb(),light_bounds)
	var estimate_after:=0
	var worst_tile:=0
	var new_vertices:=0
	for key in bins:
		var part:=_make_mesh(bins[key],v,normal,tangent,color,raw)
		if part==null:return _reject("renderer did not preserve exact decoded terrain attributes")
		new_vertices+=part.surface_get_array_len(0)
		var tile:=MeshInstance3D.new()
		tile.name="TerrainLightReceiver_%d_%d"%[key.x,key.y]
		tile.mesh=part
		tile.visible=false
		tile.material_override=_source.material_override
		tile.layers=_source.layers
		tile.cast_shadow=_source.cast_shadow
		tile.gi_mode=_source.gi_mode
		tile.lod_bias=_source.lod_bias
		tile.ignore_occlusion_culling=_source.ignore_occlusion_culling
		# Same parent/transform as source, so toggling receiver visibility does
		# not change parent visibility of any content or future scene helpers.
		game.add_child(tile)
		tile.transform=_source.transform
		_pieces.append(tile)
		var reach:=_count_pairs(tile.global_transform*part.get_aabb(),light_bounds)
		worst_tile=maxi(worst_tile,reach)
		estimate_after+=bins[key].size()/3*reach
	if estimate_after>=estimate_before:return _reject("no conservative pair-count reduction at this light selection")
	_report={"ready":true,"affected":1,"terrain_receivers":_pieces.size(),"archived_baseline_vertices":v.size(),"extra_partition_vertices":new_vertices,"extra_mesh_payload_bytes_estimate":new_vertices*24+indices.size()*2,"terrain_triangles":indices.size()/3,"visible_local_lights":light_ids.size(),"unchanged_lights":light_ids,"baseline_triangle_light_aabb_pairs":estimate_before,"chunk_triangle_light_aabb_pairs":estimate_after,"max_local_intersections_per_chunk":worst_tile,"estimate_only":"AABB intersection x triangles; not a GPU timing or measured light loop count","method":"identical triangle streams, spatial terrain receivers; no light parameters changed"}
	return diagnostics()

func _make_mesh(src:Array,v:PackedVector3Array,n:PackedVector3Array,t:PackedFloat32Array,c:PackedColorArray,raw:Dictionary)->ArrayMesh:
	var mapped:Dictionary={}
	var compact_order:=PackedInt32Array()
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var tangents:=PackedFloat32Array()
	var ids:=PackedInt32Array()
	for k:int in src:
		if not mapped.has(k):
			mapped[k]=vertices.size()
			compact_order.append(k)
			vertices.append(v[k])
			normals.append(n[k])
			for j in 4:tangents.append(t[k*4+j])
			colors.append(c[k])
		ids.append(mapped[k])
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=tangents;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=ids
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# Preserve the original packed octahedral normal/tangent exactly. A second
	# encode/decode of already-quantized normals is not necessarily idempotent.
	var orig:PackedByteArray=raw.vertex_data
	var attrib:PackedByteArray=raw.attribute_data
	var vd:=PackedByteArray()
	var ad:=PackedByteArray()
	vd.resize(vertices.size()*20)
	ad.resize(vertices.size()*4)
	for to in compact_order.size():
		var src_i:=compact_order[to]
		for j in 12:vd[to*12+j]=orig[src_i*12+j]
		for j in 8:vd[vertices.size()*12+to*8+j]=orig[v.size()*12+src_i*8+j]
		for j in 4:ad[to*4+j]=attrib[src_i*4+j]
	# The ArrayMesh storage property is the engine-native serialized surface.
	# Retain the engine-authored bounds/index width/format of the compact part;
	# only substitute packed payload bytes. Pinned to this tested 4.7.2 layout.
	var surfs:Array=mesh.get("_surfaces")
	if surfs.size()!=1 or not surfs[0].has("vertex_data") or not surfs[0].has("attribute_data"):return null
	surfs[0]["vertex_data"]=vd
	surfs[0]["attribute_data"]=ad
	mesh=ArrayMesh.new()
	mesh.set("_surfaces",surfs)
	if mesh.get_surface_count()!=1:return null
	var actual:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	if actual.get("vertex_data")!=vd or actual.get("attribute_data")!=ad:return null
	var decoded:=mesh.surface_get_arrays(0)
	# Fail closed on representation/encoding differences. No almost-equal
	# positions or reconstructed normals allowed at tile borders.
	for i in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
		if decoded[i]!=arrays[i]:return null
	return mesh

func set_enabled(on:bool)->bool:
	if not is_instance_valid(_source) or not _report.get("ready",false):return false
	if _on==on:return true
	if _on!=_pieces[0].visible or _source.visible==_on:return false
	for tile in _pieces:tile.visible=on
	_source.visible=not on
	_on=on
	return true

func diagnostics()->Dictionary:
	var out:=_report.duplicate(true)
	out["enabled"]=_on
	return out

func dispose()->void:
	if is_instance_valid(_source) and _on:_source.visible=true
	for tile in _pieces:
		if is_instance_valid(tile):tile.free()
	_pieces.clear()
	_source=null
	_on=false
	_report.clear()
