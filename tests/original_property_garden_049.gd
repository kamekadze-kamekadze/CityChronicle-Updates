extends SceneTree
const Lots=preload("res://lots.gd")
const I=preload("res://interior.gd")
const Host=preload("res://host.gd")
var errors:=0
var game
var host
var owner:String
func _initialize():
	if FileAccess.file_exists(Host.PATH):quit(2);return
	run.call_deferred()
func check(ok:bool,label:String):
	if not ok:errors+=1;printerr("FAIL ",label)
func cmd(action:String)->Dictionary:
	var p:Dictionary=host.world.players[owner]
	var d:Dictionary=host.request({"key":owner,"seq":int(p.seq)+1,"action":action})
	check(not d.has("error"),"host operation "+action)
	return d
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.open_world(false)
	host=game.host_server;owner=host.owner
	cmd("test_cash_30")
	var buy:=cmd("estate:land:30")
	check(buy.estate.has("30"),"lot acquired")
	var rev:int=int(buy.estate["30"].get("construction_revision",0))
	var build:=cmd("estate:plot_checked:30:%d:%s"%[rev,Lots.rect(15,10)])
	check(build.estate["30"].get("tiles","").count("1")==150,"actual property footprint")
	cmd("estate:garden:30")
	cmd("estate:facade_mixed:30")
	cmd("estate:roof:30")
	var entered:=cmd("estate:visit:30")
	check(entered.me.room==30 and entered.me.place=="home","actual owner enters property")
	cmd("supply:window:5")
	var window:=cmd("build:window:h:7:-4:0")
	check(window.estate["30"].get("facade_openings",{}).has("h,7,-4"),"real exterior window")
	var goods=[["bed~1",350,0],["shower~1",875,-200],["wc~1",425,-200],["stove~1",1050,0],["fridge~1",925,275],["chair@4~1",220,-190],["pc~1",1220,-160]]
	for row in goods:
		var response:=cmd("flat:30:0:finebuy:%s:%d:%d:0"%row)
		check(response.me.get("layouts",{}).get("30",{}).has(row[0]),"real purchase "+str(row[0])+" "+str(response.me.msg))
	cmd("supply:color:5")
	var recolor:=cmd("build:color:chair@4~1:6")
	var matte:=cmd("build:finish:chair@4~1:1")
	check(int(matte.me.plans["30"].get("colors",{}).get("chair@4~1",-1))==6,"stored color")
	check(int(matte.me.plans["30"].get("surface",{}).get("chair@4~1",-1))==1,"stored finish")
	game.show_world(host.request({"key":owner}))
	for i in 180:
		await process_frame
		if is_instance_valid(game.home_view) and is_instance_valid(game.home_view.flat):break
	if not is_instance_valid(game.home_view) or not is_instance_valid(game.home_view.flat):printerr("FAIL home view ",game.me.get("place")," room=",game.me.get("room")," moving=",game.moving()," msg=",game.me.get("msg"));quit(3);return
	var flat=game.home_view.flat
	var shell:Node3D=game.cottages.roots[0].get_node_or_null("FootprintShell")
	check(shell!=null and shell.get_meta("original_049_facade",false),"actual main street professional lot shell")
	check(shell.get_meta("facade_style","")=="facade_mixed" and shell.get_meta("roof_style","")=="roof","paid exterior styles preserved")
	check(shell.has_node("OriginalSlopedGable"),"actual pitched facade closed by sloped surfaces")
	var garden:Node3D=game.cottages.roots[0].get_node_or_null("OriginalGarden049")
	check(garden!=null,"actual purchased garden using exact original trees")
	if garden:
		var counts:Dictionary=garden.get_meta("original_049_plant_counts",{})
		check(counts.size()==3 and counts.values().reduce(func(a,b):return a+b,0)==3,"three persistent garden anchors")
	for item in goods:
		var key:String=item[0]
		if not flat.models.has(key):check(false,"model exists "+key);continue
		var n:Node3D=flat.models[key]
		var info:Dictionary=n.get_meta("original_049_furniture",{})
		check(not info.is_empty(),"professional furniture on property "+key)
		var box:=AABB();var first:=true
		for mesh in n.find_children("*","MeshInstance3D",true,false):
			var aabb:AABB=(n.global_transform.affine_inverse()*mesh.global_transform)*mesh.mesh.get_aabb()
			box=aabb if first else box.merge(aabb);first=false
		var dims:Vector2=I.footprint(key,flat.plan)
		check(absf(box.size.x*n.scale.x-dims.x)<.02 and absf(box.size.z*n.scale.z-dims.y)<.02,"preserve owned lot dimensions "+key)
	var chair:Node3D=flat.models.get("chair@4~1")
	if chair:
		check(chair.get_meta("original_049_custom_finish",false),"actual custom finish survives adapter")
		var before:StandardMaterial3D=chair.find_children("*","MeshInstance3D",true,false)[0].material_override
		check(is_equal_approx(before.metallic,.48) and is_equal_approx(before.roughness,.18),"metallic finish applied")
		game.graphics_settings.choose("minimum");game.apply_graphics();flat.refresh_room_state()
		check(is_equal_approx(before.metallic,.48) and is_equal_approx(before.roughness,.18),"finish survives minimum")
		check(not before.normal_enabled,"custom finish does not bypass minimum normal tier")
		game.graphics_settings.choose("ultra");game.apply_graphics();flat.refresh_room_state()
		check(is_equal_approx(before.metallic,.48) and is_equal_approx(before.roughness,.18),"finish survives ultra")
		var wood:=cmd("build:finish:chair@4~1:2")
		game.show_world(wood)
		game.home_view._process(0.0)
		var fresh:Node3D=flat.models.get("chair@4~1")
		if fresh!=null:
			check(int(fresh.get_meta("original_049_finish",-1))==2,"actual wood finish geometry refreshed")
			var mat:StandardMaterial3D=fresh.find_children("*","MeshInstance3D",true,false)[0].material_override
			var grain:Texture2D=mat.albedo_texture
			check(grain!=null,"selected paid wood grain")
			game.graphics_settings.choose("minimum");game.apply_graphics();flat.refresh_room_state()
			check(mat.albedo_texture==grain and is_equal_approx(mat.roughness,.96) and not mat.normal_enabled,"grain retained and normal tier updated")
			game.graphics_settings.choose("ultra");game.apply_graphics();flat.refresh_room_state()
			check(mat.albedo_texture==grain and is_equal_approx(mat.roughness,.96),"grain retained on ultra")
	var preview:=preload("res://house_preview_0462.gd").new()
	preview.name="PersistentHousePreview"
	game.add_child(preview)
	preview.show_house(game,0,host.request({"key":owner}).estate["30"])
	var old_house:int=preview.house.get_instance_id()
	var old_camera:int=preview.camera.get_instance_id()
	var old_viewport:int=preview.viewport.get_instance_id()
	game.graphics_settings.choose("low")
	game.apply_graphics()
	var preview_shell:Node3D=preview.house.get_node_or_null("FootprintShell")
	check(preview_shell.get_meta("original_049_quality",{})==game.original_street_049.main_quality(game.graphics_settings.values),"open preview quality updated")
	check(preview.house.get_instance_id()==old_house and preview.camera.get_instance_id()==old_camera and preview.viewport.get_instance_id()==old_viewport,"quality does not rebuild preview geometry/context")
	preview.show_house(game,0,host.request({"key":owner}).estate["30"],"facade_wood")
	check(preview.house.get_instance_id()==old_house and preview_shell.get_meta("facade_style","")=="facade_wood","draft facade changes materials only")
	preview.free()
	var acted:=cmd("flat:30:0:interact:chair@4~1.chair")
	check(acted.me.get("wear",{}).get("chair@4~1",0)==2,"real furniture action remains authoritative")
	var layout:Dictionary=acted.me.layouts["30"].duplicate(true)
	var plan:Dictionary=acted.me.plans["30"].duplicate(true)
	var record:Dictionary=acted.estate["30"].duplicate(true)
	var cash:int=acted.me.cash
	check(host.save(),"synthetic world saved")
	var reopened:=Host.new()
	check(reopened.start(owner,false).is_empty(),"isolated old-format world reopened")
	var data:Dictionary=reopened.request({"key":owner})
	check(JSON.stringify(data.me.layouts["30"])==JSON.stringify(JSON.parse_string(JSON.stringify(layout))),"purchased furniture unchanged on restart")
	check(JSON.stringify(data.me.plans["30"])==JSON.stringify(JSON.parse_string(JSON.stringify(plan))),"paint/finish/plan unchanged on restart")
	check(data.me.cash==cash and JSON.stringify(data.estate["30"])==JSON.stringify(JSON.parse_string(JSON.stringify(record))),"ownership, extras and funds unchanged")
	print("PROPERTY_GARDEN_DONE items=",goods.size()," npc=",host.world.npc_047.agents.size()," errors=",errors)
	quit(4 if errors else 0)
