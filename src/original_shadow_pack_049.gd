extends RefCounted
## Shadow-only material batching of exact source position/index arrays.
## No color geometry replacement, shadow distance/quality change, or
## approximate silhouette. Transparent, displaced, skinned and unusual
## visibility nodes stay on their original path.
var cache:Dictionary={}
var lod_free_cache:Dictionary={}
var skipped_lod:=0
var groups:Array[Dictionary]=[]
var multigroup_count:=0
var source_count:=0
var cached_triangles:=0
var active:=false
var shadow_material:=StandardMaterial3D.new()
static func requested()->bool:
	return "--original-shadow-pack-049" in OS.get_cmdline_user_args()
static func strict_requested()->bool:
	return "--original-shadow-lod-safe-049" in OS.get_cmdline_user_args()
func _init():
	shadow_material.cull_mode=BaseMaterial3D.CULL_DISABLED
static func eligible_material(mat:Material)->bool:
	if not mat is StandardMaterial3D:return false
	var m:=mat as StandardMaterial3D
	return m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and m.cull_mode==BaseMaterial3D.CULL_DISABLED and not m.grow and not m.heightmap_enabled and not m.refraction_enabled and m.depth_draw_mode==BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY and m.billboard_mode==BaseMaterial3D.BILLBOARD_DISABLED and not m.proximity_fade_enabled and m.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_DISABLED and not m.use_point_size and not m.use_particle_trails and not m.no_depth_test
static func mesh_source(mesh:Mesh)->ArrayMesh:
	if not mesh is ArrayMesh:return null
	var a:=mesh as ArrayMesh
	if a.get_surface_count()!=1 or a.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return null
	# Godot's imported shadow_mesh contains the same positions/triangles
	# with fewer attributes. Remapped street meshes may lack this; use
	# the actual current color mesh in that case (not old coordinates).
	if a.shadow_mesh and a.shadow_mesh.get_surface_count()==1 and a.shadow_mesh.surface_get_array_index_len(0)==a.surface_get_array_index_len(0):
		return a.shadow_mesh
	return a
func make_mesh(items:Array)->ArrayMesh:
	var ids:Array=[]
	for item in items:ids.append([item.mesh.get_instance_id(),item.transform])
	var key:=str(ids)
	if cache.has(key):return cache[key]
	var verts:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for item in items:
		var raw:=mesh_source(item.mesh)
		if raw==null:return null
		var arrays:=raw.surface_get_arrays(0)
		var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var index:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		if positions.is_empty() or index.is_empty() or index.size()%3!=0 or not item.transform.is_finite():return null
		var offset:=verts.size()
		verts.append_array(item.transform*positions)
		for i in index.size():
			if index[i]<0 or index[i]>=positions.size():return null
			index[i]+=offset
		indices.append_array(index)
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if mesh.get_surface_count()!=1 or mesh.surface_get_array_index_len(0)!=indices.size():return null
	mesh.surface_set_material(0,shadow_material)
	cache[key]=mesh
	cached_triangles+=indices.size()/3
	return mesh
func no_import_lod(mesh:Mesh)->bool:
	var id:=mesh.get_instance_id()
	if lod_free_cache.has(id):return lod_free_cache[id]
	var checked:=true
	var original:=mesh as ArrayMesh
	for target in [original,original.shadow_mesh if original!=null else null]:
		if target==null:continue
		var surface:=RenderingServer.mesh_get_surface(target.get_rid(),0)
		# Conservatively retain originals if backend omits metadata.
		if surface.is_empty() or not surface.has("lods") and target.surface_get_array_index_len(0)<=0:checked=false
		elif not surface.get("lods",{}).is_empty():checked=false
	lod_free_cache[id]=checked
	return checked
func can_pack(n:MeshInstance3D,root:Node3D)->bool:
	if n.get_parent()!=root or n.skin!=null or n.mesh==null or n.mesh.get_surface_count()!=1:return false
	if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:return false
	if n.material_overlay!=null or n.custom_aabb!=AABB() or n.ignore_occlusion_culling:return false
	if strict_requested() and not no_import_lod(n.mesh):skipped_lod+=1;return false
	if n.visibility_range_begin!=0. or n.visibility_range_end!=0. or n.visibility_parent!=NodePath("") or n.extra_cull_margin!=0.:return false
	if not eligible_material(n.get_active_material(0)):return false
	if not n.transform.is_finite() or n.transform.basis.determinant()<=0.:return false
	return true
static func domain(n:MeshInstance3D)->String:
	var cut:=false
	for prefix in ["Roof","Canopy","FrontGlazing"]:
		if str(n.name).begins_with(prefix):cut=true
	return "%d:%d:%d:%d"%[int(n.get_meta("lod_detail",0)),int(cut),n.layers,int(roundf(n.lod_bias*1000.))]
