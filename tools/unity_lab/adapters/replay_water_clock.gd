extends RefCounted
## Lab-only candidate: apply to native PREBOUND scene before warmup.
## The trace does not contain historical engine TIME. Set an explicit replay
## phase in both engines. Original district and its shared materials untouched.
const WATER := "res://new_city_050/shore_water.gdshader"
var replacements: Dictionary = {}
var bound_meshes: int = 0
func replacement(source: Material) -> Material:
	if not source is ShaderMaterial or source.shader == null or source.shader.resource_path != WATER:
		return source
	var key := source.get_instance_id()
	if not replacements.has(key):
		var sh := Shader.new()
		# Fail closed if source drifts; the pinned authored shader uses exactly three TIME tokens.
		if source.shader.code.count("TIME") != 3:
			push_error("Source shore shader drift")
			return null
		sh.code = source.shader.code.replace("varying vec2 world_xz;", "uniform float replay_t;\nvarying vec2 world_xz;").replace("TIME","replay_t")
		var dst := source.duplicate() as ShaderMaterial
		dst.shader = sh
		replacements[key] = dst
	return replacements[key]
func bind(root: Node) -> bool:
	for item in root.find_children("*","MeshInstance3D",true,false):
		if item.mesh == null:continue
		for i in item.mesh.get_surface_count():
			var source: Material = item.get_active_material(i)
			var target := replacement(source)
			if source != null and target == null:return false
			if source != target:
				item.set_surface_override_material(i,target)
				bound_meshes += 1
	return bound_meshes > 0
func set_time(fixed_time_seconds:float):
	for mat:ShaderMaterial in replacements.values():
		mat.set_shader_parameter("replay_t",fixed_time_seconds)
