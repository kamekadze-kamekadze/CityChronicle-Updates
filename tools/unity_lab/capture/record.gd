extends SceneTree
## Source-only fixture; never installed in the public project.
const SHA="3b5d9c4846e669707ceda636c38cb2a28fdb6f9e"
const C=Basis(Vector3(-1,0,0),Vector3.UP,Vector3.BACK)
const HZ=60
var rig_defs:Dictionary={}
var registry:Dictionary={}
var out:String
var writer:FileAccess
var exporter
var invalid:=""
var w
var counts:Dictionary={}
var print_step:=-1
var logical_tick:=0
var camera_check:Dictionary={}
var overlap:Dictionary={}
var in_bus_ticks:=0
var in_cafe_ticks:=0
var in_park_ticks:=0
var bus_arrival_ticks:=0
var pre_cafe:Array=[]
var pre_bus:Array=[]
class EndFence extends Node:
	signal sampled
	func _process(_dt):sampled.emit()

func fail(m:String):
	if invalid.is_empty():invalid=m
	printerr(m)
func cols(m:Transform3D)->Array:
	var a=m.basis
	var p=m.origin
	return [a.x.x,a.y.x,a.z.x,p.x,a.x.y,a.y.y,a.z.y,p.y,a.x.z,a.y.z,a.z.z,p.z,0,0,0,1]
func matrix(m:Transform3D)->Array:return cols(Transform3D(C*m.basis*C,C*m.origin))
func view_matrix(m:Transform3D)->Array:
	return cols(Transform3D(Basis.looking_at(C*(-m.basis.z),C*m.basis.y,true),C*m.origin))
func color(v:Color)->Array:return [v.r,v.g,v.b,v.a]
func pr(p:Projection)->Array:
	var result:=[]
	for y in 4:
		for x in 4:result.append(p[x][y])
	return result
func index_path(base:Node,item:Node)->String:
	var ids:=PackedStringArray()
	while item!=base and item!=null:
		ids.insert(0,str(item.get_index()));item=item.get_parent()
	return ".".join(ids)
func bind(root3:Node3D,key:String):
	if registry.has(key):return
	registry[key]=true
	if exporter!=null:
		var started:=Time.get_ticks_msec()
		if not exporter.export_object(root3,key,out):fail("Cannot export binding "+key)
		# Exclude synchronous asset serialization from the input driver's wall-clock stall watchdog only.
		w.play._stage_since_ms+=Time.get_ticks_msec()-started
func actor(id:String,owner3:Node3D,model:Node3D,anim:AnimationPlayer,lod:int,cam:Camera3D,appearance:Dictionary)->Dictionary:
	var matches=model.find_children("*","Skeleton3D",true,false)
	if matches.size()!=1 or anim==null:
		fail("Missing or ambiguous rig for "+id);return {}
	var sk:Skeleton3D=matches[0];var variant:=str(model.get_meta("professional_049_variant",""))
	if variant.is_empty() or sk.get_bone_count()==0:fail("No professional bones: "+id);return {}
	var key:=variant+":"+str(lod)
	if not rig_defs.has(key):
		var names:=[];var parents:=[];var rest:=[]
		for b in sk.get_bone_count():
			names.append(str(sk.get_bone_name(b)));parents.append(sk.get_bone_parent(b));rest.append_array(matrix(sk.get_bone_rest(b)))
		rig_defs[key]={"id":key,"names":names,"parents":parents,"rest":rest}
	var bones:=[]
	for b in sk.get_bone_count():bones.append_array(matrix(sk.get_bone_pose(b)))
	var binding:=id if id=="player" else "%s:lod%d"%[id,lod]
	bind(owner3,binding)
	var look:={}
	for k in appearance:
		var v=appearance[k];look[k]=color(v) if v is Color else ([v.x,v.y,v.z] if v is Vector3 else v)
	return {"id":id,"binding":binding,"world":matrix(owner3.global_transform),"rig":key,"variant":variant,"skeletonWorld":matrix(sk.global_transform),"skeletonIndexPath":index_path(owner3,sk),"lod":lod,"inFrustum":cam.is_position_in_frustum(owner3.global_position+Vector3.UP),"clip":str(anim.current_animation),"clipTime":anim.current_animation_position if not anim.current_animation.is_empty() else 0.0,"clipActive":not anim.current_animation.is_empty(),"bones":bones,"appearance":look,"source":model.scene_file_path}
