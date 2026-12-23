extends SceneTree
## Reproducible functional test, not an Android GPU benchmark.
const PATH := "res://diagnostics/optimizations/vegetation.gd"
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL vegetation: ", message)

func make_batch(cell: Node3D, level: int, shadows: bool, positions: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = positions.size()
	mm.custom_aabb = AABB(Vector3(-11, -1, -12), Vector3(22, 2, 3))
	var transforms: Array[Transform3D] = []
	for i in positions.size():
		var tx := Transform3D(Basis.IDENTITY, positions[i])
		transforms.append(tx)
		mm.set_instance_transform(i, tx)
		mm.set_instance_color(i, Color(float(i)/positions.size(),0.42,0.67))
		mm.set_instance_custom_data(i, Color(0.8, float(i)/positions.size(), 0.35))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = StandardMaterial3D.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_begin = 24.0 if level == 1 else 0.0
	n.visibility_range_begin_margin = 3.0
	n.set_meta("original_049_pine_lod", level)
	n.set_meta("original_049_pine_count",positions.size())
	n.set_meta("original_049_pine_transforms", transforms)
	cell.add_child(n)
	return n

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not ResourceLoader.exists(PATH):
		printerr("FAIL missing vegetation lane");quit(1);return
	var script: Script = load(PATH)
	var candidate = script.new()
	var city := Node3D.new();root.add_child(city)
	var cell := Node3D.new();city.add_child(cell)
	# Narrow perspective camera; three trees straddle both sides of the plane.
	var pts := [Vector3(-1,0,-10), Vector3(1,0,-10), Vector3(10,0,-10)]
	var n := make_batch(cell,1,false,pts)
	var near_tree := make_batch(cell,0,true,pts)
	var cast_far := make_batch(cell,1,true,pts)
	var material:Material = n.material_override
	var original := n.multimesh
	var original_buffer := original.buffer
	var original_aabb := original.custom_aabb
	var camera := Camera3D.new();city.add_child(camera);camera.current=true;camera.fov=20.0
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	await process_frame
	check(candidate.prepare(city).get("ready",false),"prepared authentic-tagged shadowless far source")
	check(n.multimesh.visible_instance_count == -1,"no mutation on prepare")
	check(candidate.set_enabled(true),"enabled")
	candidate.sync_frame(camera)
	check(n.multimesh.visible_instance_count == 2,"only proven invisible tail excluded")
	check(n.multimesh == original and n.material_override == material and original.custom_aabb == original_aabb,"same mesh RID, material, LOD AABB")
	check(n.visibility_range_begin==24 and n.visibility_range_begin_margin==3,"same native LOD & hysteresis")
	check(original.buffer==original_buffer and original.instance_count==3,"byte-identical transforms/instance colours/custom data and full population")
	check(near_tree.multimesh.visible_instance_count==-1 and cast_far.multimesh.visible_instance_count==-1,"near models and all casters untouched")
	camera.position=Vector3(9.5,0,0)
	candidate.sync_frame(camera)
	check(original.visible_instance_count == -1,"late-index tree becomes visible immediately; hidden prefix included")
	camera.position=Vector3(-40,0,0)
	candidate.sync_frame(camera)
	check(original.visible_instance_count==-1,"fully outside: native renderer culls, no false savings")
	check(candidate.set_enabled(false) and original.visible_instance_count==-1,"exact rollback")
	candidate.dispose()
	# A renderer-owned partially visible prefix must not be changed.
	original.visible_instance_count=2
	check(not candidate.prepare(city).get("ready",false),"reject externally managed count")
	check(original.visible_instance_count==2,"no mutation of external prefix")
	candidate.dispose();city.free()
	if "--vegetation-real-city" in OS.get_cmdline_user_args(): await real_city(script)
	print("VEGETATION_REGRESSION failures=",failures)
	quit(0 if failures==0 else 1)

# Independent (eight-corners) oracle, not the center/radius implementation.
func all_outside_one_plane(planes:Array[Plane], box:AABB) -> bool:
	for plane in planes:
		var all_outside:=true
		for k in 8:
			if plane.distance_to(box.get_endpoint(k))<=0.14:
				all_outside=false;break
		if all_outside:return true
	return false

func real_city(script:Script) -> void:
	if FileAccess.file_exists("user://quarter.json"):
		check(false,"nonempty user world; isolated datadir required");return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready: await process_frame
	check(game.original_street_049.active,"production city graphics")
	var art=game.original_street_049.landscape_art
	check(art.counts.get("forest_pines")==1574 and art.counts.get("trail_pines")==58 and art.counts.get("garden_pines")==6,"production 1638 anchors")
	var candidate=script.new()
	var base:Dictionary={}
	for n in game.find_children("*","MultiMeshInstance3D",true,false):
		if n.has_meta("original_049_pine_lod"):
			base[n]=[n.multimesh,n.multimesh.custom_aabb,n.multimesh.instance_count,n.multimesh.visible_instance_count,
				n.material_override,n.cast_shadow,n.visibility_range_begin,n.visibility_range_end,n.visibility_range_begin_margin,n.visibility_range_end_margin]
	var camera:Camera3D=game.camera
	camera.current=true
	var stats:Dictionary=candidate.prepare(game)
	check(stats.get("affected",0)>0 and candidate.set_enabled(true),"real city baseline has eligible far pines")
	var exclusions:=0
	var poses:=48
	var profile_us:=0
	var route_peak:=0
	for i in poses:
		var w:=0.5-0.5*cos(TAU*float(i)/poses)
		var focus:=Vector3(0,1,0).lerp(Vector3(-3,1,14.25),w)
		camera.global_transform=Transform3D(Basis.IDENTITY,focus+Vector3(10,8,13)).looking_at(focus,Vector3.UP)
		var start:=Time.get_ticks_usec()
		candidate.sync_frame(camera)
		profile_us+=Time.get_ticks_usec()-start
		route_peak=maxi(route_peak,candidate.diagnostics().partial_cell_skipped_part_instances)
		var planes:=camera.get_frustum()
		for n in base:
			var before:Array=base[n]
			var mm:MultiMesh=n.multimesh
			check(mm==before[0] and mm.custom_aabb==before[1] and mm.instance_count==before[2],"same mesh and LOD bounds on route")
			check(n.material_override==before[4] and n.cast_shadow==before[5] and n.visibility_range_begin==before[6] and n.visibility_range_end==before[7] and n.visibility_range_begin_margin==before[8] and n.visibility_range_end_margin==before[9],"same renderer state on route")
			if mm.visible_instance_count<0:continue
			check(n.get_meta("original_049_pine_lod")==1 and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"excluded only noncasters in far LOD")
			var ts:Array=n.get_meta("original_049_pine_transforms")
			for idx in range(mm.visible_instance_count,mm.instance_count):
				var box:AABB=(n.global_transform*ts[idx])*mm.mesh.get_aabb()
				check(all_outside_one_plane(planes,box),"every omitted part is strictly outside actual camera")
				exclusions+=1
	candidate.dispose()
	for n in base:
		check(n.multimesh==base[n][0] and n.multimesh.visible_instance_count==base[n][3],"all native batches restored")
	print("VEGETATION_CITY ",JSON.stringify({"cpu_sync_mean_us_software":float(profile_us)/poses,
		"initial":stats,"route_poses":poses,"verified_excluded_part_instances_across_poses":exclusions,"peak_excluded_part_instances":route_peak,
		"authored_forest":art.counts.forest_pines,"authored_trail":art.counts.trail_pines,"authored_garden":art.counts.garden_pines,"failures":failures}))
