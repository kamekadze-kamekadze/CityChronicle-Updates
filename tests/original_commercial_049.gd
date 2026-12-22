extends SceneTree
const City=preload("res://city.gd")
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:errors+=1;printerr("FAIL ",msg)
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var candidate=game.original_street_049
	var shops:Dictionary=candidate.get("commercial_shops") if "commercial_shops" in candidate else {}
	check(shops.size()==4,"four original commercial destinations")
	game.open_world(false)
	var host=game.host_server;var owner:String=host.owner
	for id in City.SHOPS:
		if not shops.has(id):continue
		var model:Node3D=shops[id]
		check(not game.boulevard.fronts[id].get_parent().visible,"old shop shell stays hidden "+id)
		check(model.is_visible_in_tree(),"actual main shop model "+id)
		var count:=0
		for node in model.find_children("*","MeshInstance3D",true,false):
			for i in node.mesh.get_surface_count():count+=node.mesh.surface_get_array_index_len(i)/3
		check(count>=3000,"complete shop geometry "+id)
		var nearest:Vector2i=game.roads.nearest(City.PLACES[id][1])
		var route:Array=game.roads.route(Vector3(0,.1,2),nearest)
		check(not route.is_empty(),"actual entrance route "+id)
		# Existing authoritative snapshot path; no shortcuts to a custom scene.
		var p:Dictionary=host.world.players[owner]
		game.show_world(host.request({"key":owner,"seq":int(p.seq)+1,"action":id}))
		check(game.me.place==id,"authoritative destination "+id)
		candidate.update(game,720,id,0.)
		for node in model.get_children():
			if String(node.name).begins_with("Roof") or String(node.name).begins_with("FrontGlazing") or String(node.name).begins_with("Canopy"):
				check(not node.visible,"interior cutaway "+id+" "+str(node.name))
		candidate.update(game,720,"street",0.)
		for node in model.get_children():
			if String(node.name).begins_with("Roof") or String(node.name).begins_with("FrontGlazing") or String(node.name).begins_with("Canopy"):
				check(node.visible,"restored exterior "+id+" "+str(node.name))
		# The same existing service action executes in the actual host.
		var player:Dictionary=host.world.players[owner]
		player.cash=100000;player.stock=0;player.hunger=65
		var action:String={"market":"groceries","bakery":"bread","bank":"deposit","clinic":"checkup"}[id]
		var expected:Dictionary=player.duplicate(true)
		var message:String=City.apply(expected,action,host.prices)
		var response:Dictionary=host.request({"key":owner,"seq":int(player.seq)+1,"action":action})
		check(not response.has("error"),"existing service "+action)
		var current:Dictionary=host.world.players[owner]
		check(current.cash==expected.cash and current.stock==expected.stock and current.hunger==expected.hunger and current.get("savings",0)==expected.get("savings",0),"same service effects "+action+" "+message)
		print("COMMERCIAL_SHOP ",id," tris=",count," route=",route.size()," nearest=",nearest)
	# The real gameplay process must cut away during physical arrival before
	# the authoritative shop ID changes; exit restores it on the same path.
	game.show_world(host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":"square"}))
	var actor:Node3D=game.people.get(game.me.id)
	game.set_process(false)
	for id in City.SHOPS:
		actor.position=Vector3(City.PLACES[id][1].x,.1,16.)
		game._process(0.)
		check(shops[id].get_meta("original_049_cutaway",false),"physical approach cutaway "+id)
		check(not game.boulevard.fronts[id].visible,"same hit/interact gating")
		actor.position=Vector3(0,.1,2)
		game._process(0.)
		check(not shops[id].get_meta("original_049_cutaway",true),"physical exit restores "+id)
	check(host.world.npc_047.agents.size()==176,"resident registry unchanged")
	print("COMMERCIAL_DONE shops=",shops.size()," failures=",errors)
	quit(4 if errors else 0)
