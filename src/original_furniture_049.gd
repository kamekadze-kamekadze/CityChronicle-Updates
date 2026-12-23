extends RefCounted
## Complete authored generation-483 furniture modules. Each is fitted to the
## old saved item footprint, with independent materials for the existing
## paint/finish UI and explicitly mapped physical animation contact points.
const Arch:=preload("res://benchmark/architecture_483.gd")
const CityArt:=preload("res://city_art_049.gd")
const Styles:=preload("res://styles.gd")
const ASSETS:="res://assets/city_original_049/furniture/"
const HEIGHTS:Dictionary={"bed":1.58,"sofa":1.47,"chair":1.28,"table":.81,"low":.56,"fridge":2.05,"wc":1.05,"shower":2.38,"basin":1.18,"washer":1.1,"lamp":1.83,"plant":1.20,"rug":.035,
	"counter":1.04,"drawer":1.07,"oven":1.08,"micro":1.49,"hood":2.43,"kettle":1.46,"office":1.26,"pc":1.72,"art":1.82,"mirror":1.92,"bath":.99,"pendant":.75,"switcher":1.32,"vacuum":.30,"vase":.92,"runner":.035,"pouf":.635,"chest":1.20,"night":.66,"bench":1.04,"linen":1.90,"stove":1.13,"sink":1.44,"mat":.035,"desk":1.72,"shelf":1.88,"coffee":1.81,"tv":1.32}
const PAID_GEOMETRY:=["bed","sofa","chair","bench","pouf","table","low","desk","rug","mat","lamp","fridge","washer","stove","pendant","shelf","night","chest","linen","tv","coffee","sink","wc","shower","office","pc"]
const ALIASES:Dictionary={"mat":"rug","runner":"rug"}
const PAID_CONTACTS:Dictionary={"style1_office":Vector3(0,.58,0),"style2_office":Vector3(0,.58,0),"style3_office":Vector3(0,.58,0),"style4_office":Vector3(0,.58,0),"style1_bed":Vector3(0,0.864,0),"style1_bench":Vector3(0,0.65,0.11),"style1_chair":Vector3(0,0.61,0.11),"style1_lamp":Vector3(0,1.52,0),"style1_pendant":Vector3(0,1.82,0),"style1_pouf":Vector3(0,0.61,0),"style1_shower":Vector3(0,0.29,0.05),"style1_sofa":Vector3(-0.735,0.61,0.11),"style1_wc":Vector3(0,0.689,0.11),"style2_bed":Vector3(0,0.864,0),"style2_bench":Vector3(0,0.61,0.11),"style2_chair":Vector3(0,0.61,0.11),"style2_lamp":Vector3(0,1.52,0),"style2_pendant":Vector3(0,1.82,0),"style2_pouf":Vector3(0,0.6,0.11),"style2_shower":Vector3(0,0.29,0.05),"style2_sofa":Vector3(0,0.61,0.11),"style2_wc":Vector3(0,0.689,0.11),"style3_bed":Vector3(0,0.864,0),"style3_bench":Vector3(0,0.61,0.11),"style3_chair":Vector3(0,0.61,0.11),"style3_lamp":Vector3(0,1.52,0),"style3_pendant":Vector3(0,1.82,0),"style3_pouf":Vector3(0,0.61,0),"style3_shower":Vector3(0,0.16,0.05),"style3_sofa":Vector3(-0.735,0.61,0.11),"style3_wc":Vector3(0,0.689,0.11),"style4_bench":Vector3(0,0.61,0.11),"style4_chair":Vector3(0,0.61,0.11),"style4_lamp":Vector3(0,1.52,0),"style4_pendant":Vector3(0,1.82,0),"style4_pouf":Vector3(0,0.61,0),"style4_shower":Vector3(0,0.29,0.05),"style4_sofa":Vector3(-0.3675,0.61,0.11),"style4_wc":Vector3(0,0.689,0.11)}
const SURFACE_POINTS:Dictionary={"bed":Vector3(-4.77,.916,-1.615),"sofa":Vector3(-3.64,.725,.76),"chair":Vector3(-5.23,.74,2.35),"wc":Vector3(3.31,.727,-3.69),"shower":Vector3(5.37,.370,-3.60),"lamp":Vector3(-5.37,1.47,.18),
	"office":Vector3(0,.58,0),"bench":Vector3(0,.5225,0),"pouf":Vector3(0,.645,0),"pendant":Vector3(0,1.80,0)}
