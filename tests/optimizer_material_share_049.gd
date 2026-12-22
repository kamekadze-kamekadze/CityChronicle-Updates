extends SceneTree
var errors:=0
func _initialize():run.call_deferred()
func check(b:bool,msg:String):if not b:errors+=1;printerr("FAIL ",msg)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var share=game.original_street_049.get("optimizer_material_share")
	check(share!=null and share.reused>0,"exact immutable materials reused")
	if share==null:quit(4);return
	check(share.reused>=100,"meaningful material count reduction")
	check(share.mismatches==0,"identical storage properties")
	var original=game.original_street_049
	var mutable_ids:Dictionary={}
	for root_node in original.residential+original.landscape_art.buildings:
		for mesh in root_node.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var m:Material=mesh.get_surface_override_material(i)
				if m!=null and String(m.resource_name) in ["cream","warm","lightglass"]:
					check(not mutable_ids.has(m.get_instance_id()),"mutable facade/emitter stays private")
					mutable_ids[m.get_instance_id()]=true
	for preset in ["minimum","low","medium","high","ultra","extreme"]:
		game.graphics_settings.choose(preset)
		original.update(game,720,"street",0.)
		check(share.verify_current(),"storage properties still match original/reference after profile "+preset)
		original.update(game,1320,"street",1.)
		check(share.verify_current(),"night mutations excluded "+preset)
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"registry")
	check(game.roads.revision==4484,"navigation")
	print("MATERIAL_SHARE reused=",share.reused," mutable=",mutable_ids.size()," errors=",errors)
	quit(4 if errors else 0)
