extends SceneTree
const I = preload("res://interior.gd")
var g
var h
var owner: String
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Interior-Extras-0451" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()
func advance(cmd: String) -> Dictionary:
	return h.request({"key":owner,"seq":int(h.world.players[owner].seq) + 1,"action":cmd})
func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	g = current_scene
	g.tutorial = false
	g.open_world(false)
	h = g.host_server
	owner = h.owner
	advance("test_cash_30")
	g.show_world(advance("estate:rent:4"))
	await process_frame
	await process_frame
	var apt = g.home_view
	if not is_instance_valid(apt): quit(3); return
	var initial = apt.flat.view.get_instance_id()
	var player: Dictionary = h.world.players[owner]
	var tests := [["sofa","watch",Vector3.ZERO],["chair","chair",Vector3(5,0,1)],["pc","pc",Vector3(11,0,1)],["switcher","switcher",Vector3(18,0,1)],["vacuum","vacuum",Vector3(8,0,1)]]
	for test in tests:
		var k: String = test[0]
		if not apt.flat.layout.has(k):
			if not player.has("layouts"): player.layouts = {}
			player.layouts["4"] = {k:[test[2].x,test[2].z,0]}
			g.show_world(h.request({"key":owner}))
			apt._process(0.0)
		var flat = apt.flat
		var approach = I.approach(flat.nav,k,flat.layout[k])
		if approach == null: print("FAIL approach ",k); quit(4); return
		flat.actor.position = Vector3(approach.x,0.1,approach.y)
		apt.use_item(k,test[1])
		if flat.doing == "": print("FAIL start ",k); quit(5); return
		for j in range(100):
			flat._process(0.05)
			if flat.doing == "": break
		if g.queue.is_empty(): print("FAIL queue ",k); quit(6); return
		var reply := advance(g.queue.pop_front())
		g.show_world(reply)
		apt._process(0.0)
		if reply.has("error") or reply.has("rejected_seq") or flat.view.get_instance_id() != initial or reply.me.msg == "Действие недоступно":
			print("FAIL response ",k,": ",reply.me.msg); quit(7); return
		print("EXTRA ",k," ",reply.me.msg)
	g.open_mobile()
	apt.flat._process(0.05)
	if apt.flat.actor.get_meta("character_action","") != "phone": print("FAIL phone gesture"); quit(8); return
	g.mobile.hide()
	apt.flat._process(0.05)
	if apt.flat.actor.get_meta("character_action","") != "": print("FAIL phone cleanup"); quit(9); return
	print("PASS supplemental furniture and phone actions")
	quit()