const WOOD_MATERIALS:=["wood","oak","oak_dark"]
const FABRIC_MATERIALS:=["linen","wool","sage","teal","boucle","olivecloth","satin","quilt","ribbed","knit","sateen","ochre"]
const FRAME_MATERIALS:=["brass","copper","graphite"]
static func apply_style_material(material:StandardMaterial3D,item:String,style:int):
	var name:=material.resource_name
	if item in ["mat","runner"] and name in FABRIC_MATERIALS:
		material.albedo_color=material.albedo_color.lerp(Color("718e95") if item=="mat" else Color("9d7258"),.48)
	if style<1 or style>4:return
	# The existing catalogue IDs/palettes are preserved. The original
	# full PBR geometry remains in place; textures/normal maps are retained.
	if WOOD_MATERIALS.has(name):
		material.albedo_color=material.albedo_color.lerp(Color(Styles.WOOD[style]),.68)
	elif FABRIC_MATERIALS.has(name):
		material.albedo_color=material.albedo_color.lerp(Color(Styles.FABRIC[style]),.65)
	elif FRAME_MATERIALS.has(name):
		material.albedo_color=material.albedo_color.lerp(Color(Styles.FRAME[style]),.58)
	elif name in ["cream","terrazzo","porcelain","stone","plaster","ceramic"]:
		material.albedo_color=material.albedo_color.lerp(Color(Styles.FRAME[style]),.27)
	elif name=="steel":
		material.albedo_color=material.albedo_color.lerp(Color(Styles.FRAME[style]),.18)
	elif name=="warm":
		material.albedo_color=material.albedo_color.lerp(Color(Styles.LIGHT[style]),.45)
static func install(stage:Node3D,item:String,footprint:Vector2,quality:Dictionary,style:=0,direct_quality:=true)->Dictionary:
	if not HEIGHTS.has(item):return {}
	var path:=ASSETS+String(ALIASES.get(item,item))+".glb"
	var variant:=style>0 and style<=4 and item in PAID_GEOMETRY and not (item=="bed" and style==4)
	if variant:path=ASSETS+"style%d_%s.glb"%[style,String(ALIASES.get(item,item))]
	if not ResourceLoader.exists(path):return {}
	var model:=Arch._instantiate("furniture_"+item,path,int(quality.texture_tier) if direct_quality else 2,int(quality.textures) if direct_quality else 0)
	var source:=CityArt.bounds(CityArt.local_meshes(model))
	if minf(source.size.x,minf(source.size.y,source.size.z))<.001:
		model.free()
		return {}
	if item=="bed" and style==4:
		var extra_path:=ASSETS+"style4_bed_canopy.glb"
		if not ResourceLoader.exists(extra_path):model.free();return {}
		var addon:=Arch._instantiate("furniture_bed_canopy",extra_path,int(quality.texture_tier) if direct_quality else 2,int(quality.textures) if direct_quality else 0)
		if CityArt.local_meshes(addon).is_empty():addon.free();model.free();return {}
		model.add_child(addon)
		# Preserve original base-bed fit and contact, but verify the complete
		# canopy envelope against the reserved saved footprint and ceiling.
		var combined:=CityArt.bounds(CityArt.local_meshes(model))
		var proposed_fit:=Vector3(footprint.x,float(HEIGHTS[item]),footprint.y)/source.size
		var proposed_origin:=Vector3(source.get_center().x,source.position.y,source.get_center().z)
		var box:=Transform3D(Basis.from_scale(proposed_fit),-proposed_origin*proposed_fit)*combined
		if box.position.x < -footprint.x*.5-.01 or box.end.x>footprint.x*.5+.01 or box.position.z < -footprint.y*.5-.01 or box.end.z>footprint.y*.5+.01 or box.end.y>2.48:
			model.free();return {}
	var meshes:=model.find_children("*","MeshInstance3D",true,false)
	# Each original authored mesh is a single material group. Do not drop
	# material slots or silently substitute primitive fallback on a valid import.
	for mesh in meshes:
		if mesh.mesh==null or mesh.mesh.get_surface_count()!=1:
			model.free()
			return {}
	# Distinct authored paid pieces retain real vertical dimensions, rather
	# than stretching a shorter headboard or low-backed seat to the old base.
	var target:=Vector3(footprint.x,source.size.y if variant else float(HEIGHTS[item]),footprint.y)
	var fit:=target/source.size
	var origin:=Vector3(source.get_center().x,source.position.y,source.get_center().z)
	var offset_y:=1.73 if item=="pendant" else 0.0
	var mapping:=Transform3D(Basis.from_scale(fit),-origin*fit+Vector3(0,offset_y,0))
	var result:Dictionary={"module":item,"source_path":path,"triangles":0,"style":style,"canopy":item=="bed" and style==4,"variant_geometry":variant}
	var contact:Variant=SURFACE_POINTS.get(item)
	if variant:
		contact=PAID_CONTACTS.get("style%d_%s"%[style,item])
	if contact is Vector3:
		var local:Vector3=mapping*contact
		if item in ["sofa","chair","wc","office","bench","pouf"]:
			result.seat_height=local.y
			result.seat_offset=Vector3(local.x,.1,local.z)
		elif item=="bed":result.bed_surface=local.y
		elif item=="shower":result.shower_tray=local.y
		elif item in ["lamp","pendant"]:result.fixture_y=local.y
	if not direct_quality:Arch.set_material_quality(model,int(quality.texture_tier),int(quality.textures))
	stage.add_child(model)
	for mesh in meshes:
		var t:Transform3D=mesh.transform
		var ancestor:=mesh.get_parent()
		while ancestor!=model and ancestor is Node3D:
			t=ancestor.transform*t
			ancestor=ancestor.get_parent()
		var base:=mesh.get_surface_override_material(0) as StandardMaterial3D
		if base==null:base=mesh.mesh.surface_get_material(0) as StandardMaterial3D
		var material:=base.duplicate() as StandardMaterial3D if base!=null else StandardMaterial3D.new()
		apply_style_material(material,item,style)
		# A single instance override is necessary for the existing paint UI.
		# Keeping an additional surface override on the same mesh reproduced
		# the renderer's null-material cleanup errors on catalogue removal.
		mesh.set_surface_override_material(0,null)
		mesh.material_override=material
		mesh.set_meta("original_furniture_049",item)
		if item in ["lamp","pendant"] and material.resource_name=="warm":
			mesh.set_meta("fixture_shade",true)
			material.emission_enabled=true
			material.emission_energy_multiplier=0.
		if mesh.has_meta("lod_detail"):mesh.visible=int(quality.detail)>=int(mesh.get_meta("lod_detail"))
		result.triangles+=mesh.mesh.surface_get_array_index_len(0)/3
		mesh.reparent(stage,false)
		mesh.transform=mapping*t
	model.free()
	return result

