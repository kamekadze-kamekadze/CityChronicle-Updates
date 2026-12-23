extends SceneTree
## Run under Godot --headless --path src --script ../tests/graphics_opt_shadows.gd .
const PATH := "res://diagnostics/optimizations/sun_shadows.gd"

var failed := 0
func expect(ok: bool, label: String) -> void:
	if not ok:
		failed+=1
		printerr("FAIL shadow lane: ",label)
func cube(lods:bool=false) -> ArrayMesh:
	var m:=ArrayMesh.new()
	var arrays:=BoxMesh.new().get_mesh_arrays()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{16.0:PackedInt32Array([0,1,2])} if lods else {})
	return m
func caster(parent:Node,mesh:ArrayMesh) -> MeshInstance3D:
	var n:=MeshInstance3D.new()

	n.mesh=mesh
	n.material_override=StandardMaterial3D.new()
	parent.add_child(n)
	return n
func corners(mesh:ArrayMesh) -> PackedVector3Array:
	var a:=mesh.surface_get_arrays(0)
	var result:=PackedVector3Array()
	for i in a[Mesh.ARRAY_INDEX]:
		result.append(a[Mesh.ARRAY_VERTEX][i])
	return result
func _initialize():
	if not ResourceLoader.exists(PATH):
		printerr("FAIL missing diagnostic sun shadow candidate");quit(1);return
	var script:Script=load(PATH)
	var opt=script.new()
	var city:=Node3D.new()
	var street:=Node3D.new();street.name="Original483_CentralStreet";street.set_meta("architecture_482","street");city.add_child(street)
	var reference:=cube();var n:=caster(street,reference)
	var original:=reference.surface_get_arrays(0)
	var imported:=cube(true);caster(street,imported)
	var transparent:=caster(street,cube())
	transparent.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var existing:=caster(street,cube());var previous:=cube();existing.mesh.shadow_mesh=previous
	var other:=caster(city,cube())
	var shared:=cube();caster(street,shared)
	caster(city,shared)
	var skinned:=caster(street,cube());skinned.skin=Skin.new()
	var multi_mesh:=cube();caster(street,multi_mesh)
	var multi:=MultiMeshInstance3D.new();multi.multimesh=MultiMesh.new();multi.multimesh.mesh=multi_mesh;city.add_child(multi)
	expect(opt.prepare(city).get("ready",false),"prepares eligible caster")
	expect(reference.shadow_mesh==null and n.mesh==reference,"prepare has no visual effect")
	expect(opt.set_enabled(true) and reference.shadow_mesh!=null,"enable actual replacement")
	var proxy:=reference.shadow_mesh
	if proxy!=null:
		expect(corners(reference)==corners(proxy),"exact expanded positions, winding, original triangle order")
		expect(proxy.get_aabb()==reference.get_aabb() and proxy.surface_get_array_len(0)==8,"box 24 seam vertices -> 8, identical bounds")
		expect(proxy.surface_get_format(0)&(Mesh.ARRAY_FORMAT_NORMAL|Mesh.ARRAY_FORMAT_TEX_UV)==0,"position-only stream")
	expect(original==reference.surface_get_arrays(0),"all color streams unchanged")
	expect(imported.shadow_mesh==null and transparent.mesh.shadow_mesh==null and other.mesh.shadow_mesh==null and shared.shadow_mesh==null and multi_mesh.shadow_mesh==null and skinned.mesh.shadow_mesh==null and existing.mesh.shadow_mesh==previous,"LOD/material/shared ownership/untagged guards; existing proxy preserved")
	expect(opt.set_enabled(false) and reference.shadow_mesh==null,"restore")
	expect(opt.set_enabled(true),"repeat enable");opt.dispose()
	expect(reference.shadow_mesh==null and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"dispose restores state")
	city.free()
	if "--unit-only" not in OS.get_cmdline_user_args():
		var arch=load("res://benchmark/architecture_483.gd")
		var prod=load("res://original_street_049.gd")
		var central:Node3D=arch.build_street()
		central.name="Original483_CentralStreet"
		var nodes:=central.find_children("*","MeshInstance3D",true,false)
		for node:MeshInstance3D in nodes:
			expect(prod._remap_street_mesh(node),"production street partition")
		var report:Dictionary=opt.prepare(central)
		expect(report.get("ready",false) and opt.set_enabled(true),"production remapped street caster coverage")
		var affected:=0
		for node:MeshInstance3D in nodes:
			var source:=node.mesh as ArrayMesh
			if source.shadow_mesh!=null:
				expect(corners(source)==corners(source.shadow_mesh),"real ordered triangle parity: "+str(node.name))
				affected+=1
		print("REAL_STREET_GEOMETRY ",JSON.stringify(opt.diagnostics())," affected=",affected)
		expect(affected>0,"not a no-op on production street geometry")
		opt.dispose();central.free()
	if failed==0:print("PASS graphics_opt_shadows")
	quit(1 if failed else 0)
