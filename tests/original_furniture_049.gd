extends SceneTree
const I=preload("res://interior.gd")
const Art=preload("res://original_furniture_049.gd")
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,s:String):
	if not ok:errors+=1;printerr("FAIL ",s)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(2);return
	game.tutorial=false
	game.open_world(false)
	var host=game.host_server
	var owner:String=host.owner
	var p:Dictionary=host.world.players[owner]
	p.style=[1,0,0,1,0,0,0,0]
	p.look=0
	host.request({"key":owner,"seq":int(p.seq)+1,"action":"test_cash_30"})
	game.show_world(host.request({"key":owner,"seq":int(p.seq)+1,"action":"estate:rent:1"}))
	p=host.world.players[owner]
	p.layouts={"1":{"lamp":[4.5,1.42,0],"chair":[5.5,1.42,0],"plant":[3.5,2.4,0]}}
	game.show_world(host.request({"key":owner}))
	for i in 5:await process_frame
	if not is_instance_valid(game.home_view) or not is_instance_valid(game.home_view.flat):quit(3);return
	var flat=game.home_view.flat
	var cam:int=flat.camera.get_instance_id()
	var viewport:int=flat.view.get_instance_id()
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/city_original_049/furniture/geometry.json"))
	check(Art.HEIGHTS.size()==I.SIZES.size(),"all 41 current furniture catalogue keys")
	for item in I.SIZES:check(Art.HEIGHTS.has(item),"catalogue coverage "+item)
	for item in Art.HEIGHTS:
		if not flat.models.has(item):
			# Synthetic catalogue placement at an isolated position tests the
			# exact production adapter, not a fake lab scene.
			flat.furniture(item,[30,30,0])
		var model:Node3D=flat.models[item]
		var info:Dictionary=model.get_meta("original_049_furniture",{})
		check(not info.is_empty(),"actual furniture model "+item)
		check(int(info.get("triangles",0))==int(expected[item].triangles),"full author topology "+item)
		var bounds:=AABB()
		var started:=false
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			var b:AABB=(model.global_transform.affine_inverse()*mesh.global_transform)*mesh.mesh.get_aabb()
			bounds=b if not started else bounds.merge(b)
			started=true
			check(mesh.material_override!=null,"existing material edit path "+item)
		check(absf(bounds.size.x-I.SIZES[item].x)<.02 and absf(bounds.size.z-I.SIZES[item].y)<.02,"preserve actual footprint "+item)
		print("ORIGINAL_ITEM ",item," tris=",info.get("triangles",0)," bounds=",bounds.size," contact=",info)
	# Actual production path for all saved style IDs, not just base SKU.
	var variant_count:=0
	var distinct_count:=0
	var authored:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/city_original_049/furniture/style-geometry.json"))
	for item in I.SIZES:
		for style in range(1,5):
			var sku:String=I.variant(item,style)
			flat.furniture(sku,[32,32,0])
			var variant:Node3D=flat.models[sku]
			var info:Dictionary=variant.get_meta("original_049_furniture",{})
			check(not info.is_empty() and info.get("style",-1)==style,"professional existing style "+sku)
			if not info.is_empty():variant_count+=1
			var key:String="style%d_%s"%[style,item]
			if item=="mat":key="style%d_rug"%style
			if authored.has(key):
				check(String(info.get("source_path","")).ends_with(key+".glb"),"variant actual independent asset "+sku)
				check(int(info.get("triangles",0))==int(authored[key].triangles),"variant exact topology "+sku)
				distinct_count+=1
			var union:=AABB();var first:=true
			for mesh in variant.find_children("*","MeshInstance3D",true,false):
				var bounds:AABB=(variant.global_transform.affine_inverse()*mesh.global_transform)*mesh.mesh.get_aabb()
				union=bounds if first else union.merge(bounds);first=false
			var dims:Vector2=I.SIZES[item]
			check(absf(union.size.x-dims.x)<.02 and absf(union.size.z-dims.y)<.02,"variant preserves footprint "+sku)
			var lot_dims:Vector2=I.LOT_SIZES.get(item,dims)
			check(absf(union.size.x*lot_dims.x/dims.x-lot_dims.x)<.02 and absf(union.size.z*lot_dims.y/dims.y-lot_dims.y)<.02,"scaled lot footprint "+sku)
			check(union.end.y<=2.49,"style stays below ceiling "+sku)
			if info.get("variant_geometry",false) and item in ["sofa","chair","bench","pouf","wc","office"]:
				check(info.has("seat_height") and float(info.get("seat_height",0.))>.3 and float(info.get("seat_height",0.))<.8,"valid authored physical seat "+sku)
			if sku=="bed@4":check(info.get("canopy",false) and int(info.get("triangles",0))>int(expected.bed.triangles),"existing luxury canopy geometry retained")
			flat.models.erase(sku)
			variant.free()
	check(distinct_count==103,"all 103 distinctive authored style geometry paths")
	print("FURNITURE_STYLE_VARIANTS ",variant_count,"/",I.SIZES.size()*4," distinct=",distinct_count)
	# The supported full professional rig is the actual apartment character,
	# not a separate bench test. Exercise production domestic pose path.
	for sku in ["sofa@4","chair@2","bench@1","pouf@3","wc@3","bed@2","shower@3"]:
		flat.furniture(sku,[29,29,0])
	var visual=flat.actor.get_node_or_null("CharacterVisual")
	visual.override_level=0
	visual.refresh_now()
	check(visual.professional_active,"professional actor in the real apartment")
	var pose=preload("res://character_pose.gd")
	flat.set_process(false)
	for spec in [["sofa","chair"],["chair","chair"],["office","office"],["bench","bench"],["pouf","pouf"],["wc","toilet"],["bed","rest"],["shower","wash"],["sofa@4","chair"],["chair@2","chair"],["bench@1","bench"],["pouf@3","pouf"],["wc@3","toilet"],["bed@2","rest"],["shower@3","wash"]]:
		var item:String=spec[0]
		var group:Node3D=flat.models[item]
		var info:Dictionary=group.get_meta("original_049_furniture",{})
		flat.path.clear()
		flat.doing=spec[1];flat.target=item;flat.timer=0.
		flat._process(.22)
		visual.set_pose_now(.22)
		var rig:=visual.model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		rig.force_update_all_bone_transforms()
		var pelvis_idx:int=pose.bone_index(rig,"pelvis")
		var pelvis:Vector3=group.to_local(rig.to_global(rig.get_bone_global_pose(pelvis_idx).origin))
		var anchor:Vector3=group.to_local(flat.actor.global_position)
		if info.has("seat_height"):
			var clearance:float=pelvis.y-float(info.seat_height)
			check(clearance>.02 and clearance<.28,"professional pelvis clears physical cushion "+item)
			print("ORIGINAL_SEAT_CONTACT ",item," pelvis_clearance=",clearance," anchor=",anchor)
		elif info.has("bed_surface"):
			var clearance:float=pelvis.y-float(info.bed_surface)
			check(clearance>.015 and clearance<.30,"professional lying pelvis above duvet")
			print("ORIGINAL_BED_CONTACT clearance=",clearance," anchor=",anchor)
		elif info.has("shower_tray"):
			check(absf(anchor.y-float(info.shower_tray))<.005,"feet on shower tray")
			print("ORIGINAL_SHOWER_CONTACT anchor=",anchor)
		flat.reset_task_pose()
		flat.doing="";flat.timer=0.
	flat.set_process(true)
	# Existing fixtures still change surfaces through actual OmniLight.
	game.me.light=true
	game.me.dim=false
	flat.refresh_room_state()
	var light:OmniLight3D=flat.models.lamp.get_node("TaskLight")
	check(light.visible and light.light_energy>1.0,"working original lamp actual light")
	game.me.light=false
	flat.refresh_room_state()
	check(not light.visible,"original lamp turns off")
	game.graphics_settings.choose("ultra")
	flat.refresh_room_state()
	check(flat.camera.get_instance_id()==cam and flat.view.get_instance_id()==viewport,"profile light changes preserve viewport")
	check(host.world.npc_047.agents.size()==176,"176 residents")
	print("ORIGINAL_FURNITURE_DONE modules=",Art.HEIGHTS.size()," styles=",variant_count," errors=",errors)
	quit(4 if errors else 0)
