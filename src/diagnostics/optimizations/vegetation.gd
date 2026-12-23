extends RefCounted
## Diagnostic-only. Keeps every source RID/byte, native 18 m cell, LOD range,
## mesh LOD selection bounds and original INSTANCE_ID. Only a provably
## off-screen suffix of a *shadowless far* MultiMesh is skipped. Earlier
## invisible instances remain if any later instance can contribute a pixel.
## Never use for an unconstrained multicamera/reflective production scene.
const EDGE_PAD := 0.15
const SUBCELL := 4.5
var _cells: Array = []
var _active := false
var _ready := false
var _viewport: Viewport
var _world: World3D
var _stats: Dictionary = {}
var _last_camera: Camera3D
var _last_transform := Transform3D()
var _last_projection := Projection()
var _last_rect := Rect2()

func _eligible(n: MultiMeshInstance3D, uses: Dictionary) -> bool:
	var m := n.multimesh
	if n.get_meta("original_049_pine_lod",-1) != 1 or n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return false
	if m == null or m.mesh == null or uses.get(m,0) != 1 or m.visible_instance_count != -1 or m.instance_count < 2:
		return false
	if n.get_meta("original_049_pine_count",-1) != m.instance_count or m.transform_format != MultiMesh.TRANSFORM_3D:
		return false
	var ts = n.get_meta("original_049_pine_transforms",null)
	if not ts is Array or ts.size()!=m.instance_count or not m.custom_aabb.has_volume():
		return false
	var mat := n.material_override as StandardMaterial3D
	# Vertex-displacing shaders, overlays, extra passes, impostors, particles,
	# and a future deformed tree asset must stay on the baseline path.
	if mat == null or mat.grow or mat.fixed_size or mat.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or mat.next_pass != null or n.material_overlay != null:
		return false
	if mat.use_particle_trails:
		return false
	return n.custom_aabb == AABB() and n.is_inside_tree() and n.get_world_3d()==_world

func prepare(game: Node) -> Dictionary:
	dispose()
	_stats = {"ready":false,"enabled":false,"affected":0,"eligible_cells":0,"eligible_part_instances":0,
		"partial_cell_skipped_part_instances":0,"peak_partial_cell_skipped_part_instances":0,
		"visible_count_writes":0,"counter_scope":"Geometry exclusions for boundary cells, not submitted primitives or measured GPU time; native LOD and occlusion still apply.","candidate":"conservative_shadowless_far_pine_prefix"}
	if not is_instance_valid(game) or not game.is_inside_tree(): return _stats.duplicate()
	_viewport=game.get_viewport()
	_world=_viewport.find_world_3d()
	# Source subviewports (fitting room etc.) have their own worlds; refuse
	# an active second city viewport or a reflection/GI capture.
	for other in game.get_tree().root.find_children("*","Viewport",true,false):
		if other!=_viewport and other.find_world_3d()==_world and other.get_camera_3d()!=null:
			_stats["reason"]="shared city camera"; return _stats.duplicate()
	for kind in ["ReflectionProbe","VoxelGI"]:
		for probe in game.find_children("*",kind,true,false):
			if probe.get_world_3d()==_world and probe.is_visible_in_tree():
				_stats["reason"]="secondary lighting capture"; return _stats.duplicate()
	var all := game.find_children("*","MultiMeshInstance3D",true,false)
	var uses := {}
	for node in all:
		var n := node as MultiMeshInstance3D
		if n.multimesh!=null: uses[n.multimesh]=int(uses.get(n.multimesh,0))+1
	var grouped := {}
	for node in all:
		var n := node as MultiMeshInstance3D
		if not _eligible(n,uses): continue
		var p := n.get_parent()
		if not grouped.has(p): grouped[p]=[]
		grouped[p].append(n)
	for p in grouped:
		var nodes: Array=grouped[p]
		var first:MultiMeshInstance3D=nodes[0]
		var count:=first.multimesh.instance_count
		var valid:=true
		for n in nodes:
			if n.multimesh.instance_count!=count: valid=false
		if not valid: continue
		var bins:Dictionary={}
		var native_box: AABB = first.global_transform*first.multimesh.custom_aabb
		for n in nodes:
			native_box=native_box.merge(n.global_transform*n.multimesh.custom_aabb)
		# Precompute per-part mesh bounds from the exact production placements;
		# one subtree AABB conservatively includes every part of every member.
		for i in count:
			var anchor: Transform3D=first.get_meta("original_049_pine_transforms")[i]
			var key:=Vector2i(floori(anchor.origin.x/SUBCELL),floori(anchor.origin.z/SUBCELL))
			var whole:=AABB()
			var initialized:=false
			for n in nodes:
				var t:Transform3D=n.get_meta("original_049_pine_transforms")[i]
				var box: AABB = (n.global_transform*t)*n.multimesh.mesh.get_aabb()
				if not box.is_finite() or not box.has_volume(): valid=false;break
				whole=whole.merge(box) if initialized else box
				initialized=true
			if not valid: break
			if bins.has(key): whole=whole.merge(bins[key].box)
			bins[key]={"box":whole,"last":i+1}
		if not valid or bins.is_empty():continue
		var groups:Array=[]
		for info in bins.values():
			var b:AABB=info.box
			groups.append({"center":b.get_center(),"half":b.size*.5,"last":info.last})
		_cells.append({"nodes":nodes,"n":count,"groups":groups,"center":native_box.get_center(),"half":native_box.size*.5,"written":-1})
		_stats.affected+=nodes.size()
		_stats.eligible_part_instances+=nodes.size()*count
	_stats.eligible_cells=_cells.size()
	_ready=not _cells.is_empty()
	_stats.ready=_ready
	return _stats.duplicate()