func vehicle(id:String,v:Node3D)->Dictionary:
	bind(v,id)
	var parts:=[]
	for k in ["wheels","front_axles","doors"]:
		for item in v.get_meta(k,[]):
			var n:Node3D=item[0] if item is Array else item
			parts.append({"kind":k,"path":str(v.get_path_to(n)),"indexPath":index_path(v,n),"local":matrix(n.transform)})
	var sigs:=[];var brakes:=[]
	for a in v.get_meta("indicators",[]):sigs.append({"side":a[1],"emissionEnergy":a[0].emission_energy_multiplier})
	for b in v.get_meta("brakes",[]):brakes.append(b.emission_energy_multiplier)
	return {"id":id,"binding":id,"world":matrix(v.global_transform),"parts":parts,"indicators":sigs,"brakeEmission":brakes,"night":v.get_meta("night",false)}
func probe(cam:Camera3D)->Dictionary:
	# Non-axis-centred local point in front of camera -> world -> rendered viewport.
	# Consumer test projects reflected point through converted Unity pose.
	var q:=cam.global_transform*Vector3(1.31,.47,-7.3)
	var pq:=cam.unproject_position(q);var p:=C*q
	return {"unityWorld":[p.x,p.y,p.z],"godotPixelTopLeft":[pq.x,pq.y]}
