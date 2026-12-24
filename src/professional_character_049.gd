extends RefCounted
## Shared approved lab assets. This is an internal integration candidate only;
## no public switch until all existing appearances, roles and crowd lanes pass.
const RigTrace=preload("res://npc_rig_trace.gd")
const FULL := "res://benchmark/character483_assets/arianna_483.glb"
const LOD := "res://benchmark/character483_assets/arianna_483_lod.glb"
const MOTION := "res://assets/characters/arianna_483_motion.res"
const VARIANTS := "res://assets/city_original_049/characters/"
const PackedCrowd:=preload("res://professional_crowd_pack_049.gd")
const Workwear:=preload("res://professional_clothing.gd")
const CLIPS := ["idle","walk","run","stop","talk","turn"]
const MATERIAL_LIMIT := 160
static var models: Dictionary = {}
static var materials: Dictionary = {}
static var motion: AnimationLibrary
static var variant_motions:Dictionary={}
static var atlas_textures:Dictionary={}
static var footwear_meshes:Dictionary={}
static var hair_templates:Dictionary={}
# Resources and animation libraries are immutable imported assets. Validate once
# per actual resource pair; wardrobe/skin shaping never changes the rig paths.
const MOTION_VALIDATION_LIMIT := 16
static var validated_motion_pairs:Dictionary={}

## Do not silently give every resident the same face, sex or costume.
## These are deliberately narrow validation cases, not a public policy.
static func variant_key(look:Dictionary={}) -> String:
	var sex: String="female" if int(look.get("sex",1))==1 else "male"
	var band:=int(look.get("band",2))
	var age:String="child" if band==0 else ("old" if band==3 else "young")
	return sex+"_"+age
static func supports(look: Dictionary) -> bool:
	# All sex/age bases now have a professional 48-bone source. Additional
	# hairstyles/costume shapes remain guarded until their actual assets pass.
	return look.get("hair") is Color and look.get("eyes") is Color and int(look.get("sex",-1)) in [0,1] and int(look.get("band",-1)) in [0,1,2,3] and int(look.get("hat",-1)) in [0,1,2,3] and int(look.get("hair_shape",-1)) in [0,1,2] and int(look.get("face",-1)) in [0,1,2] and (Workwear.OUTFITS.has(str(look.get("uniform",""))) or (str(look.get("uniform","")).is_empty() and int(look.get("top_shape",-1)) in [0,1,2,3] and int(look.get("pants_shape",-1)) in [0,1,2,3] and int(look.get("shoe_shape",-1)) in [0,1,2,3]))

static func _motion_for(look:Dictionary={}) -> AnimationLibrary:
	var key:=variant_key(look)
	if key=="female_young":
		if motion==null and ResourceLoader.exists(MOTION,"AnimationLibrary"):motion=RigTrace.load_exact(MOTION) as AnimationLibrary
		return motion
	if not variant_motions.has(key):
		var path:=VARIANTS+key+"/motion.res"
		variant_motions[key]=RigTrace.load_exact(path) as AnimationLibrary if ResourceLoader.exists(path,"AnimationLibrary") else null
	return variant_motions[key] as AnimationLibrary

static func motion_ready(look:Dictionary={}) -> bool:
	var lib:=_motion_for(look)
	if lib==null:return false
	for key in CLIPS:
		if not lib.has_animation(key):return false
	return true

static func _resource(lod:int,look:Dictionary={}) -> PackedScene:
	var key:=variant_key(look)
	var path:String=FULL if lod==0 else LOD
	if key!="female_young":path=VARIANTS+key+("/arianna_483.glb" if lod==0 else "/arianna_483_lod.glb")
	if not models.has(path):
		models[path]=RigTrace.load_exact(path) as PackedScene if ResourceLoader.exists(path,"PackedScene") else null
	return models[path] as PackedScene