func pack_root(root:Node3D):
	if not is_instance_valid(root) or root.has_meta("original_shadow_packed_049"):return
	root.set_meta("original_shadow_packed_049",true)
	var buckets:Dictionary={}
	for n in root.get_children():
		if not n is MeshInstance3D or not can_pack(n,root):continue
		var key:=domain(n)
		if not buckets.has(key):buckets[key]=[]
		buckets[key].append(n)
	for key in buckets:
		var members:Array=buckets[key]
		if members.size()<2:continue
		var mesh:=make_mesh(members)
		if mesh==null:continue
		var proxy:=MeshInstance3D.new()
		proxy.name="ShadowOnly049"
		proxy.mesh=mesh
		proxy.layers=members[0].layers
		proxy.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		proxy.lod_bias=members[0].lod_bias
		proxy.set_meta("original_shadow_proxy_049",true)
		proxy.set_meta("source_count",members.size())
		root.add_child(proxy,true)
		var g:Dictionary={"members":members,"proxy":proxy,"source_mode":GeometryInstance3D.SHADOW_CASTING_SETTING_ON}
		groups.append(g)
		source_count+=members.size()
		for n in members:
			n.set_meta("original_shadow_source_049",true)
			n.visibility_changed.connect(sync_group.bind(g))
		sync_group(g)
static func sync_group(g:Dictionary):
	var proxy:GeometryInstance3D=g.proxy
	if not is_instance_valid(proxy):return
	var visible_count:=0
	var total:=0
	for n in g.members:
		if not is_instance_valid(n):continue
		total+=1
		if n.visible:visible_count+=1
	# If any local visibility diverges or source is lost, fall back to the
	# individual original caster modes. No missing or duplicated shadows.
	var use_proxy:bool=total==g.members.size() and visible_count==total
	proxy.visible=use_proxy
	for n in g.members:
		if is_instance_valid(n):
			n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use_proxy or visible_count==0 else g.source_mode
func pack_pine_cell(cell:Node3D):
	var members:Array[MultiMeshInstance3D]=[]
	for n in cell.get_children():
		if n is MultiMeshInstance3D and n.get_meta("original_049_pine_lod",-1)==0 and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and n.multimesh and eligible_material(n.material_override):
			members.append(n)
	if members.size()<2:return
	if strict_requested():
		for n in members:
			if not no_import_lod(n.multimesh.mesh):skipped_lod+=members.size();return
	var first:=members[0]
	var transforms:Array=first.get_meta("original_049_pine_transforms",[])
	if transforms.size()!=first.multimesh.instance_count:return
	var items:Array=[]
	for n in members:
		if n.multimesh.instance_count!=transforms.size() or n.multimesh.custom_aabb!=first.multimesh.custom_aabb or n.layers!=first.layers or n.visibility_range_end!=first.visibility_range_end or n.visibility_range_end_margin!=first.visibility_range_end_margin or n.visibility_range_begin!=first.visibility_range_begin or not n.transform.is_equal_approx(first.transform):return
		if n.visibility_range_begin_margin!=first.visibility_range_begin_margin or n.visibility_range_fade_mode!=first.visibility_range_fade_mode or n.extra_cull_margin!=first.extra_cull_margin or n.lod_bias!=first.lod_bias or n.visibility_parent!=first.visibility_parent or n.multimesh.visible_instance_count!=first.multimesh.visible_instance_count or n.material_overlay!=null or n.ignore_occlusion_culling:return
		var tr:Array=n.get_meta("original_049_pine_transforms",[])
		if tr.size()!=transforms.size():return
		for i in tr.size():
			if not tr[i].is_equal_approx(transforms[i]):return
		items.append({"mesh":n.multimesh.mesh,"transform":Transform3D.IDENTITY})
	var merged:=make_mesh(items)
	if merged==null:return
	var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=merged;multi.instance_count=transforms.size()
	for i in transforms.size():multi.set_instance_transform(i,transforms[i])
	multi.custom_aabb=first.multimesh.custom_aabb
	multi.visible_instance_count=first.multimesh.visible_instance_count
	var proxy:=MultiMeshInstance3D.new();proxy.name="PineShadowOnly049";proxy.multimesh=multi
	proxy.layers=first.layers;proxy.transform=first.transform
	proxy.visibility_range_begin=first.visibility_range_begin
	proxy.visibility_range_begin_margin=first.visibility_range_begin_margin
	proxy.visibility_range_end=first.visibility_range_end
	proxy.visibility_range_end_margin=first.visibility_range_end_margin
	proxy.visibility_range_fade_mode=first.visibility_range_fade_mode
	proxy.extra_cull_margin=first.extra_cull_margin
	proxy.lod_bias=first.lod_bias
	proxy.visibility_parent=first.visibility_parent
	proxy.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	proxy.set_meta("original_shadow_proxy_049",true)
	proxy.set_meta("source_count",members.size())
	proxy.set_meta("source_instances",transforms.size())
	cell.add_child(proxy,true)
	var g:Dictionary={"members":members,"proxy":proxy,"source_mode":GeometryInstance3D.SHADOW_CASTING_SETTING_ON}
	groups.append(g)
	source_count+=members.size();multigroup_count+=1
	for n in members:
		n.set_meta("original_shadow_source_049",true)
		n.visibility_changed.connect(sync_group.bind(g))
	sync_group(g)
func install(street):
	var roots:Array=[street.house,street.cafe,street.setting]+street.residential+street.commercial_shops.values()+street.landscape_art.buildings+street.landscape_art.fixtures+street.street_modules+street.street_trees
	for root in roots:pack_root(root)
	for tree_root in [street.landscape_art.garden,street.landscape_art.trail,street.landscape_art.forest]:
		if is_instance_valid(tree_root):
			for cell in tree_root.get_children():pack_pine_cell(cell)
	active=not groups.is_empty()
	print("SHADOW_PACK groups=",groups.size()," source_meshes=",source_count," pine_cells=",multigroup_count," cached_meshes=",cache.size()," cached_tris=",cached_triangles," skipped_import_lod=",skipped_lod)
