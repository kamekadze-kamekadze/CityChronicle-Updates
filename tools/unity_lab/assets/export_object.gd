extends RefCounted
## Render-only bridge: clone runtime geometry, never reparent, rename, or write live world.
## export_object return = GLB + sidecar written, NOT URP material/visual acceptance.
var rows:Array=[]
var materials:Array=[]
var textures:Array=[]
var warnings:Dictionary={}
var src_nodes:Dictionary={}
var dst_nodes:Dictionary={}
var links:Array=[]
var material_ids:Dictionary={}
var texture_ids:Dictionary={}
var stream_memo:Dictionary={}
var stream_ids:Dictionary={}
var mesh_streams:Array=[]
var out_root:String
var extent:=AABB()
var have_extent:=false
var dense_count:=0
var triangles:=0
var meshes:=0
var rig_count:=0
var source_root:Node3D
var wrapper:Node3D
var last_error:String
var staged_textures:Dictionary={}
var cottage_cache:Dictionary={}
func _cottage_catalog()->Dictionary:
	if not cottage_cache.is_empty():return cottage_cache
	# Observer in a separate script object, outside the active game: exact pinned private factory
	# and all original arguments, with one extra copy of the transforms supplied to the native RID.
	var cp:="res://cottage_shell_046.gd";var ap:="res://new_city_050/district_art.gd"
	if FileAccess.get_sha256(cp)!="de95c80e49223c5a129d1ec0fb6304b4221d5f18ec48f2d71fb626231a56c054" or FileAccess.get_sha256(ap)!="1d6b4e7bc78e44583aaa6133010dc1639337ea364e8f68e7a91cfce71826aca3":return {}
	var cs:=FileAccess.get_file_as_string(cp);var anchor:="\t\tvisual.multimesh = batch"
	if cs.count(anchor)!=1:return {}
	var shell:=GDScript.new();shell.source_code=cs.replace(anchor,anchor+"\n\t\tvisual.set_meta(\"export_setter\",pieces[hex].duplicate())")
	if shell.reload()!=OK:return {}
	var a:=FileAccess.get_file_as_string(ap)
	var start:=a.find("func _house(index:int)");var finish:=a.find("\nfunc _label(",start)
	if start<0 or finish<=start:return {}
	var ms:=GDScript.new()
	ms.source_code="extends RefCounted\nconst Lots=preload(\"res://lots.gd\")\nconst P=preload(\"res://new_city_050/district_plan.gd\")\nvar _cottages:Dictionary={}\nvar Cottage:Script\n"+a.substr(start,finish-start)
	if ms.reload()!=OK:return {}
	var maker=ms.new();maker.Cottage=shell
	for j in 3:
		var model:Node3D=maker._house(j)
		var buckets:Dictionary={}
		for shape:Node in model.find_children("*","MultiMeshInstance3D",true,false):
			var values:Array=shape.get_meta("export_setter",[])
			if values.size()!=shape.multimesh.instance_count:model.free();return {}
			buckets[str(shape.get_index())]=values
		cottage_cache[str(model.name)]=buckets;model.free()
	return cottage_cache

func _cottage_transforms(n:Node3D)->Array:
	var shell:=n.get_parent()
	if not shell or str(shell.name)!="FootprintShell" or not shell.get_parent():return []
	return _cottage_catalog().get(str(shell.get_parent().name),{}).get(str(n.get_index()),[])



static func _v(v:Vector3)->Array:return [v.x,v.y,v.z]
static func _rgba(c:Color)->Array:return [c.r,c.g,c.b,c.a]
static func _tr(t:Transform3D)->Array:return [_v(t.basis.x),_v(t.basis.y),_v(t.basis.z),_v(t.origin)]
static func _safe(s:String)->String:
	return s.validate_filename().replace(":","_").replace("/","_").replace("\\","_")
func _warn(code:String)->void:warnings[code]=int(warnings.get(code,0))+1
func _fail(s:String)->bool:
	last_error=s
	push_error("VISUAL_EXPORT: "+s)
	return false

