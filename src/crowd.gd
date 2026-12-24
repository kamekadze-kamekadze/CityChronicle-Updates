extends RefCounted
const Telemetry = preload("res://perf/performance_monitor.gd")
const Fashion = preload("res://fashion.gd")
const CharacterVisual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
const WalkShader = preload("res://crowd_walk.gdshader")
const LIMB_WEIGHTS_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const STRIDE_LENGTH := 1.12



const LINES = [
	[9, -11, 2.25, -5, 2.5, 5, 2.5, 11, 2.25, 8, 5.75, -8, 5.75], 
	[5, 0, -12, 0, -5, -2.75, 2.25, 2.75, 2.25, 0, -5], 
	[7, -27, 5.5, -15, 5.5, -6, 5.75], 
	[7, 6, 5.75, 15, 5.5, 27, 5.5], 
	[12, -27, 12.75, -14, 13.5, 0, 12.5, 14, 13.5, 27, 12.5], 
	[6, -7, 14, 0, 14, 7, 14, 6.5, 22.75, -6.5, 22.75], 
	[4, -20, 4, -20, 13, -14, 13.75], 
	[4, 20, 4, 20, 13, 24, 13.75], 
	[3, 2.25, 5.75, 2.25, 13.5, 0, 15], 
	[9, -27, -13, -12, -13, 0, -13, 15, -13, 27, -13], 
	[9, -27, -20, -13, -20, 0, -20, 14, -20, 27, -20], 
	[10, -28, -28, -17, -28, 0, -28, 17, -28, 28, -28], 
	[5, -6, -34, 6, -34, 0, -34, 0, -28], 
	[3, -17, -13, -17, -28], 
	[3, 17, -13, 17, -28], 
	[3, 0, -13, 0, -28], 
	[5, -30.75, -18, -30.75, 4], 
	[7, -57, 24, -38, 24, -15, 23, -2, 23, 15, 23, 25, 23], 
	[4, -56, 24, -56, 46, -40, 46], 
	[4, -21, 24, -21, 46], 
	[4, 21, 24, 21, 46], 
	[12, -58, 46, -35, 46, -20, 46, 0, 46, 20, 46], 
	[5, -21, 46, -16, 60, 0, 60, 16, 60, 21, 46], 
	[4, -21, 60, -12, 60], 
	[4, 11, 60, 21, 60], 
	[4, -57, 46, -49, 46], 
	[4, 84, 60, 92, 60], 
	[5, -8, 45.5, 8, 45.5], 
	[7, 18, 59, 42, 58, 66, 54, 90, 60]]
const LIMIT = 24
const PARTS = 26
var node
var mesh = MultiMesh.new() # Emergency primitive fallback only.
var lanes: Dictionary = {}
var lane_count := 0
var batched_person_count := 0
var professional_pending:=0
var visual_sequence:=0
var professional_visible:=0
var professional_rebuilds:=0
var professional_upgrade_pending:=0
var accessories: MultiMesh
var accessory_count := 0
const ACCESSORIES_PER_PERSON := 3
static var lane_geometry: Dictionary = {}
var circuits = []
var nearby = []
var visible_positions = []
var visible_ids = []
var active_pose_count := 0
const R = preload("res://residents.gd")
const Routes = preload("res://npc_routes_047.gd")
const NpcPosture = preload("res://npc_posture_047.gd")
const Roads = preload("res://paths.gd")
const LocalAvoidance = preload("res://npc_avoidance_0471.gd")
var local_avoidance := LocalAvoidance.new()
var live_heading: Dictionary = {}
var named_rows: Dictionary = {}
var named_displaced: Dictionary = {}
const NAMED_OFFSET := -1000
var authoritative := false
var live_snapshot: Variant
var live_rows: Dictionary = {}
var live_entries: Array = []
var live_at := 0.0
var live_rate := 1.0
var legacy_circuits_ready := false

func update_live(rows: Dictionary) -> void:
	if is_same(live_snapshot,rows): return
	live_snapshot = rows
	live_at = age
	live_rows.clear()
	named_rows.clear()
	named_displaced.clear()
	live_entries.clear()
	uniforms.clear()
	for key in rows:
		if not key is String or not key.is_valid_int(): continue
		var citizen := int(key)
		var row = rows[key]
		if citizen < 0 or citizen >= 200 or not Routes.valid_public_row(row) or row[6]: continue
		if citizen < 8:
			named_rows[citizen] = row
			continue
		var id := citizen-8
		live_rows[id] = row
		live_entries.append([[],0,0,1.6,id,true])
		uniforms[id] = str(row[13])
	refresh = 0.0

# Optional host heading for a stopped conversation, used by both render LODs.
static func live_target_heading(row: Array, velocity: Vector2, fallback: float) -> float:
	if velocity.length_squared() > 0.01: return atan2(velocity.x,velocity.y)
	if row.size() > 16 and (row[16] is float or row[16] is int) and is_finite(float(row[16])):
		return float(row[16])
	return fallback

static func reserved_bench_slot(pos: Vector3, id: int) -> int:
	var slot := posmod(id,4)
	var target := Vector2(pos.x,pos.z)
	var best := 1.0
	for i in range(4):
		var d := target.distance_squared_to(NpcPosture.park_approach(i))
		if d < best:
			best = d
			slot = i
	return slot

static func fixed_row(row: Array) -> bool:
	return (row.size() > 15 and row[15] == "sit") or (row.size() > 17 and row[17] == true)

