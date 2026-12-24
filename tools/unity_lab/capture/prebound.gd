extends "playback.gd"
## Warm render workload. No live stream, Host updates, JSON decode, rig/cell construction
## or disk IO in apply(); this runner verifies application logic, not device presentation.
var frames:Array=[]
var objects:Dictionary={}
var light_pool:Array=[]
var drawn:=0
var pose_calls:=0
var shown:Dictionary={}
const SizeProbe=preload("res://new_city_050/internal_size_probe.gd")
var cam:Camera3D
func part(base:Node,path:String,cache:Dictionary):
	if not cache.has(path):cache[path]=index_node(base,path)
	return cache[path]
func obtain(a:Dictionary):
	if objects.has(a.binding):return objects[a.binding]
	apply_actor(a)
	if error!="":return null
	var actor:Node3D;var sk:Skeleton3D
	if a.id=="player":
		actor=w.play.player;sk=w.play.avatar.find_children("*","Skeleton3D",true,false)[0]
	else:
		var v=active[a.id];actor=v.actor;sk=v.sk
		active.erase(a.id) # Keep rendered binding rather than rebuilding on LOD changes.
	actor.hide();objects[a.binding]={"actor":actor,"sk":sk}
	return objects[a.binding]
func prepare(f:Dictionary):
	# Direct references & native source transforms, no lookup in the render loop.
	var d={"cam":native(f.camera.world,true),"cull":int(f.camera.cullMask),"near":f.camera.near,"far":f.camera.far,"fov":f.camera.fov,"camAspect":int(f.camera.keepAspect),"sun":native(f.sun.world,true),"sunColor":unpack_color(f.sun.color),"sunEnergy":f.sun.energy,"env":f.environment,"lamps":[],"actors":[],"veh":[],"cells":[],"mask":[],"room":f.cafeVisible,"roomTr":native(f.cafeWorld) if f.cafeVisible else Transform3D.IDENTITY,"horizon":native(f.horizonWorld),"segment":f.segment,"phase":f.phase,"sourceT":f.t,"tick":f.tick,"vis":f.visibleNPC,"probe":f.camera.probe}
	for source in f.lights:
		if source.type!="OmniLight3D":reject("unbound additional light");return
		d.lamps.append([native(source.world,true),unpack_color(source.color),source.energy,source.range,source.attenuation,source.size,source.shadows])
		if light_pool.size()<d.lamps.size():
			var lamp:=OmniLight3D.new();w.add_child(lamp);lamp.hide();light_pool.append(lamp)
	for v in f.vehicles:
		var n:Node3D=w.play.transport.bus if v.id=="bus" else w.play.transport.taxi
		var rec=[n,native(v.world),[],[],[]]
		if not objects.has(v.id):objects[v.id]={"parts":{}}
		for p in v.parts:rec[2].append([part(n,p.indexPath,objects[v.id].parts),native(p.local)])
		var inds:Array=n.get_meta("indicators",[]);var brakes:Array=n.get_meta("brakes",[])
		for i in inds.size():rec[3].append([inds[i][0],v.indicators[i].emissionEnergy])
		for i in brakes.size():rec[4].append([brakes[i],v.brakeEmission[i]])
		d.veh.append(rec)
	for a in f.actors:
		var obj=obtain(a)
		if obj==null:return
		var poses:Array[Transform3D]=[]
		poses.resize(obj.sk.get_bone_count())
		if a.bones.size()!=poses.size()*16:reject("short frame rig");return
		for i in poses.size():poses[i]=native(a.bones,false,16*i)
		d.actors.append([obj.actor,obj.sk,native(a.world),native(a.skeletonWorld),poses,a.id!="player"])
	var hor:Node3D=w.stream._horizon
	if not objects.has("horizon"):objects.horizon={"parts":{}}
	for c in f.cells:
		if int(c.level)<2:
			if not objects.has(c.binding):
				var built:int=int(c.get("builtLevel",c.level))
				var n:Node3D=w.art.build_cell(c.id,built)
				if n==null:reject("native cell absent");return
				w.stream.add_child(n);n.hide();objects[c.binding]={"n":n,"parts":{}}
				if built!=int(c.level) and not w.art.retier_cell(n,c.id,int(c.level)):reject("bad retier");return
			var cell=objects[c.binding];var n:Node3D=cell.n
			if c.visible:
				d.cells.append([n,native(c.world)])
				for s in c.shells:d.mask.append([part(n,s.indexPath,cell.parts),s.visible])
		for p in c.farParts:d.mask.append([part(hor,p.indexPath,objects.horizon.parts),p.visible])
	frames.append(d)
