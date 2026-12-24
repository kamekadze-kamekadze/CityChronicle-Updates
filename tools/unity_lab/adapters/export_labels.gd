extends SceneTree
## Reconstruct private captured label fields with Godot's own Label3D and actual FontFile cache.
## Writes detached glyph quads + atlas pixels. No changes to production shaders/game/state.
const CONTROL="3b5d9c4846e669707ceda636c38cb2a28fdb6f9e"
var OUT:String
var error:=""
var allow_calibration:=false
func fail(s:String):
	if error.is_empty():error=s
	printerr(s)
func cv(c:Color)->Array:return [c.r,c.g,c.b,c.a]
func c_from(q:Array)->Color:return Color(q[0],q[1],q[2],q[3])
func same_color(a:Color,b:Color)->bool:
	return absf(a.r-b.r)<=1.5/255. and absf(a.g-b.g)<=1.5/255. and absf(a.b-b.b)<=1.5/255. and absf(a.a-b.a)<=1.5/255.
func file_json(path:String,value)->bool:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:fail("write "+path);return false
	f.store_string(JSON.stringify(value));f.close();return true
func bytes_sha(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func atlas_dump(img:Image)->String:
	if img==null or img.is_empty():fail("Missing glyph image cache");return ""
	var rgba:=img.duplicate() as Image
	if rgba.is_compressed() and rgba.decompress()!=OK:fail("Compressed glyph cache unsupported");return ""
	rgba.convert(Image.FORMAT_RGBA8)
	var payload:=rgba.save_png_to_buffer()
	var name:="atlas/"+bytes_sha(payload)+".png"
	var target:=OUT+"/"+name
	if not FileAccess.file_exists(target):
		var file:=FileAccess.open(target,FileAccess.WRITE)
		if not file:fail("atlas write");return ""
		file.store_buffer(payload);file.close()
	return name

func label_dump(info:Dictionary,rid:String,node:Dictionary,font:FontFile)->Dictionary:
	var meta:Dictionary=node.label
	var n:=Label3D.new()
	n.text=meta.text;n.font_size=int(meta.fontSize);n.pixel_size=float(meta.pixelSize);n.outline_size=int(meta.outline)
	n.modulate=c_from(meta.color);n.shaded=meta.shaded
	n.horizontal_alignment=int(meta.alignment);n.vertical_alignment=int(meta.verticalAlignment);n.double_sided=meta.doubleSided
	# Only source setters not present in old receipts: district_art.gd:339; others use exact engine defaults.
	if rid.begins_with("cell:"):n.outline_modulate=Color("333c38")
	if not (rid.begins_with("cell:") or rid in ["bus","taxi","cafe"]):fail("Unsupported label root "+rid);n.free();return {}
	if n.billboard!=BaseMaterial3D.BILLBOARD_DISABLED or n.no_depth_test or n.fixed_size or n.alpha_cut!=Label3D.ALPHA_CUT_DISABLED:
		fail("Unexpected non-default shader/geometry state: "+rid);n.free();return {}
	for cp:String in meta.text:
		if not font.has_char(cp.unicode_at(0)):fail("Unverified font fallback: "+cp);n.free();return {}
	root.add_child(n)
	await process_frame
	await process_frame
	var base:=n.get_base()
	var output:={"id":rid,"path":node.path,"gltfNode":node.gltfNode,"text":meta.text,"fontSize":n.font_size,"pixelSize":n.pixel_size,
		"shaded":n.shaded,"doubleSided":n.double_sided,"billboard":n.billboard,"fixedSize":n.fixed_size,"noDepthTest":n.no_depth_test,
		"alphaCut":n.alpha_cut,"textureFilter":n.texture_filter,"castShadow":n.cast_shadow,"outlineSize":n.outline_size,
		"fillColor":cv(n.modulate),"outlineColor":cv(n.outline_modulate),"renderPriority":n.render_priority,"outlineRenderPriority":n.outline_render_priority,
		"alignment":n.horizontal_alignment,"verticalAlignment":n.vertical_alignment,"surfaces":[]}
	if RenderingServer.mesh_get_surface_count(base)==0:fail("No Label3D glyph mesh "+rid)
	for s in RenderingServer.mesh_get_surface_count(base):
		var arr:Array=RenderingServer.mesh_surface_get_arrays(base,s)
		var pos:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var cols:PackedColorArray=arr[Mesh.ARRAY_COLOR]
		var uvs:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var norms:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
		var inds:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		if pos.size()==0 or pos.size()%4!=0 or inds.size()!=pos.size()/4*6 or pos.size()!=cols.size() or pos.size()!=uvs.size() or pos.size()!=norms.size():
			fail("Unexpected glyph mesh "+rid);continue
		var color:Color=cols[0]
		var outline:bool=n.outline_size>0 and same_color(color,n.outline_modulate)
		var fill:bool=same_color(color,n.modulate)
		if outline==fill:
			fail("Ambiguous layer color "+rid);continue
		for col in cols:
			if not same_color(col,color):fail("Nonuniform layer "+rid)
		var size:=Vector2i(n.font_size,n.outline_size if outline else 0)
		var count:=font.get_texture_count(0,size)
		# A separate page is not assumed. These exact label fixtures must have one atlas per font size and outline.
		if count!=1:fail("Ambiguous atlas page count "+str(size)+" "+str(count));continue
		var im:=font.get_texture_image(0,size,0)
		if not im or im.is_empty():fail("No font image "+rid);continue
		var dims:=Vector2(im.get_width(),im.get_height())
		var rects:Array=[]
		for glyph in font.get_glyph_list(0,size):
			if font.get_glyph_texture_idx(0,size,glyph)==0:
				rects.append(font.get_glyph_uv_rect(0,size,glyph))
		for q in range(0,uvs.size(),4):
			var v0:=uvs[q]*dims;var lo:=v0;var hi:=v0
			for j in range(1,4):
				var v:=uvs[q+j]*dims
				lo=lo.min(v);hi=hi.max(v)
			var found:=false
			for rect:Rect2 in rects:
				if (rect.position-lo).length()<0.05 and (rect.end-hi).length()<0.05:
					found=true;break
			if not found:fail("Glyph UV does not match source FontFile atlas "+rid+" "+str(Rect2(lo,hi-lo)))
		var verts:Array=[];var normal:Array=[];var uv:Array=[]
		for v in pos:verts.append_array([v.x,v.y,v.z])
		for v in norms:normal.append_array([v.x,v.y,v.z])
		for v in uvs:uv.append_array([v.x,v.y])
		var triangles:Array=[]
		for k in inds:
			if k<0 or k>=pos.size():fail("Index out of bounds "+rid)
			triangles.append(k)
		var path:=atlas_dump(im)
		output.surfaces.append({"vertices":verts,"normals":normal,"uv":uv,"triangles":triangles,
			"atlas":path,"width":im.get_width(),"height":im.get_height(),"outline":outline,
			"sourceVertexColor":cv(color),"sourceTint":cv(n.outline_modulate if outline else n.modulate),
			"priority":n.outline_render_priority if outline else n.render_priority,"glyphQuads":int(pos.size()/4)})
	n.queue_free()
	if output.surfaces.size()!=(2 if n.outline_size>0 else 1):fail("Missing glyph layer "+rid)
	return output

func _initialize():
	call_deferred("run")
func run():
	var source:=OS.get_environment("CC_LABEL_CAPTURE_DIRECTORY")
	OUT=OS.get_environment("CC_LABEL_OUTPUT")
	allow_calibration=OS.get_environment("CC_LABEL_CALIBRATION")=="1"
	var version:=Engine.get_version_info()
	var pinned:bool=int(version.major)==4 and int(version.minor)==7 and int(version.patch)==2 and String(version.status)=="stable" and String(version.hash).begins_with("ed1daf0bf")
	if not pinned and not allow_calibration:fail("Expected exact 4.7.2 ed1daf0bf, got "+str(version));quit(1);return
	if not source.is_absolute_path() or not OUT.is_absolute_path() or DirAccess.make_dir_recursive_absolute(OUT+"/atlas")!=OK:
		fail("Missing safe input/output");quit(1);return
	var font:=ThemeDB.get_fallback_font() as FontFile
	if not font or font.get_font_name()!="Open Sans SemiBold" or font.multichannel_signed_distance_field:
		fail("Unverified project default font");quit(1);return
	var names:=DirAccess.get_files_at(source+"/geometry")
	var labels:Array=[]
	for filename in names:
		if not filename.ends_with(".json"):continue
		var receipt=JSON.parse_string(FileAccess.get_file_as_string(source+"/geometry/"+filename))
		if not receipt is Dictionary or receipt.get("sourceCommit")!=CONTROL or receipt.get("control")!="stream":
			fail("Bad control receipt");continue
		for node in receipt.nodes:
			if node.has("label"):labels.append(await label_dump(receipt,receipt.rootId,node,font))
	var size_names:=PackedStringArray()
	for sz in font.get_size_cache_list(0):size_names.append(str(sz))
	var record:={"schema":"citychronicle.labels/1","sourceControl":CONTROL,"engine":version.string,"engineHash":version.hash,
		"exactEngine":pinned,"font":font.get_font_name(),"style":font.get_font_style_name(),"fontSha256":bytes_sha(font.data),
		"fontLicense":"Open Sans Project Authors; SIL Open Font License 1.1. Godot bundled runtime default font.",
		"fontMSDF":font.multichannel_signed_distance_field,"fontMipmaps":font.generate_mipmaps,"fontCacheSizes":size_names,
		"labels":labels,"structuralPass":error.is_empty() and labels.size()==17 and pinned,"calibrationOnly":not pinned,
		"rendererParity":false,"firstError":error}
	if labels.size()!=17:fail("Expected 17 source bindings; got "+str(labels.size()))
	file_json(OUT+"/labels.json",record)
	print("LABELS ",labels.size()," structural=",record.structuralPass," calibration=",record.calibrationOnly," error=",error)
	quit(0 if error.is_empty() and labels.size()==17 else 1)

