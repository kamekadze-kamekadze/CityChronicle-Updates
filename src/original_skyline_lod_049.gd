extends RefCounted
## Explicit complement: at most one geometry lane per cell, even after
## teleport or camera direction reversal. Full original near MultiMeshes
## are never rebuilt. Far cells merge real author source by material.
const Arch=preload("res://benchmark/architecture_483.gd")
const CityArt=preload("res://city_art_049.gd")
const CELL:=32.
const DIST:=42.
const MARGIN:=4.
var cells:Dictionary={}
var templates:Array[Node3D]=[]
var far_batches:Array[MeshInstance3D]=[]
var far_triangles:=0
var last_camera:=Vector3.INF
var active:=false
# The current compact city keeps its cheaper linear walk. Larger cities
# query only tiles within the far hysteresis radius and previously near cells.
const INDEX_MIN_CELLS:=64
var near_tiles:Dictionary={}
var indexed_size:=-1
var last_cells_examined:=0
static func requested()->bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-skyline-lod-049")
static func tile_of(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))
static func is_far(distance:float,previous:bool)->bool:
	return distance>DIST-MARGIN if previous else distance>DIST+MARGIN
func merge_surface(record:Dictionary,source:MeshInstance3D,at:Vector3,tint:Color)->bool:
	var a:=source.mesh.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var tang:PackedFloat32Array=a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
	var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	if v.is_empty() or n.size()!=v.size() or uv.size()!=v.size() or idx.is_empty() or not source.transform.basis.is_equal_approx(Basis.IDENTITY):return false
	if not tang.is_empty() and tang.size()!=v.size()*4:return false
	var offset:int=record.vertices.size()
	var vertices:PackedVector3Array=record.vertices
	var normals:PackedVector3Array=record.normals
	var tex:PackedVector2Array=record.uv
	var tangent:PackedFloat32Array=record.tangent
	var index:PackedInt32Array=record.indices
	var colors:PackedColorArray=record.colors
	vertices.append_array(Transform3D(Basis.IDENTITY,at)*source.transform*v)
	normals.append_array(n);tex.append_array(uv)
	if tang.is_empty():
		# All source imports currently have tangent channels; reject a
		# mismatch rather than silently producing wrong tangent normals.
		if not tangent.is_empty():return false
	elif offset>0 and tangent.is_empty():return false
	else:tangent.append_array(tang)
	for i in idx.size():idx[i]+=offset
	index.append_array(idx)
	if record.tinted:
		var c:=PackedColorArray();c.resize(v.size());c.fill(tint)
		colors.append_array(c)
	record.vertices=vertices;record.normals=normals;record.uv=tex
	record.tangent=tangent;record.indices=index;record.colors=colors
	return true
func fail(source:Node3D,far:Node3D,near:Node3D)->bool:
	source.free();far.free();near.free()
	cells.clear();templates.clear();far_batches.clear();far_triangles=0
	active=false
	return false
func baked_requested()->bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-skyline-baked-049")
func build_baked(parent:Node3D,rows:Array,full:Array[MultiMeshInstance3D])->bool:
	var path:="res://assets/city_original_049/skyline_cells_far_049.scn"
	if not ResourceLoader.exists(path):return false
	var resource:=load(path) as PackedScene
	if resource==null:return false
	var far_parent:=resource.instantiate() as Node3D
	var near_parent:=Node3D.new();near_parent.name="NearSkylineCells"
	var dummy:=Node3D.new()
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(var_to_bytes(rows))
	if far_parent.get_meta("anchors_sha256","")!=hash.finish().hex_encode():
		return fail(dummy,far_parent,near_parent)
	var table:Dictionary={}
	for row in rows:
		var tile:=tile_of(row.position)
		if not table.has(tile):table[tile]=[]
		table[tile].append(row.position)
	var mats:Dictionary={}
	for batch in full:
		var mat:=batch.material_override as StandardMaterial3D
		var key:=mat.resource_name+":"+str(batch.get_meta("lod_detail",0))
		if not mats.has(key):mats[key]=mat
	for far in far_parent.get_children():
		var tile:Variant=far.get_meta("tile")
		if not tile is Vector2i or not table.has(tile) or cells.has(tile):return fail(dummy,far_parent,near_parent)
		var near:=Node3D.new();near.name="Near_%s"%str(tile);near_parent.add_child(near,true)
		var bounds:=AABB();var started:=false
		for node in far.get_children():
			if not node is MeshInstance3D or node.mesh==null or node.mesh.get_surface_count()!=1:return fail(dummy,far_parent,near_parent)
			var key:String=str(node.get_meta("material_key"))+":"+str(node.get_meta("lod_detail",0))
			if not mats.has(key):return fail(dummy,far_parent,near_parent)
			node.material_override=mats[key]
			far_batches.append(node);far_triangles+=node.mesh.surface_get_array_index_len(0)/3
			var b:AABB=node.mesh.get_aabb()
			bounds=b if not started else bounds.merge(b);started=true
		if not started:return fail(dummy,far_parent,near_parent)
		cells[tile]={"near":near,"far":far,"bounds":bounds,"anchors":table[tile],"is_far":false}
		far.hide()
	if cells.size()!=table.size() or far_triangles!=int(far_parent.get_meta("triangles",-1)):return fail(dummy,far_parent,near_parent)
	for batch in full:
		var anchors:PackedVector3Array=batch.get_meta("original_049_tower_anchors")
		if not cells.has(tile_of(anchors[0])):return fail(dummy,far_parent,near_parent)
	for batch in full:
		var anchors:PackedVector3Array=batch.get_meta("original_049_tower_anchors")
		var cell:Dictionary=cells[tile_of(anchors[0])]
		var b:=batch.multimesh.mesh.get_aabb()
		var t:Transform3D=batch.get_meta("original_049_mesh_transform")
		for anchor in anchors:cell.bounds=cell.bounds.merge(Transform3D(Basis.IDENTITY,anchor)*t*b)
		batch.reparent(cell.near,false)
	parent.add_child(far_parent);parent.add_child(near_parent)
	dummy.free()
	active=true
	print("SKYLINE_BAKED_READY cells=",cells.size()," batch=",far_batches.size()," tris=",far_triangles)
	return true
