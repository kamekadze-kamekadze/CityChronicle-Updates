extends RefCounted
## Counterfactuals in the isolated, frozen real-city lab only. Never an optimization or quality preset.
const FACTORS := ["sun_off","vegetation_hidden","vegetation_hidden_sun_off","vegetation_shadows_off","buildings_shadows_off","npc_shadows_off","transport_shadows_off","terrain_shadows_off","sun_one_cascade","sun_two_cascades","street_shadows_off","other_shadows_off"]
const GROUPS := ["vegetation","buildings","npc","transport","terrain","street","other"]
const PLANTS := ["tree_0","tree_1","tree_2","garden_shrub","garden_flower"]
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
var factor:String=""
var _rows:Array=[]
var _on:=false
var _data:Dictionary={}
var _roots:Dictionary={}
var _tri_cache:Dictionary={}

func _enroll(items:Array, group:String)->void:
	for item in items:
		if is_instance_valid(item) and item is Node: _roots[item]=group

func _identify_roots(game:Node)->void:
	if "boulevard" in game and game.get("boulevard")!=null:
		var city=game.get("boulevard")
		_enroll(city.cars,"transport")
		_enroll(city.walkers,"npc")
		var crowd=city.crowd
		_enroll([crowd.node],"npc")
		for entry in crowd.modern.values():_enroll([entry.actor],"npc")
	if "people" in game:
		# Exclude player avatars even if nested under another visual.
		_enroll(game.get("people").values(),"other")
	if "original_street_049" in game and game.get("original_street_049")!=null:
		var s=game.get("original_street_049")
		_enroll([s.house,s.cafe],"buildings")
		_enroll(s.residential,"buildings")
		_enroll(s.commercial_shops.values(),"buildings")
		_enroll(s.landscape_art.buildings,"buildings")
		_enroll([s.setting],"street")
		_enroll(s.street_modules,"street")
		_enroll(s.street_trees,"vegetation")
	if "cottages" in game and game.get("cottages")!=null:
		for cottage in game.get("cottages").roots.values():
			if is_instance_valid(cottage):_enroll([cottage.get_node_or_null("Resident")],"npc")

func _terrain(n:GeometryInstance3D,game:Node)->bool:
	# src/landscape.gd build(): unnamed direct child, 107×107 signed-coordinate grid.
	if n.get_parent()!=game or not n is MeshInstance3D:return false
	var mesh:=(n as MeshInstance3D).mesh as ArrayMesh
	if not mesh or mesh.get_surface_count()!=1 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return false
	if mesh.surface_get_array_len(0)!=107*107 or mesh.surface_get_array_index_len(0)!=106*106*6:return false
	var mat:=n.material_override as StandardMaterial3D
	return mat!=null and mat.vertex_color_use_as_albedo and mat.cull_mode==BaseMaterial3D.CULL_DISABLED and is_equal_approx(mesh.get_aabb().size.x,626.0) and is_equal_approx(mesh.get_aabb().size.z,626.0)

func _group(n:GeometryInstance3D,game:Node)->String:
	if _terrain(n,game):return "terrain"
	var p:Node=n
	while p and p!=game:
		if _roots.has(p):return _roots[p]
		if p.has_meta("original_049_pine_lod") or p.has_meta("original_049_tree") or p.has_meta("city_tree_legacy") or p.get_meta("original_049_garden_asset","") in PLANTS or str(p.name).begins_with("CityArt049Tree_"):return "vegetation"
		if p.has_meta("original_shadow_proxy_049") and str(p.name).begins_with("PineShadowOnly049"):return "vegetation"
		if p.has_meta("original_049_residential") or p.has_meta("original_049_commercial") or p.has_meta("original_049_facade") or p.has_meta("original_049_skyline") or p.has_meta("original_skyline_far"):return "buildings"
		if p.has_meta("original_483_vehicle"):return "transport"
		if p.has_meta("qa_professional_049"):return "npc"
		p=p.get_parent()
	return "other"

