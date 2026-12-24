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
		var k:=String(m.name)
		var matched:=false
		for prefix in KEYS:
			if k.begins_with(prefix):matched=true;break
		var isproxy:=k.begins_with("ParkShadow")
		if not matched and not isproxy:continue
		var mesh:=m.multimesh.mesh;var t:=tris(mesh)*m.multimesh.instance_count
		if m.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:shadow+=t
		if isproxy:proxy_batches+=1;continue
		batches+=1;triangles+=t
		for i in m.multimesh.instance_count:
			var tr:=m.multimesh.get_instance_transform(i);count+=1
			# Imported color meshes are shared resource objects in simultaneous roots;
			# exact mesh RID + source transform proves original material/LOD streams retained.
			values.append(str(mesh.get_rid())+":"+str(tr))
	values.sort()
	return {"signature":values,"instances":count,"color_triangles":triangles,"static_shadow_triangles":shadow,"batches":batches,"proxy_batches":proxy_batches}
func run()->void:
	var a:=Art.new();var b:=Art.new()
	b.set_park_optimization(true)
	var totals={}
	for art_mode in ["stock","spatial"]:
		totals[art_mode]={"color_triangles":0,"static_shadow_triangles":0,"batches":0,"proxy_batches":0}
	for id:String in P.cells():
		var n0:=a.build_cell(id,0);root.add_child(n0)
		var n1:=b.build_cell(id,0);root.add_child(n1)
		var med:=a.build_cell(id,1);root.add_child(med)
		var x:=signature(n0);var y:=signature(n1)
		check(x.signature==y.signature,"original color transforms+mesh RID "+id)
		check(x.static_shadow_triangles==y.static_shadow_triangles,"exact original shadow geometry "+id)
		for shape in [["stock",x],["spatial",y]]:
			for k in totals[shape[0]]:totals[shape[0]][k]+=int(shape[1][k])
		check(b.retier_cell(n1,id,1),"full demotion "+id)
		check(signature(n1).signature==signature(med).signature,"demoted exact medium trees "+id)
		check(b.retier_cell(n1,id,0),"warm promotion "+id)
		check(signature(n1).signature==x.signature,"restored exact full trees "+id)
		check(not a.retier_cell(med,id,0),"cold medium must not pretend promotable "+id)
		for n in [n0,n1,med]:n.free()
	print("PARK_GEOMETRY ",JSON.stringify({"failure_count":failures.size(),"failures":failures,"full_cell_totals":totals,"note":"static triangle totals; no frame/GPU claim"}))
	quit(0 if failures.is_empty() else 1)