func build(parent:Node3D,rows:Array,full:Array[MultiMeshInstance3D])->bool:
	if baked_requested() and build_baked(parent,rows,full):return true
	var sources:Dictionary={}
	var source_parent:=Node3D.new();source_parent.name="FarSkylineMaterialSources"
	var far_parent:=Node3D.new();far_parent.name="FarSkylineCells"
	var near_parent:=Node3D.new();near_parent.name="NearSkylineCells"
	var prepared:Dictionary={}
	for floors in range(3,9):
		var path:="res://assets/city_original_049/skyline_far_%d.glb"%floors
		if not ResourceLoader.exists(path):
			return fail(source_parent,far_parent,near_parent)
		var root:=Arch._instantiate("skyline_far_%d"%floors,path)
		var pieces:=CityArt.local_meshes(root)
		if pieces.is_empty():
			root.free();return fail(source_parent,far_parent,near_parent)
		for piece in pieces:
			var mesh:Mesh=piece[0]
			if mesh.get_surface_count()!=1 or mesh.surface_get_array_index_len(0)<=0 or not mesh.surface_get_material(0) is StandardMaterial3D:
				root.free();return fail(source_parent,far_parent,near_parent)
		source_parent.add_child(root);sources[floors]=root
	var material_by_key:Dictionary={}
	for row in rows:
		var at:Vector3=row.position
		var tile:=tile_of(at)
		if not prepared.has(tile):prepared[tile]={"records":{},"anchors":[]}
		var cell:Dictionary=prepared[tile]
		cell.anchors.append(at)
		for s in sources[row.floors].find_children("*","MeshInstance3D",true,false):
			var mat:StandardMaterial3D=s.get_surface_override_material(0)
			if mat==null:mat=s.mesh.surface_get_material(0)
			var detail:int=int(s.get_meta("lod_detail",0))
			var key:String=mat.resource_name+":"+str(detail)
			if not material_by_key.has(key):
				var tinted:bool=mat.resource_name=="cream"
				if tinted:mat.vertex_color_use_as_albedo=true
				material_by_key[key]=mat
			if not cell.records.has(key):
				cell.records[key]={"vertices":PackedVector3Array(),"normals":PackedVector3Array(),"uv":PackedVector2Array(),"tangent":PackedFloat32Array(),"indices":PackedInt32Array(),"colors":PackedColorArray(),"tinted":mat.resource_name=="cream","detail":detail}
			if not merge_surface(cell.records[key],s,at,Color.WHITE.lerp(row.tint,.48)):
				return fail(source_parent,far_parent,near_parent)
	# All source geometry preflight and arrays complete before hiding originals.
	for tile in prepared:
		var cell:Dictionary=prepared[tile]
		var far:=Node3D.new();far.name="Far_%s"%str(tile);far_parent.add_child(far,true)
		var near:=Node3D.new();near.name="Near_%s"%str(tile);near_parent.add_child(near,true)
		var bounds:=AABB();var started:=false
		for key in cell.records:
			var r:Dictionary=cell.records[key]
			var arr:=[];arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX]=r.vertices;arr[Mesh.ARRAY_NORMAL]=r.normals;arr[Mesh.ARRAY_TEX_UV]=r.uv;arr[Mesh.ARRAY_INDEX]=r.indices
			if not r.tangent.is_empty():arr[Mesh.ARRAY_TANGENT]=r.tangent
			if r.tinted:arr[Mesh.ARRAY_COLOR]=r.colors
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			if mesh.get_surface_count()!=1:
				return fail(source_parent,far_parent,near_parent)
			var node:=MeshInstance3D.new();node.name="FarSkyline_"+key.replace(":","_")
			node.mesh=mesh;node.material_override=material_by_key[key]
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("lod_detail",r.detail)
			node.set_meta("original_skyline_far",true)
			node.set_meta("original_skyline_tile",tile)
			far.add_child(node,true);far_batches.append(node)
			far_triangles+=r.indices.size()/3
			var b:AABB=mesh.get_aabb()
			bounds=b if not started else bounds.merge(b);started=true
		cells[tile]={"near":near,"far":far,"bounds":bounds,"anchors":cell.anchors,"is_far":false}
		far.hide()
	# Full cell AABB is the reference, independent of material surface.
	# Source position/transform retained: parent transforms are identity.
	for batch in full:
		var anchor:Vector3=batch.get_meta("original_049_tower_anchors")[0]
		var tile:=tile_of(anchor)
		if not cells.has(tile):
			return fail(source_parent,far_parent,near_parent)
	for batch in full:
		var anchors:PackedVector3Array=batch.get_meta("original_049_tower_anchors")
		var tile:=tile_of(anchors[0])
		var cell:Dictionary=cells[tile]
		var b:=batch.multimesh.mesh.get_aabb()
		var trans:Transform3D=batch.get_meta("original_049_mesh_transform")
		for anchor in anchors:cell.bounds=cell.bounds.merge(Transform3D(Basis.IDENTITY,anchor)*trans*b)
		batch.reparent(cell.near,false)
	parent.add_child(source_parent);source_parent.hide()
	parent.add_child(far_parent);parent.add_child(near_parent)
	for root in sources.values():templates.append(root)
	active=true
	return true