func apply(d:Dictionary,serial:int):
	cam.global_transform=d.cam;cam.fov=d.fov;cam.near=d.near;cam.far=d.far;cam.cull_mask=d.cull;cam.keep_aspect=d.camAspect
	w.sun.global_transform=d.sun;w.sun.light_color=d.sunColor;w.sun.light_energy=d.sunEnergy
	var e=d.env
	w.env.fog_density=e.fogDensity;w.env.fog_light_color=unpack_color(e.fogColor);w.env.ambient_light_energy=e.ambientEnergy
	w.sky_material.sky_top_color=unpack_color(e.skyTop);w.sky_material.sky_horizon_color=unpack_color(e.skyHorizon);w.sky_material.ground_bottom_color=unpack_color(e.groundBottom);w.sky_material.ground_horizon_color=unpack_color(e.groundHorizon)
	for i in light_pool.size():
		var l:OmniLight3D=light_pool[i]
		l.visible=i<d.lamps.size()
		if l.visible:
			var p=d.lamps[i];l.global_transform=p[0];l.light_color=p[1];l.light_energy=p[2];l.omni_range=p[3];l.omni_attenuation=p[4];l.light_size=p[5];l.shadow_enabled=p[6]
	w.cafe._room.visible=d.room
	if d.room:w.cafe._room.global_transform=d.roomTr
	w.stream._horizon.global_transform=d.horizon
	for c in d.cells:
		c[0].visible=true;c[0].global_transform=c[1];shown[c[0]]=serial
	for p in d.mask:p[0].visible=p[1]
	for v in d.veh:
		v[0].global_transform=v[1]
		for p in v[2]:p[0].transform=p[1]
		for t in v[3]:t[0].emission_energy_multiplier=t[1]
		for t in v[4]:t[0].emission_energy_multiplier=t[1]
	for a in d.actors:
		var n:Node3D=a[0];var sk:Skeleton3D=a[1];n.visible=true;shown[n]=serial
		n.global_transform=a[2];sk.global_transform=a[3]
		for bone in sk.get_bone_count():sk.set_bone_pose(bone,a[4][bone])
		pose_calls+=sk.get_bone_count()
	for n in shown:
		if shown[n]!=serial and n.visible:n.hide()
	drawn+=1
func validate_state(d:Dictionary):
	var v:=0
	for a in d.actors:
		if a[5] and a[0].is_visible_in_tree() and cam.is_position_in_frustum(a[0].global_position+Vector3.UP):v+=1
		for b in a[4].size():
			if not a[1].get_bone_pose(b).is_equal_approx(a[4][b]):reject("unapplied bone pose");return
	if v!=int(d.vis):reject("native prebound frustum mismatch");return
	var p=d.probe.unityWorld;var q=d.probe.godotPixelTopLeft
	var dif:=cam.unproject_position(C*Vector3(p[0],p[1],p[2])).distance_to(Vector2(q[0],q[1]))
	if dif>.025:reject("camera check failed");return
	pxerr=maxf(pxerr,dif)
func run():
	var prep_start:=Time.get_ticks_msec()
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
	for id in w.population.active:w.population.active[id].actor.free()
	w.population.active.clear()
	for id in w.stream._resident.keys():w.stream._remove(id)
	cam=w.play.get_camera()
	for i in 2000:
		w.cafe.preload_near(w.plan.CAFE)
		if w.cafe.ready_for_entry():break
		await process_frame
	if not w.cafe.ready_for_entry():quit(10);return
	w.cafe._room.hide()
	var f:=FileAccess.open(out.path_join("frames.jsonl"),FileAccess.READ)
	if f==null:quit(8);return
	while f.get_position()<f.get_length():
		var row=JSON.parse_string(f.get_line())
		if not row is Dictionary:reject("malformed pose");break
		prepare(row)
		if error!="":break
	f.close()
	var expected:=0
	for k in hdr.counts:expected+=int(hdr.counts[k])
	if frames.size()!=expected or error!="":printerr("Prebind failed: ",error);quit(9);return
	# Authored replacements have identical photometry. Never double-render the source lights.
	for sub in [w.play.transport,w.stream,w.cafe]:
		for l in sub.find_children("*","Light3D",true,false):l.hide()
	# Populate the visibility-generation table once so applying frames never adds IDs.
	for entry in objects.values():
		if entry.has("actor"):shown[entry.actor]=-1
		elif entry.has("n"):shown[entry.n]=-1
	var prep_ms:=Time.get_ticks_msec()-prep_start
	var base_nodes:=get_node_count()
	if "--native-app-intervals" in OS.get_cmdline_user_args():
		await cadence(out,prep_ms)
		return
	# This pass is a functional assertion runner. Never mix verification into performance timing.
	for i in frames.size():
		apply(frames[i],i);validate_state(frames[i])
		if get_node_count()!=base_nodes:reject("scene tree count changed during prebound replay")
		if error!="":printerr(error," tick ",frames[i].tick);quit(11);return
		await process_frame
	print("PASS prebound native replay ",JSON.stringify({"frames":drawn,"poseApplications":pose_calls,"sceneNodesBeforeAndAfter":base_nodes,"maxCameraProbePx":pxerr,"preparationWallMs":prep_ms,"driver":DisplayServer.get_name(),"measuredPerformance":false}))
	quit()

