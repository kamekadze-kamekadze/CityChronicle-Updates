extends SceneTree
const Art=preload("res://new_city_050/district_art.gd")
var errors:=0
func check(ok:bool,why:String)->void:
	if not ok:errors+=1;printerr("FAIL ",why)
func _initialize():run.call_deferred()
func snapshot(node:Node3D)->Dictionary:
	var result:Dictionary={}
	for m:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		for i in m.mesh.get_surface_count():
			var mat:=m.get_surface_override_material(i) as StandardMaterial3D
			if mat==null:continue
			var values:Dictionary={}
			for p:Dictionary in mat.get_property_list():
				if not (int(p.usage)&PROPERTY_USAGE_STORAGE):continue
				if p.name in ["resource_local_to_scene","resource_name","resource_path","script"]:continue
				var v=mat.get(p.name)
				if v is Resource:values[p.name]=[v.get_class(),v.resource_path]
				else:values[p.name]=v
			result[str(node.get_path_to(m))+":"+str(i)]=values
	return result
func run():
	var baseline:=Art.new()
	var candidate:=Art.new();candidate.set_landmark_finish_reuse(true)
	var golden:Dictionary={}
	var hits:=0
	for path:String in [Art.APT,Art.CAFE]:
		for detail in 2:
			var before:=baseline._landmark(path,Vector3.ZERO,detail)
			golden[path+str(detail)]=snapshot(before)
			before.free()
	for cycle in 3:
		for path:String in [Art.APT,Art.CAFE]:
			for detail in 2:
				var node:=candidate._landmark(path,Vector3.ZERO,detail)
				check(snapshot(node)==golden[path+str(detail)],"all stored material parameters exact "+path)
				node.free()
		check(candidate._landmark_finishes.size()<=Art.LANDMARK_FINISH_CAP,"bounded cache")
		for key in candidate._landmark_finishes:
			var rec:Dictionary=candidate._landmark_finishes[key]
			check(rec.base is StandardMaterial3D and rec.finish is StandardMaterial3D and rec.base.get_instance_id()==key,"exact identity; no meshes or Nodes")
			check(candidate._landmark_finish(rec.base)==rec.finish,"stable finish handle")
	var retained:=candidate._landmark_finishes.size()
	hits=candidate._landmark_finish_hits
	var before_refs:Array[WeakRef]=[]
	for row in candidate._landmark_finishes.values():before_refs.append(weakref(row.finish))
	candidate.set_landmark_finish_reuse(false)
	check(candidate._landmark_finishes.is_empty(),"disable releases cache")
	for ref in before_refs:check(ref.get_ref()==null,"released cached finish after all roots freed")
	print("LANDMARK_FINISH_CONTRACT ",JSON.stringify({"errors":errors,"retained":retained,"hits":hits}))
	quit(0 if errors==0 else 1)