static func apply_quality(group:Node3D,quality:Dictionary,finish:int):
	for mesh in group.find_children("*","MeshInstance3D",true,false):
		if mesh.material_override is StandardMaterial3D:
			var mat:StandardMaterial3D=mesh.material_override
			var custom_grain:Texture2D=mat.albedo_texture if finish==2 else null
			Arch.configure_material_quality(mat,int(quality.texture_tier),int(quality.textures))
			# Update normal/texture tiers even for paid finishes. The 128x64
			# custom wood-grain albedo is a user-selected finish and survives
			# all profiles while roughness is intentionally uniform.
			if finish==1:
				mat.roughness=.18;mat.metallic=.48;mat.roughness_texture=null
			elif finish==2:
				mat.albedo_texture=custom_grain;mat.roughness=.96;mat.roughness_texture=null
		if mesh.has_meta("lod_detail"):mesh.visible=int(quality.detail)>=int(mesh.get_meta("lod_detail"))


## Original apartment finishes use the same approved PBR image files,
## existing saved tint, and metre-scale world UV across actual wall/floor
## segments. A cache keeps material identity stable when room is rebuilt.
static var surface_cache:Dictionary={}
static func finish_material(kind:String,tint:Color,quality:Dictionary)->StandardMaterial3D:
	var key:=kind+":"+tint.to_html()
	var m:=surface_cache.get(key) as StandardMaterial3D
	if m==null:
		m=StandardMaterial3D.new()
		m.resource_name=kind
		m.albedo_color=tint
		m.roughness=.88 if kind=="plaster" else (.72 if kind=="oak" else .76)
		m.uv1_triplanar=true
		m.uv1_world_triplanar=true
		m.uv1_scale=Vector3(.50,1./.75,.50) if kind=="brick" else Vector3.ONE*(1./2.35 if kind=="plaster" else (1./2.1 if kind=="oak" else 1./2.15))
		surface_cache[key]=m
	Arch.configure_material_quality(m,int(quality.texture_tier),int(quality.textures))
	return m

static func apply_surface_quality(quality:Dictionary):
	for m in surface_cache.values():
		Arch.configure_material_quality(m,int(quality.texture_tier),int(quality.textures))

static var window_material:StandardMaterial3D
static func original_glass()->StandardMaterial3D:
	if window_material==null:
		window_material=StandardMaterial3D.new()
		window_material.resource_name="clear"
		window_material.albedo_color=Color("9cb1b13d")
		window_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		window_material.roughness=.21
		window_material.metallic=.17
	return window_material
