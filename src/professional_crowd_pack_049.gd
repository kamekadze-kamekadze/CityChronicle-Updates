extends RefCounted
## Exact source geometry, indices, normals, tangents, UV and skin weights.
## A single opaque surface with per-material parameters. Textured face,
## eyes and hair stay on original materials; no raster impostor.
const SHADER=preload("res://professional_crowd_pack_049.gdshader")
const PARTS := ["Skin • hands","Brass • small details","Coat • auburn cord","Coat • seams","Footwear • rubber","Footwear • walnut leather","Footwear • woven lace","Knit top • flax","Trouser • smoked teal","Trouser • topstitch"]
const FORMAT:=Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const CACHE_LIMIT:=36
static var meshes:Dictionary={}
static var materials:Dictionary={}
static var rejected:Dictionary={}
static func requested()->bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-crowd-pack-049")
static func eligible(base:StandardMaterial3D)->bool:
	if base==null or not PARTS.has(base.resource_name):return false
	return base.albedo_texture==null and base.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and base.uv1_scale.is_equal_approx(Vector3.ONE) and base.uv1_offset.is_zero_approx() and base.cull_mode==BaseMaterial3D.CULL_DISABLED and base.shading_mode==BaseMaterial3D.SHADING_MODE_PER_PIXEL and not base.emission_enabled and not base.rim_enabled and not base.clearcoat_enabled and not base.ao_enabled and not base.heightmap_enabled and not base.refraction_enabled and base.roughness_texture==null and base.metallic_texture==null
static func pack(model:Node3D,rig:Skeleton3D,variant_key:String,polo:=false)->MeshInstance3D:
	if rejected.has(variant_key):return null
	var sources:Array[MeshInstance3D]=[]
	var palette:=PackedVector4Array();palette.resize(PARTS.size())
	var pbr:=PackedVector4Array();pbr.resize(PARTS.size())
	var seen:Dictionary={}
	var source_skin:Skin
	var source_parent:Node3D
	var source_ids:=PackedInt64Array()
	var origin:Transform3D
	var pores:Texture2D
	var weave:Texture2D
	for node in model.find_children("*","MeshInstance3D",true,false):
		var mi:=node as MeshInstance3D
		if mi.mesh==null or mi.mesh.get_surface_count()!=1:continue
		var base:=mi.mesh.surface_get_material(0) as StandardMaterial3D
		if not eligible(base):continue
		# The current saved polo overlay hides exactly these three original
		# components. Leave their separate nodes for Details049 visibility
		# handling instead of baking them into the opaque draw.
		if polo and base.resource_name in ["Coat • seams","Knit top • flax","Brass • small details"]:continue
		var actual:=mi.get_surface_override_material(0) as StandardMaterial3D
		if actual==null:actual=base
		if not eligible(actual):return null
		if mi.skin==null or mi.get_node_or_null(mi.skeleton)!=rig:return null
		if source_skin==null:
			source_skin=mi.skin;source_parent=mi.get_parent();origin=mi.transform
		elif mi.skin!=source_skin or source_parent!=mi.get_parent() or not mi.transform.is_equal_approx(origin):return null
		var id:=PARTS.find(base.resource_name)
		var col:Color=actual.albedo_color.srgb_to_linear()
		var color:=Vector4(col.r,col.g,col.b,col.a)
		var normal:=0.
		if actual.normal_enabled:
			if actual.normal_texture==null:return null
			if id==0:
				if pores!=null and pores!=actual.normal_texture:return null
				pores=actual.normal_texture;normal=actual.normal_scale
			elif id in [2,7,8]:
				if weave!=null and weave!=actual.normal_texture:return null
				weave=actual.normal_texture;normal=1.+actual.normal_scale
			else:return null
		var param:=Vector4(actual.roughness,actual.metallic,actual.metallic_specular,normal)
		if seen.has(id) and (not palette[id].is_equal_approx(color) or not pbr[id].is_equal_approx(param)):return null
		seen[id]=true;palette[id]=color;pbr[id]=param
		sources.append(mi);source_ids.append(mi.mesh.get_instance_id())
	if sources.size()<5 or seen.size()!=PARTS.size()-(3 if polo else 0) or pores==null or weave==null:return null
	var key:=variant_key+":"+str(source_ids)
	var combined:=meshes.get(key) as ArrayMesh
	var total:=0
	for mi in sources:total+=mi.mesh.surface_get_array_index_len(0)
	if combined==null:
		var vertices:=PackedVector3Array();var normals:=PackedVector3Array()
		var uv:=PackedVector2Array();var tangents:=PackedFloat32Array()
		var indices:=PackedInt32Array();var bones:=PackedInt32Array()
		var weights:=PackedFloat32Array();var part:=PackedFloat32Array()
		for mi in sources:
			var a:=mi.mesh.surface_get_arrays(0)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			var t:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
			var u:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
			var index:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var b:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			if v.is_empty() or n.size()!=v.size() or t.size()!=v.size()*4 or u.size()!=v.size() or b.size()!=v.size()*4 or w.size()!=b.size():
				rejected[variant_key]=true;return null
			var offset:=vertices.size()
			var id:=PARTS.find(mi.mesh.surface_get_material(0).resource_name)
			vertices.append_array(v);normals.append_array(n);tangents.append_array(t);uv.append_array(u)
			bones.append_array(b);weights.append_array(w)
			for j in index.size():index[j]+=offset
			indices.append_array(index)
			var p:=PackedFloat32Array();p.resize(4*v.size())
			for j in v.size():p[j*4]=float(id)
			part.append_array(p)
		var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=tangents
		arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
		arrays[Mesh.ARRAY_BONES]=bones;arrays[Mesh.ARRAY_WEIGHTS]=weights;arrays[Mesh.ARRAY_CUSTOM0]=part
		combined=ArrayMesh.new()
		combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FORMAT)
		if combined.get_surface_count()!=1 or combined.surface_get_array_index_len(0)!=total:
			rejected[variant_key]=true;return null
		if meshes.size()>=CACHE_LIMIT:meshes.erase(meshes.keys().front())
		meshes[key]=combined
	var mat_key:=str(palette)+str(pbr)+str(pores.get_instance_id())+str(weave.get_instance_id())
	var mat:=materials.get(mat_key) as ShaderMaterial
	if mat==null:
		mat=ShaderMaterial.new();mat.shader=SHADER
		mat.set_shader_parameter("palette",palette);mat.set_shader_parameter("pbr",pbr)
		mat.set_shader_parameter("pores",pores);mat.set_shader_parameter("weave",weave)
		if materials.size()>=96:materials.erase(materials.keys().front())
		materials[mat_key]=mat
	var merged:=MeshInstance3D.new();merged.name="ProfessionalPackedOpaque049";merged.mesh=combined
	merged.skin=source_skin;merged.transform=origin;merged.material_override=mat
	merged.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source_parent.add_child(merged)
	merged.skeleton=merged.get_path_to(rig)
	merged.set_meta("full_source_triangles",total/3)
	merged.set_meta("source_surface_count",sources.size())
	# Only remove old surfaces after successful construction + validation.
	for mi in sources:mi.free()
	model.set_meta("professional_049_packed",true)
	return merged
