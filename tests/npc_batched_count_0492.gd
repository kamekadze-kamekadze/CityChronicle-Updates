extends SceneTree
const Crowd = preload("res://crowd.gd")
func _initialize():
	var c := Crowd.new()
	var body := Color.WHITE
	var look := {"top":body,"skin":body,"hair":body,"pants":body,"shoes":body,"hair_shape":0,"hat":0,"hat_color":body,
		"scale":Vector3.ONE,"style":[0,0,0,0,0,0,0,0],"uniform":""}
	c.mesh.transform_format = MultiMesh.TRANSFORM_3D
	c.mesh.use_colors = true
	c.mesh.mesh = BoxMesh.new()
	c.mesh.instance_count = 100
	c.draw_person(Vector3.ZERO,0.0,0,0.0,look)
	if c.batched_person_count != 1 or c.cursor <= 1:
		push_error("Emergency mesh parts must not be counted as residents")
		quit(1)
		return
	# Lane fallback uses a single instance in an arbitrary subset of the
	# matching lane meshes; one call still represents just one resident.
	var lane := MultiMesh.new()
	lane.transform_format = MultiMesh.TRANSFORM_3D
	lane.use_colors = true
	lane.use_custom_data = true
	lane.mesh = BoxMesh.new()
	lane.instance_count = 4
	c.lanes["fixed"] = lane
	c.draw_person(Vector3.ZERO,0.0,0,0.0,look)
	if c.batched_person_count != 2 or c.lane_count != 1:
		push_error("Lane count must represent a single resident")
		quit(1)
		return
	print("PASS emergency parts and lane representatives both count actual people")
	quit()