# Optional REAL-renderer cadence path. It emits raw intervals only, with the
# same ordered-application policy as the Unity lab. No renderer -> fail, not zero.
func cadence(out:String,prep_ms:int):
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or "--fixed-fps" in OS.get_cmdline_args() or "--disable-render-loop" in OS.get_cmdline_args():
		printerr("Cadence requires actual uncoupled Mobile Vulkan display frames");quit(12);return
	var dst:=out.path_join("native-run-"+str(Time.get_ticks_usec()))
	if DirAccess.make_dir_recursive_absolute(dst)!=OK:quit(13);return
	if root.msaa_3d!=Viewport.MSAA_4X or root.scaling_3d_scale!=1.0 or Engine.max_fps!=60:quit(14);return
	var before:Vector2i=await SizeProbe.new().measure(cam,self)
	if before!=Vector2i(2712,1220):printerr("Internal render target mismatch");quit(15);return
	var min_seconds:=0
	if "--native-20min" in OS.get_cmdline_user_args():min_seconds=1200
	apply(frames[0],1)
	var warm_start:=Time.get_ticks_usec();var warmed:=PackedInt64Array();warmed.resize(31);warmed[0]=warm_start
	for j in 30:
		await process_frame
		warmed[j+1]=Time.get_ticks_usec()
	var serial:=0;var runs:=0;var start:=Time.get_ticks_usec()
	var max_samples:=maxi(frames.size()*4,60*(min_seconds+5)+frames.size()*2)
	var stamps:=PackedInt64Array();stamps.resize(max_samples+1);stamps[0]=start
	while runs<3 or Time.get_ticks_usec()-start<min_seconds*1000000:
		for d in frames:
			if serial>=max_samples:printerr("Interval capacity exceeded; incomplete");quit(16);return
			apply(d,serial+2)
			await process_frame
			serial+=1;stamps[serial]=Time.get_ticks_usec()
			if not root.has_focus():printerr("Lost focus; incomplete");quit(17);return
		runs+=1
	var after:Vector2i=await SizeProbe.new().measure(cam,self)
	if before!=after or root.msaa_3d!=Viewport.MSAA_4X or root.scaling_3d_scale!=1.0:quit(18);return
	var file:=FileAccess.open(dst.path_join("intervals.csv"),FileAccess.WRITE)
	if file==null:quit(19);return
	file.store_line("pass,tick,source_s,phase,segment,visible_npc,start_monotonic,end_monotonic,interval_ms")
	for j in serial:
		var d=frames[j%frames.size()]
		file.store_line("%d,%d,%.9f,%s,%s,%d,%d,%d,%.6f"%[j/frames.size(),d.tick,d.sourceT,d.phase,d.segment,d.vis,stamps[j],stamps[j+1],(stamps[j+1]-stamps[j])*.001])
	file.close()
	var warm:=FileAccess.open(dst.path_join("warmup-ms.csv"),FileAccess.WRITE)
	warm.store_line("interval_ms")
	for i in 30:warm.store_line(str((warmed[i+1]-warmed[i])*.001))
	warm.close()
	# Screen reads are OUTSIDE measured windows. Never export a downsampled photo.
	var seen:={}
	for j in frames.size():
		var d:Dictionary=frames[j];var key:String=d.segment+":"+d.phase+":"+str(d.room)
		if seen.has(key):continue
		seen[key]=true
		apply(d,serial+j+2);await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		if img==null or img.get_size()!=before or img.save_png(dst.path_join("pose-%d.png"%d.tick))!=OK:quit(20);return
	var meta:=FileAccess.open(dst.path_join("report.json"),FileAccess.WRITE)
	meta.store_string(JSON.stringify({"status":"cadence-only; not a migration verdict","sourceCommit":SHA,"framesSha256":FileAccess.get_sha256(out.path_join("frames.jsonl")),"timer":"process-frame to process-frame, microseconds; NOT display-present proof","driver":RenderingServer.get_video_adapter_name(),"internalStart":[before.x,before.y],"internalEnd":[after.x,after.y],"configuredMSAA":4,"scale":1,"fixedCap":60,"passes":runs,"intervals":serial,"preparationMs":prep_ms,"coldCafeLoadMeasured":false,"thermal":null,"matchedVisualReviewPassed":false,"acceptance":false}))
	meta.close()
	print("PASS native cadence execution only: ",dst);quit()