static func atlas(name:String)->Texture2D:
	if not atlas_textures.has(name):
		var path:=VARIANTS+name+".png"
		atlas_textures[name]=RigTrace.load_exact(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null
	return atlas_textures[name] as Texture2D

static func _hair_pack(lod:int,look:Dictionary)->PackedScene:
	var style:=int(look.get("hair_shape",0))
	if style==0 or int(look.get("hat",0))!=0:return null
	var path:=VARIANTS+variant_key(look)+"/hair_"+str(style)+("/arianna_483.glb" if lod==0 else "/arianna_483_lod.glb")
	if not models.has(path):models[path]=RigTrace.load_exact(path) as PackedScene if ResourceLoader.exists(path,"PackedScene") else null
	return models[path] as PackedScene

static func _is_hair(mesh:MeshInstance3D)->bool:
	if mesh.mesh==null:return false
	for s in mesh.mesh.get_surface_count():
		var m:=mesh.mesh.surface_get_material(s)
		if m!=null and m.resource_name.begins_with("Hair •"):return true
	return false

static func _relative_transform(n:Node3D,base:Node3D)->Transform3D:
	var t:=Transform3D.IDENTITY
	while n!=base and n!=null:
		t=n.transform*t
		n=n.get_parent() as Node3D
	return t

# The offline asset is validated against the actual imported source in tests.
# The runtime no longer instantiates a temporary GLB and scans every weight on
# the first appearance. The original validated path remains a fail-closed fallback.
const HAIR_PREPARED_PATH := "res://assets/city_original_049/characters/prepared_hair_0496.res"
static var prepared_hair_catalog:Resource

static func _hair_template(rig:Skeleton3D,lod:int,look:Dictionary)->Dictionary:
	var key:=variant_key(look)+":"+str(look.hair_shape)+":"+str(0 if lod==0 else 1)
	if hair_templates.has(key):return hair_templates[key]
	var template:=_load_prepared_hair(rig,lod,look)
	if template.is_empty():template=_build_hair_template(rig,lod,look)
	if not template.is_empty():hair_templates[key]=template
	return template

static func _load_prepared_hair(rig:Skeleton3D,lod:int,look:Dictionary)->Dictionary:
	var key:=variant_key(look)+"_"+str(look.hair_shape)+"_"+str(0 if lod==0 else 1)
	if prepared_hair_catalog==null:
		if not ResourceLoader.exists(HAIR_PREPARED_PATH):return {}
		prepared_hair_catalog=RigTrace.load_exact(HAIR_PREPARED_PATH)
	if prepared_hair_catalog==null or not prepared_hair_catalog.get("template") is Dictionary:return {}
	var value=prepared_hair_catalog.get("template").get(key,{})
	if not value is Dictionary:return {}
	var head:=rig.find_bone("Head")
	if head<0 or not value.get("rest") is Transform3D or not rig.get_bone_global_rest(head).is_equal_approx(value.rest) or not value.get("meshes") is Array or value.meshes.is_empty():return {}
	var packed:=_hair_pack(lod,look)
	if packed==null:return {}
	var state:=packed.get_state()
	var rows:Array[Dictionary]=[]
	for row in value.meshes:
		if not row is Dictionary or not row.get("skin") is Skin or not row.get("transform") is Transform3D or not row.transform.is_finite() or not row.get("name") is String or row.name.is_empty() or row.skin.get_bind_count()==0:return {}
		var mesh:Mesh
		for i in state.get_node_count():
			if str(state.get_node_path(i))!=row.get("path",""):continue
			for j in state.get_node_property_count(i):
				if state.get_node_property_name(i,j)==&"mesh":
					mesh=state.get_node_property_value(i,j) as Mesh
					break
			break
		if mesh==null or mesh.resource_name!=row.get("mesh_name","") or mesh.get_surface_count()!=row.get("surface_count",0):return {}
		rows.append({"mesh":mesh,"skin":row.skin,"transform":row.transform,"name":row.name})
	return {"rest":value.rest,"meshes":rows}

static func _build_hair_template(rig:Skeleton3D,lod:int,look:Dictionary)->Dictionary:
	var resource:=_hair_pack(lod,look)
	if resource==null:return {}
	var source:=resource.instantiate() as Node3D
	var rs:=source.find_children("*","Skeleton3D",true,false)
	if rs.size()!=1:source.free();return {}
	var source_rig:=rs[0] as Skeleton3D
	var source_head:=source_rig.find_bone("Head")
	var target_head:=rig.find_bone("Head")
	if source_head<0 or target_head<0 or not source_rig.get_bone_global_rest(source_head).is_equal_approx(rig.get_bone_global_rest(target_head)):
		source.free();return {}
	var descriptors:Array[Dictionary]=[]
	for n in source.find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		if not _is_hair(mi) or mi.skin==null:source.free();return {}
		# Resolve each skin binding once. A weighted vertex must still refer
		# to the identical Head binding; unused bones are not rejected.
		var bone_count:=mi.skin.get_bind_count()
		var head_bindings:=PackedByteArray()
		head_bindings.resize(bone_count)
		for bind in bone_count:
			var label:=String(mi.skin.get_bind_name(bind))
			if label.is_empty():
				var bone:=mi.skin.get_bind_bone(bind)
				if bone>=0 and bone<source_rig.get_bone_count():label=source_rig.get_bone_name(bone)
			head_bindings[bind]=int(label=="Head")
		for si in mi.mesh.get_surface_count():
			var a:=mi.mesh.surface_get_arrays(si)
			var joints:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			if joints.size()!=weights.size():source.free();return {}
			for j in joints.size():
				if weights[j]<.0001:continue
				var bind:=joints[j]
				if bind<0 or bind>=bone_count or head_bindings[bind]==0:source.free();return {}
		var skin:=mi.skin.duplicate() as Skin
		for b in skin.get_bind_count():
			var label:=String(skin.get_bind_name(b))
			if label.is_empty():
				var old:=skin.get_bind_bone(b)
				if old>=0 and old<source_rig.get_bone_count():label=source_rig.get_bone_name(old)
			if not label.is_empty() and rig.find_bone(label)>=0:skin.set_bind_bone(b,rig.find_bone(label))
		descriptors.append({"mesh":mi.mesh,"skin":skin,"transform":_relative_transform(mi,source),"name":str(mi.name)})
	var rest:=source_rig.get_bone_global_rest(source_head)
	source.free()
	if descriptors.is_empty():return {}
	return {"rest":rest,"meshes":descriptors}

static func replace_hair(model:Node3D,rig:Skeleton3D,lod:int,look:Dictionary)->bool:
	if int(look.get("hair_shape",0))==0 or int(look.get("hat",0))!=0:return true
	var template:=_hair_template(rig,lod,look)
	if template.is_empty():return false
	var target_head:=rig.find_bone("Head")
	if target_head<0 or not rig.get_bone_global_rest(target_head).is_equal_approx(template.rest):return false
	for node in model.find_children("*","MeshInstance3D",true,false):
		if _is_hair(node):node.free()
	for row in template.meshes:
		var mi:=MeshInstance3D.new()
		mi.name=row.name;mi.mesh=row.mesh;mi.skin=row.skin;mi.transform=row.transform
		model.add_child(mi)
		mi.skeleton=mi.get_path_to(rig)
		mi.set_meta("professional_hair_049",int(look.hair_shape))
	return true

## Keep material features, texture slots, alpha cutout and PBR settings intact.
## The exact approved reference is returned when no colour override is asked.
static func clothes_variant(base: StandardMaterial3D, role: String, colour: Color, texture:Texture2D=null) -> StandardMaterial3D:
	var key := str(base.get_instance_id()) + ":" + role + ":" + colour.to_html()+":"+str(texture.get_instance_id() if texture else 0)
	if not materials.has(key):
		if materials.size() >= MATERIAL_LIMIT: materials.erase(materials.keys().front())
		var variant := base.duplicate() as StandardMaterial3D
		variant.albedo_color = colour
		if texture:
			variant.albedo_texture=texture
			variant.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		materials[key] = variant
	return materials[key]

static func _material_role(name: String) -> String:
	if name.begins_with("Coat •"): return "top"
	if name.begins_with("Trouser •"): return "pants"
	if name == "Footwear • walnut leather": return "shoes"
	if name.begins_with("Skin •"): return "skin"
	if name.begins_with("Eye • projected"): return "eyes"
	if name.begins_with("Hair •") or name.begins_with("Eyebrows •"): return "hair"
	return ""

# Use median swatches measured on the original lab PNGs. Apply the
# same skin gain to hands and face, retaining texture detail. Hair colour
# is bounded to the two dark options until light variants are verified.
static func _relative_tint(base: Color, from: Color, target: Color, limit: float) -> Color:
	var b := base.srgb_to_linear()
	var r := from.srgb_to_linear()
	var t := target.srgb_to_linear()
	return Color(b.r * clampf(t.r / maxf(r.r,0.0001),0.15,limit),
		b.g * clampf(t.g / maxf(r.g,0.0001),0.15,limit),
		b.b * clampf(t.b / maxf(r.b,0.0001),0.15,limit),b.a).linear_to_srgb()

## Use exactly the original skinned footwear geometry, UV, weights,
## material and normal channels. Shape variants change the last height and
## sole width/length across all component meshes consistently.
# A shaped shoe keeps the imported vertex ordering. Preserve the engine's
# actual screen-size LOD index buffers instead of silently discarding them
# when recreating the ArrayMesh. Inflate its error threshold conservatively
# for the source's maximum geometric scale, so detail is never dropped
# earlier merely because the shoe is wider or taller.
static func _source_lods(mesh: ArrayMesh, max_scale: float) -> Dictionary:
	var surface:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	var count:=int(surface.get("vertex_count",0))
	if count<=0:return {}
	var result:Dictionary={}
	var width:=2 if count<=65536 else 4
	for lod in surface.get("lods",[]):
		var bytes:PackedByteArray=lod.index_data
		if bytes.is_empty() or bytes.size()%(width*3)!=0:return {}
		var indices:=PackedInt32Array();indices.resize(bytes.size()/width)
		for j in indices.size():
			var idx:=bytes.decode_u16(j*width) if width==2 else bytes.decode_u32(j*width)
			if idx>=count:return {}
			indices[j]=idx
		var threshold:=float(lod.edge_length)*maxf(1.,max_scale)
		result[threshold]=indices
	return result

static func shape_footwear(root:Node3D,rig:Skeleton3D,look:Dictionary):
	var style:=int(look.get("shoe_shape",0))
	if style==0 or not str(look.get("uniform","")).is_empty():return
	var scale3:Vector3=[Vector3.ONE,Vector3(1.08,.91,1.05),Vector3(1.02,1.22,.98),Vector3(1.10,1.05,1.07)][style]
	var foot_l:=rig.get_bone_global_rest(rig.find_bone("Foot_L")).origin
	var foot_r:=rig.get_bone_global_rest(rig.find_bone("Foot_R")).origin
	for node in root.find_children("*","MeshInstance3D",true,false):
		var source:=node.mesh as ArrayMesh
		if source==null or source.get_surface_count()!=1:continue
		var mat:=source.surface_get_material(0)
		if mat==null or not mat.resource_name.begins_with("Footwear •"):continue
		var key:=str(source.get_instance_id())+":"+str(style)
		if not footwear_meshes.has(key):
			var a:=source.surface_get_arrays(0)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			var t:PackedFloat32Array=a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
			for j in v.size():
				var center:=foot_l if v[j].x>0. else foot_r
				center.y=0.
				center.z=.035
				v[j]=center+(v[j]-center)*scale3
				n[j]=(n[j]/scale3).normalized()
				if t.size()==v.size()*4:
					var tangent:Vector3=(Vector3(t[4*j],t[4*j+1],t[4*j+2])*scale3).normalized()
					for k in 3:t[4*j+k]=tangent[k]
			a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n
			if not t.is_empty():a[Mesh.ARRAY_TANGENT]=t
			var new:=ArrayMesh.new()
			var flags:int=Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if a[Mesh.ARRAY_BONES].size()==v.size()*8 else 0
			new.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],_source_lods(source,maxf(scale3.x,maxf(scale3.y,scale3.z))),flags)
			new.surface_set_material(0,mat)
			if footwear_meshes.size()>=96:footwear_meshes.erase(footwear_meshes.keys().front())
			footwear_meshes[key]=new
		node.mesh=footwear_meshes[key]
		node.set_meta("saved_shoe_style",style)

