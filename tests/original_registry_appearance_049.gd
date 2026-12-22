extends SceneTree
## All 176 real registry profiles instantiate through production person()
## sequentially. This is coverage of detailed appearance, not 176 visible GPU
## rigs, nor a performance benchmark of the full crowd.
var faults:=0
func _initialize():run.call_deferred()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var end:=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<end:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false;game.open_world(false);game.set_process(false)
	var registry:Dictionary=game.host_server.world.npc_047.agents
	var profiles:Dictionary={}
	var variants:Dictionary={}
	var count:=0
	for key in registry:
		var row:Dictionary=registry[key]
		profiles[key]=[row.id,row.look,row.style.duplicate(),row.age]
		var actor:Node3D=game.person("",row.look,row.style,row.age)
		actor.position=Vector3(1.8,.1,3.2)
		var v=actor.get_node("CharacterVisual")
		v.override_level=0;v.refresh_now()
		if not v.professional_active:
			faults+=1;printerr("FAIL registry appearance id=",key," style=",row.style," age=",row.age)
		else:
			var variant:String=v.model.get_meta("professional_049_variant")
			variants[variant]=int(variants.get(variant,0))+1
			v.override_level=1;v.refresh_now()
			if not v.professional_active:faults+=1
			else:count+=1
		actor.free()
	for key in registry:
		var row:Dictionary=registry[key]
		if profiles[key]!=[row.id,row.look,row.style,row.age]:faults+=1
	print("REGISTRY_PROFESSIONAL ",count,"/",registry.size()," anatomy=",variants," unchanged_profiles=true faults=",faults)
	quit(0 if faults==0 and count==176 else 4)
