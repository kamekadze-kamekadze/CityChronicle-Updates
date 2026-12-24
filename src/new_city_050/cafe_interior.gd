extends Node3D
## Interior adapter for the original 0.4.8.3 café. Same metric coordinates
## as the outdoor building; the real street remains visible through glazing.
## No second camera, viewport, world simulation, save file or fake backdrop.
signal entered
signal exited
const Plan = preload("res://new_city_050/district_plan.gd")
const Arch = preload("res://benchmark/architecture_483.gd")
const MODEL := "res://benchmark/architecture483_assets/cafe.glb"
const FLOOR_Y := 0.23
const PREPARE_RADIUS := 21.0
const RELEASE_RADIUS := 31.0
const ROOM_LAYER := 2
# Only spatial-frequency maps actually used by the authored café model.
const FAMILIES := ["stone","oak","brick","plaster","boucle"]
enum State {COLD, READING, DRESSING, READY, INSIDE, FAILED}
var state := State.COLD
var _assets: Dictionary = {}
var _paths: Array[String] = []
var _request := ""
var _error := ""
var _room: Node3D
var _meshes: Array[Node] = []
var _mesh_i := 0
var _shared := {}
var _prepared := 0
var _released := 0
var _max_prepare_us := 0
var _transitions := 0

func doorway() -> Vector3:
	return Plan.anchors().cafe

func ready_for_entry() -> bool:
	return state==State.READY or state==State.INSIDE

func _map_paths(family: String) -> Array[String]:
	var dir: String = Arch.PRIOR_TEXTURES if family=="boucle" else Arch.LEGACY_MAPS
	return [dir+"%s_base_%d.jpg"%[family,Arch.DETAIL_SIZES[family]],dir+family+"_normal.png",dir+family+"_rough.jpg"]

func _begin() -> void:
	state=State.READING
	_paths.clear()
	_paths.append(MODEL)
	for family: String in FAMILIES:
		_paths.append_array(_map_paths(family))

func _release() -> void:
	if is_instance_valid(_room): _room.free()
	_room=null
	_shared.clear()
	_assets.clear()
	_meshes.clear()
	_mesh_i=0
	_paths.clear()
	_request=""
	_released+=1
	state=State.COLD

func _fail(reason: String) -> void:
	_release()
	state=State.FAILED
	_error=reason
	push_error(reason)

func _finish_io() -> void:
	var packed := _assets[MODEL] as PackedScene
	if packed==null:
		_fail("Café resource is not a PackedScene: "+MODEL)
		return
	_room=packed.instantiate() as Node3D
	if _room==null:
		_fail("Café resource has no Node3D root")
		return
	_room.name="LipaInterior"
	_room.position=Plan.CAFE
	_room.visible=false
	add_child(_room)
	_meshes=_room.find_children("*","MeshInstance3D",true,false)
	if _meshes.is_empty():
		_fail("Café loaded without mesh instances")
		return
	state=State.DRESSING

func _dress_mesh(mi: MeshInstance3D) -> void:
	mi.layers=ROOM_LAYER
	if mi.mesh==null: return
	for i in mi.mesh.get_surface_count():
		var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
		if base==null: continue
		var family: String = Arch.TEXTURED.get(base.resource_name,"")
		if not family in FAMILIES: continue
		var key := base.get_instance_id()
		if not _shared.has(key):
			var m := base.duplicate() as StandardMaterial3D
			var maps := _map_paths(family)
			m.albedo_texture=_assets[maps[0]]
			m.normal_enabled=true
			m.normal_scale=0.47 if family=="boucle" else 1.0
			m.normal_texture=_assets[maps[1]]
			m.roughness_texture=_assets[maps[2]]
			m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			_shared[key]=m
		mi.set_surface_override_material(i,_shared[key])