func frame(segment:String)->Dictionary:
	var cam:Camera3D=w.play.get_camera();var s:DirectionalLight3D=w.sun;var e:Environment=w.env
	var actors:=[];var visible:=0
	for id in w.population.active:
		var rec:Dictionary=w.population.active[id]
		if not rec.actor.is_visible_in_tree() or not rec.vis.model.is_visible_in_tree():continue
		var a=actor("npc:%03d"%int(id),rec.actor,rec.vis.model,rec.vis.animation,rec.vis.lod,cam,rec.vis.look)
		if a.is_empty():return {}
		if a.inFrustum:visible+=1
		actors.append(a)
	if w.play.avatar.is_visible_in_tree():
		actors.append(actor("player",w.play.player,w.play.avatar,w.play.motion,0,cam,{}))
	var cells:=[]
	var stream=w.stream
	bind(stream._horizon,"horizon")
	for id in stream._centers:
		var rec:Dictionary=stream._resident.get(id,{})
		var far_parts:=[];var shells:=[];var shell_visible:=false;var fv:=false;var level:=2;var binding:=""
		if not rec.is_empty():
			level=rec.level;binding="cell:%s:lod%d"%[id,level];bind(rec.node,binding)
			shell_visible=rec.node.is_visible_in_tree()
			for shell in rec.node.get_meta("cafe_shells_050",[]):
				shells.append({"indexPath":index_path(rec.node,shell),"visible":shell.visible})
		for n in stream._far.get(id,[]):
			far_parts.append({"indexPath":index_path(stream._horizon,n),"visible":n.visible});fv=fv or n.is_visible_in_tree()
		cells.append({"id":id,"binding":binding,"level":level,"visible":shell_visible,"world":matrix(rec.node.global_transform) if not rec.is_empty() else [],"builtLevel":rec.node.get_meta("built_detail_050",level) if not rec.is_empty() else 2,"farVisible":fv,"farParts":far_parts,"shells":shells})
	var room:Node3D=w.cafe._room
	var room_on:=is_instance_valid(room) and room.is_visible_in_tree()
	if room_on:bind(room,"cafe")
	var sun:={"world":view_matrix(s.global_transform),"color":color(s.light_color),"energy":s.light_energy,"shadows":s.shadow_enabled,"shadowMaxDistance":s.directional_shadow_max_distance,"blend":s.directional_shadow_blend_splits,"cascadeSplits":[s.directional_shadow_split_1,s.directional_shadow_split_2,s.directional_shadow_split_3]}
	var lights:=[]
	for group in [w.cafe,w.play.transport,stream]:
		for n in group.find_children("*","Light3D",true,false):
			if not n.is_visible_in_tree():continue
			var entry:={"sourceGroup":"cafe" if group==w.cafe else ("vehicles" if group==w.play.transport else "cells"),"size":n.light_size,"name":str(n.name),"world":view_matrix(n.global_transform),"energy":n.light_energy,"color":color(n.light_color),"shadows":n.shadow_enabled,"type":n.get_class(),"range":n.omni_range if n is OmniLight3D else (n.spot_range if n is SpotLight3D else 0),"attenuation":n.omni_attenuation if n is OmniLight3D else (n.spot_attenuation if n is SpotLight3D else 0)}
			lights.append(entry)
	var env:={"ambientEnergy":e.ambient_light_energy,"fogDensity":e.fog_density,"fogColor":color(e.fog_light_color),"skyTop":color(w.sky_material.sky_top_color),"skyHorizon":color(w.sky_material.sky_horizon_color),"groundBottom":color(w.sky_material.ground_bottom_color),"groundHorizon":color(w.sky_material.ground_horizon_color),"tonemap":e.tonemap_mode}
	var ph:String=w.play.location_phase()+"_day"
	return {"tick":logical_tick,"t":float(logical_tick)/HZ,"segment":segment,"phase":ph,"logicalMinute":w.population.world.npc_047.minute,"minute":w.minute,"routeStep":w.play.route_step,"cafeEntries":w.play.cafe_count,"camera":{"world":view_matrix(cam.global_transform),"projectionGodot":pr(cam.get_camera_projection()),"fov":cam.fov,"near":cam.near,"far":cam.far,"cullMask":cam.cull_mask,"keepAspect":cam.keep_aspect,"probe":probe(cam)},"environment":env,"sun":sun,"lights":lights,"vehicles":[vehicle("bus",w.play.transport.bus),vehicle("taxi",w.play.transport.taxi)],"actors":actors,"cells":cells,"visibleNPC":visible,"sourceVisibleNPC":w.population.visible_count,"cafeVisible":room_on,"cafeWorld":matrix(room.global_transform) if room_on else [],"horizonWorld":matrix(stream._horizon.global_transform)}
func output_f(f:Dictionary):
	writer.store_line(JSON.stringify(f,"",false))
	counts[f.segment]=int(counts.get(f.segment,0))+1
func ring_add(r:Array,f:Dictionary):
	r.append(f)
	if r.size()>18:r.pop_front()
func flush_ring(r:Array):
	for f in r:output_f(f)
	r.clear()
