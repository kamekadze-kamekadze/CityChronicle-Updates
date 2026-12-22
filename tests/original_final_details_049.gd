extends SceneTree
const Art=preload("res://original_furniture_049.gd")
const I=preload("res://interior.gd")
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:errors+=1;printerr("FAIL ",label)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var art=game.original_street_049.landscape_art
	check(art.counts.get("south_planters",0)==10,"all ten original southern planter anchors")
	check(art.counts.get("north_planters",0)==10,"all ten original northern planter anchors")
	check(game.roads.revision==4484,"navigation unchanged")
	var quality:Dictionary=game.original_street_049.main_quality(game.graphics_settings.values)
	for item in ["office","pc"]:
		var sources:Dictionary={}
		for style in range(1,5):
			var stage:=Node3D.new()
			game.add_child(stage)
			var info:Dictionary=Art.install(stage,item,I.SIZES[item],quality,style)
			check(info.get("variant_geometry",false),"distinct "+item+" style "+str(style))
			if not info.is_empty():
				sources[info.get("source_path","")]=true
				if item=="office":check(absf(float(info.get("seat_height",0))-.58)<.065,"seat contact "+str(style))
				var bounds:=AABB();var first:=true
				for mesh in stage.find_children("*","MeshInstance3D",true,false):
					var b:AABB=(stage.global_transform.affine_inverse()*mesh.global_transform)*mesh.mesh.get_aabb()
					bounds=b if first else bounds.merge(b);first=false
				check(absf(bounds.size.x-I.SIZES[item].x)<.02 and absf(bounds.size.z-I.SIZES[item].y)<.02 and absf(bounds.position.y)<.02,"paid footprint and ground "+item+str(style))
			stage.free()
		check(sources.size()==4,"four separate imported geometries "+item)
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"registry")
	print("FINAL_DETAILS ",art.counts," nav=",game.roads.revision," errors=",errors)
	quit(4 if errors else 0)
