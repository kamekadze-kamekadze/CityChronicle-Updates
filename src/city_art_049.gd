extends RefCounted
## Main-world presentation adapter. No simulation, persistence or physics writes.
const SURFACES := preload("res://surface_library_048.gd")
const MODELS := {
	"house": preload("res://assets/city_049/house_upper.glb"),
	"tree": preload("res://assets/city_049/tree.glb"),
	"sofa": preload("res://assets/city_049/sofa.glb"),
	"bed": preload("res://assets/city_049/bed.glb"),
	"bench": preload("res://assets/city_049/bench.glb"),
	"espresso": preload("res://assets/city_049/espresso.glb"),
	"taxi": preload("res://assets/city_049/taxi.glb"),
	"bus": preload("res://assets/city_049/bus.glb"),
}
const MAP := {"brick":"brick","cream":"plaster","plaster":"plaster","concrete":"concrete","stone":"concrete","oak":"wood","oak_dark":"wood","boucle":"fabric","olivecloth":"fabric","satin":"fabric","sateen":"fabric"}
static var finish_cache := {}
static var tire := CylinderMesh.new()
static var hub := CylinderMesh.new()

static func finish(base: StandardMaterial3D, vehicle_color: Color = Color.TRANSPARENT) -> StandardMaterial3D:
	var key := str(base.get_instance_id()) + ":" + vehicle_color.to_html()
	if finish_cache.has(key): return finish_cache[key]
	var mat := base.duplicate() as StandardMaterial3D
	var n := str(base.resource_name)
	if n in MAP:
		var kind: String = MAP[n]
		var shared := SURFACES.surface(kind,base.albedo_color,kind,true)
		mat = shared
	elif "Taxi yellow" in n and vehicle_color.a > 0:
		mat.albedo_color = vehicle_color
		mat.metallic = 0.05
		mat.roughness = 0.34
	elif "glazing" in n.to_lower() or n.begins_with("Neutral UV laminate"):
		# The main-world camera never boards a rendered cabin. Preserve a
		# consistent tinted opaque window rather than show the absent lab seats.
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.albedo_color = Color("314b56")
		mat.metallic = 0.08
		mat.roughness = 0.31
	finish_cache[key] = mat
	return mat

static func local_meshes(source: Node3D) -> Array:
	var result: Array = []
	for node in source.find_children("*","MeshInstance3D",true,false):
		if node.mesh == null: continue
		var t: Transform3D = node.transform
		var p: Node = node.get_parent()
		while p != source and p is Node3D:
			t = p.transform*t
			p=p.get_parent()
		result.append([node.mesh,t,str(node.name)])
	return result

static func bounds(pieces: Array) -> AABB:
	var result := AABB()
	var first := true
	for piece in pieces:
		var box: AABB = piece[1] * piece[0].get_aabb()
		result = box if first else result.merge(box)
		first=false
	return result

static func fitted(parent: Node3D,id: String,at: Vector3,dims: Vector3,rotation_y := 0.0, private_colors := false,color := Color.TRANSPARENT) -> Node3D:
	var source := (MODELS[id] as PackedScene).instantiate() as Node3D
	var pieces := local_meshes(source)
	source.free()
	if pieces.is_empty(): return null
	var aabb := bounds(pieces)
	if minf(aabb.size.x,minf(aabb.size.y,aabb.size.z)) <= .001: return null
	if id in ["taxi","bus"]:
		var end_y := aabb.end.y
		aabb.position.y=0.0
		aabb.size.y=end_y
	var root := Node3D.new()
	root.name = "CityArt049_"+id
	root.set_meta("city_art_049",id)
	parent.add_child(root)
	root.position=at
	root.rotation.y=rotation_y
	root.scale=dims/aabb.size
	var origin := Vector3(aabb.get_center().x,aabb.position.y,aabb.get_center().z)
	root.set_meta("source_origin",origin)
	for piece in pieces:
		var visual := MeshInstance3D.new()
		visual.name=piece[2]
		visual.mesh=piece[0]
		var t: Transform3D=piece[1]
		t.origin-=origin
		visual.transform=t
		for i in visual.mesh.get_surface_count():
			var base := visual.mesh.surface_get_material(i) as StandardMaterial3D
			if base==null: continue
			var material := finish(base,color)
			if private_colors:
				# A furniture finish is mutable (paint, varnish). Keep baked albedo, no normal/roughness tier state.
				var own := material.duplicate() as StandardMaterial3D
				own.normal_enabled=false
				own.normal_texture=null
				own.roughness_texture=null
				own.albedo_texture=preload("res://benchmark/architecture482_assets/boucle_base_512.jpg") if str(base.resource_name) in ["boucle","olivecloth","sateen","satin"] else base.albedo_texture
				visual.set_surface_override_material(i,own)
			else: visual.set_surface_override_material(i,material.duplicate() if str(base.resource_name)=="lightglass" else material)
		if private_colors and visual.mesh.get_surface_count()==1:
			visual.material_override=visual.get_surface_override_material(0)
		root.add_child(visual)
	return root

