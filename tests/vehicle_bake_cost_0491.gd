extends SceneTree
const Cars = preload("res://benchmark/vehicles_483.gd")
func _initialize(): run.call_deferred()
func run():
	var digests: Array = []
	var times: Array = []
	for i in range(4):
		var started := Time.get_ticks_usec()
		var vehicle := Cars.build_bus() if i % 2 == 0 else Cars.build_taxi(i==1, Color("ba4e3a"))
		times.append((Time.get_ticks_usec()-started)/1000.0)
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		var vertices := 0
		var triangles := 0
		for node: MeshInstance3D in vehicle.find_children("*","MeshInstance3D",true,false):
			if node.mesh==null:continue
			for surface in node.mesh.get_surface_count():
				var arrays = node.mesh.surface_get_arrays(surface)
				if arrays[Mesh.ARRAY_VERTEX] == null: continue
				vertices+=arrays[Mesh.ARRAY_VERTEX].size()
				triangles+=(arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null else arrays[Mesh.ARRAY_VERTEX].size())/3
				# Encode full vertex and normal arrays and triangle indices; excludes names and transient RIDs.
				for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_INDEX]:
					hash.update(var_to_bytes(arrays[key]))
		digests.append({"type":vehicle.get_meta("vehicle_type"),"vertices":vertices,"triangles":triangles,"hash":hash.finish().hex_encode()})
		vehicle.free()
	var expected := [
		"eb2cef25f491d5d1e1cc715ce2d2b19cec38b4bf7383d1f29bb63bd936073532",
		"12845791f7f3860ae18b307b908bfa9bee91fc47756f1221669245ec8c44bb0f",
		"eb2cef25f491d5d1e1cc715ce2d2b19cec38b4bf7383d1f29bb63bd936073532",
		"e2e3c4282da6777eedf533d1ad8913e26b3b8368e1242031ca2dd12e32bf55f9"]
	print("VEHICLE_BAKE ",JSON.stringify({"ms":times,"geometry":digests}))
	for i in expected.size():
		if digests[i].hash != expected[i]:
			printerr("FAIL geometry differs from published 0.4.9 source bake, vehicle ",i)
			quit(1);return
	print("PASS full vehicle geometry hashes match 0.4.9 baseline")
	quit()
