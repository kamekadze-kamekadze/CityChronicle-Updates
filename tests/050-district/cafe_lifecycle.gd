extends SceneTree
## Actual Godot-imported model + original normal/roughness/color maps, no mock.
const Cafe=preload("res://new_city_050/cafe_interior.gd")
var faults:=0
func test(ok:bool,reason:String):
	if not ok:
		faults+=1
		printerr("FAIL ",reason)
func _initialize():run.call_deferred()
func run():
	var c:=Cafe.new()
	root.add_child(c)
	var outside:=c.doorway()
	test(c.enter()==outside and not c.stats().active,"cannot enter an unprepared room")
	var observations:=[]
	for cycle in 2:
		var timeout:=Time.get_ticks_msec()+60000
		while not c.ready_for_entry() and c.stats().error=="" and Time.get_ticks_msec()<timeout:
			c.preload_near(outside)
			await process_frame
		test(c.ready_for_entry(),"full café prepared: "+str(c.stats()))
		if not c.ready_for_entry():break
		test(not c._room.visible,"preloaded room not rendered from street")
		var meshes:=c._room.find_children("*","MeshInstance3D",true,false)
		var mapped:=0
		for mi:MeshInstance3D in meshes:
			for i in mi.mesh.get_surface_count():
				var mat:=mi.get_surface_override_material(i) as StandardMaterial3D
				if mat and mat.albedo_texture and mat.normal_texture and mat.roughness_texture:mapped+=1
		test(meshes.size()>=30 and mapped>=5,"original meshes and full map set")
		test(c._room.find_children("FrontGlazing*","MeshInstance3D",true,false).size()>=2,"authored front glazing")
		test(c._room.find_children("*","OmniLight3D",true,false).size()==5,"five actual café pendants")
		test(c._room.find_children("*","Viewport",true,false).is_empty(),"no secondary scene camera render")
		var pos:=c.enter()
		test(c._room.visible and c.contains_walk_point(pos),"entry spawn in customer aisle")
		test(not c.contains_walk_point(Cafe.Plan.CAFE+Vector3(-3.15,0,2.18)),"cannot walk through table")
		test(not c.contains_walk_point(Cafe.Plan.CAFE+Vector3(0,0,-1.14)),"cannot walk through bar")
		c.preload_near(Vector3(500,0,500))
		test(c.stats().active,"active room retained")
		test(c.exit_to_street()==outside and not c._room.visible,"exit restores exterior")
		var ref=weakref(c._room)
		c.preload_near(Vector3(60,0,48))
		test(ref.get_ref()==null and c.get_child_count()==0 and not c.ready_for_entry(),"far unload frees scene")
		observations.append({"meshes":meshes.size(),"textured_surfaces":mapped})
	print("DISTRICT_CAFE_LIFECYCLE ",JSON.stringify({"errors":faults,"cycles":observations,"state":c.stats()}))
	c.free()
	quit(0 if faults==0 else 1)
