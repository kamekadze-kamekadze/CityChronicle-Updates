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
	var c=game.original_street_049
	check(c.active and c.extended_street_ready,"original street extension active")
	var count:Dictionary={}
	for m in c.street_modules:
		var id:String=m.get_meta("original_049_street_module")
		count[id]=int(count.get(id,0))+1
		check(m.find_children("*","MeshInstance3D",true,false).size()>0,"actual original module "+id)
		if id=="outerroad":
			var asphalt:Node3D=m.find_children("*asphalt*","MeshInstance3D",true,false)[0]
			var actual:AABB=asphalt.global_transform*asphalt.mesh.get_aabb()
			check(absf(actual.size.z-4.5)<.01,"exact original arterial lane width")
			check(absf(actual.size.x-109.52)<.01,"continuous arterial extension")
	check(count.get("outerroad",0)==2 and count.get("outerpaving",0)==2,"both sides road and pavers")
	check(count.get("lamp",0)==6 and count.get("shelter",0)==1 and count.get("sign",0)==3,"original stop and lamp coverage")
	check(count.get("bench",0)==game.city_benches.size(),"all existing park bench anchors")
	for old in game.landscape.outer_road_legacy:check(not old.visible,"old arterial road hidden")
	for n in game.get_children():
		if n.has_meta("original_049_old_lamp") or n.has_meta("original_049_old_stop"):check(not n.visible,"old duplicate prop hidden")
	for id in ["west_bus","east_bus","east_exit","west_exit","market","bakery","bank","clinic","park","cafe","home"]:
		var pt:Vector2=City.PLACES[id][1]
		var nearest:Vector2i=game.roads.nearest(pt)
		check(Vector2(nearest).distance_to(pt*4.)<=4.,"approach near actual point "+id)
		var route:Array=game.roads.route(Vector3(0,.1,2),nearest)
		check(not route.is_empty(),"actual route "+id)
		print("EXTENDED_REACH ",id," ",nearest," points=",route.size())
	print("STREET_EXTENSIONS_DONE modules=",count," nav_revision=",game.roads.revision," failures=",errors)
	quit(4 if errors else 0)
