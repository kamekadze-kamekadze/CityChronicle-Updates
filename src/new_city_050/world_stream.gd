extends Node3D
## Private district visual residency. Persistent city/NPC/physics data are NOT
## children of these cells. Cell meshes are authored in district coordinates.
const CAFE_CELL := "2:1" # placement contract with district_plan / café exterior
const FULL := 0
const OUTLINE := 1
const UNLOADED := 2
const HALF_CELL := 12.0
const NEAR_IN := 17.0
const NEAR_OUT := 23.0
const MEDIUM_IN := 47.0
const MEDIUM_OUT := 54.0
const MAX_CELLS := 26
const PRELOAD_SECONDS := 0.85
const MAX_LEAD := 8.0
const INTERIOR_LEASE_S := 8.0
const EVENT_CAP := 256
var _candidate := false
var _lease_remaining := 0.0
var _retier_count := 0
var _replan_count := 0
var _lease_hits := 0
var _events: Array[Dictionary] = []
var _event_seq := 0
var _dropped_events := 0
var _max_build_us := 0
var _max_attach_us := 0
var _max_retire_us := 0

var _art
var _centers := {}
var _resident := {} # id -> {level, node}; exactly one attached root per id
var _horizon: Node3D
var _far := {} # cell id -> Array[Node3D]; distant landmarks only
var _desired := {}
var _jobs: Array[Dictionary] = []
var _cursor := 0
var _inside := false
var _dirty := true
var _last_focus := Vector3.INF
var _last_lead := Vector3.ZERO
var _built := 0
var _evicted := 0
var _failed := 0
var _peak := 0
var _last_work_us := 0
var _max_work_us := 0

func configure(art, centers: Dictionary, candidate: bool=false) -> void:
	_candidate=candidate
	for id in _resident.keys():
		_remove(str(id))
	if is_instance_valid(_horizon): _horizon.free()
	_far.clear()
	_art = art
	if _art!=null and _art.has_method("set_landmark_finish_reuse"):
		_art.set_landmark_finish_reuse(candidate)
	_centers = centers.duplicate()
	if _art!=null and _art.has_method("build_horizon"):
		_horizon=_art.build_horizon()
		if is_instance_valid(_horizon):
			add_child(_horizon)
			for part in _horizon.find_children("*","Node3D",true,false):
				if not part.has_meta("far_cell_050"): continue
				var id: String = str(part.get_meta("far_cell_050"))
				if not _far.has(id): _far[id]=[]
				_far[id].append(part)
				_sync_far(id)
	_jobs.clear()
	_cursor = 0
	_dirty = true

func _distance(p: Vector3, c: Vector3) -> float:
	# Minimum distance to the 24 m square, not its centre: protects edges.
	return Vector2(maxf(0.0,absf(p.x-c.x)-HALF_CELL),maxf(0.0,absf(p.z-c.z)-HALF_CELL)).length()

func _in_window_region(center: Vector3) -> bool:
	# Café glazing faces +Z. Keep immediate surroundings and a wedge across
	# the actual avenue. No SubViewport, no miniature/duplicate city.
	var delta := center - Vector3(-18,0,-12)
	return delta.z >= -HALF_CELL and delta.z <= 60.0 and absf(delta.x) <= 22.0 + maxf(delta.z,0.0)*0.65