func _texture(t:Texture2D,role:String)->int:
	if not t:return -1
	var rid:=t.get_instance_id()
	if texture_ids.has(rid):return texture_ids[rid]
	var slot:=textures.size()
	texture_ids[rid]=slot
	var original:=t.resource_path
	var item:={"id":slot,"source":original,"roleAtFirstUse":role,"width":t.get_width(),"height":t.get_height()}
	textures.append(item)
	var path:String=staged_textures.get(rid,"")
	if path.is_empty():
		var file_source:=original.begins_with("res://") and original.get_extension().to_lower() in ["png","jpg","jpeg","webp"] and FileAccess.file_exists(original)
		if file_source:
			var digest:=FileAccess.get_sha256(original)
			path="textures/"+digest+"."+original.get_extension().to_lower()
			if not FileAccess.file_exists(out_root+"/"+path) and DirAccess.copy_absolute(ProjectSettings.globalize_path(original),out_root+"/"+path)!=OK:
				path=""
		else:
			var img:=t.get_image()
			if img and not img.is_empty():
				if img.is_compressed() and img.decompress()!=OK:
					_warn("texture_decompress_failed")
				else:
					var bytes:=img.save_png_to_buffer()
					var h:=HashingContext.new()
					h.start(HashingContext.HASH_SHA256);h.update(bytes)
					path="textures/"+h.finish().hex_encode()+".png"
					if not FileAccess.file_exists(out_root+"/"+path):
						var f:=FileAccess.open(out_root+"/"+path,FileAccess.WRITE)
						if f:f.store_buffer(bytes);f.close()
						else:path=""
		if not path.is_empty():staged_textures[rid]=path
	item.path=path
	if path.is_empty():_warn("texture_pixels_unavailable")
	return slot

func _material(m:Material)->int:
	if not m:return -1
	var key:=m.get_instance_id()
	if material_ids.has(key):return material_ids[key]
	var idx:=materials.size()
	material_ids[key]=idx
	var row:={"id":idx,"name":m.resource_name,"source":m.resource_path,"class":m.get_class()}
	materials.append(row)
	if m is BaseMaterial3D:
		var b:=m as BaseMaterial3D
		row.baseColor=_rgba(b.albedo_color);row.metallic=b.metallic;row.roughness=b.roughness;row.specular=b.metallic_specular
		row.normalEnabled=b.normal_enabled;row.normalScale=b.normal_scale;row.emissionEnabled=b.emission_enabled;row.emission=_rgba(b.emission);row.emissionEnergy=b.emission_energy_multiplier
		row.cullMode=b.cull_mode;row.transparency=b.transparency;row.alphaCutoff=b.alpha_scissor_threshold;row.vertexColorAsAlbedo=b.vertex_color_use_as_albedo
		row.shadingMode=b.shading_mode;row.uv1Scale=_v(b.uv1_scale);row.uv1Offset=_v(b.uv1_offset);row.filter=b.texture_filter;row.repeat=b.texture_repeat
		row.roughnessChannel=b.roughness_texture_channel;row.metallicChannel=b.metallic_texture_channel;row.aoChannel=b.ao_texture_channel
		row.clearcoatEnabled=b.clearcoat_enabled;row.clearcoat=b.clearcoat;row.clearcoatRoughness=b.clearcoat_roughness
		row.aoEnabled=b.ao_enabled
		row.maps={}
		for role in ["albedo","normal","roughness","metallic","ao","emission","clearcoat","detail_albedo","detail_normal","detail_mask"]:
			var t=b.get(role+"_texture") if not role.begins_with("detail_") else b.get(role)
			if t is Texture2D:row.maps[role]=_texture(t,role)
	elif m is ShaderMaterial:
		var sh:Shader=(m as ShaderMaterial).shader
		row.shader=sh.resource_path if sh else ""
		row.shaderCode=sh.code if sh else ""
		row.parameters={}
		if sh:
			for parameter in sh.get_shader_uniform_list():
				var name_key:String=parameter.name
				var value=m.get_shader_parameter(name_key)
				if value is Texture2D:row.parameters[name_key]={"texture":_texture(value,name_key)}
				elif value is Color:row.parameters[name_key]=_rgba(value)
				elif value is Vector3:row.parameters[name_key]=_v(value)
				elif value!=null:row.parameters[name_key]=str(value)
		_warn("custom_shader_requires_verified_urp_adapter")
	else:_warn("unknown_material_requires_adapter")
	return idx

