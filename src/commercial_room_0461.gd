extends SubViewportContainer
## A single, event-rendered cutaway of the managed space.
var vp := SubViewport.new()
var scene := Node3D.new()
var materials := {}

func render_room(unit: int, finish: int) -> void:
	custom_minimum_size.y = 150
	stretch = true
	stretch_shrink = 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vp)
	vp.own_world_3d = true
	vp.world_3d = World3D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(scene)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(7, 5.1, 8)
	camera.look_at(Vector3(0, 0.5, 0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.2
	camera.current = true
	var key := DirectionalLight3D.new()
	scene.add_child(key)
	key.rotation_degrees = Vector3(-53, -37, 0)
	key.light_energy = 1.05
	var env := WorldEnvironment.new()
	scene.add_child(env)
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("152734")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d0e0eb")
	env.environment.ambient_light_energy = 0.62
	var wall: String = ["c8bba4", "ad6960", "d8c5a4"][clampi(finish, 0, 2)]
	var floor: String = ["b78f71", "9b8171", "bd9868"][clampi(finish, 0, 2)]
	block(Vector3(0,-0.12,0), Vector3(5,0.22,4), floor)
	block(Vector3(0,1.15,-2), Vector3(5,2.3,0.16), wall)
	block(Vector3(-2.5,1.15,0), Vector3(0.16,2.3,4), wall)
	block(Vector3(0,0.08,-1.89), Vector3(5,0.16,0.045), "59463d")
	block(Vector3(-2.39,0.08,0), Vector3(0.045,0.16,4), "59463d")
	block(Vector3(0.7,1.52,-1.893), Vector3(2.3,1.08,0.042), "7ea2ad")
	for x in [-0.43, 0.73, 1.86]:
		block(Vector3(x,1.52,-1.858), Vector3(0.055,1.14,0.046), "ebdfbc")
	for y in [0.98, 2.06]:
		block(Vector3(0.72,y,-1.858), Vector3(2.35,0.05,0.046), "ebdfbc")
	match unit:
		41:
			block(Vector3(-0.95,0.49,0), Vector3(2.6,0.98,0.77), "4a5e52")
			block(Vector3(-0.95,1.02,0), Vector3(2.75,0.09,0.84), "d8ab74")
			block(Vector3(-1.7,1.28,-0.03), Vector3(0.7,0.43,0.46), "2b383b")
			block(Vector3(-1.77,1.29,0.22), Vector3(0.53,0.1,0.04), "d1c5a0")
			for loc in [Vector3(1.5,0,0.92), Vector3(0.5,0,1.38)]: desk(loc, "7b5748")
		42:
			desk(Vector3(0.8,0,-0.8), "a37b61")
			desk(Vector3(-0.8,0,0.6), "a37b61")
			block(Vector3(-0.8,0.9,0.51), Vector3(0.53,0.34,0.063), "364957")
		44:
			block(Vector3(-0.4,0.25,0.35), Vector3(2.65,0.5,1.2), "667d82")
		_:
			for x in [-1.57, 0.2, 1.67]:
				for y in [0.25, 0.9, 1.55]:
					block(Vector3(x,y,-0.77), Vector3(0.95,0.13,0.54), "536f78")
					if y < 1.5: block(Vector3(x,y+0.2,-0.77), Vector3(0.59,0.28,0.37), "c99f70")
	# Force a new frame if mobile layout resizes the pane.
	resized.connect(func(): vp.render_target_update_mode = SubViewport.UPDATE_ONCE)

func desk(at: Vector3, color: String) -> void:
	block(at + Vector3(0,0.75,0), Vector3(0.88,0.09,0.63), color)
	block(at + Vector3(0,0.35,0), Vector3(0.12,0.70,0.12), "495959")

func block(at: Vector3, dims: Vector3, color: String) -> void:
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.roughness = 0.77
		materials[color] = mat
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	mesh.material = materials[color]
	instance.mesh = mesh
	scene.add_child(instance)
	instance.position = at