var talking = -999
var known = {}
var travel = {}
var known_key = ""
func update_known(game):
	var p = game.me
	var m = int(game.latest.get("minutes", 480))
	var book = p.get("friends", {})
	var partner = p.get("household", {}).get("id", "")
	var key = str([m, p.get("name", ""), book.size(), p.get("household", {}).get("partner_active", false), p.get("lineage", []).size(), p.get("meeting", {}), p.get("encounter", {}), partner])
	if key == known_key: return
	known_key = key
	refresh = 0
	known.clear()
	for id in book:
		var i = int(id)
		if i < 8: continue
		var state = R.status(p, i, m)
		if state[0] in ["home", "yard"]:
			known[i - 8] = null
		elif state.size() > 4:
			known[i - 8] = Vector3(state[4].x, 0, state[4].y)
		else:
			var end = game.boulevard.destination(i % 8, state[0])
			if state[3] >= 1:
				known[i - 8] = game.roads.point(end)
			else:
				var route = str([i % 8, state[2], state[0]])
				if not travel.has(route):
					travel[route] = game.roads.grid.get_id_path(game.boulevard.destination(i % 8, state[2]), end)
				var path = travel[route]
				if path: known[i - 8] = game.roads.point(path[int(state[3] * (path.size() - 1))])
	for generation in p.get("lineage", []):
		if int(generation.id) >= 8: known[int(generation.id) - 8] = null
	if int(partner) >= 8: known[int(partner) - 8] = null

var spot = Vector3.ZERO
var delays = {}
func pause_person(id, point):
	talking = id
	spot = point
	refresh = 0
func resume_person():
	talking = -999
	refresh = 0
var crossing = []
var count = 0
var cursor = 0
var root_pose
var ready = false
var age = 0.0
var refresh = 0.0
var pose_delay = 0.0
var last = Vector3.INF
var night = false
var modern: Dictionary = {}
var retained: Dictionary = {}
var create_budget := 2
# Keep the existing count cap; stop spending this presentation slice once
# a creation/LOD upgrade exceeded its CPU budget. The same pending resident
# remains visible through the existing batch until its rig is ready.
const CREATE_SLICE_USEC := 4500
var create_spent_usec := 0
var deferred_due_to_cost := 0
const RigTrace=preload("res://npc_rig_trace.gd")
const RigPrefetch=preload("res://npc_rig_prefetch.gd")
var rig_trace
var rig_prefetch
func _notification(what):
	if what==NOTIFICATION_PREDELETE and rig_prefetch:rig_prefetch.drain()
func configure_live_probe(candidate:bool):
	if rig_prefetch:rig_prefetch.drain()
	rig_trace=RigTrace.new()
	rig_prefetch=RigPrefetch.new() if candidate else null
func snapshot_live_probe()->Dictionary:
	var data:Dictionary=rig_trace.snapshot() if rig_trace else {}
	data.prefetch=rig_prefetch.stats() if rig_prefetch else {}
	return data

func _available_creation()->bool:
	return create_budget>0 and create_spent_usec<CREATE_SLICE_USEC

func _creation_start()->int:
	create_budget-=1
	return Time.get_ticks_usec()

func _creation_done(start:int)->void:
	if start>0:create_spent_usec+=Time.get_ticks_usec()-start

const RETAIN_LIMIT := 8
const RETAIN_SECONDS := 2.0
# Experiment: reuse the same bounded retained pool and creation budget.
# No simulation changes, hidden rigs, and only real public-route residents.
const PREWARM_RADIUS_SQ:=34.0*34.0
const PREWARM_SECONDS:=4.0
var prewarm_count:=0
var prewarm_hits:=0
var prewarm_failed:Dictionary={}
var prewarm_candidates:Array=[]
static func prewarm_requested()->bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-crowd-prewarm-049")

func _new_visual_item(game,look:Dictionary,hidden:=false)->Dictionary:
	var actor:=Node3D.new()
	actor.set_meta("mobile",true)
	if game.original_street_049.enabled():actor.set_meta("qa_professional_049",true)
	actor.scale=Appearance.body_scale(look.style)
	if hidden:
		actor.hide()
		actor.process_mode=Node.PROCESS_MODE_DISABLED
	var attach_t:=RigTrace.start()
	game.add_child(actor)
	var visual:=CharacterVisual.new()
	visual.setup(look,game.graphics_settings)
	visual.externally_managed=game.original_street_049.enabled()
	actor.add_child(visual)
	RigTrace.end(&"actor_setup_attach",attach_t)
	return {"actor":actor,"visual":visual,"outfit":look.outfit,"uniform":look.get("uniform",""),"profile":look.get("profile",[])}

func _prewarm(game,_focus:Vector3)->void:
	if not authoritative or not prewarm_requested() or not game.original_street_049.enabled():return
	prewarm_count=0
	# Prewarming is strictly secondary to the visible resident budget.
	for entry in prewarm_candidates:
		var id:int=entry[1][4]
		if not _available_creation():break
		if modern.has(id) or retained.has(id) or game.cottages.resting.has(id+8):continue
		if retained.size()>=RETAIN_LIMIT:break
		var outfit:=int(fashion[id+8]) if id+8<fashion.size() else 0
		var look:=citizen_look(game,id,outfit)
		if rig_trace:rig_trace.begin("prewarm",id,false)
		if not CharacterVisual.Professional049.supports(look) or not CharacterVisual.Professional049.motion_ready(look):
			if rig_trace:rig_trace.finish()
			continue
		var key:=str([look.get("profile",[]),outfit,look.get("uniform","")])
		if prewarm_failed.get(id,"")==key:
			if rig_trace:rig_trace.finish()
			continue
		var cost:=_creation_start()
		var started:=Telemetry.span_start()
		var item:=_new_visual_item(game,look,true)
		item.actor.position=position(entry[1],age)
		item.actor.set_meta("professional_far_049",true)
		item.visual.override_level=2
		var rt:=RigTrace.start()
		item.visual.refresh_now(true)
		RigTrace.end(&"refresh_now",rt)
		if item.visual.professional_active and item.visual.has_modern_model():
			item.prewarmed=true
			item.expires=age+PREWARM_SECONDS
			retained[id]=item
			prewarm_count+=1
		else:
			prewarm_failed[id]=key
			_discard(item)
		Telemetry.span_end(&"npc_visual_create",started)
		_creation_done(cost)
		if rig_trace:rig_trace.finish()


