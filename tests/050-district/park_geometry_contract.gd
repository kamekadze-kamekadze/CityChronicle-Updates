extends SceneTree
## Actual Godot Mesh/MultiMesh contracts across same cells & transforms.
const Art=preload("res://new_city_050/district_art.gd")
const P=preload("res://new_city_050/district_plan.gd")
const KEYS=["tree_0","tree_1","garden_shrub","garden_flower"]
var failures:Array[String]=[]
func _initialize()->void:run.call_deferred()
func check(v:bool,reason:String)->void:
	if not v:failures.append(reason)
func tris(mesh:Mesh)->int:
	var result:=0
	for i in mesh.get_surface_count():result+=int(mesh.surface_get_array_index_len(i)/3)
	return result
func signature(node:Node3D)->Dictionary:
	var values:=[];var count:=0;var triangles:=0;var shadow:=0;var batches:=0;var proxy_batches:=0
	for m:MultiMeshInstance3D in node.find_children("*","MultiMeshInstance3D",true,false):
		if not m.is_visible_in_tree():continue
		if not String(m.get_meta("flora_asset_050","")) in KEYS:continue
		var mesh:=m.multimesh.mesh;var t:=tris(mesh)*m.multimesh.instance_count
		if m.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:shadow+=t
		batches+=1;triangles+=t
		for i in m.multimesh.instance_count:
			var authored:Array=m.get_meta("flora_transforms_050",[])
			var tr:Transform3D=authored[i];count+=1
			# Dummy renderer returns identity transform on read-back. Compare exactly
			# the transform submitted by the source setter, not a dummy RID read-back.
			# Simultaneous roots retain the same imported geometry/material RID.
			values.append(str(mesh.get_rid())+":"+str(tr))
	values.sort()
	return {"signature":values,"instances":count,"color_triangles":triangles,"static_shadow_triangles":shadow,"batches":batches,"proxy_batches":proxy_batches}
func _bounds_batch(m:MultiMeshInstance3D)->AABB:
	var mm:=m.multimesh;var result:=AABB()
	for i in mm.instance_count:
		var authored:Array=m.get_meta("flora_transforms_050",[])
		var t:Transform3D=m.global_transform*authored[i]
		var bounds:=t*mm.mesh.get_aabb()
		result=bounds if i==0 else result.merge(bounds)
	return result
func _can_hit(b:AABB,planes:Array[Plane],anchor:Vector3)->bool:
	# Reject only if all eight corners outside any camera plane; handle
	# plane orientation by reference point well inside the frustum.
	for plane in planes:
		var positive_inside:=plane.distance_to(anchor)>0.
		var all_out:=true
		for i in 8:
			var d:=plane.distance_to(b.get_endpoint(i))
			if (positive_inside and d>=0.) or (not positive_inside and d<=0.):all_out=false;break
		if all_out:return false
	return true
func route_model(nodes:Array[Node3D],camera:Camera3D)->Dictionary:
	var parts:Array[Dictionary]=[]
	for node in nodes:
		for m:MultiMeshInstance3D in node.find_children("*","MultiMeshInstance3D",true,false):
			if not String(m.get_meta("flora_asset_050","")) in KEYS:continue
			parts.append({"box":_bounds_batch(m),"triangles":tris(m.multimesh.mesh)*m.multimesh.instance_count})
	var grand:=0;var batches:=0;var poses:=0
	camera.fov=75;camera.far=110;camera.near=.05
	for p:Vector3 in [Vector3(29,0,20),Vector3(15,0,20),Vector3(38,0,20),Vector3(8,0,12),Vector3(8,0,34)]:
		for deg in range(0,360,30):
			var f:=Vector3(sin(deg_to_rad(deg)),0,cos(deg_to_rad(deg)))
			camera.position=p+Vector3.UP*2.-f*6.
			camera.look_at(p+Vector3.UP*1.4)
			var planes:=camera.get_frustum()
			var inner:=p+Vector3.UP*1.4
			for part in parts:
				if _can_hit(part.box,planes,inner):grand+=int(part.triangles);batches+=1
			poses+=1
	return {"poses":poses,"possible_full_color_triangle_submissions":grand,"possible_batch_submissions":batches,"note":"CPU bounding-box model not actual draw calls, LOD, or GPU timing"}
func run()->void:
	var a:=Art.new();var b:=Art.new()
	b.set_park_optimization(true)
	# Exact source parity is tested independently of this culling model.
	var totals={}
	var stock_nodes:Array[Node3D]=[];var spatial_nodes:Array[Node3D]=[]
	for art_mode in ["stock","spatial"]:
		totals[art_mode]={"color_triangles":0,"static_shadow_triangles":0,"batches":0,"proxy_batches":0}
	for id:String in P.cells():
		var n0:=a.build_cell(id,0);root.add_child(n0)
		var n1:=b.build_cell(id,0);root.add_child(n1)
		var med:=a.build_cell(id,1);root.add_child(med)
		var x:=signature(n0);var y:=signature(n1)
		check(x.signature==y.signature,"original submitted color transforms+mesh RID "+id)
		check(x.static_shadow_triangles==y.static_shadow_triangles,"exact original shadow geometry "+id)
		for shape in [["stock",x],["spatial",y]]:
			for k in totals[shape[0]]:totals[shape[0]][k]+=int(shape[1][k])
		check(b.retier_cell(n1,id,1),"full demotion "+id)
		check(signature(n1).signature==signature(med).signature,"demoted exact medium trees "+id)
		check(b.retier_cell(n1,id,0),"warm promotion "+id)
		check(signature(n1).signature==x.signature,"restored exact full trees "+id)
		check(not a.retier_cell(med,id,0),"cold medium must not pretend promotable "+id)
		stock_nodes.append(n0);spatial_nodes.append(n1);med.free()
	var camera:=Camera3D.new();root.add_child(camera);camera.make_current()
	var model:Dictionary={"stock":route_model(stock_nodes,camera),"spatial":route_model(spatial_nodes,camera)}
	for n in stock_nodes+spatial_nodes:n.free()
	camera.free()
	print("PARK_GEOMETRY ",JSON.stringify({"failure_count":failures.size(),"failures":failures,"full_cell_totals":totals,"frustum_model":model,"note":"static triangle totals; no frame/GPU claim"}))
	quit(0 if failures.is_empty() else 1)
