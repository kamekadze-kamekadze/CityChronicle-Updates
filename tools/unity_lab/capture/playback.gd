extends SceneTree
## Functional replay on *native* district factories/materials. JSONL decode and
## resource prep below are not on-device performance instrumentation.
const C=Basis(Vector3(-1,0,0),Vector3.UP,Vector3.BACK)
const SHA="3b5d9c4846e669707ceda636c38cb2a28fdb6f9e"
const Body=preload("res://character_visual.gd")
var w
var rig_defs={}
var active={}
var cells={}
var error:=""
var count:=0
var skeleton_samples:=0
var pxerr:=0.
var first_room:=false
var light_checks:=0
func reject(msg:String):
	if error=="":error=msg
func native(a:Array,view:=false,offset:=0)->Transform3D:
	var i:=offset
	var x:=Vector3(a[i],a[i+4],a[i+8]);var y:=Vector3(a[i+1],a[i+5],a[i+9]);var z:=Vector3(a[i+2],a[i+6],a[i+10])
	var b:=Basis(C*x,C*y,-(C*z)) if view else C*Basis(x,y,z)*C
	# Reflected X for generic local coordinate system; camera local X is also reflected.
	if view:b.x=C*x
	return Transform3D(b,C*Vector3(a[i+3],a[i+7],a[i+11]))
func index_node(n:Node,path:String)->Node:
	if path==".":return n
	for seg in path.split(".",false):
		if not seg.is_valid_int() or int(seg)<0 or int(seg)>=n.get_child_count():reject("missing indexPath "+path);return null
		n=n.get_child(int(seg))
	return n
func unpack_color(v:Array)->Color:return Color(v[0],v[1],v[2],v[3])
func get_look(a:Dictionary)->Dictionary:
	var l:Dictionary=a.appearance.duplicate(true)
	for k in ["skin","hair","top","eyes","pants","shoes","hat_color"]:l[k]=unpack_color(l[k])
	var v=l.scale
	if v is Array:l.scale=Vector3(v[0],v[1],v[2])
	else: # older development samples; use the source age-band scale, never guess a rig
		l.scale=[Vector3(.72,.68,.74),Vector3(.9,.9,.9),Vector3.ONE,Vector3(1,.97,1)][int(l.band)]
	for k in ["band","sex","hair_shape","build","face","outfit","hat","top_shape","pants_shape","shoe_shape"]:l[k]=int(l[k])
	return l
func apply_actor(a:Dictionary):
	var id:String=a.id
	var owner3:Node3D;var sk:Skeleton3D
	if id=="player":
		owner3=w.play.player;owner3.show();w.play.avatar.show();sk=w.play.avatar.find_children("*","Skeleton3D",true,false)[0]
	else:
		if active.has(id) and active[id].binding!=a.binding:active[id].actor.free();active.erase(id)
		if not active.has(id):
			owner3=Node3D.new();owner3.set_meta("qa_professional_049",true);owner3.set_meta("mobile",true);w.population.add_child(owner3)
			owner3.global_transform=native(a.world)
			var v=Body.new();v.setup(get_look(a),w.population.fx);v.override_level=int(a.lod);v.externally_managed=true;owner3.add_child(v);v.refresh_now()
			if not v.professional_active or v.lod!=int(a.lod):reject("native rig unavailable "+id);return
			sk=v.model.find_children("*","Skeleton3D",true,false)[0]
			active[id]={"actor":owner3,"sk":sk,"binding":a.binding}
		owner3=active[id].actor;sk=active[id].sk
	owner3.global_transform=native(a.world)
	sk.global_transform=native(a.skeletonWorld)
	var rig:Dictionary=rig_defs[a.rig]
	if sk.get_bone_count()!=rig.names.size() or a.bones.size()!=16*sk.get_bone_count():reject("wrong bone count");return
	for i in sk.get_bone_count():
		if str(sk.get_bone_name(i))!=rig.names[i] or sk.get_bone_parent(i)!=int(rig.parents[i]):reject("rig hierarchy changed");return
		var pose:=native(a.bones,false,i*16)
		sk.set_bone_pose(i,pose)
		if not sk.get_bone_pose(i).is_equal_approx(pose):reject("pose mismatch "+id);return
		skeleton_samples+=1