func _discard(item: Dictionary) -> void:
	item.actor.hide()
	item.actor.queue_free()

func _retain(id: int, item: Dictionary) -> void:
	if retained.size() >= RETAIN_LIMIT:
		var victim = retained.keys()[0]
		_discard(retained[victim])
		retained.erase(victim)
	item.actor.hide()
	item.actor.process_mode = Node.PROCESS_MODE_DISABLED
	item.visual.previous = Vector3.INF
	item.visual.animation_pacing.reset()
	item.visual.visible_before = false
	item.expires = age + RETAIN_SECONDS
	retained[id] = item

var looks: Dictionary = {}
var uniforms: Dictionary = {}
var uniform_minute := -1

func citizen_look(game, id: int, outfit: int) -> Dictionary:
	var current: Dictionary = looks.get(id, {})
	# Anonymous street routes are not work schedules. Only residents with
	# authoritative visibility of their actual workplace enter this cache.
	var uniform: String = uniforms.get(id, "")
	var row: Array = live_rows.get(id,[]) if authoritative else []
	var profile := [row[10],row[11],row[12]] if not row.is_empty() else []
	if current.is_empty() or current.outfit != outfit or current.get("uniform", "") != uniform or current.get("profile",[]) != profile:
		var citizen_id := id + 8
		var citizen_style: Array = row[11] if not row.is_empty() and row[11] is Array and row[11].size() >= 7 else R.style(citizen_id)
		current = Appearance.decode(R.look(citizen_id) if row.is_empty() else int(row[10]), Fashion.dressed(citizen_style, outfit), game.palette, R.age(citizen_id) if row.is_empty() else int(row[12]))
		current.profile = profile
		Appearance.work_clothes(current, uniform)
		looks[id] = current
	return current

func detailed_person(game, id: int, pos: Vector3, yaw: float, walking: bool, speed: float, look: Dictionary, phase: float, far_professional:=false) -> bool:
	var guard_miss:bool=rig_trace!=null and not CharacterVisual.scenes.has(1)
	if guard_miss:rig_trace.begin("compatibility_resource_guard",id,false)
	var fallback_scene:=CharacterVisual.scene_for(1)
	if guard_miss:rig_trace.finish()
	if not fallback_scene:return false
	var item: Dictionary = modern.get(id, {})
	var from_retained:=false
	var had_item:=not item.is_empty() or retained.has(id)
	if item.is_empty() and retained.has(id):
		item = retained[id]
		retained.erase(id)
		if item.outfit == look.outfit and item.uniform == look.get("uniform", "") and item.get("profile",[]) == look.get("profile",[]):
			from_retained=true
			item.actor.process_mode = Node.PROCESS_MODE_INHERIT
			if item.get("prewarmed",false):
				prewarm_hits+=1
				item.erase("prewarmed")
			modern[id] = item
			if rig_trace:
				rig_trace.begin("retained_reactivated",id,true)
				rig_trace.finish()
		else:
			_discard(item)
			item = {}
	var created_at := 0
	var cost_at := 0
	var created_new:=false
	var previous_item:Dictionary={}
	if item.is_empty() or item.outfit != look.outfit or item.uniform != look.get("uniform", "") or item.get("profile",[]) != look.get("profile",[]):
		var retry_deferred:bool=rig_prefetch!=null and not item.is_empty() and age<float(item.get("retry_after",-1.0)) and is_same(item.get("failed_look"),look)
		if (retry_deferred or not _available_creation()) and not item.is_empty() and game.original_street_049.enabled():
			# Keep existing professional instance during a queued wardrobe
			# refresh for one tick; no old visual fallback for an active rig.
			professional_upgrade_pending+=1
		else:
			if not item.is_empty():
				if rig_prefetch and item.visual.professional_active:previous_item=item
				else:_discard(item)
				modern.erase(id)
			if not _available_creation():
				if create_budget>0:deferred_due_to_cost+=1
				return false # Same resident remains in existing batched representation.
			cost_at = _creation_start()
			created_at = Telemetry.span_start()
			created_new=true
			if rig_trace:rig_trace.begin("appearance_change" if had_item else "new_instance",id,false)
			item = _new_visual_item(game,look)
			modern[id] = item
	item.actor.position = pos
	item.actor.rotation.y = yaw
	item.actor.show()
	var previous: String = item.visual.explicit_motion
	if authoritative:
		var row: Array = live_rows.get(id,[])
		var pose := str(row[15]) if row.size()>15 else "idle"
		if pose == "sit" and id != talking:
			var slot := reserved_bench_slot(pos,id+8)
			item.actor.position = NpcPosture.park_seat(slot,pos.y)
			item.actor.rotation.y = NpcPosture.seat_heading(slot)
		NpcPosture.apply(item.actor,item.visual,pose,speed if walking else 0.0,age+(id+8)*0.37,id == talking)
	else:
		NpcPosture.apply(item.actor,item.visual,"idle",0.0,age,id==talking)
		item.visual.explicit_motion = "talk" if id == talking else ("walk" if walking else "idle")
		item.visual.explicit_speed = speed
	if item.visual.explicit_motion in ["walk","run"] and previous not in ["walk","run"]:
		item.visual.explicit_phase = fposmod(phase,TAU)/TAU
	if game.original_street_049.enabled():
		var quality:String=game.graphics_settings.mode
		var shadow:int=game.graphics_settings.values.shadows
		var distance:float=item.actor.global_position.distance_to(game.camera.global_position)
		# Camera-distance hysteresis for remote animation evaluation;
		# close rigs, conversations and interaction poses stay full rate.
		item.visual.remote_animation_lod = far_professional and distance >= (15.0 if item.visual.remote_animation_lod else 17.0)
		var target_level:int=2 if far_professional else Appearance.level(quality,distance,shadow)
		# Preserve the original near LOD hysteresis; all actual rig changes
		# now share the same two-per-30Hz-tick presentation budget.
		if not far_professional and item.visual.lod>=0 and target_level!=item.visual.lod:
			var biased:float=distance-.65 if target_level>item.visual.lod else distance+.65
			if Appearance.level(quality,biased,shadow)==item.visual.lod:target_level=item.visual.lod
		item.actor.set_meta("professional_far_049",far_professional)
		var requested_pack:bool=far_professional and CharacterVisual.Professional049.PackedCrowd.requested() and (item.visual.professional_active or item.visual.professional_failure_key.is_empty()) and CharacterVisual.Professional049.supports(look)
		var needs_refresh:bool=item.visual.lod!=target_level or item.visual.graphics_key!=str(shadow) or item.visual.model==null or item.visual.packed_requested!=requested_pack
		if needs_refresh:
			if created_new or _available_creation():
				if not created_new:
					cost_at=_creation_start()
					created_at=Telemetry.span_start()
					if rig_trace:rig_trace.begin("retained_refresh" if from_retained else "existing_refresh",id,from_retained)
				var before_id:int=item.visual.model.get_instance_id() if is_instance_valid(item.visual.model) else 0
				item.visual.override_level=target_level
				var rt:=RigTrace.start()
				item.visual.refresh_now()
				RigTrace.end(&"refresh_now",rt)
				if is_instance_valid(item.visual.model) and item.visual.model.get_instance_id()!=before_id:professional_rebuilds+=1
			else:
				professional_upgrade_pending+=1
				if create_budget>0:deferred_due_to_cost+=1
	elif item.visual.lod<0:item.visual.refresh_now()

	if not previous_item.is_empty():
		if item.visual.professional_active and item.visual.has_modern_model():_discard(previous_item)
		else:
			_discard(item)
			item=previous_item
			item.failed_look=look
			item.retry_after=age+1.0
			if rig_trace:RigTrace.current["replacement_failed"]=true
			item.actor.position=pos;item.actor.rotation.y=yaw
			modern[id]=item
	if game.original_street_049.enabled() and item.visual.has_modern_model() and item.visual.professional_active:
		professional_visible+=1
	Telemetry.span_end(&"npc_visual_create", created_at)
	_creation_done(cost_at)
	if rig_trace and (created_new or cost_at>0):rig_trace.finish()
	return item.visual.has_modern_model()

