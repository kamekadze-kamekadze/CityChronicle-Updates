extends SceneTree

const VEHICLES = preload("res://benchmark/vehicles_483.gd")
const BEFORE = preload("res://benchmark/vehicles_482.gd")
var errors := 0

func check(ok: bool, label: String) -> void:
	if ok: return
	errors += 1
	push_error(label)

func _mesh_count(parent: Node3D) -> int:
	var count := 0
	for actor: MeshInstance3D in parent.find_children("*","MeshInstance3D",true,false):
		if actor.mesh == null: continue
		for i in range(actor.mesh.get_surface_count()):
			var arrays := actor.mesh.surface_get_arrays(i)
			count += (arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return count

func _max_edge_span_x(actor: MeshInstance3D) -> float:
	var span := 0.0
	for i in range(actor.mesh.get_surface_count()):
		var a := actor.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for j in range(0,indices.size(),3):
			var left := minf(vertices[indices[j]].x,minf(vertices[indices[j+1]].x,vertices[indices[j+2]].x))
			var right := maxf(vertices[indices[j]].x,maxf(vertices[indices[j+1]].x,vertices[indices[j+2]].x))
			span = maxf(span,right-left)
	return span

func _as_canvas() -> void:
	root.size = Vector2i(1024,660)
	var rig := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("d9e4e9")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d7dfed")
	e.ambient_light_energy = 0.53
	rig.environment = e
	root.add_child(rig)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40,41,0)
	sun.light_energy = 0.91
	sun.shadow_enabled = true
	root.add_child(sun)
	var plane := MeshInstance3D.new()
	var panel := PlaneMesh.new()
	panel.size = Vector2(200,200)
	plane.mesh = panel
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("7f8787")
	m.roughness = 0.86
	plane.material_override = m
	root.add_child(plane)
	var cam := Camera3D.new()
	cam.fov = 51
	cam.near = 0.03
	root.add_child(cam)
	cam.make_current()
	var positions := {
		"taxi_3q":[Vector3(3.6,2.05,3.9),Vector3(0,.76,.14)],
		"taxi_side":[Vector3(5.6,1.38,0.13),Vector3(0,.75,0.0)],
		"taxi_rear":[Vector3(3.0,1.75,-4.4),Vector3(0,.75,-.13)],
		"taxi_top":[Vector3(0,6.65,0.58),Vector3(0,.7,0)],
		"taxi_wheel":[Vector3(1.962,.65,1.79),Vector3(.755,.50,1.46)],
		"taxi_front":[Vector3(.12,1.42,5.40),Vector3(0,.73,.18)],
		"taxi_driver":[Vector3(-.405,1.198,.287),Vector3(-.19,.94,1.02)],
		"taxi_passenger":[Vector3(.34,1.188,-.65),Vector3(.07,1.04,.46)],
		"bus_3q":[Vector3(9.6,3.7,9.6),Vector3(0,1.42,0)],
		"bus_inner":[Vector3(.15,1.89,-3.29),Vector3(-.12,1.6,4.58)],
		"taxi_floor_day":[Vector3(3.92,.32,3.7),Vector3(0,.69,.04)],
		"taxi_floor_night":[Vector3(3.92,.32,3.7),Vector3(0,.69,.04)],
		"bus_night":[Vector3(9.6,3.7,9.6),Vector3(0,1.42,0)],
	}
	var out := OS.get_environment("CC_VEHICLE_OUT")
	for variant in ["old","new"]:
		var s = BEFORE if variant == "old" else VEHICLES
		var taxi: Node3D = s.build_taxi()
		var bus: Node3D = s.build_bus()
		root.add_child(taxi)
		root.add_child(bus)
		for id: String in positions:
			taxi.visible = id.begins_with("taxi")
			bus.visible = not taxi.visible
			var night := id.ends_with("_night")
			e.background_color = Color("263544") if night else Color("d9e4e9")
			e.ambient_light_energy = 0.27 if night else 0.53
			sun.light_energy = 0.085 if night else 0.91
			s.pose(taxi,0.0,false,false,night)
			s.pose(bus,0.0,false,false,night)
			var p: Array = positions[id]
			cam.position = p[0]
			cam.look_at(p[1])
			for i in range(3): await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			check(im.save_png(out.path_join("%s_%s.png" % [id,variant]))==OK,id)
		taxi.free()
		bus.free()

func _run() -> void:
	for model: Node3D in [VEHICLES.build_taxi(),VEHICLES.build_bus()]:
		root.add_child(model)
		var taxi: bool = model.get_meta("vehicle_type")=="taxi"
		var expected := "TaxiShell" if taxi else "CoachContinuousShell"
		var shell := model.find_child(expected,true,false) as MeshInstance3D
		check(shell != null,"Original GLB shell node exists "+expected)
		check(shell != null and shell.mesh.get_surface_count()>=4,"Shell uses integrated multiple real materials")
		if not taxi:
			var glass := model.find_child("CoachGlazing",true,false) as MeshInstance3D
			check(glass != null and _max_edge_span_x(glass)<0.68,"Bus panes remain in their authored wall, not diagonal across saloon")
		var wheels: Array = model.get_meta("wheels",[])
		var doors: Array = model.get_meta("doors",[])
		var optics: Array = model.get_meta("lenses",[])
		check(wheels.size()==4 and doors.size()==4, "Four doors/leaves and wheels")
		check(optics.size() >= 2, "Both optical materials imported and dynamically bound")
		var initial := (doors[0][0] as Node3D).position
		VEHICLES.pose(model,1.19,true,true,true)
		check(absf(wheels[0].rotation.x)>.01,"Wheel spin")
		check(absf(doors[0][0].rotation.y)>.01 if taxi else initial.distance_to(doors[0][0].position)>.05,"Working vehicle door")
		check(model.get_node("HeadlampBeam").visible,"Night beam")
		check(optics.size() >= 2 and optics[0][0].emission_energy_multiplier > 0.8, "Night lens emission")
		VEHICLES.pose(model,0.0,false,false,false)
		check(not model.get_node("HeadlampBeam").visible,"Day beam disabled")
		print(model.name, " triangles=",_mesh_count(model))
		model.free()
	if not OS.get_environment("CC_VEHICLE_OUT").is_empty(): await _as_canvas()
	if errors == 0: print("PASS imported distinct vehicle GLBs, animation, doors, materials and lighting")
	quit(1 if errors else 0)

func _initialize() -> void:
	_run.call_deferred()