func _bytes(data:PackedByteArray, ext:String)->String:
	if data.is_empty():return ""
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256);h.update(data)
	var rel:="meshdata/"+h.finish().hex_encode()+"."+ext
	if not FileAccess.file_exists(out_root+"/"+rel):
		var file:=FileAccess.open(out_root+"/"+rel,FileAccess.WRITE)
		if not file:_warn("mesh_stream_write_error");return ""
		file.store_buffer(data);file.close()
	return rel

func _mesh_stream(mesh:Mesh,shadow:bool=false)->Dictionary:
	if mesh==null:return {}
	var key:=str(mesh.get_instance_id())+("s" if shadow else "c")
	if stream_memo.has(key):return stream_memo[key]
	var ret:={"surfaces":[]}
	stream_memo[key]=ret
	for i in mesh.get_surface_count():
		var surf:Dictionary=RenderingServer.mesh_get_surface(mesh.get_rid(),i)
		var lods:Array=surf.get("lods",[])
		var row:={"index":i,"lods":[]}
		ret.surfaces.append(row)
		if surf.is_empty():row.inspected=false;_warn("godot_mesh_driver_stream_unavailable");continue
		row.inspected=true;row.vertices=int(surf.get("vertex_count",0))
		var arrays:Array=mesh.surface_get_arrays(i)
		if shadow or not lods.is_empty():
			var vertices=arrays[Mesh.ARRAY_VERTEX]
			if vertices is PackedVector3Array:
				row.originalPositions=_bytes(vertices.to_byte_array(),"xyzf32le")
			else:
				# Shadow-only dummy-driver meshes can expose packed vertices, but no
				# decoded ARRAY_VERTEX. Preserve bytes/format and require an adapter.
				row.packedFormat=str(surf.get("format",0))
				var box:AABB=surf.get("aabb",AABB())
				row.packedBounds=[_v(box.position),_v(box.size)]
				for stream in ["vertex_data","attribute_data","skin_data","index_data"]:
					var bytes=surf.get(stream)
					if bytes is PackedByteArray and not bytes.is_empty():row[stream]=_bytes(bytes,"godotbuffer")
				if not row.has("vertex_data"):_warn("shadow_vertex_payload_unavailable")
				else:_warn("shadow_packed_requires_unity_decode")
			var ix=arrays[Mesh.ARRAY_INDEX]
			if ix!=null:row.originalIndices=_bytes(ix.to_byte_array(),"i32le")
		for lod in lods:
			var data:PackedByteArray=lod.index_data
			var width:=2 if int(row.vertices)<=65536 else 4
			row.lods.append({"edgeLength":float(lod.edge_length),"indexBytes":width,"count":int(data.size()/width),"indices":_bytes(data,"indices")})
	if not shadow and mesh is ArrayMesh and mesh.shadow_mesh!=null:
		ret.shadow=_mesh_stream(mesh.shadow_mesh,true)
	return ret