## The light batch keeps the same rest mesh as the rig. Collapse import skin
## weights to four limb channels; no skeleton or animation nodes in the batch.
static func limb_channel(name: String) -> int:
	var left := name.ends_with(".L")
	if not left and not name.ends_with(".R"): return -1
	if name.begins_with("thigh.") or name.begins_with("shin.") or name.begins_with("foot."):
		return 0 if left else 1
	if name.begins_with("upper_arm.") or name.begins_with("forearm.") or name.begins_with("hand."):
		return 2 if left else 3
	return -1

static func limb_channels_for(skin: Skin, skeleton: Skeleton3D) -> PackedInt32Array:
	var channels := PackedInt32Array()
	channels.resize(skin.get_bind_count())
	for i in channels.size():
		var name := String(skin.get_bind_name(i))
		var bone := skin.get_bind_bone(i)
		if name.is_empty() and bone >= 0 and bone < skeleton.get_bone_count():
			name = skeleton.get_bone_name(bone)
		channels[i] = limb_channel(name)
	return channels

static func pack_limb_weights(arrays: Array, vertex_count: int, channels: PackedInt32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(vertex_count * 4)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if bones.size() != weights.size() or vertex_count == 0: return result
	var slots := int(float(bones.size()) / vertex_count)
	for i in vertex_count:
		for slot in slots:
			var k := i * slots + slot
			var bone := bones[k]
			if bone < 0 or bone >= channels.size(): continue
			var target := channels[bone]
			if target >= 0: result[4 * i + target] += weights[k]
	return result

static func stripped_surface(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, weights: PackedFloat32Array, colors := PackedColorArray()) -> ArrayMesh:
	var trimmed := []
	trimmed.resize(Mesh.ARRAY_MAX)
	trimmed[Mesh.ARRAY_VERTEX] = vertices
	trimmed[Mesh.ARRAY_NORMAL] = normals
	trimmed[Mesh.ARRAY_INDEX] = indices
	trimmed[Mesh.ARRAY_CUSTOM0] = weights
	if not colors.is_empty(): trimmed[Mesh.ARRAY_COLOR] = colors
	var output := ArrayMesh.new()
	output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, trimmed, [], {}, LIMB_WEIGHTS_FORMAT)
	return output
