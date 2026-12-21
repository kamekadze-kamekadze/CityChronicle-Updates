extends SceneTree
const A=preload("res://benchmark/architecture_483.gd")
const B=preload("res://benchmark/architecture_482.gd")
const C=preload("res://benchmark/architecture_481.gd")
const RIGS := [
	["bed","apartment",Vector3(-4.38,0.91,-2.6),Vector3(-2.24,1.95,-0.5),55.0,false],
	["sofa","apartment",Vector3(-4.5,0.69,1.26),Vector3(-3.1,1.56,3.14),55.0,false],
	["overview","apartment",Vector3(0,0.84,-0.06),Vector3(8,13.84,10.94),58.0,false],
	["eye","apartment",Vector3(-3.8,1.37,1.17),Vector3(-1.4,1.63,3.98),61.0,true],
	["bath","apartment",Vector3(3.84,1.15,-2.93),Vector3(5.3,1.81,-0.49),58.0,true],
	["cafe","cafe",Vector3(-0.64,1.36,-1.68),Vector3(-0.5,1.62,2.2),60.0,false],
	["leaf","street",Vector3(-7.44,2.66,11.71),Vector3(-10.3,2.80,14.91),60.0,false]
]
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-51.0,-37.0,0)
	sun.light_energy=1.05
	sun.shadow_enabled=true
	root.add_child(sun)
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("9bbbc3")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("e2e8e6")
	env.environment.ambient_light_energy=0.56
	root.add_child(env)
	var cam=Camera3D.new();cam.near=0.065
	root.add_child(cam)
	var folder=OS.get_environment("CC483_ARCH_SHOTS")
	var only=OS.get_environment("CC483_ARCH_ONLY").split(",",false)
	for cfg in RIGS:
		var id: String=cfg[0]
		if not only.is_empty() and id not in only: continue
		var stage_id: String=cfg[1]
		var methods := {"apartment":"build_apartment","cafe":"build_cafe","street":"build_street"}
		for old in [true,false]:
			if old and OS.get_environment("CC483_ARCH_AFTER")=="1": continue
			var lib=load("res://benchmark/architecture_%s.gd" % ("481" if stage_id=="street" else "482" if old else "483")) if old else load("res://benchmark/architecture_483.gd")
			var scene: Node3D=lib.call(methods[stage_id])
			root.add_child(scene)
			lib.set_material_quality(scene,2)
			lib.set_lighting(scene,true,0.88,1,8)
			if stage_id=="apartment" and not old: lib.set_apartment_view(scene,cfg[5])
			if stage_id=="cafe": lib.set_cafe_cutaway(scene,true)
			cam.position=cfg[3];cam.fov=cfg[4];cam.look_at(cfg[2])
			for i in range(5): await process_frame
			var path=folder.path_join(id+("_482" if old else "_483")+".png")
			if root.get_texture().get_image().save_png(path)!=OK:
				push_error("Capture failed "+id);quit(1);return
			print("PASS capture ",path)
			scene.queue_free();await process_frame
	quit()