func apply_frame(f:Dictionary):
	var cam:Camera3D=w.play.get_camera()
	cam.global_transform=native(f.camera.world,true)
	cam.fov=f.camera.fov;cam.near=f.camera.near;cam.far=f.camera.far;cam.cull_mask=int(f.camera.cullMask);cam.keep_aspect=int(f.camera.keepAspect)
	var probe=f.camera.probe;var p=probe.unityWorld;var q=probe.godotPixelTopLeft
	pxerr=maxf(pxerr,cam.unproject_position(C*Vector3(p[0],p[1],p[2])).distance_to(Vector2(q[0],q[1])))
	if pxerr>.025:reject("camera projection roundtrip failed: "+str(pxerr));return
	w.sun.global_transform=native(f.sun.world,true);w.sun.light_energy=f.sun.energy;w.sun.light_color=unpack_color(f.sun.color)
	var e=f.environment
	w.env.ambient_light_energy=e.ambientEnergy;w.env.fog_density=e.fogDensity;w.env.fog_light_color=unpack_color(e.fogColor);w.env.tonemap_mode=int(e.tonemap)
	w.sky_material.sky_top_color=unpack_color(e.skyTop);w.sky_material.sky_horizon_color=unpack_color(e.skyHorizon)
	for item in f.cells:
		var id:String=item.id
		if cells.has(id) and cells[id].level!=int(item.level):cells[id].n.free();cells.erase(id)
		if item.level!=2:
			if not cells.has(id):
				var built:int=int(item.get("builtLevel",item.level))
				var n:Node3D=w.art.build_cell(id,built)
				if n==null:reject("missing cell "+id);return
				w.stream.add_child(n);cells[id]={"n":n,"level":int(item.level)}
				if built!=int(item.level) and not w.art.retier_cell(n,id,int(item.level)):reject("retier failed");return
			var n:Node3D=cells[id].n;n.global_transform=native(item.world);n.visible=bool(item.visible)
			for sh in item.shells:
				var shell=index_node(n,sh.indexPath)
				if shell==null:return
				shell.visible=sh.visible
		for part in item.farParts:
			var far=index_node(w.stream._horizon,part.indexPath)
			if far==null:return
			far.visible=part.visible
	w.play.avatar.hide();var seen:={}
	for a in f.actors:seen[a.id]=true;apply_actor(a)
	for id in active.keys():
		if not seen.has(id):active[id].actor.free();active.erase(id)
	for v in f.vehicles:
		var n:Node3D=w.play.transport.bus if v.id=="bus" else w.play.transport.taxi
		n.global_transform=native(v.world)
		for part in v.parts:
			var nd=index_node(n,part.indexPath)
			if nd==null:return
			nd.transform=native(part.local)
		var indicators:Array=n.get_meta("indicators",[]);var brakes:Array=n.get_meta("brakes",[])
		if indicators.size()!=v.indicators.size() or brakes.size()!=v.brakeEmission.size():reject("lamp binding");return
		for i in indicators.size():indicators[i][0].emission_energy_multiplier=v.indicators[i].emissionEnergy
		for i in brakes.size():brakes[i].emission_energy_multiplier=v.brakeEmission[i]
	if f.cafeVisible and not first_room:
		# First room build is explicit outside performance; actual authored cafe with live windows.
		for i in 1800:
			w.cafe.preload_near(w.plan.CAFE)
			if w.cafe.ready_for_entry():break
			await process_frame
		if not w.cafe.ready_for_entry():reject("missing native cafe");return
		first_room=true
	if is_instance_valid(w.cafe._room):
		w.cafe._room.visible=f.cafeVisible
		if f.cafeVisible:w.cafe._room.global_transform=native(f.cafeWorld)
	# Day-only fixture: daylight exterior lamps are off; the first café shows
	# its genuine five fixtures. Compare their actual transforms and photometry.
	var live_lights:Array=[]
	for sub in [w.play.transport,w.stream,w.cafe]:
		for lt in sub.find_children("*","Light3D",true,false):
			if lt.is_visible_in_tree():live_lights.append(lt)
	if live_lights.size()!=f.lights.size():reject("native active-light count");return
	for src in f.lights:
		var where:Vector3=native(src.world,true).origin
		var found:Light3D
		for light in live_lights:
			if light.global_position.distance_to(where)<0.0001 and light.get_class()==src.type:
				found=light;break
		if found==null or not is_equal_approx(found.light_energy,float(src.energy)) or not found.light_color.is_equal_approx(unpack_color(src.color)):
			reject("native light parity");return
		live_lights.erase(found);light_checks+=1
	var n_visible:=0
	for a in f.actors:
		if a.id!="player" and cam.is_position_in_frustum(active[a.id].actor.global_position+Vector3.UP):n_visible+=1
	if n_visible!=int(f.visibleNPC):reject("frustum parity at "+str(f.tick));return
	count+=1
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("CAPTURE_OUT")
	if not out.is_absolute_path():quit(2);return
	var hdr=JSON.parse_string(FileAccess.get_file_as_string(out.path_join("header.json")))
	if hdr==null or hdr.sourceCommit!=SHA or hdr.variant!="stream" or hdr.schema!="district050-render-replay-v1":quit(3);return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED;root.content_scale_size=Vector2i(2712,1220);root.size=Vector2i(2712,1220)
	for r in JSON.parse_string(FileAccess.get_file_as_string(out.path_join("rigs.json"))):rig_defs[r.id]=r
	if change_scene_to_file("res://new_city_050/district.tscn")!=OK:quit(5);return
	for i in 120:
		await process_frame
		if current_scene!=null and current_scene.get("ready_for_play"):break
	w=current_scene
	if w==null or not w.ready_for_play or w.variant!="stream":quit(7);return
	w.process_mode=Node.PROCESS_MODE_DISABLED
	for layer in w.find_children("*","CanvasLayer",true,false):layer.hide()
	# Freeze the Host; retain the native factories, single camera, lights, materials, world.
	for id in w.population.active:w.population.active[id].actor.free()
	w.population.active.clear()
	for id in w.stream._resident.keys():w.stream._remove(id)
	var file:=FileAccess.open(out.path_join("frames.jsonl"),FileAccess.READ)
	var expected:=0
	for segment in hdr.counts:expected+=int(hdr.counts[segment])
	if file==null:quit(8);return
	while file.get_position()<file.get_length():
		var f=JSON.parse_string(file.get_line())
		if not f is Dictionary:reject("malformed frame");break
		await apply_frame(f)
		if error!="":break
		await process_frame
	if error!="" or count!=expected:printerr("native playback failed: ",error," ",count,"/",expected);quit(9);return
	print("PASS native replay ",JSON.stringify({"frames":count,"bonePoseChecks":skeleton_samples,"activeLightChecks":light_checks,"maxCameraProbePx":pxerr,"driver":DisplayServer.get_name(),"performanceAcceptance":false}))
	quit()