func _fixtures() -> void:
	# Original 483 cafe fixture positions/photometry. Exterior sconces
	# belong to the street; no second set of real lamps is activated.
	for x in [-3.58,-1.73,0.02,1.83,3.62]:
		var lamp := OmniLight3D.new()
		lamp.position=Vector3(x,2.24,1.3)
		lamp.light_color=Color("ffd3a2")
		lamp.omni_range=4.85
		lamp.light_energy=0.8
		lamp.omni_attenuation=1.35
		lamp.light_size=0.17
		_room.add_child(lamp)
	var lettering:=Label3D.new()
	lettering.text="СВЕЖАЯ ОБЖАРКА"
	lettering.position=Vector3(-1.2,2.95,-3.997)
	lettering.font_size=49
	lettering.pixel_size=0.0045
	lettering.outline_size=0
	lettering.modulate=Color("542c1e")
	lettering.shaded=true
	_room.add_child(lettering)

func preload_near(player: Vector3) -> void:
	if state==State.INSIDE or state==State.FAILED: return
	var dist := player.distance_to(Plan.CAFE)
	if state==State.COLD:
		if dist>PREPARE_RADIUS: return
		_begin()
	if state==State.READY and dist<=RELEASE_RADIUS: return
	var begin:=Time.get_ticks_usec()
	if not _request.is_empty():
		var status := ResourceLoader.load_threaded_get_status(_request)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		if status!=ResourceLoader.THREAD_LOAD_LOADED:
			_fail("Café resource could not load: "+_request)
			return
		# Never wait on a thread from the main thread.
		_assets[_request]=ResourceLoader.load_threaded_get(_request)
		_request=""
	if dist>RELEASE_RADIUS:
		_release()
		return
	if state==State.READING:
		if _paths.is_empty():
			_finish_io()
		else:
			_request=_paths.pop_front()
			if ResourceLoader.load_threaded_request(_request)!=OK:
				_fail("Café resource request rejected: "+_request)
	elif state==State.DRESSING:
		var first_idx:=_mesh_i
		var end_idx:=mini(first_idx+4,_meshes.size())
		while _mesh_i<end_idx and (_mesh_i==first_idx or Time.get_ticks_usec()-begin<900):
			_dress_mesh(_meshes[_mesh_i] as MeshInstance3D)
			_mesh_i+=1
		if _mesh_i==_meshes.size():
			_fixtures()
			_meshes.clear()
			_shared.clear()
			_assets.clear()
			_prepared+=1
			state=State.READY
	_max_prepare_us=maxi(_max_prepare_us,Time.get_ticks_usec()-begin)

func enter() -> Vector3:
	if not ready_for_entry(): return doorway()
	if state!=State.INSIDE:
		state=State.INSIDE
		entered.emit() # Hide the overlapping exterior shell before showing room.
		_room.visible=true
		_transitions+=1
	return Plan.CAFE+Vector3(0.83,FLOOR_Y,3.0)

func exit_to_street() -> Vector3:
	if state==State.INSIDE:
		_room.visible=false
		state=State.READY
		exited.emit()
		_transitions+=1
	return doorway()

func contains_walk_point(pos: Vector3) -> bool:
	var v:=Vector2(pos.x-Plan.CAFE.x,pos.z-Plan.CAFE.z)
	# Room envelope with player-radius clearance and customer side of bar.
	if not Rect2(-4.52,-0.21,8.94,3.96).has_point(v): return false
	for center: Vector2 in [Vector2(3.25,0.17),Vector2(3.42,2.19),Vector2(-3.15,2.18)]:
		if absf(v.x-center.x)<1.31 and absf(v.y-center.y)<0.70: return false
	return true

func stats() -> Dictionary:
	return {"state":State.keys()[state],"prepared":_prepared,"released":_released,
		"active":state==State.INSIDE,"preparing":state==State.READING or state==State.DRESSING,
		"transitions":_transitions,"max_prepare_work_us":_max_prepare_us,"error":_error}
