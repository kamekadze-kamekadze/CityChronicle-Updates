extends SceneTree
## Run with a rendering backend exposing mesh arrays. Unit fixture mirrors the
## production landscape topology; does not run the game or read player data.
const SCRIPT := "res://diagnostics/optimizations/night_lights.gd"
var failures := 0

func check(ok:bool, message:String):
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func _initialize():
	if "--production-terrain" in OS.get_cmdline_user_args():
		_production.call_deferred()
	else:_run.call_deferred()

func _production():
	# The normal Host may initialize a world; only allow a fresh disposable
	# desktop user-data root, never an owner's Android runtime or existing save.
	if OS.get_name()!="Linux" or OS.get_environment("XDG_DATA_HOME").get_file()!="citychronicle-terrain-test" or FileAccess.file_exists("user://quarter.json") or not "--city-graphics-candidate-049" in OS.get_cmdline_user_args():
		printerr("Use a fresh isolated XDG_DATA_HOME ending in citychronicle-terrain-test and opt into approved city graphics")
		quit(2);return
	seed(496735)
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false
	game.open_world(false)
	game.graphics_settings.choose("extreme")
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game.camera.position=Vector3(10,9,13);game.camera.look_at(Vector3(0,1,0))
	game.district.clock=-1;game.district.update(game,1320,"")
	var opt=load(SCRIPT).new()
	var info:Dictionary=opt.prepare(game)
	print("PRODUCTION_TERRAIN ",JSON.stringify(info))
	check(info.get("ready",false) and info.get("visible_local_lights",0)==8 and info.get("terrain_triangles",0)==22472,"production lights / geometry inventory")
	check(opt.set_enabled(true) and opt.set_enabled(false),"production roundtrip")
	opt.dispose()
	print("GRAPHICS_OPT_LIGHTS_PRODUCTION ", "PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)


func axis(i:int)->float:
	return i*3.0+signi(i)*maxi(0,absi(i)-39)*11

func fixture()->MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-53,54):
		for x in range(-53,54):
			st.set_color(Color(.4,.2+float(x+53)/256.,.7))
			st.add_vertex(Vector3(axis(x),sin(x*.17)*.2+cos(z*.11),56.0 if z==19 else axis(z)))
			if x<53 and z<53:
				var i:=(z+53)*107+x+53
				for j in [i,i+1,i+107,i+107,i+1,i+108]:st.add_index(j)
	st.generate_normals()
	var m:=MeshInstance3D.new()
	m.mesh=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.material_override=mat
	return m

# Ordered corners (including winding/normal/color), sorted across triangles:
# compare exact decoded payload per corner, not just aggregate vertex count.
func sig(meshes:Array)->Array:
	var out:Array=[]
	for m:MeshInstance3D in meshes:
		var a:=m.mesh.surface_get_arrays(0)
		var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		for i in range(0,idx.size(),3):
			var row:Array=[]
			for k in range(3):
				var j:=idx[i+k]
				row.append_array([a[Mesh.ARRAY_VERTEX][j],a[Mesh.ARRAY_NORMAL][j],a[Mesh.ARRAY_COLOR][j],a[Mesh.ARRAY_TANGENT].slice(j*4,j*4+4)])
			out.append(var_to_bytes(row).hex_encode())
	out.sort()
	return out

func _run():
	if not ResourceLoader.exists(SCRIPT):
		printerr("FAIL missing terrain light-receiver candidate")
		quit(1);return
	var candidate=load(SCRIPT).new()
	var game:=Node3D.new()
	root.add_child(game)
	game.position=Vector3(1,0,-2)
	var terrain:=fixture()
	game.add_child(terrain)
	var light:=OmniLight3D.new()
	light.omni_range=8
	light.light_energy=.8
	game.add_child(light)
	var lamps:Array[OmniLight3D]=[light]
	for k in range(1,8):
		var extra:=OmniLight3D.new()
		extra.position=Vector3(k-3,2,k)
		extra.omni_range=5
		game.add_child(extra)
		lamps.append(extra)
	var original_rid:=terrain.mesh.get_rid()
	var expected:=sig([terrain])
	var info:Dictionary=candidate.prepare(game)
	check(info.get("ready",false),str(info))
	print("CHUNKS ",info.get("terrain_receivers")," TRIANGLES ",info.get("terrain_triangles")," AABB LIGHT*TRI BEFORE ",info.get("baseline_triangle_light_aabb_pairs")," AFTER ",info.get("chunk_triangle_light_aabb_pairs"))
	check(terrain.visible and terrain.mesh.get_rid()==original_rid,"prepare must leave baseline active")
	check(candidate.set_enabled(true),"enable")
	var active:Array=[]
	for n in game.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree():
			active.append(n)
			check(n.material_override==terrain.material_override and n.cast_shadow==terrain.cast_shadow and n.layers==terrain.layers,"appearance parity")
			check(n.global_transform==terrain.global_transform,"unchanged transform")
	check(active.size()>1 and not active.has(terrain),"subdivided receiver only")
	check(sig(active)==expected,"same decoded corner positions, normals, colors, winding, triangle multiplicity")
	check(light.visible and is_equal_approx(light.light_energy,.8) and light.omni_range==8,"original light untouched")
	check(candidate.diagnostics().get("chunk_triangle_light_aabb_pairs",INF)<candidate.diagnostics().get("baseline_triangle_light_aabb_pairs",0),"smaller estimated conservative receiver/light workload")
	check(candidate.set_enabled(true) and candidate.set_enabled(false) and candidate.set_enabled(false),"idempotent toggles")
	check(terrain.visible and terrain.mesh.get_rid()==original_rid,"exact baseline resource restored")
	candidate.dispose()
	check(game.get_child_count()==9,"no helper nodes after disposal")
	var ninth:=OmniLight3D.new()
	game.add_child(ninth)
	check(not candidate.prepare(game).get("ready",false),"too many lights may change nearest-eight selection")
	ninth.free()
	for lamp in lamps:lamp.hide()
	check(not candidate.prepare(game).get("ready",false),"no active lights must not pass")
	candidate.dispose()
	game.free()
	print("GRAPHICS_OPT_LIGHTS ", "PASS" if failures==0 else "FAIL", " failures=",failures)
	quit(0 if failures==0 else 1)