# -1 outside (strictly separated), 0 boundary, 1 fully inside. Godot camera
# frustum plane normals point outward. Positive padding keeps grazing foliage.
static func _classify(center:Vector3, half:Vector3, planes:Array[Plane], abs_normals:PackedVector3Array) -> int:
	var result:=1
	for j in planes.size():
		var dist:=planes[j].distance_to(center)
		var radius:=abs_normals[j].dot(half)
		if dist-radius>EDGE_PAD: return -1
		if dist+radius>=-EDGE_PAD: result=0
	return result

func _write(cell:Dictionary, count:int) -> void:
	if cell.written==count: return
	for node in cell.nodes:
		if is_instance_valid(node) and node.multimesh!=null:
			node.multimesh.visible_instance_count=count
			_stats.visible_count_writes+=1
	cell.written=count

func sync_frame(camera:Camera3D) -> void:
	if not _active: return
	if not is_instance_valid(camera) or not camera.is_inside_tree() or camera.get_viewport()!=_viewport or camera.get_world_3d()!=_world or camera!=_viewport.get_camera_3d():
		for cell in _cells: _write(cell,-1)
		_last_camera=null
		_stats.partial_cell_skipped_part_instances=0
		return
	var tf:=camera.get_camera_transform()
	var proj:=camera.get_camera_projection()
	var rect:=_viewport.get_visible_rect()
	if camera==_last_camera and tf==_last_transform and proj==_last_projection and rect==_last_rect: return
	_last_camera=camera;_last_transform=tf;_last_projection=proj;_last_rect=rect
	var planes:=camera.get_frustum()
	var abs_normals:=PackedVector3Array()
	for plane in planes: abs_normals.append(plane.normal.abs())
	var saved:=0
	for cell in _cells:
		var relation:=_classify(cell.center,cell.half,planes,abs_normals)
		# Entirely outside: baseline renderer already culls this cell. Leave
		# its original buffer untouched rather than count it as a GPU saving.
		if relation!=0:
			_write(cell,-1);continue
		var prefix:=0
		for group in cell.groups:
			if group.last>prefix and _classify(group.center,group.half,planes,abs_normals)>=0:
				prefix=group.last
		_write(cell,-1 if prefix==cell.n else prefix)
		saved+=(int(cell.n)-prefix)*cell.nodes.size()
	_stats.partial_cell_skipped_part_instances=saved
	_stats.peak_partial_cell_skipped_part_instances=maxi(_stats.peak_partial_cell_skipped_part_instances,saved)

func set_enabled(on:bool) -> bool:
	if on and not _ready:return false
	if not on:
		for cell in _cells: _write(cell,-1)
		_stats.partial_cell_skipped_part_instances=0
	_active=on;_stats.enabled=on;_last_camera=null
	return true

func diagnostics() -> Dictionary:
	return _stats.duplicate()

func dispose() -> void:
	if _active: set_enabled(false)
	_cells.clear();_world=null;_viewport=null;_last_camera=null;_active=false;_ready=false
	_stats.ready=false;_stats.affected=0