func _amount(n:GeometryInstance3D)->int:
	if n is MeshInstance3D:return 1 if n.mesh else 0
	if n is MultiMeshInstance3D:
		if not n.multimesh or not n.multimesh.mesh:return 0
		var m:MultiMesh=n.multimesh
		return m.instance_count if m.visible_instance_count<0 else mini(m.instance_count,m.visible_instance_count)
	return 1 # Labels etc.: one renderer object; source topology unknown.

func _source_triangles(n:GeometryInstance3D)->int:
	var m:Mesh
	if n is MeshInstance3D:m=n.mesh
	elif n is MultiMeshInstance3D:m=n.multimesh.mesh
	if not m is ArrayMesh:return -1
	if _tri_cache.has(m):return _tri_cache[m]
	var result:=0
	var am:=m as ArrayMesh
	for i in am.get_surface_count():
		if am.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:
			result=-1;break
		var count:=am.surface_get_array_index_len(i)
		if count==0:count=am.surface_get_array_len(i)
		result+=floori(float(count)/3.0)
	_tri_cache[m]=result
	return result

## Necessary plane-wise bounds for a directional extrusion, not GPU culling, ray tracing or proof of shadow.
static func bound_relation(box:AABB, planes:Array[Plane], ray:Vector3)->String:
	if planes.is_empty() or not box.is_finite() or box.size==Vector3.ZERO or not ray.is_finite() or ray.is_zero_approx():return "unknown"
	var center:=box.get_center();var half:=box.size*.5
	var outside:=false;var lower:=0.;var upper:=INF
	for plane in planes:
		var d:=plane.distance_to(center)-plane.normal.abs().dot(half)-0.05
		outside=outside or d>0.
		var slope:=plane.normal.dot(ray)
		if slope<0.:lower=maxf(lower,-d/slope)
		elif slope>0.:upper=minf(upper,-d/slope)
		elif d>0.:return "off_camera_ray_misses"
	if not outside:return "in_or_crosses_frustum"
	return "off_camera_possible" if lower<=upper else "off_camera_ray_misses"

func _bounds(n:GeometryInstance3D,group:String)->AABB:
	# No readback of skinned, GPU-particle or generated geometry.
	if group in ["npc","transport"] or not (n is MeshInstance3D or n is MultiMeshInstance3D):return AABB()
	if n is MeshInstance3D and (n.skin!=null or n.get_blend_shape_count()>0):return AABB()
	var box:=n.custom_aabb
	if box==AABB() and n is MultiMeshInstance3D and n.multimesh.custom_aabb!=AABB():
		box=n.multimesh.custom_aabb
	if box==AABB():box=n.get_aabb()
	if box==AABB():return AABB()
	return n.global_transform*box.grow(maxf(0.,n.extra_cull_margin))

# Nominal receiver depth slices only: *not* Godot shadow atlas/caster culling volumes.
# Internal stabilisation, blend, caster masks and driver submission are not observable here.
func _slices(camera:Camera3D,sun:DirectionalLight3D,frustum:Array[Plane])->Array:
	var result:Array=[]
	if not camera or frustum.size()!=6 or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE:return result
	var near_z:=camera.near
	var end:=minf(camera.far,sun.directional_shadow_max_distance)
	if near_z>=end:return result
	var splits:Array[float]=[]
	if sun.directional_shadow_mode!=DirectionalLight3D.SHADOW_ORTHOGONAL:splits.append(sun.directional_shadow_split_1)
	if sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS:splits.append_array([sun.directional_shadow_split_2,sun.directional_shadow_split_3])
	splits.append(1.)
	var tx:=camera.get_camera_transform();var forward:Vector3=-tx.basis.z.normalized()
	for fraction in splits:
		var far_z:=lerpf(camera.near,end,fraction)
		if far_z<=near_z:return []
		var planes:Array[Plane]=frustum.duplicate()
		planes[0]=Plane(-forward,tx.origin+forward*near_z)
		planes[1]=Plane(forward,tx.origin+forward*far_z)
		result.append({"range_m":[near_z,far_z],"planes":planes,"possible_groups":{}})
		near_z=far_z
	return result

