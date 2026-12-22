extends SceneTree
const Life=preload("res://life.gd")
var errors:=0
var game
var host
var owner:String
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:errors+=1;printerr("FAIL ",msg)
func command(a:String):
	var seq:=int(host.world.players[owner].seq)+1
	var d:Dictionary=host.request({"key":owner,"seq":seq,"action":a})
	check(not d.has("error") and d.get("me",{}).get("seq",-1)==seq,"command "+a)
	game.show_world(d)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	var deadline:=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready or not game.original_street_049.active:quit(3);return
	game.tutorial=false;game.nickname.text="QA cafe";game.capital.select(2);game.open_world(false)
	host=game.host_server;owner=host.owner
	command("cafe")
	check(game.me.place=="cafe","same host location")
	check(game.district.roofs.cafe.visible and game.original_street_049.cafe.is_visible_in_tree(),"original cafe exists inside")
	for child in game.original_street_049.cafe.get_children():
		if String(child.name).begins_with("FrontGlazing") or String(child.name).begins_with("Roof"):check(not child.visible,"cutaway "+child.name)
	for node in game.original_street_049.legacy_shells:
		if node.get_meta("original_street_shell")=="cafe":check(not node.visible,"old shell not shown")
	for key in ["anna","table"]:
		var goal:Vector2i=game.roads.nearest(Life.SPOTS[key][2])
		var route:Array=game.roads.route(Vector3(-6,.1,.5),goal)
		check(not route.is_empty(),"reachable original "+key)
		print("CAFE_APPROACH ",key," cell=",goal," points=",route.size())
	var p:Dictionary=host.world.players[owner]
	var cash:int=p.cash
	var hunger:int=p.hunger
	command("food")
	check(int(host.world.players[owner].cash)==cash-int(host.prices.food),"same cafe price")
	check(int(host.world.players[owner].hunger)==maxi(0,hunger-45),"same hunger mechanic")
	command("shift")
	check(host.world.players[owner].shift,"same work start")
	cash=int(host.world.players[owner].cash)
	command("serve")
	check(not host.world.players[owner].shift and int(host.world.players[owner].cash)==cash+int(host.prices.pay),"same pay one shift")
	cash=int(host.world.players[owner].cash)
	command("serve")
	check(int(host.world.players[owner].cash)==cash,"no duplicate salary")
	command("square")
	check(game.me.place=="square" and game.district.roofs.cafe.visible,"return exterior")
	for child in game.original_street_049.cafe.get_children():
		if String(child.name).begins_with("FrontGlazing") or String(child.name).begins_with("Roof"):check(child.visible,"restore exterior "+child.name)
	check(host.world.npc_047.agents.size()==176,"resident registry")
	print("CAFE_INTEGRATION world=main.tscn npc=",host.world.npc_047.agents.size()," failures=",errors)
	quit(0 if errors==0 else 4)