func _initialize():run.call_deferred()
func run():
	out=OS.get_environment("CAPTURE_OUT")
	if not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	var ident=JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json"))
	if ident==null or ident.source_commit!=SHA or not "--district-variant=stream" in OS.get_cmdline_user_args():quit(3);return
	if Engine.get_version_info().hex!=0x040702:quit(4);return
	var library:=OS.get_environment("CROSS_EXPORT_SCRIPT")
	if library!="":
		exporter=load(library).new()
		if exporter==null:quit(6);return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i(2712,1220)
	root.size=Vector2i(2712,1220)
	if change_scene_to_file("res://new_city_050/district.tscn")!=OK:quit(5);return
	for _i in 120:
		await process_frame
		if current_scene!=null and current_scene.get("ready_for_play"):break
	w=current_scene
	if w==null or not w.ready_for_play or w.variant!="stream" or w.population.profiles.size()!=100:quit(7);return
	print("Capture viewport ",root.get_visible_rect()," size ",root.size)
	if root.get_visible_rect().size!=Vector2(2712,1220):quit(11);return
	writer=FileAccess.open(out.path_join("frames.jsonl"),FileAccess.WRITE)
	if writer==null:quit(8);return
	# A fixed input warmup at spawn, analogous to the user starting the auto test.
	# Do not wait for the cafe or warm its GPU resources. The very first entrance is retained.
	for _i in 180:await process_frame
	var fence:=EndFence.new()
	fence.process_priority=2147483647
	root.add_child(fence)
	w.play.set_auto_route(true)
	for tick in 10000:
		await fence.sampled
		logical_tick=tick
		var ph:String=w.play.location_phase()
		var step:int=w.play.route_step
		if step!=print_step:
			print("ROUTE ",tick," step=",step," ",ph," visible=",w.population.visible_count)
			print_step=step
		if w.play.cafe_count==0 and w.play.player.position.distance_to(w.cafe.doorway())<1.8:
			ring_add(pre_cafe,frame("first_cafe"))
		elif w.play.cafe_count==1 and ph=="cafe" and in_cafe_ticks<66:
			flush_ring(pre_cafe);output_f(frame("first_cafe"));in_cafe_ticks+=1
		if w.play.route_loops==0 and step==5 and w.play.transport.bus_point.distance_to(w.play.player.position)<14:
			ring_add(pre_bus,frame("bus_approach"))
		elif ph=="bus" and in_bus_ticks<144:
			flush_ring(pre_bus);output_f(frame("bus_approach"));in_bus_ticks+=1
		if ph=="bus" and in_bus_ticks>=144 and w.play.transport.bus_point.x>19.0 and bus_arrival_ticks<60:
			output_f(frame("bus_arrival"));bus_arrival_ticks+=1
		if ph=="park" and in_park_ticks<120:
			output_f(frame("day_park"));in_park_ticks+=1
		if not invalid.is_empty():quit(9);return
		if in_park_ticks>=120 or step>=9:break
	writer.close()
	var vp=w.play.get_camera().get_viewport()
	if not w.play.route_error.is_empty() or in_cafe_ticks!=66 or in_bus_ticks!=144 or bus_arrival_ticks!=60 or in_park_ticks<30 or w.night or vp.get_visible_rect().size!=Vector2(2712,1220) or w.population.stats().failed_rigs!=0 or w.population.stats().asset_errors!=0 or w.stream.stats().build_errors!=0 or not w.cafe.stats().error.is_empty():
		fail("Incomplete capture "+str([counts,in_cafe_ticks,in_bus_ticks,in_park_ticks,vp.get_visible_rect(),w.play.route_error]));quit(10);return
	var header={"schema":"district050-render-replay-v1","sourceCommit":SHA,"variant":"stream","engine":Engine.get_version_info().string,"fixedHz":HZ,"width":2712,"height":1220,"captureDriver":DisplayServer.get_name(),"coordinate":"Unity/glTFast X reflection; affine rows, C*M*C, camera+lights look down Unity +Z","projectionConvention":"Godot row-major native projection; pixel probe top-left","logicalResidents":100,"counts":counts,"assetBindingCount":registry.size(),"geometryExportRequested":exporter!=null,"performanceMeasurement":false,"samplePoint":"end of idle processing after native CharacterVisual pose and presentation; before drawing","clock":"fixed simulation tick; source streaming IO asynchronous; replay frozen after capture","segmentsContinuous":true}
	var h:=FileAccess.open(out.path_join("header.json"),FileAccess.WRITE);h.store_string(JSON.stringify(header));h.close()
	var r:=FileAccess.open(out.path_join("rigs.json"),FileAccess.WRITE);r.store_string(JSON.stringify(rig_defs.values()));r.close()
	print("PASS source capture ",counts);quit()