func _surfaces(mi:MeshInstance3D,row:Dictionary)->void:
	var refs:Array=[]
	if mi.mesh:
		for i in mi.mesh.get_surface_count():refs.append(_material(mi.get_active_material(i)))
	row.surfaceMaterials=refs
	row.meshResource=mi.mesh.resource_path if mi.mesh else ""
	if mi.mesh:
		var key:=mi.mesh.get_instance_id()
		if not stream_ids.has(key):
			stream_ids[key]=mesh_streams.size()
			mesh_streams.append(_mesh_stream(mi.mesh))
		row.meshStream=int(stream_ids[key])
	row.castsShadows=int(mi.cast_shadow);row.layers=mi.layers
	if mi.mesh:
		meshes+=1
		for i in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:
				_warn("non_triangle_source");continue
			var arr:=mi.mesh.surface_get_arrays(i)
			if arr.size()>Mesh.ARRAY_INDEX:
				var indices=arr[Mesh.ARRAY_INDEX]
				var vertices=arr[Mesh.ARRAY_VERTEX]
				triangles+=int((indices.size() if indices!=null and indices.size()>0 else (vertices.size() if vertices!=null else 0))/3)

func _extent(m:Mesh,t:Transform3D)->void:
	if m==null:return
	var box:AABB=t*m.get_aabb()
	extent=extent.merge(box) if have_extent else box
	have_extent=true

