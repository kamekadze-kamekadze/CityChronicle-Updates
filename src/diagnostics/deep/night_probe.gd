extends RefCounted
## GraphicsCompare only. Preparation/inventory is outside all measured frames.
## No production code uses these ablations; the only image-preserving lane is Terrain.
const Terrain = preload("res://diagnostics/optimizations/night_lights.gd")
const FACTORS:=["bank_off","street_off","all_off","night_receiver_candidate"]
var factor: String = ""
var _lights:Array[OmniLight3D]=[]
var _groups:Array[String]=[]
var _targets:Array[OmniLight3D]=[]
var _terrain
var _on:=false
var _data:Dictionary={}
func _bad(msg:String,details:Dictionary={})->Dictionary:
	dispose()
	_data={"ready":false,"affected":0,"factor":factor,"reason":msg,"observed":details}
	return diagnostics()

static func sphere_hits_aabb(center:Vector3,radius:float,box:AABB)->bool:
	# Includes grazing and zero-thickness receivers; no cube-corner false positives.
	var point:=center.clamp(box.position,box.end)
	return center.distance_squared_to(point)<=radius*radius

static func _radius(light:OmniLight3D)->float:
	# Conservatively cover both the unscaled physical range and the transformed
	# range if parents scale/shear. Upper bound on largest singular value.
	var b:=light.global_transform.basis
	var g:=b.transposed()*b
	var bound:=maxf(g.x.abs().dot(Vector3.ONE),maxf(g.y.abs().dot(Vector3.ONE),g.z.abs().dot(Vector3.ONE)))
	return light.omni_range*maxf(1.,sqrt(bound))

func _group(light:OmniLight3D,street,bank:Node)->String:
	if not street.lamps.has(light):return ""
	var n:=String(light.name)
	if bank.is_ancestor_of(light) and (n.begins_with("CommercialPendant") or n.begins_with("CommercialEntry")):return "bank"
	if n.begins_with("StreetLantern"):
		if is_instance_valid(street.setting) and street.setting.is_ancestor_of(light):return "street"
		for root in street.street_modules:
			if is_instance_valid(root) and root.is_ancestor_of(light):return "street"
	return ""

func prepare(game:Node)->Dictionary:
	dispose()
	if factor not in FACTORS:return _bad("unrecognized night diagnostic factor")
	if not is_instance_valid(game) or not game is Node3D or not game.is_inside_tree():return _bad("missing live city")
	var street=game.get("original_street_049")
	if street==null:return _bad("production street unavailable")
	var bank=street.commercial_shops.get("bank")
	if not is_instance_valid(bank):return _bad("bank model unavailable")
	var rows:Array=[]
	var rejected:Array=[]
	for n in game.find_children("*","Light3D",true,false):
		if n is DirectionalLight3D or not n.is_visible_in_tree() or n.get_world_3d()!=game.get_world_3d():continue
		var path:=str(game.get_path_to(n))
		if not n is OmniLight3D:rejected.append(path);continue
		var l:=n as OmniLight3D
		var group:=_group(l,street,bank)
		if group=="" or l.shadow_enabled or l.light_energy<=0. or l.omni_range<=0.:
			rejected.append(path);continue
		_lights.append(l);_groups.append(group)
		rows.append({"path":path,"group":group,"position_m":[l.global_position.x,l.global_position.y,l.global_position.z],"range_m":l.omni_range,"bounds_radius_m":_radius(l),"attenuation":l.omni_attenuation,"energy":l.light_energy,"source_size":l.light_size,"color":l.light_color.to_html(),"mask":l.light_cull_mask,"casts_shadows":l.shadow_enabled})
		if factor=="all_off" or factor==group+"_off":_targets.append(l)
	if not rejected.is_empty() or _groups.count("bank")!=5 or _groups.count("street")!=3:
		return _bad("fixture differs: expected exactly five original bank Omnis and three original street Omnis",{"lights":rows,"unrecognized_or_incompatible":rejected})
	var overlapping:Array=[]
	for i in _lights.size():
		for j in range(i+1,_lights.size()):
			var d:=_lights[i].global_position.distance_to(_lights[j].global_position)
			if d<=_radius(_lights[i])+_radius(_lights[j]):
				overlapping.append({"i":i,"j":j,"distance_m":d,"cross_group":_groups[i]!=_groups[j]})
	var audit:=_receivers(game)
	_data={"ready":true,"factor":factor,"affected":_targets.size(),"method":"diagnostic ablation, never a production preset","lights":rows,"overlapping_bound_pairs":overlapping,"receiver_inventory":audit,"renderer_light_lists_available":false,"per_material_gpu_ms":null}
	if factor=="night_receiver_candidate":
		_terrain=Terrain.new()
		var t:Dictionary=_terrain.prepare(game)
		if not t.get("ready",false):return _bad("preserving receiver candidate not applicable",t)
		_data.affected=t.affected
		_data.method="terrain partition only; all eight original lights remain enabled"
		_data.receiver_candidate=t
	return diagnostics()