func _replan(focus: Vector3, lead: Vector3) -> void:
	_replan_count+=1
	_last_focus = focus
	_last_lead = lead
	_dirty = false
	_desired.clear()
	_jobs.clear()
	_cursor = 0
	var candidates: Array[Dictionary] = []
	for id in _centers:
		var c: Vector3 = _centers[id]
		var old := int(_resident[id].level) if _resident.has(id) else UNLOADED
		var actual := _distance(focus,c)
		var anticipated := minf(actual,_distance(focus+lead,c))
		if _inside and not _in_window_region(c):
			continue
		var level := UNLOADED
		if anticipated <= NEAR_IN or (old==FULL and actual<=NEAR_OUT):
			level = FULL
		elif anticipated <= MEDIUM_IN or (old!=UNLOADED and actual<=MEDIUM_OUT):
			level = OUTLINE
		if level!=UNLOADED:
			candidates.append({"id":id,"level":level,"distance":anticipated,"center_distance":c.distance_squared_to(focus)})
	candidates.sort_custom(func(a,b):
		if a.level!=b.level: return a.level<b.level
		if a.distance!=b.distance: return a.distance<b.distance
		if a.center_distance!=b.center_distance: return a.center_distance<b.center_distance
		return a.id<b.id)
	for i in mini(candidates.size(),MAX_CELLS):
		var item := candidates[i]
		_desired[item.id] = item.level
	# A brief café visit masks exterior geometry immediately. Preserve only
	# already resident roots, under the identical capacity cap, for 8 seconds.
	# No hidden near root is newly created by this lease.
	if _candidate and _inside and _lease_remaining>0.0:
		for id in _resident:
			if _desired.size()>=MAX_CELLS:break
			if _desired.has(id) or _in_window_region(_centers[id]):continue
			_desired[id]=int(_resident[id].level)
			_lease_hits+=1
	# An unloaded/stale cell can't occupy a slot needed for a new one.
	# Interleave evictions with loads rather than waiting for a teleport's
	# entire old neighbourhood to be freed before showing the new location.
	var removals: Array[Dictionary] = []
	for id in _resident:
		if not _desired.has(id):
			removals.append({"id":id,"level":UNLOADED})
	var predicted_size := _resident.size()
	for item in candidates:
		if not _desired.has(item.id): continue
		if _resident.has(item.id) and _resident[item.id].level==item.level: continue
		if not _resident.has(item.id):
			if predicted_size>=MAX_CELLS and not removals.is_empty():
				_jobs.append(removals.pop_back())
				predicted_size-=1
			predicted_size+=1
		_jobs.append(item)
	_jobs.append_array(removals)
	if _art.has_method("sync_residency"):_art.sync_residency(_desired)

func _sync_far(id: String) -> void:
	if not _far.has(id): return
	var show_far := not _resident.has(id)
	if _inside:
		show_far = show_far and id!=CAFE_CELL and _centers.has(id) and _in_window_region(_centers[id])
	for part: Node3D in _far[id]: part.visible=show_far

func _remove(id: String) -> void:
	if not _resident.has(id): return
	var old: Node3D = _resident[id].node
	_resident.erase(id)
	remove_child(old)
	old.free()
	_evicted+=1
	_sync_far(id)

func _mask(node: Node3D, center: Vector3) -> void:
	node.visible = not _inside or _in_window_region(center)
	# Do not scan the SceneTree or meshes every frame. Exterior shell nodes
	# are discovered once, while the cell is built.
	for shell: Node3D in node.get_meta("cafe_shells_050",[]):
		shell.visible = not _inside

func _record(op:String,id:String,old:int,wanted:int,started:int,build_us:int=0,attach_us:int=0,retire_us:int=0)->void:
	_event_seq+=1
	if _events.size()>=EVENT_CAP:
		_events.pop_front()
		_dropped_events+=1
	var end:=Time.get_ticks_usec()
	_events.append({"seq":_event_seq,"process_frame":Engine.get_process_frames(),"ticks_us":started,
		"end_ticks_us":end,"operation":op,"cell":id,"from":old,"to":wanted,"duration_us":end-started,
		"build_us":build_us,"attach_us":attach_us,"retire_us":retire_us,
		"focus":[_last_focus.x,_last_focus.y,_last_focus.z],"interior":_inside})

func drain_events()->Array[Dictionary]:
	var out:=_events
	_events=[]
	return out