static func build_lane_geometry(packed: PackedScene) -> Dictionary:
	if not packed: return {}
	var scene := packed.instantiate()
	if not scene is Node3D:
		scene.free()
		return {}
	var source := scene as Node3D
	var children := source.find_children("*", "MeshInstance3D", true, false)
	if children.size() != 1:
		source.free()
		return {}
	var visual := children[0] as MeshInstance3D
	var skeleton := visual.get_node_or_null(visual.skeleton) as Skeleton3D
	if not visual.mesh or not visual.skin or not skeleton:
		source.free()
		return {}
	var model_transform := Transform3D.IDENTITY
	var n: Node3D = visual
	while n != source:
		model_transform = n.transform * model_transform
		n = n.get_parent() as Node3D
		if not n:
			source.free()
			return {}
	var result := {}
	var channels := limb_channels_for(visual.skin, skeleton)
	var fixed_vertices := PackedVector3Array()
	var fixed_normals := PackedVector3Array()
	var fixed_indices := PackedInt32Array()
	var fixed_weights := PackedFloat32Array()
	var fixed_colors := PackedColorArray()
	for i in visual.mesh.get_surface_count():
		var material := visual.mesh.surface_get_material(i) as StandardMaterial3D
		if not material: continue
		var arrays := visual.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty() or vertices.size() != normals.size(): continue
		var weights := pack_limb_weights(arrays, vertices.size(), channels)
		for j in vertices.size():
			vertices[j] = model_transform * vertices[j]
			normals[j] = (model_transform.basis * normals[j]).normalized()
		if CharacterVisual.TINTS.has(material.resource_name):
			result[CharacterVisual.TINTS[material.resource_name]] = stripped_surface(vertices, normals, indices, weights)
		else:
			for j in indices: fixed_indices.append(fixed_vertices.size() + j)
			for j in vertices.size(): fixed_colors.append(material.albedo_color.srgb_to_linear())
			fixed_vertices.append_array(vertices)
			fixed_normals.append_array(normals)
			fixed_weights.append_array(weights)
	source.free()
	for key in CharacterVisual.TINTS.values():
		if not result.has(key): return {}
	if not fixed_vertices.is_empty():
		result["fixed"] = stripped_surface(fixed_vertices, fixed_normals, fixed_indices, fixed_weights, fixed_colors)
	return result

func make_batch(model: Mesh, capacity: int, mat: Material, gait := false) -> MultiMesh:
	var render := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = gait
	batch.mesh = model
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	render.multimesh = batch
	render.material_override = mat
	render.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(render)
	return batch

func build_batches():
	if lane_geometry.is_empty():
		lane_geometry = build_lane_geometry(CharacterVisual.scene_for(2))
	if lane_geometry.is_empty(): return
	var mat := ShaderMaterial.new()
	mat.shader = WalkShader
	for key in lane_geometry:
		var batch := make_batch(lane_geometry[key], LIMIT, mat, true)
		if key == "fixed":
			for i in LIMIT: batch.set_instance_color(i, Color.WHITE)
		lanes[key] = batch
	var detail := SphereMesh.new()
	detail.radial_segments = 7
	detail.rings = 3
	var accessory_mat := StandardMaterial3D.new()
	accessory_mat.vertex_color_use_as_albedo = true
	accessory_mat.roughness = 0.9
	accessories = make_batch(detail, LIMIT * ACCESSORIES_PER_PERSON, accessory_mat)

func build_emergency_mesh():
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 5
	sphere.height = 2.0
	sphere.radius = 0.5
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = sphere
	mesh.instance_count = LIMIT * PARTS
	mesh.visible_instance_count = 0
	node.multimesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	node.material_override = mat

func init_visuals(game: Node3D):
	node = MultiMeshInstance3D.new()
	node.set_meta("mobile", true)
	game.add_child(node)
	build_batches()
	if lanes.is_empty(): build_emergency_mesh()

func init(game):
	if not ready:
		init_visuals(game)
		ready = true
	if legacy_circuits_ready: return
	legacy_circuits_ready = true
	var roads = game.roads
	for line in LINES:
		var points = []
		for j in range(1, line.size(), 2):
			var cell = roads.nearest(Vector2(line[j], line[j + 1]))
			if not points.is_empty():
				var path = roads.grid.get_id_path(points.back(), cell)
				for u in range(1, path.size()): points.append(path[u])
			else: points.append(cell)
		var pts = PackedVector3Array()
		for cell in points: pts.append(roads.point(cell))
		var length = pts.size() - 1
		if length < 2: continue
		for j in range(line[0]):
			var id = circuits.size()
			var offset = fmod(float(j) / line[0] + 0.037 * line[1] + 0.217, 1.0)
			var speed = 1.07 + fmod(absf(line[1] * 0.277 + line[2] * 0.125), 0.54)
			circuits.append([pts, length, offset * length * 2, speed, id, j % 3 != 2])
	ready = true

func position(c, t):
	if authoritative:
		var sample := Routes.motion(live_rows[c[4]],(t-live_at)*live_rate)
		var pt: Vector2 = sample[0]
		return Vector3(pt.x,Roads.floor_y(pt.y,pt.x),pt.y)
	if known.get(c[4]) != null: return known[c[4]]
	t -= delays.get(c[4], 0.0)
	var d = pingpong(c[2] + t * 4 * c[3], float(c[1]))
	var index = mini(int(d), c[1] - 1)
	return c[0][index].lerp(c[0][index + 1], d - index)