func _classify(path:String)->String:
	# Path labels only; facade category contains all building surfaces, not just external walls.
	var s:=path.to_lower()
	if "charactervisual" in s or "crowd" in s:return "npc_or_character"
	if "asphalt" in s or "outerroad" in s or "paving" in s or "sidewalk" in s:return "road_or_paving"
	if "facade" in s or "commercial_" in s or "house7" in s or "cafelipa" in s or "residential" in s or "skyline" in s:return "facade_or_building"
	return "other"
static func _inc(row:Dictionary,k:String,v:int=1)->void:
	row[k]=int(row.get(k,0))+v
static func _matkey(mat:Material)->String:
	if mat==null:return "default_lit"
	var label:=str(mat.resource_name) if not mat.resource_name.is_empty() else mat.get_class()
	if mat is BaseMaterial3D:
		label+=" / %s / trans=%d / normal=%d"%[["unshaded","per_pixel","per_vertex"][mat.shading_mode],mat.transparency,int(mat.normal_enabled)]
	elif mat is ShaderMaterial:label+=" / custom shader"
	return label
func _receivers(game:Node)->Dictionary:
	var cats:Dictionary={}
	var coverage:Dictionary={}
	var per_lamp:Array=[]
	var materials:Dictionary={}
	var overlap_examples:Array=[]
	var table:Dictionary={}
	for _i in _lights.size():per_lamp.append({})
	for n in game.find_children("*","GeometryInstance3D",true,false):
		if not n.is_visible_in_tree() or n.get_world_3d()!=game.get_world_3d():continue
		if not (n is MeshInstance3D or n is MultiMeshInstance3D):
			_inc(coverage,"other_geometry_unassessed");continue
		var mesh:Mesh
		if n is MeshInstance3D:mesh=n.mesh
		elif n.multimesh!=null and n.multimesh.visible_instance_count!=0:mesh=n.multimesh.mesh
		if mesh==null:continue
		var path:=str(game.get_path_to(n))
		var category:=_classify(path)
		var c:Dictionary=cats.get_or_add(category,{})
		_inc(c,"visible_tree_mesh_instances")
		var bounds:AABB=n.custom_aabb if n.custom_aabb!=AABB() else n.get_aabb()
		var world_bounds:AABB=n.global_transform*bounds.grow(n.extra_cull_margin)
		var static_box:bool=not (n is MeshInstance3D and n.skeleton!=NodePath("") and n.get_node_or_null(n.skeleton) is Skeleton3D)
		var hits:Array[int]=[]
		var corner_misses:=0
		# One MultiMesh counts as one aggregate receiver, not its many instances.
		for i in _lights.size():
			var l:=_lights[i]
			if (n.layers & l.light_cull_mask)==0:continue
			_inc(c,"mask_eligible_pairs")
			if sphere_hits_aabb(l.global_position,_radius(l),world_bounds):
				hits.append(i);_inc(c,"bound_hit_pairs");_inc(per_lamp[i],category)
			else:
				_inc(c,"outside_reported_bounds_pairs")
				var ext:=Vector3.ONE*_radius(l)
				# Broad source AABB might select this receiver, even though no point
				# of its reported bounds lies inside this light's sphere.
				if AABB(l.global_position-ext,2.*ext).intersects(world_bounds):
					corner_misses+=1
					_inc(c,"cube_hits_but_sphere_misses")
		if hits.is_empty() and corner_misses>0:_inc(c,"cube_only_receivers")
		if hits.size()>=2:_inc(c,"multiple_light_receivers")
		var a:=false;var b:=false
		for i in hits:
			a=a or _groups[i]=="bank";b=b or _groups[i]=="street"
		if a and b:
			_inc(c,"both_groups_receivers")
			if overlap_examples.size()<8:overlap_examples.append({"category":category,"path":path,"lights":hits})
		for s in mesh.get_surface_count():
			var mat:Material=n.get_active_material(s) if n is MeshInstance3D else (n.material_override if n.material_override!=null else mesh.surface_get_material(s))
			var key:=category+" | "+_matkey(mat)
			var m:Dictionary=materials.get_or_add(key,{"surface_instances":0,"receiver_bound_pairs":0,"outside_individual_surface_bound_pairs":0})
			_inc(m,"surface_instances");_inc(m,"receiver_bound_pairs",hits.size())
			if mat is BaseMaterial3D and mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: _inc(c,"unshaded_surface_instances")
			# Test finer, imported per-surface bounds only when first-pass bounds overlap.
			# Exclude animation/custom displacement, aggregate MultiMeshes, custom bounds,
			# chains and overlays. This does not inspect physical GPU shading work.
			if hits.is_empty() or not n is MeshInstance3D or not static_box or not mesh is ArrayMesh or n.custom_aabb!=AABB() or n.material_overlay!=null or mesh.get_blend_shape_count()>0 or (mat!=null and (not mat is BaseMaterial3D or mat.next_pass!=null)):continue
			var key_s:=str(mesh.get_instance_id())+":"+str(s)
			if not table.has(key_s):
				var sf:=RenderingServer.mesh_get_surface(mesh.get_rid(),s)
				table[key_s]=sf.get("aabb",null)
			if not table[key_s] is AABB:continue
			var sb:AABB=table[key_s]
			var wb:AABB=n.global_transform*sb.grow(n.extra_cull_margin)
			for i in hits:
				_inc(c,"surface_refinement_tests")
				if not sphere_hits_aabb(_lights[i].global_position,_radius(_lights[i]),wb):
					_inc(c,"outside_individual_surface_bound_pairs");_inc(m,"outside_individual_surface_bound_pairs")
	_inc(coverage,"material_labels",materials.size())
	# Rank trace examples, not by cost; keep the HTML payload bounded.
	var keys:=materials.keys()
	keys.sort_custom(func(a,b):return materials[a].receiver_bound_pairs>materials[b].receiver_bound_pairs if materials[a].receiver_bound_pairs!=materials[b].receiver_bound_pairs else str(a)<str(b))
	var top_by_class:Dictionary={}
	for k in keys:
		var category:=str(k).get_slice(" | ",0)
		var examples:Array=top_by_class.get_or_add(category,[])
		if examples.size()<8:examples.append({"material":k,"counts":materials[k]})
	return {"scope":"frozen scene tree with visibility on, not raster visibility; names classify surfaces by owning object, not pixel/material GPU time","geometry_method":"mask + conservative Omni sphere vs world instance AABB, including eligible aggregate MultiMesh. Outside means outside reported bounds only. Cube-only means geometric corner-case opportunity; it does not prove the renderer submitted a light. Selected static surfaces additionally test imported surface AABB; no counted pairs are measured shader invocations. No inference on animated or displaced vertices.","coverage":coverage,"by_owner_class":cats,"per_lamp_bound_hits_in_light_order":per_lamp,"material_examples_ranked_by_bounds":top_by_class,"cross_group_examples":overlap_examples}

func set_enabled(on:bool)->bool:
	if not bool(_data.get("ready",false)):return false
	for i in _lights.size():
		if not is_instance_valid(_lights[i]):return false
		if _lights[i].visible!=(not (_on and _targets.has(_lights[i]))):return false
	if _terrain!=null and not _terrain.set_enabled(on):return false
	for l in _targets:l.visible=not on
	_on=on
	return true
func diagnostics()->Dictionary:
	var out:=_data.duplicate(true)
	out["enabled"]=_on
	return out
func dispose()->void:
	if _terrain!=null:_terrain.dispose();_terrain=null
	if _on:
		for l in _targets:
			if is_instance_valid(l):l.visible=true
	_targets.clear();_lights.clear();_groups.clear();_data.clear();_on=false
