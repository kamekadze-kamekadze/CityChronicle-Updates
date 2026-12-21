extends SceneTree
const PATH := "res://npc_avoidance_0471.gd"
var failures := 0

func check(ok: bool, title: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",title)

func _initialize() -> void:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-40,-40,81,81)
	grid.update()
	var implementation = load(PATH) if ResourceLoader.exists(PATH) else null
	var solver = implementation.new() if implementation != null else null
	var opposing := [[1,Vector2(0,0),Vector2(1,0),false],[2,Vector2(0,0),Vector2(-1,0),false]]
	var output: Dictionary = solver.solve(opposing,grid,0.2) if solver != null else {1:Vector2.ZERO,2:Vector2.ZERO}
	check(output[1].distance_to(output[2]) >= 0.50,"opposing NPCs need separate lanes at the crossing")
	if solver == null:
		quit(failures)
		return
	check(output[1].y * output[2].y < 0.0,"opposing traffic yields to opposite sides")
	solver.clear()
	output = solver.solve([[1,Vector2.ZERO,Vector2.ZERO,true],[2,Vector2.ZERO,Vector2.RIGHT,false]],grid,0.2)
	check(output[1] == Vector2.ZERO and output[2].length() >= 0.48,"stationary reserved anchor cannot be displaced")
	solver.clear()
	for z in range(-16,17): grid.set_point_solid(Vector2i(1,z))
	output = solver.solve([[2,Vector2.ZERO,Vector2.DOWN,false],[1,Vector2.ZERO,Vector2.ZERO,true]],grid,0.2)
	check(output[2].x <= 0.0 and output[2].length() >= 0.48,"wall blocks the preferred side but not the free side")
	solver.clear()
	output = solver.solve([[1,Vector2.ZERO,Vector2.RIGHT,false],[2,Vector2.ZERO,Vector2.RIGHT,false]],grid,0.2)
	check(output[1].distance_to(output[2]) >= 0.50,"same-route NPCs also create separation")
	for z in range(-16,17): grid.set_point_solid(Vector2i(1,z),false)
	solver.clear()
	var min_gaps := 0.0
	var overlaps_before := 0
	var overlaps_after := 0
	var visible_progress := 0.0
	for frame in range(15):
		var points := []
		for i in range(25):
			var group := i/2
			var lane := (float(group%4)-2.0)*0.95
			var trip := lane+float(group/4)*0.7-1.8+float(frame)*0.24
			points.append([i,Vector2(trip,lane) if i%2==0 else Vector2(lane,trip),Vector2.RIGHT if i%2==0 else Vector2.DOWN,false])
		output = solver.solve(points,grid,0.15)
		for p in points:
			check(output[p[0]].is_finite() and output[p[0]].distance_to(p[1]) <= 0.67,"25 crossing agents stay on bounded routes")
		for i in range(25):
			for j in range(i):
				min_gaps += minf(0.55,output[i].distance_to(output[j]))-minf(0.55,points[i][1].distance_to(points[j][1]))
				overlaps_before += int(points[i][1].distance_to(points[j][1]) < 0.35)
				overlaps_after += int(output[i].distance_to(output[j]) < 0.35)
		if frame == 0: visible_progress -= output[0].x
		if frame == 14: visible_progress += output[0].x
	print("crossing clearance gain=", min_gaps, " progress=", visible_progress," overlaps=",overlaps_before," to ",overlaps_after)
	check(min_gaps > 0.0 and overlaps_after < overlaps_before and visible_progress >= 2.1,"crossing crowd gains clearance without stopping travel")
	var crowd_script = load("res://crowd.gd")
	var left := Vector3(-4.75,0,15.5)
	check(crowd_script.reserved_bench_slot(left,3)==0,"seat follows actual reserved spot instead of old ID")
	var row: Array = []
	row.resize(18)
	row[16] = PI*0.5
	row[17] = true
	check(is_equal_approx(crowd_script.live_target_heading(row,Vector2.ZERO,0.0),PI*0.5) and crowd_script.fixed_row(row),"arrived social side uses host heading and stays pinned")
	check(is_equal_approx(crowd_script.live_target_heading(row,Vector2.DOWN,2.0),0.0),"moving actor follows route instead of conversation heading")
	if failures == 0: print("PASS 25 crossing, opposing/same routes, reserved anchor, wall and bounded detours; aggregate clearance added=", min_gaps)
	quit(failures)