static func closer(a, b): return a[0] < b[0]
var fashion = []
func tick(game, dt, focus):
	fashion = game.latest.get("fashion", [])
	if not game.running:
		if ready: node.hide()
		for item in modern.values(): _discard(item)
		for item in retained.values(): _discard(item)
		modern.clear()
		retained.clear()
		prewarm_candidates.clear()
		prewarm_failed.clear()
		prewarm_count=0
		prewarm_hits=0
		looks.clear()
		uniforms.clear()
		uniform_minute = -1
		live_snapshot = null
		local_avoidance.clear()
		live_heading.clear()
		named_rows.clear()
		named_displaced.clear()
		live_rows.clear()
		live_entries.clear()
		visible_positions.clear()
		visible_ids.clear()
		batched_person_count = 0
		active_pose_count = 0
		professional_pending=0
		professional_visible=0
		count = 0
		return
	var mode: bool = game.latest.get("npc_047") is Dictionary
	if mode != authoritative:
		authoritative = mode
		local_avoidance.clear()
		live_heading.clear()
		named_rows.clear()
		named_displaced.clear()
		nearby.clear()
		prewarm_candidates.clear()
		prewarm_failed.clear()
		live_snapshot = null
		uniform_minute = -1
		refresh = 0.0
	if authoritative:
		if not ready:
			init_visuals(game)
			ready = true
		live_rate = 3.0 if game.latest.get("fast",false) else 1.0
		update_live(game.latest.npc_047)
	else:
		init(game)
		update_known(game)
	node.show()
	var world_minute := int(game.latest.get("minutes", 480))
	if not authoritative and world_minute != uniform_minute:
		uniform_minute = world_minute
		uniforms.clear()
		for id in known:
			if known[id] == null: continue
			var citizen_id: int = id + 8
			var role := R.work_uniform(citizen_id, R.status(game.me, citizen_id, world_minute))
			if not role.is_empty(): uniforms[id] = role
	if rig_prefetch and not rig_prefetch.pending.is_empty():rig_prefetch.poll()
	age += dt
	if talking >= 0: delays[talking] = delays.get(talking, 0.0) + dt
	pose_delay -= dt
	refresh -= dt
	var minutes = int(game.latest.get("minutes", 480)) % 1440
	var dark = minutes < 360 or minutes >= 1320
	if pose_delay > 0 and last.distance_squared_to(focus) < 9 and dark == night: return
	pose_delay = 1.0 / 30.0
	create_budget = 2
	create_spent_usec=0
	for id in retained.keys():
		if retained[id].expires <= age:
			_discard(retained[id])
			retained.erase(id)
	if refresh <= 0 or last.distance_squared_to(focus) > 9 or night != dark:
		night = dark
		last = focus
		refresh = 0.22
		nearby.clear()
		prewarm_candidates.clear()
		var should_prewarm:bool=authoritative and prewarm_requested() and game.original_street_049.enabled()
		var center = Vector3(focus.x, 0, focus.z)
		var predicted_id:=-1
		var closest_prediction:=INF
		for c in live_entries if authoritative else circuits:
			if not authoritative and known.has(c[4]) and known[c[4]] == null: continue
			if not authoritative and not known.has(c[4]) and night and not c[5] and c[4] != talking: continue
			var dist = center.distance_squared_to(position(c, age))
			if dist < 625: nearby.append([dist, c])
			elif should_prewarm and dist<PREWARM_RADIUS_SQ:prewarm_candidates.append([dist,c])
			elif rig_prefetch and should_prewarm and age>2.0 and dist>=PREWARM_RADIUS_SQ and dist<45.0*45.0 and dist<closest_prediction and not rig_prefetch.covered.has(c[4]) and not game.cottages.resting.has(c[4]+8):
				predicted_id=c[4];closest_prediction=dist
		# Predict only outside the original prewarm radius; never delay a visible actor.
		if predicted_id>=0:
			var outfit:=int(fashion[predicted_id+8]) if predicted_id+8<fashion.size() else 0
			var predicted:=citizen_look(game,predicted_id,outfit)
			if CharacterVisual.Professional049.supports(predicted):
				if rig_prefetch.ready(predicted):rig_prefetch.covered[predicted_id]=true
		nearby.sort_custom(closer)
		if should_prewarm:
			prewarm_candidates.sort_custom(closer)
			for entry in prewarm_candidates:
				var id:int=entry[1][4]
				if retained.has(id) and retained[id].get("prewarmed",false):retained[id].expires=age+PREWARM_SECONDS
	var distant_budget: int = game.graphics_settings.values.crowd
	var distant_count := 0
	var detailed := {}
	var near_detailed_count:=0
	var budget := 4 if game.graphics_settings.mode in ["minimum", "low"] else (8 if game.graphics_settings.mode in ["high", "ultra", "extreme"] else 6)
	var hero = game.people.get(game.me.get("id", -1))
	cursor = 0
	lane_count = 0
	professional_pending=0
	professional_visible=0
	professional_rebuilds=0
	professional_upgrade_pending=0
	accessory_count = 0
	visible_positions.clear()
	visible_ids.clear()
	batched_person_count = 0
	active_pose_count = 0
	crossing.clear()
	var adjusted := {}
	var motion_now := {}
	var present_heading := {}
	if authoritative:
		var samples := []
		if hero: samples.append([-1,Vector2(hero.position.x,hero.position.z),Vector2.ZERO,true])
		for entry in nearby:
			var id: int = entry[1][4]
			if not live_rows.has(id) or (game.cottages.resting.has(id+8) and id != talking): continue
			var row: Array = live_rows[id]
			var motion := Routes.motion(row,(age-live_at)*live_rate)
			motion_now[id] = motion
			var anchor: Vector2 = motion[0]
			var fixed: bool = id == talking or fixed_row(row)
			if id == talking: anchor = Vector2(spot.x,spot.z)
			samples.append([id,anchor,Vector2(motion[1])*live_rate,fixed])
		var focal := Vector2(focus.x,focus.z)
		for i: int in named_rows:
			var row: Array = named_rows[i]
			var motion := Routes.motion(row,(age-live_at)*live_rate)
			var anchor: Vector2 = motion[0]
			var chatting: bool = talking == -i-1
			if chatting: anchor = Vector2(spot.x,spot.z)
			if anchor.distance_squared_to(focal) > 625.0: continue
			samples.append([NAMED_OFFSET-i,anchor,Vector2(motion[1])*live_rate,chatting or fixed_row(row)])
		adjusted = local_avoidance.solve(samples,game.roads.grid,maxf(dt,1.0/30.0))
		named_displaced.clear()
		for i: int in named_rows:
			if adjusted.has(NAMED_OFFSET-i): named_displaced[i] = adjusted[NAMED_OFFSET-i]
	for entry in nearby:
		var c = entry[1]
		if game.cottages.resting.has(c[4] + 8) and c[4] != talking: continue
		var pos: Vector3
		var speed: float
		var yaw: float
		if authoritative:
			if not motion_now.has(c[4]): continue
			var motion: Array = motion_now[c[4]]
			var pt: Vector2 = adjusted[c[4]]
			pos = Vector3(pt.x,Roads.floor_y(pt.y,pt.x),pt.y)
			var velocity: Vector2 = motion[1]
			speed = velocity.length()*live_rate
			var old_head: float = live_heading.get(c[4],0.0)
			var aim := live_target_heading(live_rows[c[4]],velocity,old_head)
			yaw = rotate_toward(old_head,aim,maxf(dt,1.0/30.0)*8.0) if live_heading.has(c[4]) else aim
			present_heading[c[4]] = yaw
		else:
			pos = position(c,age)
			var front: Vector3 = position(c,age + 0.14) - pos
			speed = front.length() / 0.14
			yaw = atan2(front.x,front.z)
			if front.is_zero_approx(): front = Vector3.FORWARD
			var offset := Vector3(front.z,0,-front.x).normalized()*0.21
			if hero:
				var delta: Vector3 = hero.position-pos
				var lane := offset.normalized()
				var side := delta.dot(lane)
				if absf(side) < 1.0:
					var gap := smoothstep(0.0,1.6,1.6-absf(delta.dot(front.normalized())))
					offset = offset.lerp(lane*(side+(0.9 if side < 0.21 else -0.9)),gap)
			var cell := Vector2i(roundi((pos.x+offset.x)*4),roundi((pos.z+offset.z)*4))
			if game.roads.grid.region.has_point(cell) and not game.roads.grid.is_point_solid(cell): pos += offset
		if c[4] == talking:
			pos = spot
			if hero:
				var dir = hero.position - pos
				yaw = atan2(dir.x, dir.z)
		if pos.z >= 6.3 and pos.z <= 11.3 or absf(pos.z + 23.5) < 2.25: crossing.append(pos)
		if visible_positions.size() >= LIMIT: continue
		if c[4] != talking and pos.distance_squared_to(focus) > 100.0:
			if distant_count >= distant_budget: continue
			distant_count += 1
		visible_positions.append(pos)
		visible_ids.append(c[4])
		var walking: bool = c[4] != talking and (authoritative or not known.has(c[4])) and speed > 0.1
		var phase: float = TAU * (age * c[3] / STRIDE_LENGTH + fposmod(c[4] * 0.618034, 1.0))
		var outfit := int(fashion[c[4] + 8]) if c[4] + 8 < fashion.size() else 0
		var look := citizen_look(game, c[4], outfit)
		var range_sq := 55.0 if modern.has(c[4]) else 38.0
		var near:bool=c[4]==talking or (near_detailed_count<budget and pos.distance_squared_to(focus)<range_sq)
		if near:near_detailed_count+=1
		if near or game.original_street_049.enabled():
			detailed[c[4]] = true
			# First prove full visual coverage on the EXISTING visible
			# population, with original professional LOD for far residents.
			# Keep the existing 2-rigs-per-tick budget; any not-yet-created
			# resident remains visible in the previous lane temporarily.
			if detailed_person(game,c[4],pos,yaw,walking,speed,look,phase,not near):
				active_pose_count += 1
				# Polling a seated NPC references the same anchor shown by its rig.
				if authoritative: visible_positions[-1] = modern[c[4]].actor.position
				continue
		if game.original_street_049.enabled():professional_pending+=1
		if walking: active_pose_count += 1
		draw_person(pos, yaw, c[4], phase, look, minf(speed, 1.65) / 1.65 if walking else 0.0)
	for id in modern.keys():
		if id not in detailed:
			_retain(id,modern[id])
			modern.erase(id)
	live_heading = present_heading
	finish_visuals()
	count = visible_positions.size()
	visual_sequence+=1
	_prewarm(game,focus)

