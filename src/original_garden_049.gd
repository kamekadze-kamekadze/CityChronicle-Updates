extends RefCounted
## Reuses the exact approved 483 trees and independently authored leaves,
## clustered by location without decimation. Only visual placement changes.
const Arch=preload("res://benchmark/architecture_483.gd")
const CityArt=preload("res://city_art_049.gd")
const Art=preload("res://original_furniture_049.gd")
const ASSETS="res://assets/city_original_049/"
var templates:Dictionary={}
var rows:Dictionary={}
var paving:Dictionary={}
var counts:Dictionary={}
var quality:Dictionary={}
func prepare(ids:Array,settings:Dictionary)->bool:
	quality=settings.duplicate()
	for id in ids:
		var path:String=ASSETS+str(id)+".glb"
		if not ResourceLoader.exists(path):clear();return false
		var model:=Arch._instantiate("garden_"+str(id),path)
		var pieces:=CityArt.local_meshes(model)
		if pieces.is_empty():model.free();clear();return false
		for piece in pieces:
			var mesh:Mesh=piece[0]
			var t:Transform3D=piece[1]
			if mesh.get_surface_count()!=1 or not mesh.surface_get_material(0) is StandardMaterial3D or not t.is_finite() or mesh.surface_get_array_index_len(0)<=0:
				model.free();clear();return false
		for source in model.find_children("*","MeshInstance3D",true,false):
			var actual:Material=source.get_surface_override_material(0)
			if actual==null:actual=source.mesh.surface_get_material(0)
			if not actual is StandardMaterial3D:model.free();clear();return false
		Arch.set_material_quality(model,int(quality.texture_tier),int(quality.textures))
		templates[id]=model
	return true
func clear():
	for item in templates.values():
		if is_instance_valid(item):item.free()
	templates.clear()
func add(id:String,at:Vector3,scale3:Vector3,angle:float=0.,tint:Color=Color.WHITE):
	var tile:=Vector2i(floori(at.x/12.),floori(at.z/12.))
	var key:Array=[id,tile]
	if not rows.has(key):rows[key]=[]
	rows[key].append({"transform":Transform3D(Basis(Vector3.UP,angle).scaled_local(scale3),at),"tint":tint})
	counts[id]=int(counts.get(id,0))+1
func add_paving(at:Vector3,extent:Vector3,tone:Color):
	var key:=tone.to_html()
	if not paving.has(key):paving[key]=[]
	paving[key].append(Transform3D(Basis.from_scale(extent),at))
func finish(parent:Node3D)->Node3D:
	var root:=Node3D.new()
	root.name="OriginalGarden049"
	root.set_meta("original_049_garden",true)
	root.set_meta("original_049_plant_counts",counts.duplicate())
	parent.add_child(root,true)
	for key in rows:
		var model:Node3D=templates[key[0]]
		var entries:Array=rows[key]
		for source in model.find_children("*","MeshInstance3D",true,false):
			var mat:StandardMaterial3D=source.get_surface_override_material(0) as StandardMaterial3D
			if mat==null:mat=source.mesh.surface_get_material(0) as StandardMaterial3D
			# Source variants with identical geometry use actual petal colors
			# via instance color. All surrounding leaves retain source shades.
			var petals:bool=mat.resource_name=="flower_rose"
			if petals:
				mat=mat.duplicate() as StandardMaterial3D
				mat.albedo_color=Color.WHITE
				mat.vertex_color_use_as_albedo=true
			var multi:=MultiMesh.new()
			multi.transform_format=MultiMesh.TRANSFORM_3D
			multi.use_colors=petals
			multi.mesh=source.mesh
			multi.instance_count=entries.size()
			for i in entries.size():
				var relative:Transform3D=source.transform
				var ancestor:Node=source.get_parent()
				while ancestor!=model and ancestor is Node3D:
					relative=ancestor.transform*relative
					ancestor=ancestor.get_parent()
				var t:Transform3D=entries[i].transform*relative
				multi.set_instance_transform(i,t)
				if petals:multi.set_instance_color(i,entries[i].tint)
			var node:=MultiMeshInstance3D.new()
			node.multimesh=multi
			node.material_override=mat
			node.name="Garden_%s_%s"%[key[0],source.name]
			node.set_meta("original_049_garden_asset",key[0])
			node.set_meta("original_049_garden_count",entries.size())
			node.set_meta("original_049_garden_transforms",entries.map(func(e):return e.transform))
			if source.has_meta("lod_detail"):
				node.set_meta("lod_detail",source.get_meta("lod_detail"))
				node.visible=int(quality.detail)>=int(node.get_meta("lod_detail"))
			root.add_child(node,true)
	var cube:=BoxMesh.new()
	for key in paving:
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=cube
		multi.instance_count=paving[key].size()
		for i in multi.instance_count:multi.set_instance_transform(i,paving[key][i])
		var node:=MultiMeshInstance3D.new()
		node.name="GardenPaving"
		node.multimesh=multi
		node.material_override=Art.finish_material("stone",Color(key),quality)
		root.add_child(node,true)
	clear()
	return root
static func apply_quality(root:Node3D,quality:Dictionary):
	for n in root.find_children("*","MultiMeshInstance3D",true,false):
		if n.has_meta("lod_detail"):n.visible=int(quality.detail)>=int(n.get_meta("lod_detail"))
		if n.material_override is StandardMaterial3D:
			Arch.configure_material_quality(n.material_override,int(quality.texture_tier),int(quality.textures))
