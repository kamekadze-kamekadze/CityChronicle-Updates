extends SceneTree
## Godot invocation requires imported/staged assets: --headless --path STAGE --script ABSOLUTE_PATH.
const Art=preload("res://new_city_050/district_art.gd")
const Plan=preload("res://new_city_050/district_plan.gd")
var failures:Array[String]=[]
func check(val:bool,why:String)->void:
	if not val:failures.append(why)
func _initialize()->void:run.call_deferred()
func run()->void:
	var art:=Art.new();var horizon:=art.build_horizon();root.add_child(horizon)
	var far:=0;var full_cottage_nodes:=0
	for child in horizon.get_children():
		if child.has_meta("far_cell_050"):
			far+=1;full_cottage_nodes+=child.find_children("FootprintShell","",true,false).size()
	check(far==5 and full_cottage_nodes==0,"5 far landmarks with no duplicate full cottage nodes")
	check(horizon.has_node("Surface_water") and horizon.has_node("Surface_asphalt"),"river and arterial")
	var trees:=0;var shells:=0;var homes:=0;var shelters:=0;var lamps:=0
	var data:Dictionary=Plan.cells();check(data.size()==30,"30 architectural cells")
	for id:String in data:
		check(Plan.cell_id(data[id])==id,"cell center roundtrip "+id)
		var full:=art.build_cell(id,0);root.add_child(full)
		trees+=int(full.get_meta("district_050_tree_count",0))
		for n:Node in full.find_children("*","Node3D",true,false):
			if n.is_in_group("district_050_cafe_shell"):shells+=1
			if str(n.name).begins_with("GardenHome"):homes+=1
			if n.is_in_group("district_050_lamps"):
				lamps+=1;check(not n.visible,"sunlit practical disabled")
			if n is Label3D and str(n.text).ends_with("07"):shelters+=1
		art.set_night(true)
		for n in get_nodes_in_group("district_050_lamps"):check(n.visible,"night light active")
		art.set_night(false)
		full.free()
	check(trees==53,"deterministic authored tree anchors, got "+str(trees))
	check(shells==1 and homes==3 and shelters==2 and lamps==9,"actual civic landmarks and practical count")
	for k in Plan.anchors():
		var p:Vector3=Plan.anchors()[k]
		for obstacle in Plan.obstacles():check(not obstacle.has_point(Vector2(p.x,p.z)),"anchor inside wall: "+k)
	horizon.free()
	print("DISTRICT_050_LAYOUT ",JSON.stringify({"cells":data.size(),"far_landmarks":far,"full_cottage_nodes_on_horizon":full_cottage_nodes,"tree_anchors":trees,"cafes":shells,"houses":homes,"stops":shelters,"lamps":lamps,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