func finish_visuals():
	if lanes.is_empty():
		mesh.visible_instance_count = cursor
		return
	for batch in lanes.values(): batch.visible_instance_count = lane_count
	accessories.visible_instance_count = accessory_count

func draw_accessory(pose: Transform3D, point: Vector3, dims: Vector3, color: Color):
	accessories.set_instance_transform(accessory_count, pose * Transform3D(Basis.from_scale(dims), point))
	accessories.set_instance_color(accessory_count, color.srgb_to_linear())
	accessory_count += 1

static func gait_instance(phase: float, pace: float) -> Color:
	return Color(sin(phase) * 0.5 + 0.5, cos(phase) * 0.5 + 0.5, clampf(pace, 0.0, 1.0), 0.0)

func draw_lane_person(pos: Vector3, yaw: float, _id: int, phase: float, look: Dictionary, pace: float):
	var gait := gait_instance(phase, pace)
	var proportions: Vector3 = look.scale * Appearance.body_scale(look.style)
	var pose := Transform3D(Basis(Vector3.UP, yaw).scaled_local(proportions), pos)
	for key in lanes:
		var batch: MultiMesh = lanes[key]
		batch.set_instance_transform(lane_count, pose)
		batch.set_instance_custom_data(lane_count, gait)
		if key != "fixed": batch.set_instance_color(lane_count, Color(look[key]).srgb_to_linear())
	lane_count += 1
	var uniform := str(look.get("uniform", ""))
	if not uniform.is_empty():
		var point := Vector3(0, 1.16, 0.14)
		var size := Vector3(0.21, 0.28, 0.047)
		if uniform == "courier":
			point.z = -0.165
			size = Vector3(0.30, 0.33, 0.14)
		draw_accessory(pose, point, size, Color("324f52"))
	if look.hat != 0:
		var color: Color = look.hat_color
		draw_accessory(pose, Vector3(0, 1.747, -0.023), Vector3(0.238, 0.126, 0.234), color)
		if look.hat == 2:
			draw_accessory(pose, Vector3(0, 1.815, -0.033), Vector3.ONE * 0.05, color.lightened(0.22))
		elif look.hat == 1:
			draw_accessory(pose, Vector3(0, 1.724, 0.08), Vector3(0.231, 0.028, 0.174), color.darkened(0.16))
		else:
			draw_accessory(pose, Vector3(0, 1.724, -0.022), Vector3(0.319, 0.028, 0.31), color.darkened(0.16))
	elif look.hair_shape == 1:
		for side in [-1, 1]:
			draw_accessory(pose, Vector3(side * 0.092, 1.609, -0.035), Vector3(0.076, 0.225, 0.164), look.hair)
	elif look.hair_shape == 2:
		draw_accessory(pose, Vector3(0, 1.75, -0.137), Vector3(0.118, 0.112, 0.106), look.hair)