static func furniture(stage: Node3D,id: String,dims: Vector3) -> bool:
	var root := fitted(stage,id,Vector3.ZERO,dims,0.0,true)
	if root==null: return false
	# The furniture code recolors/rescales these exact mesh nodes and stores
	# an unchanged group/anchor. Do not introduce new objects into the plan.
	for n in root.get_children():
		var t: Transform3D=root.transform*n.transform
		n.reparent(stage,false);n.transform=t
	root.free()
	return true

static func house(parent: Node3D) -> Node3D:
	var model := fitted(parent,"house",Vector3(6,3.10,-1.90),Vector3(8.40,12.38,7.52))
	if model==null: return null
	# Existing ground floor, sign, front door and cutaway remain untouched.
	for node in parent.get_children():
		if node!=model and node is MeshInstance3D and node.position.y>3.25:
			node.hide()
	return model

static func trees(parent: Node3D,positions: Array) -> void:
	var cells := {}
	for v:Vector3 in positions:
		var id:=Vector2i(floori((v.x+8)/16),floori((v.z+8)/16))
		if not cells.has(id): cells[id]=[]
		cells[id].append(v)
	for cell in cells.values(): _tree_cluster(parent,cell)

static func _tree_cluster(parent:Node3D,positions:Array) -> void:
	var scene := (MODELS.tree as PackedScene).instantiate() as Node3D
	var pieces := local_meshes(scene)
	scene.free()
	if pieces.is_empty(): return
	var aabb := bounds(pieces)
	var origin:=Vector3(aabb.get_center().x,aabb.position.y,aabb.get_center().z)
	for piece in pieces:
		# Near foliage from source, not the extra fine layer of the lab.
		if str(piece[2]).begins_with("DetailFine"): continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=piece[0]
		mm.instance_count=positions.size()
		for i in positions.size():
			var v:Vector3=positions[i]
			var scale3:=Vector3(0.72,0.86,0.72)*(0.91+float(i%3)*.085)
			var basis:=Basis(Vector3.UP,float(i)*2.399).scaled_local(scale3)
			var local:Transform3D=piece[1];local.origin-=origin
			mm.set_instance_transform(i,Transform3D(basis,v)*local)
		var visual:=MultiMeshInstance3D.new()
		visual.name="CityArt049Tree_"+str(piece[2])
		visual.multimesh=mm
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if str(piece[2]).begins_with("TreeLeaves"): visual.set_meta("distant_decor",true)
		parent.add_child(visual)

static func vehicle(parent:Node3D,bus:bool,taxi:bool,color:Color) -> bool:
	var id:="bus" if bus else "taxi"
	var model:=fitted(parent,id,Vector3.ZERO,Vector3(1.40,2.04,3.08) if bus else Vector3(1.28,1.35,2.96),PI*.5,false,Color("edc05a") if taxi else color)
	if model==null: return false
	# The original traffic root's length and width determine safety gaps.
	# Wheel coordinates remain in the procedural traffic bounding box.
	for child in parent.get_children():
		if child!=model and child is MeshInstance3D: child.hide()
	# Source wheel apertures and wheel centres are preserved in the same fitted
	# transform as the body. No arbitrary world-space axle or radius.
	tire.top_radius=1;tire.bottom_radius=1;tire.height=1;tire.radial_segments=16
	hub.top_radius=1;hub.bottom_radius=1;hub.height=1;hub.radial_segments=16
	var radius := .49 if bus else .345
	var axle_x := 1.046 if bus else .84
	var axle_z: Array = [-3.56,3.5] if bus else [-1.49,1.455]
	var origin:Vector3=model.get_meta("source_origin")
	for wheel_mesh in [tire,hub]:
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=wheel_mesh;multi.instance_count=4
		var slot:=0
		for x in [-axle_x,axle_x]:
			for z in axle_z:
				var r:float=radius if wheel_mesh==tire else radius*.62
				var width:float=(.27 if bus else .211)+(.01 if wheel_mesh==hub else 0.0)
				var rot:=Basis(Vector3.BACK,PI/2).scaled_local(Vector3(r,width,r))
				multi.set_instance_transform(slot,Transform3D(rot,Vector3(x,radius,z)-origin));slot+=1
		var mi:=MultiMeshInstance3D.new();mi.multimesh=multi
		mi.material_override=SURFACES.surface("plastic" if wheel_mesh==tire else "metal",Color("24292c") if wheel_mesh==tire else Color("b2b7b8"))
		model.add_child(mi)
	if taxi:
		var sign_mesh:=BoxMesh.new();sign_mesh.size=Vector3(.42,.14,.27)
		var sign_node:=MeshInstance3D.new();sign_node.mesh=sign_mesh;sign_node.position=Vector3(0,1.40,0)
		sign_node.material_override=SURFACES.surface("plastic",Color("eac477"))
		parent.add_child(sign_node)
	return true
