extends RefCounted
## Opt-in experiment prompted by GameOptimizer live/material-per-object.
## World architecture only. Imported material identity and all stored
## rendering properties must be equal; exclude all mutable facade paints,
## emitters, room furniture, characters, transport, transparent materials.
var reused:=0
var mismatches:=0
var eligible:=0
var records:Array[Dictionary]=[]
var pool:Dictionary={}
const EXCLUDED=["cream","lightglass","warm"]
const QUALITY_FIELDS=["albedo_texture","normal_enabled","normal_scale","normal_texture","roughness_texture","texture_filter"]
static func requested()->bool:
	return "--optimizer-share-static-materials-049" in OS.get_cmdline_user_args()

static func comparable(m:StandardMaterial3D)->bool:
	return m!=null and not m.resource_name in EXCLUDED and m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not m.emission_enabled and m.next_pass==null

static func properties(m:StandardMaterial3D,immutable_only:=false)->Dictionary:
	var out:Dictionary={}
	for p in m.get_property_list():
		var name:String=p.name
		if not int(p.usage)&PROPERTY_USAGE_STORAGE:continue
		if name in ["resource_path","resource_scene_unique_id","metadata/optimizer_shared_static_049","metadata/optimizer_quality_key_049"]:continue
		if immutable_only and name in QUALITY_FIELDS:continue
		out[name]=m.get(name)
	return out

func install(roots:Array):
	if not requested():return
	for root in roots:
		if not is_instance_valid(root):continue
		for node in root.find_children("*","MeshInstance3D",true,false):
			var mesh:Mesh=node.mesh
			if mesh==null or node.material_override!=null or node.material_overlay!=null:continue
			for i in mesh.get_surface_count():
				var m:=node.get_surface_override_material(i) as StandardMaterial3D
				var base:=mesh.surface_get_material(i) as StandardMaterial3D
				if not comparable(m) or base==null:continue
				eligible+=1
				var key:int=base.get_instance_id()
				var props:=properties(m)
				var match_material:StandardMaterial3D=null
				for entry in pool.get(key,[]):
					if entry.props==props:
						match_material=entry.material
						break
				if match_material==null:
					if not pool.has(key):pool[key]=[]
					pool[key].append({"material":m,"props":props})
					continue
				if match_material==m:continue
				if properties(match_material)!=props:
					mismatches+=1
					continue
				node.set_surface_override_material(i,match_material)
				match_material.set_meta("optimizer_shared_static_049",true)
				records.append({"node":weakref(node),"surface":i,"material":match_material,"immutable":properties(match_material,true)})
				reused+=1
	pool.clear()
	print("OPTIMIZER_MATERIAL_SHARED eligible=",eligible," reused=",reused," mismatches=",mismatches)

func verify_current()->bool:
	for entry in records:
		var node:MeshInstance3D=entry.node.get_ref()
		if not is_instance_valid(node):continue
		var m:=node.get_surface_override_material(entry.surface) as StandardMaterial3D
		if m!=entry.material:return false
		var current:=properties(m,true)
		current.erase("metadata/optimizer_quality_key_049")
		var before:Dictionary=entry.immutable.duplicate()
		before.erase("metadata/optimizer_quality_key_049")
		if current!=before:return false
	return true
