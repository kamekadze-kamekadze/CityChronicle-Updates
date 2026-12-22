extends SceneTree
const Occlusion=preload("res://original_wall_occlusion_0491.gd")
func _initialize():run.call_deferred()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var s=game.original_street_049
	var oc:=Occlusion.new()
	var start:=Time.get_ticks_usec()
	oc.install([s.house,s.cafe]+s.residential+s.commercial_shops.values()+s.landscape_art.buildings)
	print("OCCLUDER_HEADLESS_INVENTORY build_us=",Time.get_ticks_usec()-start," nodes=",oc.nodes.size()," triangles=",oc.triangles)
	for n in oc.nodes:n.queue_free()
	quit(0 if oc.triangles>0 and oc.triangles<=Occlusion.LIMIT else 3)