func _update_cell(tile:Vector2i,camera:Vector3)->void:
	var cell:Dictionary=cells[tile]
	# Same nearest-anchor distance and hysteresis as the original loop.
	var d:=INF
	for p in cell.anchors:d=minf(d,Vector2(camera.x-p.x,camera.z-p.z).length())
	var far:=is_far(d,cell.is_far)
	if far!=cell.is_far:
		cell.is_far=far;cell.near.visible=not far;cell.far.visible=far
	if far:near_tiles.erase(tile)
	else:near_tiles[tile]=true
	last_cells_examined+=1

func update(camera:Vector3):
	if not active or camera.distance_squared_to(last_camera)<.04:return
	last_camera=camera
	last_cells_examined=0
	if cells.size()<=INDEX_MIN_CELLS:
		# Keep the original small-world loop, avoiding per-cell dispatch
		# and per-frame dictionary updates on today's city.
		last_cells_examined=cells.size()
		indexed_size=-1
		for cell in cells.values():
			var d:=INF
			for p in cell.anchors:d=minf(d,Vector2(camera.x-p.x,camera.z-p.z).length())
			var far:=is_far(d,cell.is_far)
			if far!=cell.is_far:cell.is_far=far;cell.near.visible=not far;cell.far.visible=far
		return
	if indexed_size!=cells.size():
		# First pass establishes exact state for all loaded cells. A later
		# expansion also resets the index, even if it occurred between frames.
		near_tiles.clear()
		for tile in cells:_update_cell(tile,camera)
		indexed_size=cells.size()
		return
	var candidates:Dictionary=near_tiles.duplicate()
	var lo:=tile_of(camera-Vector3(DIST+MARGIN,0,DIST+MARGIN))
	var hi:=tile_of(camera+Vector3(DIST+MARGIN,0,DIST+MARGIN))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var tile:=Vector2i(x,z)
			if cells.has(tile):candidates[tile]=true
	# Far cells outside the radius cannot cross either hysteresis edge.
	# Formerly near tiles are included even after teleportation.
	for tile in candidates:_update_cell(tile,camera)
func apply_detail(detail:int):
	if not active:return
	for node in far_batches:
		if is_instance_valid(node):node.visible=detail>=int(node.get_meta("lod_detail",0))
