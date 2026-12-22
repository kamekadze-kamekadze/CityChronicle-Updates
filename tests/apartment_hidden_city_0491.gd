extends SceneTree
var faults:=0
func _initialize():
	if FileAccess.file_exists("user://quarter.json"): quit(2);return
	run.call_deferred()
func check(ok:bool,label:String):
	if not ok:
		faults+=1
		printerr("FAIL ",label)
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready: await process_frame
	var initial=root.disable_3d
	game.tutorial=false
	game.open_world(false)
	var host=game.host_server
	var key=host.owner
	game.show_world(host.request({"key":key,"seq":int(host.world.players[key].seq)+1,"action":"test_cash_30"}))
	game.show_world(host.request({"key":key,"seq":int(host.world.players[key].seq)+1,"action":"estate:rent:1"}))
	for i in range(30):
		await process_frame
		if is_instance_valid(game.home_view) and is_instance_valid(game.home_view.flat):break
	var apt=game.home_view
	if not is_instance_valid(apt):print("FAIL no apartment");quit(3);return
	await process_frame
	check(root.disable_3d,"opaque apartment suppresses hidden city rendering")
	check(apt.flat.view.own_world_3d and not apt.flat.view.disable_3d,"own-world interior still renders")
	apt.apartment_backdrop.modulate.a=0.5
	await process_frame
	await process_frame
	check(root.disable_3d==initial,"translucent overlay restores city")
	apt.apartment_backdrop.modulate.a=1.0
	await process_frame
	await process_frame
	check(root.disable_3d,"opaque overlay reacquires gate")
	apt.apartment_backdrop.offset_left=32.0
	await process_frame
	check(root.disable_3d==initial,"partial overlay restores city")
	apt.apartment_backdrop.offset_left=0.0
	await process_frame
	check(root.disable_3d,"full overlay reacquires gate")
	apt.hide()
	check(root.disable_3d==initial,"hide restores previous root rendering synchronously")
	apt.show()
	await process_frame
	check(root.disable_3d,"visible apartment reacquires root rendering gate")
	apt.hide()
	root.disable_3d=true
	apt.show()
	await process_frame
	apt.hide()
	check(root.disable_3d,"preexisting disabled state preserved")
	root.disable_3d=initial
	apt.show()
	await process_frame
	var interior=apt.flat.view.get_instance_id()
	game.show_world(host.request({"key":key,"seq":int(host.world.players[key].seq)+1,"action":"estate:leave:1"}))
	await process_frame
	await process_frame
	check(not is_instance_valid(apt),"overlay freed on exit")
	check(root.disable_3d==initial,"exit restores previous root rendering")
	check(not is_instance_id_valid(interior),"subviewport freed normally")
	print("APARTMENT_CITY_GATE errors=",faults)
	quit(1 if faults else 0)
