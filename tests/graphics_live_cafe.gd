extends SceneTree
const P=preload("res://diagnostics/deep/cafe_probe.gd")
class MemoryHost extends "res://host.gd":
	func save(_path=PATH):
		dirty=false
		return true
var errors:Array=[]
func ck(x:bool,m:String):
	if not x:errors.append(m);printerr("CAFE FAIL ",m)
func _initialize():run.call_deferred()
func snapshot(g)->Array:
	var d:Array=[]
	for n in g.find_children("*","GeometryInstance3D",true,false):
		d.append([n.get_instance_id(),n.visible,n.cast_shadow,n.custom_aabb,n.multimesh.visible_instance_count if n is MultiMeshInstance3D and n.multimesh else null])
	for n in g.find_children("*","Light3D",true,false):d.append([n.get_instance_id(),n.visible,n.light_energy,n.shadow_enabled])
	return d
func image_now()->PackedByteArray:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if not im:return PackedByteArray()
	im.convert(Image.FORMAT_RGB8)
	return im.get_data()
func pixel_delta(a:PackedByteArray,b:PackedByteArray)->int:
	if a.is_empty() or a.size()!=b.size():return -1
	var n:=0
	for i in range(0,a.size(),3):
		if a[i]!=b[i] or a[i+1]!=b[i+1] or a[i+2]!=b[i+2]:n+=1
	return n
func run():
	if FileAccess.file_exists("user://quarter.json") or "--city-graphics-candidate-049" not in OS.get_cmdline_user_args():printerr("fresh fixture and candidate flag required");quit(2);return
	seed(496735);change_scene_to_file("res://main.tscn");await scene_changed
	var g=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not g.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not g.boot_ready:printerr("boot timeout");quit(1);return
	g.process_mode=Node.PROCESS_MODE_DISABLED
	var h=MemoryHost.new(g.roads);h.owner="004900490049004900490049004900490049004900490049";h.world.estate={};h.prepare_living_city()
	g.host_server=h;g.running=true;g.tutorial=false
	g.show_world(h.request({"key":h.owner,"name":"Кафе","start":h.prices.start[0],"look":0,"npc_view_047":true}))
	g.graphics_settings.mode="extreme";g.graphics_settings.values=g.graphics_settings.PRESETS.extreme.duplicate(true);g.apply_graphics()
	var p:=P.new();ck(not p.setup(g).get("ready",false),"reject square")
	# Frozen diagnostic cutaway, not a live Host movement/lighting benchmark.
	g.me.place="cafe";g.original_street_049.cafe_cutaway(true)
	g.district.clock=-1;g.district.update(g,780,"cafe")
	g.camera.position=Vector3(-3,8,8);g.camera.look_at(Vector3(-6,.7,-2));g.camera.current=true
	var digest:=JSON.stringify(h.world.npc_047).sha256_text()
	var before:=snapshot(g);var meta:=p.setup(g)
	print("CAFE_REAL_INVENTORY ",JSON.stringify(meta))
	ck(meta.ready and meta.cutaway and meta.cafe_meshes_visible_in_tree>0 and meta.external_static_meshes_visible_in_tree>0,"real cafe")
	var rendered:=DisplayServer.get_name()!="headless"
	# Compare rendered world, not wall-clock HUD. Test-only, never player state.
	if rendered:
		for layer in root.find_children("*","CanvasLayer",true,false):layer.visible=false
	for factor in P.FACTORS:
		var v:=p.apply(factor)
		print("CAFE_REAL_FACTOR ",JSON.stringify({"id":factor,"ready":v.ready,"affected":v.affected,"reason":v.reason,"candidate":v.get("candidate")}))
		if factor in ["exterior_color","exterior_shadows","stock","cafe_candidate"]:ck(v.ready,"active "+factor)
		if v.ready:ck(p.check_active(),"owned factor "+factor)
		if factor=="cafe_candidate" and v.ready:
			var peak:=0
			for pose in [Vector3(-3,8,8),Vector3(-7,4,-3),Vector3(-8,3,1),Vector3(-2,5,2),Vector3(-2,4,7)]:
				g.camera.position=pose;g.camera.look_at(Vector3(-6,1,-2));p.prefix.refresh()
				var planes:Array[Plane]=g.camera.get_frustum()
				for r in p.prefix.rows:
					var first:int=r.m.visible_instance_count
					if first<0:continue
					for idx in range(first,int(r.count)):
						var box:AABB=r.boxes[idx];var excluded:=false
						for plane in planes:
							var all_out:=true
							for corner in 8:
								if plane.distance_to(box.get_endpoint(corner))<=.25:all_out=false;break
							if all_out:excluded=true;break
						ck(excluded,"excluded suffix not wholly off-camera")
				peak=maxi(peak,p.prefix.stats.skipped)
				# Manually refresh because the fixture is frozen. Never mix these
				# readback intervals into the live route's performance timing.
				if rendered:
					var skipped:int=p.prefix.stats.skipped
					p.prefix.restore();var a:PackedByteArray=await image_now()
					ck(p.prefix.activate(),"reenable");p.prefix.refresh();var b:PackedByteArray=await image_now()
					p.prefix.restore();var c:PackedByteArray=await image_now()
					var drift:=pixel_delta(a,c);var changed:=pixel_delta(a,b)
					print("CAFE_RAW_PIXELS ",str(pose)," skipped=",skipped," stock_restored=",drift," stock_candidate=",changed)
					ck(drift==0 and changed==0,"frozen A/B/A exact "+str(pose))
					ck(p.prefix.activate(),"rearm");p.prefix.refresh()
			print("CAFE_PREFIX_EVIDENCE ",JSON.stringify(p.prefix.stats))
			ck(peak>0,"nonzero verified off-frustum exclusions")
		ck(p.restore() and snapshot(g)==before,"all properties restored "+factor)
	ck(h.world.npc_047.agents.size()==176 and JSON.stringify(h.world.npc_047).sha256_text()==digest,"roster unchanged")
	ck(not FileAccess.file_exists("user://quarter.json"),"no save")
	print("CAFE_REAL_PASS errors=",JSON.stringify(errors))
	quit(0 if errors.is_empty() else 1)