static func paint(root: Node3D, look: Dictionary, shadowed: bool):
	for n in root.find_children("*","MeshInstance3D",true,false):
		var mesh := n as MeshInstance3D
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadowed else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null: continue
			var role := _material_role(base.resource_name)
			if role.is_empty() or not look.get(role) is Color: continue
			var colour: Color = look[role]
			var texture:Texture2D
			if role=="skin":
				if base.resource_name.begins_with("Skin • calibrated"):
					texture=atlas("skin_blush_normalized" if int(look.get("face",0))==2 else "skin_face_normalized")
				else:colour=colour.darkened(.10)
			elif role=="hair":
				if base.resource_name.begins_with("Eyebrows •"):
					colour=colour.darkened(.24)
				else:
					texture=atlas("scalp_neutral" if base.resource_name.begins_with("Hair • continuous") else "hair_neutral")
			elif role=="eyes":
				var colours=[Color("604139"),Color("618486"),Color("4d674c"),Color("453833")]
				var index:=colours.find(colour)
				texture=atlas("iris_"+["brown","blue","green","dark"][maxi(index,0)])
				colour=Color.WHITE
			if String(base.resource_name).ends_with("seams"): colour=colour.darkened(0.25)
			if String(base.resource_name).ends_with("topstitch"): colour=colour.lightened(0.15)
			var cache_role:=role
			if role=="pants":cache_role+=":"+str(look.get("pants_shape",0))
			if role=="shoes":cache_role+=":"+str(look.get("shoe_shape",0))
			var material:=clothes_variant(base,cache_role,colour,texture)
			if role=="pants" and int(look.get("pants_shape",0))!=0:material.roughness=[.78,.87,.82,.92][int(look.pants_shape)]
			if role=="shoes" and int(look.get("shoe_shape",0))!=0:material.roughness=[.47,.69,.47,.61][int(look.shoe_shape)]
			mesh.set_surface_override_material(i,material)