func _copy(n:Node,parent:Node3D,idxpath:String,rel:Transform3D)->void:
	# Preserve exact original hierarchy indices including non-3D nodes. No script is copied.
	var name_id:="CCN%05d"%rows.size()
	var dst:=Node3D.new()
	if n is MeshInstance3D:
		dst.free();dst=MeshInstance3D.new()
	elif n is Skeleton3D:
		dst.free();dst=Skeleton3D.new()
	elif n is BoneAttachment3D:
		dst.free();dst=BoneAttachment3D.new()
	var source_local:Transform3D=n.transform if n is Node3D else Transform3D.IDENTITY
	dst.name=name_id
	parent.add_child(dst);dst.owner=wrapper
	dst.transform=Transform3D.IDENTITY if n==source_root else source_local
	var next_rel:Transform3D=rel*dst.transform
	src_nodes[n.get_instance_id()]=n;dst_nodes[n.get_instance_id()]=dst
	var row:={"path":idxpath,"name":str(n.name),"gltfNode":name_id,"class":n.get_class(),"sourceLocal":_tr(source_local),"visible":n.visible if n is Node3D else true}
	rows.append(row)
	if n is GeometryInstance3D:
		row.visibilityRange=[n.visibility_range_begin,n.visibility_range_end,n.visibility_range_begin_margin,n.visibility_range_end_margin]
	if n is MeshInstance3D:
		dst.mesh=n.mesh;dst.skin=n.skin
		for s in n.get_surface_override_material_count():
			if n.get_surface_override_material(s):dst.set_surface_override_material(s,n.get_surface_override_material(s))
		dst.material_override=n.material_override
		_surfaces(n,row)
		_extent(n.mesh,next_rel)
		if n.skin or (n.mesh and (n.mesh as Mesh).get_blend_shape_count()>0 if n.mesh is ArrayMesh else false):
			row.blendWeights=[]
			for bi in n.get_blend_shape_count():
				dst.set_blend_shape_value(bi,n.get_blend_shape_value(bi));row.blendWeights.append(n.get_blend_shape_value(bi))
		if n.get_node_or_null(n.skeleton) is Skeleton3D:links.append([n,dst,row])
	elif n is Skeleton3D:
		rig_count+=1
		var bones:Array=[]
		for i in n.get_bone_count():
			var j:int=dst.add_bone(n.get_bone_name(i))
			dst.set_bone_parent(j,n.get_bone_parent(i));dst.set_bone_rest(j,n.get_bone_rest(i))
			dst.set_bone_pose_position(j,n.get_bone_pose_position(i));dst.set_bone_pose_rotation(j,n.get_bone_pose_rotation(i));dst.set_bone_pose_scale(j,n.get_bone_pose_scale(i))
			bones.append({"index":i,"name":n.get_bone_name(i),"parent":n.get_bone_parent(i),"rest":_tr(n.get_bone_rest(i))})
		row.bones=bones
	elif n is BoneAttachment3D:
		var src_rig:=n.get_parent() as Skeleton3D
		var bone_index:int=n.bone_idx
		if src_rig and bone_index>=0 and bone_index<src_rig.get_bone_count():
			dst.bone_idx=bone_index
			row.attachBone=src_rig.get_bone_name(bone_index);row.attachBoneIndex=bone_index
		else:
			row.attachBone=n.bone_name;_warn("unresolved_bone_attachment")
		if n.use_external_skeleton:_warn("external_bone_attachment_requires_bind")
	elif n is MultiMeshInstance3D and n.multimesh:
		var mm:MultiMesh=n.multimesh
		row.instances=[];row.sourceInstanceCount=mm.instance_count;row.visibleInstanceCount=mm.visible_instance_count;row.castsShadows=int(n.cast_shadow);row.layers=n.layers
		var authored:Array=n.get_meta("flora_transforms_050",[])
		row.instanceSource="flora_transforms_050" if authored.size()==mm.instance_count else "renderer_readback"
		if authored.size()!=mm.instance_count:
			authored=_cottage_transforms(n)
			if authored.size()==mm.instance_count:row.instanceSource="cottage_shell_setter"
		if authored.size()!=mm.instance_count and DisplayServer.get_name()=="headless":_warn("unverified_headless_instance_transforms")
		var count:int=mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count
		for i in count:
			var visual:=MeshInstance3D.new();visual.name=name_id+"I%04d"%i;visual.mesh=mm.mesh;visual.material_override=n.material_override
			dst.add_child(visual);visual.owner=wrapper;visual.transform=authored[i] if authored.size()==mm.instance_count else mm.get_instance_transform(i)
			var ir:={"gltfNode":str(visual.name),"instance":i,"local":_tr(visual.transform)}
			if mm.use_colors:ir.color=_rgba(mm.get_instance_color(i));_warn("instance_color_requires_binding")
			if mm.use_custom_data:ir.custom=_rgba(mm.get_instance_custom_data(i));_warn("instance_data_requires_binding")
			_surfaces(visual,ir);row.instances.append(ir);_extent(mm.mesh,next_rel*visual.transform);dense_count+=1
	elif n is Light3D:
		row.light={"type":n.get_class(),"color":_rgba(n.light_color),"energy":n.light_energy,"indirect":n.light_indirect_energy,"shadows":n.shadow_enabled,"cullMask":n.light_cull_mask,"size":n.light_size}
		if n is OmniLight3D:row.light.range=n.omni_range;row.light.attenuation=n.omni_attenuation
		if n is SpotLight3D:row.light.range=n.spot_range;row.light.spotAngle=n.spot_angle;row.light.attenuation=n.spot_attenuation
		_warn("light_requires_photometric_binding")
	elif n is Label3D:
		row.label={"text":n.text,"color":_rgba(n.modulate),"fontSize":n.font_size,"pixelSize":n.pixel_size,"shaded":n.shaded,"outline":n.outline_size,"alignment":n.horizontal_alignment,"verticalAlignment":n.vertical_alignment,"doubleSided":n.double_sided}
		_warn("label_requires_font_layout_binding")
	for i in n.get_child_count():
		_copy(n.get_child(i),dst,str(i) if idxpath=="." else idxpath+"."+str(i),next_rel)