func _row(node:Node,prop:String,before:Variant,after:Variant)->void:
	_rows.append([node,prop,before,after])

func _reason(message:String)->Dictionary:
	_data["reason"]=message;_data.ready=false;_data.affected=0
	_rows.clear();_roots.clear();_tri_cache.clear()
	return diagnostics()

func prepare(game:Node)->Dictionary:
	dispose()
	_data={"factor":factor,"ready":false,"enabled":false,"affected":0,"group_inventory":{},"per_cascade_gpu_ms":null,"per_cascade_submitted_primitives":null,
		"scope":"Visible-in-tree renderer objects in the camera world; source LOD0 triangles × instance slots before LOD, frustum, occlusion or cascade submission. Never a GPU measurement.",
		"bounds_scope":"One preparation pose; optical frustum vs authored mesh bounds extruded along sun rays. No deformation, live receivers, cascade fit, actual visibility, screen contribution or GPU time inferred. Never used to cull."}
	if not is_instance_valid(game) or not game.is_inside_tree() or factor not in FACTORS:return _reason("missing active fixture or unsupported factor")
	var view:=game.get_viewport()
	var world:=view.find_world_3d()
	var sun:=game.get_node_or_null("Sun") as DirectionalLight3D
	if sun==null or not sun.is_inside_tree() or sun.get_world_3d()!=world or not sun.is_visible_in_tree() or not sun.shadow_enabled or sun.light_energy<=0.0:return _reason("no active shadow-casting game/Sun")
	var ray:Vector3=-sun.global_basis.z.normalized()
	var camera:=view.get_camera_3d()
	var planes:Array[Plane]=[]
	if camera:planes=camera.get_frustum()
	_data["source_camera_transform"]=str(camera.global_transform) if camera else null
	_data["source_sun"]={"cascade_count":[1,2,4][sun.directional_shadow_mode],"mode":sun.directional_shadow_mode,"max_distance_m":sun.directional_shadow_max_distance,
		"split_offsets":[sun.directional_shadow_split_1,sun.directional_shadow_split_2,sun.directional_shadow_split_3],"blend_splits":sun.directional_shadow_blend_splits,"pancake_size":sun.directional_shadow_pancake_size,"direction_world":str(ray),"light_energy":sun.light_energy,
		"configured_map_size":ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size")}
	var slices:Array=_slices(camera,sun,planes) if factor=="sun_off" else []
	var additional:=0
	for light:Light3D in game.find_children("*","Light3D",true,false):
		if light!=sun and light.get_world_3d()==world and light.is_visible_in_tree() and light.shadow_enabled and light.light_energy>0.:additional+=1
	_data["additional_active_shadow_lights"]=additional
	_identify_roots(game)
	for group in GROUPS:
		_data.group_inventory[group]={"geometry_nodes":0,"caster_nodes":0,"caster_part_instances":0,"known_lod0_caster_triangles":0,"caster_nodes_topology_unknown":0,"bound_counts":{}}
	var target:=factor.trim_suffix("_shadows_off")
	var hide_vegetation:=factor in ["vegetation_hidden","vegetation_hidden_sun_off"]
	var target_geometry:=0
	for n:GeometryInstance3D in game.find_children("*","GeometryInstance3D",true,false):
		if n.get_world_3d()!=world or not n.is_visible_in_tree():continue
		var amount:=_amount(n)
		if amount<=0:continue
		var group:=_group(n,game)
		var bucket:Dictionary=_data.group_inventory[group];bucket.geometry_nodes+=1
		if n.cast_shadow!=OFF:
			bucket.caster_nodes+=1;bucket.caster_part_instances+=amount
			var tris:=_source_triangles(n)
			if tris>=0:bucket.known_lod0_caster_triangles+=tris*amount
			else:bucket.caster_nodes_topology_unknown+=1
			var box:=_bounds(n,group)
			var relation:=bound_relation(box,planes,ray)
			for depth in slices:
				var range_relation:=bound_relation(box,depth.planes,ray)
				var by_group:Dictionary=depth.possible_groups
				if not by_group.has(group):by_group[group]={"possible_nodes":0,"unknown_nodes":0,"known_lod0_triangles_possible":0}
				if range_relation=="unknown":by_group[group].unknown_nodes+=1
				elif range_relation!="off_camera_ray_misses":
					by_group[group].possible_nodes+=1
					if tris>=0:by_group[group].known_lod0_triangles_possible+=tris*amount
			bucket.bound_counts[relation]=bucket.bound_counts.get(relation,0)+1
		var hide:=hide_vegetation and group=="vegetation"
		var mute:=target==group and n.cast_shadow!=OFF
		if not hide and not mute:continue
		if hide or n.cast_shadow==ONLY:
			# Visibility propagates to children. Refuse mixed subtrees rather than polluting other factors.
			for child:VisualInstance3D in n.find_children("*","VisualInstance3D",true,false):
				if child.is_visible_in_tree() and (not hide or not child is GeometryInstance3D or _group(child as GeometryInstance3D,game)!=group):
					return _reason("mixed visible descendant; cannot isolate without other color changes")
			_row(n,"visible",n.visible,false)
		else:_row(n,"cast_shadow",n.cast_shadow,OFF)
		target_geometry+=1
	if not slices.is_empty():
		for depth in slices:depth.erase("planes")
		_data["nominal_receiver_depth_slices"]=slices
		_data["nominal_slices_scope"]="Analytic camera-depth bands using configured split fractions and distance. Overlap across bands is allowed. These are possible intersections for static authored bounds, not engine cascade bounds, submissions or timings; do not sum."
	if hide_vegetation and target_geometry==0:return _reason("no vegetation geometry")
	if factor in ["sun_off","vegetation_hidden_sun_off"]:_row(sun,"shadow_enabled",true,false)
	elif factor in ["sun_one_cascade","sun_two_cascades"]:
		var new_mode:=DirectionalLight3D.SHADOW_ORTHOGONAL if factor=="sun_one_cascade" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if sun.directional_shadow_mode==new_mode:return _reason("cascade control already active")
		_row(sun,"directional_shadow_mode",sun.directional_shadow_mode,new_mode)
	if target=="terrain" and target_geometry!=1:return _reason("expected one active production terrain")
	if _rows.is_empty():return _reason("no eligible active targets")
	_roots.clear();_tri_cache.clear()
	_data.ready=true;_data.affected=_rows.size();_data["target_geometry"]=target_geometry
	return diagnostics()

func set_enabled(on:bool)->bool:
	if on and not _data.get("ready",false):return false
	if _on==on:return true
	if on:
		# Preflight all rows before the first write.
		for row in _rows:
			if not is_instance_valid(row[0]) or row[0].get(row[1])!=row[2]:return false
	_on=on;_data.enabled=on
	var ok:=true
	for row in _rows:
		if not is_instance_valid(row[0]):ok=false;continue
		if not on and row[0].get(row[1])!=row[2] and row[0].get(row[1])!=row[3]:
			# Fail the run instead of overwriting an unrelated writer's new state.
			ok=false;continue
		row[0].set(row[1],row[3] if on else row[2])
	for row in _rows:
		if not is_instance_valid(row[0]) or row[0].get(row[1])!=(row[3] if on else row[2]):ok=false
	if on and not ok:set_enabled(false)
	return ok

func diagnostics()->Dictionary:return _data.duplicate(true)

func dispose()->void:
	if _on:set_enabled(false)
	_rows.clear();_roots.clear();_tri_cache.clear();_data={};_on=false