func update_focus(focus: Vector3, velocity: Vector3=Vector3.ZERO, delta: float=0.016) -> void:
	if _art==null: return
	if _inside and _lease_remaining>0:
		_lease_remaining=maxf(0.0,_lease_remaining-maxf(delta,0.0))
		if _lease_remaining==0.0:_dirty=true
	var lead := (Vector3(velocity.x,0,velocity.z)*PRELOAD_SECONDS).limit_length(MAX_LEAD)
	if _dirty or focus.distance_squared_to(_last_focus)>2.25 or lead.distance_squared_to(_last_lead)>4.0:
		_replan(focus,lead)
	_last_work_us = 0
	if _cursor>=_jobs.size(): return
	var job := _jobs[_cursor]
	if _art.has_method("prepare_cell"):
		# Request two upcoming landmarks ahead of their draw. Never touch the
		# SceneTree from a worker or synchronously wait for an unfinished resource.
		var current_ready:=true
		for j in range(_cursor,mini(_cursor+3,_jobs.size())):
			var pending:Dictionary=_jobs[j]
			if int(pending.level)==UNLOADED:continue
			var ready:bool=_art.prepare_cell(String(pending.id),int(pending.level))
			if j==_cursor:current_ready=ready
		if not current_ready:return
	_cursor+=1
	var id: String = job.id
	var started := Time.get_ticks_usec()
	var old_level:=int(_resident[id].level) if _resident.has(id) else UNLOADED
	var operation:="eviction" if job.level==UNLOADED else ("build" if old_level==UNLOADED else "swap")
	var build_us:=0
	var attach_us:=0
	var retire_us:=0
	if job.level==UNLOADED:
		_remove(id)
		retire_us=Time.get_ticks_usec()-started
	elif _candidate and old_level!=UNLOADED and _art.has_method("retier_cell") and _art.retier_cell(_resident[id].node,id,int(job.level)):
		operation="retier"
		_resident[id].level=job.level
		_mask(_resident[id].node,_centers[id])
		_retier_count+=1
	else:
		var new_root: Node3D = _art.build_cell(id,job.level)
		build_us=Time.get_ticks_usec()-started
		if not is_instance_valid(new_root):
			_failed+=1
			operation="failed_"+operation
		else:
			var shells: Array[Node3D] = []
			if id==CAFE_CELL:
				for part in new_root.find_children("*","Node3D",true,false):
					if part.has_meta("district_050_cafe_shell"): shells.append(part)
				if new_root.has_meta("district_050_cafe_shell"): shells.append(new_root)
			new_root.set_meta("cafe_shells_050",shells)
			# Replacement created detached; old and new are never rendered together.
			var before_retire:=Time.get_ticks_usec()
			_remove(id)
			retire_us=Time.get_ticks_usec()-before_retire
			var before_attach:=Time.get_ticks_usec()
			add_child(new_root)
			_resident[id] = {"node":new_root,"level":job.level}
			_sync_far(id)
			_mask(new_root,_centers[id])
			_built+=1
			_peak=maxi(_peak,_resident.size())
			attach_us=Time.get_ticks_usec()-before_attach
	_record(operation,id,old_level,int(job.level),started,build_us,attach_us,retire_us)
	_max_build_us=maxi(_max_build_us,build_us)
	_max_attach_us=maxi(_max_attach_us,attach_us)
	_max_retire_us=maxi(_max_retire_us,retire_us)
	_last_work_us=Time.get_ticks_usec()-started
	_max_work_us=maxi(_max_work_us,_last_work_us)

func set_interior(active: bool) -> void:
	if _inside==active: return
	var started:=Time.get_ticks_usec()
	_inside=active
	_lease_remaining=INTERIOR_LEASE_S if active and _candidate else 0.0
	for id in _far: _sync_far(str(id))
	for id in _resident:
		_mask(_resident[id].node,_centers[id])
	_dirty=true
	_record("interior_enter" if active else "interior_leave","",0,0,started)

func stats() -> Dictionary:
	var far_visible := 0
	for parts: Array in _far.values():
		for part: Node3D in parts:
			if part.visible: far_visible+=1
	var full := 0
	var medium := 0
	var visible_cells := 0
	for rec in _resident.values():
		if rec.level==FULL: full+=1
		else: medium+=1
		if rec.node.visible: visible_cells+=1
	return {"full":full,"medium":medium,"unloaded":_centers.size()-_resident.size(),
		"loaded":_resident.size(),"visible_cells":visible_cells,"peak_loaded":_peak,
		"far_landmarks_visible":far_visible,"horizon_loaded":is_instance_valid(_horizon),
		"candidate":_candidate,"retier_operations":_retier_count,"interior_lease_selection_count":_lease_hits,
		"interior_lease_remaining_sec":_lease_remaining,"replans":_replan_count,
		"operation_events":_event_seq,"operation_events_dropped":_dropped_events,
		"max_build_us":_max_build_us,"max_attach_us":_max_attach_us,"max_retire_us":_max_retire_us,
		"capacity":MAX_CELLS,"queued":_jobs.size()-_cursor,"builds":_built,
		"evictions_including_lod_swaps":_evicted,"build_errors":_failed,
		"resource_preparation":_art.resource_stats() if _art!=null and _art.has_method("resource_stats") else {},
		"interior":_inside,"last_activation_us":_last_work_us,"max_activation_us":_max_work_us}