func part(loc, dims, tint, angle = 0.0):
	mesh.set_instance_transform(cursor, root_pose * Transform3D(Basis(Vector3.RIGHT, angle).scaled_local(dims), loc))
	mesh.set_instance_color(cursor, Color(tint).srgb_to_linear())
	cursor += 1

func draw_person(pos, yaw, id, t, look, pace = 1.0):
	batched_person_count += 1
	if not lanes.is_empty():
		draw_lane_person(pos, yaw, id, t, look, pace)
		return
	var step = sin(t) * pace
	var scale_factor = 0.91 + (id * 7 % 13) * 0.012
	root_pose = Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(scale_factor, scale_factor, scale_factor)), pos + Vector3.UP * (0.025 * absf(step)))
	var shirt = look.top
	var skin = look.skin
	var hair = look.hair
	var pants = look.pants
	var shoes = look.shoes
	for side in [-1, 1]:
		var swing = step * side * 0.51
		var hip = Vector3(side * 0.13, 0.68, 0)
		var knee = hip + Vector3(0, - 0.32, 0).rotated(Vector3.RIGHT, swing)
		var bend = swing + maxf(0, side * cos(t)) * 0.5 * pace
		var foot = knee + Vector3(0, - 0.29, 0).rotated(Vector3.RIGHT, bend)
		part((hip + knee) * 0.5, Vector3(0.24, 0.235, 0.27), pants, swing)
		part((knee + foot) * 0.5, Vector3(0.2, 0.207, 0.23), pants, bend)
		part(foot + Vector3(0, 0, 0.06), Vector3(0.24, 0.09, 0.39), shoes, bend * 0.45)
		var arm = Vector3(side * 0.32, 1.25, 0)
		part(arm + Vector3(0, - 0.22, 0).rotated(Vector3.RIGHT, - swing), Vector3(0.21, 0.31, 0.25), shirt, - swing)
		part(arm + Vector3(0, - 0.53, 0).rotated(Vector3.RIGHT, - swing), Vector3(0.16, 0.11, 0.17), skin)
	part(Vector3(0, 0.96, 0), Vector3(0.66, 0.46, 0.46), shirt)
	part(Vector3(0, 1.51, 0), Vector3(0.51, 0.28, 0.49), skin)
	part(Vector3(0, 1.73, - 0.04), Vector3(0.56, 0.17, 0.53), hair)
	part(Vector3(0, 1.56, - 0.15), Vector3(0.54, 0.39 if look.hair_shape == 1 else 0.23, 0.32), hair)
	if look.hair_shape == 2 and look.hat == 0:
		part(Vector3(0, 1.76, -0.3), Vector3.ONE * 0.24, hair)
	for side in [-1, 1]:
		part(Vector3(0.105 * side, 1.54, 0.226), Vector3(0.052, 0.032, 0.04), "302330")
	part(Vector3(0, 1.42, 0.23), Vector3(0.11, 0.016, 0.035), "a45e50")
	var hat = look.hat
	if hat:
		var col = look.hat_color
		part(Vector3(0, 1.84, 0), Vector3(0.6, 0.18, 0.59), col)
		if hat == 1: part(Vector3(0, 1.78, 0.23), Vector3(0.57, 0.04, 0.54), col)
		if hat == 2: part(Vector3(0, 2.03, 0), Vector3(0.16, 0.09, 0.16), "fff0d7")
		if hat == 3: part(Vector3(0, 1.79, 0), Vector3(0.84, 0.06, 0.84), col)
	if id % 4 == 1: part(Vector3(0, 1.04, - 0.25), Vector3(0.53, 0.34, 0.29), "85573a")
	if id % 4 == 2: part(Vector3(0, 1.23, 0), Vector3(0.54, 0.12, 0.5), "ffcc72")
