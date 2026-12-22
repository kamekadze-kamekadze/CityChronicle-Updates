extends SceneTree
const LandscapeArt = preload("res://original_landscape_049.gd")
func _initialize():run.call_deferred()
func run():
	var rng=RandomNumberGenerator.new()
	rng.seed=4901
	var anchors: Array=[]
	for i in range(1638):
		var p=Vector3(rng.randf_range(-160,160),rng.randf_range(0,8),rng.randf_range(-160,160))
		anchors.append({"position":p,"width":4.0,"height":6.9,"tint":Color("457350")})
	var samples=[]
	var signatures=[]
	for iteration in range(4):
		var art=LandscapeArt.new()
		var trees=Node3D.new()
		root.add_child(trees)
		var started=Time.get_ticks_usec()
		if not art.pine(trees,anchors,false):quit(2);return
		var ms=(Time.get_ticks_usec()-started)/1000.0
		var h=HashingContext.new();h.start(HashingContext.HASH_SHA256)
		var nodes=trees.find_children("*","MultiMeshInstance3D",true,false)
		for n in nodes:
			h.update(var_to_bytes([n.name,n.get_parent().position,n.multimesh.custom_aabb,n.get_meta("original_049_pine_transforms")]))
		signatures.append(h.finish().hex_encode())
		samples.append(ms)
		print("PINE_COST iteration=",iteration," ms=",ms," nodes=",nodes.size()," signature=",signatures[-1])
		trees.free()
		await process_frame
	print("PINE_COST_SUMMARY ",JSON.stringify(samples)," ",JSON.stringify(signatures))
	quit()