func export_object(root:Node3D,id:String,out:String)->bool:
	last_error=""
	if not is_instance_valid(root) or id.is_empty() or not out.is_absolute_path():return _fail("invalid object/id/path")
	rows=[];materials=[];textures=[];warnings={};src_nodes={};dst_nodes={};links=[];texture_ids={};material_ids={}
	if out_root!=out:staged_textures={};stream_memo={}
	out_root=out;source_root=root;stream_ids={};mesh_streams=[];extent=AABB();have_extent=false;triangles=0;meshes=0;rig_count=0;dense_count=0
	var safe:=_safe(id)
	for d in ["geometry","textures","meshdata"]:
		if DirAccess.make_dir_recursive_absolute(out+"/"+d)!=OK:return _fail("creating "+d)
	var filename:="geometry/"+safe+".glb"
	var sidefile:=out+"/geometry/"+safe+".json"
	if FileAccess.file_exists(sidefile):return _fail("duplicate export key "+id)
	wrapper=Node3D.new();wrapper.name="CCProjection"
	_copy(root,wrapper,".",Transform3D.IDENTITY)
	for link in links:
		var src=link[0];var target=src.get_node_or_null(src.skeleton)
		if target and dst_nodes.has(target.get_instance_id()):
			link[1].skeleton=link[1].get_path_to(dst_nodes[target.get_instance_id()])
			link[2].skeletonNode=str(dst_nodes[target.get_instance_id()].name)
		elif src.skin:_warn("missing_linked_rig")
	var doc:=GLTFDocument.new();var state:=GLTFState.new()
	# Include all cloned nodes, even if their source is hidden at this sequence point.
	var err:=doc.append_from_scene(wrapper,state,0)
	if err==OK:err=doc.write_to_filesystem(state,out+"/"+filename)
	wrapper.free();wrapper=null;src_nodes.clear();dst_nodes.clear();links.clear()
	if err!=OK:return _fail("GLB write "+id+" "+str(err))
	# Native serializer 4.7.2 declares an absent 8-byte BIN header for truly empty cells.
	# Rebuild only the JSON-only GLB: no geometry or image bytes are changed or fabricated.
	if meshes==0:
		var json_only:Dictionary=state.json.duplicate(true)
		if json_only.get("bufferViews",[]).is_empty() and json_only.get("accessors",[]).is_empty():
			json_only.erase("buffers")
			var raw:=JSON.stringify(json_only).to_utf8_buffer()
			while raw.size()%4:raw.append(32)
			var file:=FileAccess.open(out+"/"+filename,FileAccess.WRITE)
			if not file:return _fail("empty cell header")
			file.store_buffer("glTF".to_ascii_buffer());file.store_32(2);file.store_32(20+raw.size());file.store_32(raw.size());file.store_buffer("JSON".to_ascii_buffer());file.store_buffer(raw);file.close()
	var node_indexes:Dictionary={}
	var json:Dictionary=state.json
	for i in json.get("nodes",[]).size():
		var entry:Dictionary=json.nodes[i];var nm:String=entry.get("name","")
		if not node_indexes.has(nm):node_indexes[nm]=[]
		node_indexes[nm].append(i)
	for row in rows:
		row.gltfIndices=node_indexes.get(row.gltfNode,[])
		if row.gltfIndices.is_empty() and row.get("surfaceMaterials",[]).size()>0:_warn("mesh_node_name_not_resolved")
		for ins in row.get("instances",[]):ins.gltfIndices=node_indexes.get(ins.gltfNode,[])
	var receipt:={"schema":"citychronicle.geometry/1","control":"stream","sourceCommit":"3b5d9c4846e669707ceda636c38cb2a28fdb6f9e","rootId":id,"glb":filename,"sha256":FileAccess.get_sha256(out+"/"+filename),"space":"Godot RH meters, +Y up; glTFast mirrors X; sourceLocal columns [X,Y,Z,position]","sourceLocal":_tr(root.transform),"nodes":rows,"materials":materials,"meshStreams":mesh_streams,"textures":textures,"adapterRequirements":warnings,"visualParityVerified":false,"sourceTriangleInstances":triangles,"sourceMeshInstances":meshes,"expandedMultiMeshInstances":dense_count,"skeletonCount":rig_count,"boundsLocal":{"min":_v(extent.position),"max":_v(extent.end)} if have_extent else null}
	var f:=FileAccess.open(sidefile,FileAccess.WRITE)
	if not f:return _fail("writing sidecar")
	f.store_string(JSON.stringify(receipt));f.close()
	return true

