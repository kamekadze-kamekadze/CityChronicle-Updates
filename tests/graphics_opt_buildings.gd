extends SceneTree
## Run outside production user://, using the real imported mesh format.
class Game extends Node3D:
	var original_street_049
	var camera:Camera3D
class Street extends RefCounted:
	var active:=true
	var house:Node3D
	var cafe:Node3D
	var residential:Array=[]
	var commercial_shops:Dictionary={}
	var landscape_art=null
var errors:Array=[]
func expect(ok:bool,msg:String)->void:
	if not ok:errors.append(msg)
func _initialize(): work.call_deferred()
func make_wall(parent:Node3D,name_:String,indices_by_lod:Dictionary,alpha:=false)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.name=name_;parent.add_child(n)
	var m:=ArrayMesh.new()
	var a:=[];a.resize(Mesh.ARRAY_MAX)
	# Two disjoint faces. The middle gap must never become an occluder.
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3(4,0,0),Vector3(0,4,0),Vector3(6,0,0),Vector3(10,0,0),Vector3(6,4,0)])
	a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,3,4,5])
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],indices_by_lod)
	var mat:=StandardMaterial3D.new();mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if alpha:mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.surface_set_material(0,mat);n.mesh=m;return n
func work():
	var S=load("res://diagnostics/optimizations/buildings.gd")
	if S==null:printerr("FAIL missing reversible building candidate");quit(1);return
	var opt=S.new()
	var g:=Game.new();root.add_child(g);g.camera=Camera3D.new();g.add_child(g.camera);g.camera.current=true
	var street:=Street.new();g.original_street_049=street;street.house=Node3D.new();g.add_child(street.house)
	var wall:=make_wall(street.house,"Geometry_brick",{1.0:PackedInt32Array([5,3,4])})
	var transparent:=make_wall(street.house,"Geometry_cream",{},true)
	var cut:=make_wall(street.house,"FrontGlazing_brick",{})
	var one:=make_wall(street.house,"Geometry_concrete",{})
	one.get_active_material(0).cull_mode=BaseMaterial3D.CULL_BACK
	var warped:=make_wall(street.house,"Geometry_stone",{})
	warped.get_active_material(0).use_z_clip_scale=true
	var mesh:=wall.mesh;var mat:=wall.get_active_material(0);var old:=root.use_occlusion_culling
	var report:Dictionary=opt.prepare(g)
	expect(report.ready and report.affected==1,"exactly one eligible wall")
	expect(report.get("occluder_triangles",0)==1,"LOD0-only face must not occlude")
	expect(root.use_occlusion_culling==old,"preparation changed viewport")
	expect(not transparent.get_child_count() and not cut.get_child_count() and not one.get_child_count() and not warped.get_child_count(),"transparent, single-sided or cutaway source admitted")
	expect(opt.set_enabled(true),"activation failed")
	expect(root.use_occlusion_culling,"viewport did not enable")
	if wall.get_child_count()==1:
		var occ:OccluderInstance3D=wall.get_child(0);var shape:=occ.occluder as ArrayOccluder3D
		for p in shape.vertices:expect(p.x>6. and p.x+p.y<10. and p.y>0. and p.z==0.,"fabricated coverage over gap/lower LOD")
		wall.hide();expect(not occ.is_visible_in_tree(),"unparented or orphan occluder");wall.show()
	else: errors.append("missing wall occluder")
	expect(wall.mesh==mesh and wall.get_active_material(0)==mat and wall.visible,"changed original representation")
	expect(opt.set_enabled(false) and root.use_occlusion_culling==old,"failed restoration")
	opt.dispose();expect(wall.get_child_count()==0,"orphaned occluder")
	g.camera.cull_mask=2
	var unsupported:Dictionary=opt.prepare(g)
	expect(not unsupported.ready and not opt.set_enabled(true),"camera excludes layer: must report unavailable")
	opt.dispose()
	g.free()
	if "--check-real-city" in OS.get_cmdline_user_args():await check_city(S)
	if errors.is_empty():print("PASS graphics-opt-buildings: LOD, gaps, cutaway, transparency, original materials, viewport lifecycle");quit()
	else:printerr("FAIL ",errors);quit(1)

func stamp(g:Node)->Array:
	var rows:Array=[]
	for n in g.find_children("*","MeshInstance3D",true,false):
		var mats:Array=[]
		if n.mesh!=null:
			for i in n.mesh.get_surface_count():mats.append(n.get_active_material(i))
		rows.append([n.get_instance_id(),n.mesh,n.visible,n.global_transform,n.cast_shadow,n.layers,mats])
	return rows

func check_city(script:Script):
	# Never run this optional main-scene inventory against a real save.
	if FileAccess.file_exists("user://quarter.json"):
		errors.append("refusing occupied user directory");return
	change_scene_to_file("res://main.tscn");await scene_changed
	var g=current_scene
	while not g.boot_ready:await process_frame
	g.set_process(false);g.graphics_settings.choose("extreme")
	var before:=stamp(g);var impl=script.new();var prior:=root.use_occlusion_culling
	var scan:Dictionary=impl.prepare(g)
	expect(scan.ready and scan.affected>0,"no eligible production walls")
	expect(not scan.enabled and prior==root.use_occlusion_culling,"baseline contaminated")
	expect(impl.set_enabled(true) and before==stamp(g),"production meshes/materials changed")
	expect(impl.set_enabled(false),"real city could not revert")
	impl.dispose()
	expect(before==stamp(g) and prior==root.use_occlusion_culling,"production restoration mismatch")
	print("REAL_CITY_WALL_INVENTORY meshes=",before.size()," ",scan)