static func create(lod: int, look: Dictionary, shadowed: bool, packed_far:=false) -> Node3D:
	if not supports(look) or not motion_ready(look): return null
	var resource := _resource(lod,look)
	var library:=_motion_for(look)
	if resource == null: return null
	var stage:=RigTrace.start()
	var model := resource.instantiate() as Node3D
	RigTrace.end(&"instantiate",stage)
	if model == null: return null
	stage=RigTrace.start()
	var rig_nodes := model.find_children("*","Skeleton3D",true,false)
	if rig_nodes.size()!=1: model.free();return null
	var rig := rig_nodes[0] as Skeleton3D
	RigTrace.end(&"skeleton_discovery",stage)
	stage=RigTrace.start()
	if not replace_hair(model,rig,lod,look):model.free();return null
	RigTrace.end(&"hair",stage)
	stage=RigTrace.start()
	shape_footwear(model,rig,look)
	RigTrace.end(&"footwear",stage)
	stage=RigTrace.start()
	# The library was generated against the full model. Check every track
	# path before allowing either LOD to animate with that shared library.
	var validation_key := "%d/%d" % [resource.get_instance_id(),library.get_instance_id()]
	if not validated_motion_pairs.has(validation_key):
		for name in CLIPS:
			var anim := library.get_animation(name)
			for track in anim.get_track_count():
				var path := anim.track_get_path(track)
				if path.get_subname_count()!=1 or model.get_node_or_null(NodePath(path.get_concatenated_names()))!=rig or rig.find_bone(path.get_subname(0))<0:
					model.free();return null
		if validated_motion_pairs.size()>=MOTION_VALIDATION_LIMIT:validated_motion_pairs.erase(validated_motion_pairs.keys().front())
		validated_motion_pairs[validation_key]=true
	var player := AnimationPlayer.new()
	player.name="ProfessionalMotion049"
	player.root_node=NodePath("..")
	model.add_child(player)
	if player.add_animation_library("",library)!=OK:
		model.free();return null
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	RigTrace.end(&"animation_validation_setup",stage)
	stage=RigTrace.start()
	paint(model,look,shadowed)
	RigTrace.end(&"materials",stage)
	stage=RigTrace.start()
	if packed_far and lod==2 and not shadowed:PackedCrowd.pack(model,rig,variant_key(look),int(look.get("top_shape",0))==1 and str(look.get("uniform","")).is_empty())
	RigTrace.end(&"pack_far",stage)
	model.set_meta("professional_049_candidate",true)
	model.set_meta("professional_049_variant",variant_key(look))
	return model
