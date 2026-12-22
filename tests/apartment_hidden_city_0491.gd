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
	# The apartment releases its own lease on exit, but the production
	# NPC entry overlay can now legitimately own the root lease while it
	# is opaque. Verify the intermediate owner and wait for real completion,
	# rather than treating an active loading overlay as a stuck viewport.
	var gate=game.original_entry_gate_049
	if root.disable_3d!=initial:
		check(gate.active and gate._covers_viewport() and gate.render_viewport==root,"exit retains only the opaque crowd-entry lease")
	var deadline:int=Time.get_ticks_msec()+gate.MAX_WALL_MS+3000
	while gate.active and Time.get_ticks_msec()<deadline:
		await process_frame
	check(not gate.active,"crowd entry completes after apartment exit")
	check(root.disable_3d==initial,"exit plus entry completion restores previous root rendering")
	check(not is_instance_id_valid(interior),"subviewport freed normally")
	print("APARTMENT_CITY_GATE errors=",faults)
	quit(1 if faults else 0)
