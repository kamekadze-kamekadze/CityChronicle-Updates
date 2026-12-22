extends SceneTree
const Street = preload("res://original_street_049.gd")
const Arch = preload("res://benchmark/architecture_483.gd")
func _initialize():
	run.call_deferred()
func run():
	var street=Street.new()
	if not street.has_method("rebuild_window_cache") or not street.has_method("update_window_cache"):
		printerr("FAIL no cache API")
		quit(1);return
	var house:=Node3D.new()
	var m:=StandardMaterial3D.new()
	m.set_meta("initial_color",Color("d0b070"))
	for i in 2:
		var mi:=MeshInstance3D.new()
		mi.name="lightglass%d"%i
		mi.mesh=BoxMesh.new()
		mi.set_surface_override_material(0,m)
		house.add_child(mi)
	root.add_child(house)
	street.rebuild_window_cache([house])
	if street.window_materials.size()!=1:
		printerr("FAIL material dedup");quit(2);return
	for night in [0.,.05,.06,.7,1.]:
		Arch.tint_windows(house,night)
		var expected:=[m.albedo_color,m.emission_enabled,m.emission,m.emission_energy_multiplier]
		m.albedo_color=Color.RED;m.emission_enabled=false;m.emission=Color.GREEN;m.emission_energy_multiplier=0.
		street.update_window_cache(night)
		if [m.albedo_color,m.emission_enabled,m.emission,m.emission_energy_multiplier]!=expected:
			printerr("FAIL exact color equivalence ",night);quit(3);return
		if street.update_window_cache(night)!=0:
			printerr("FAIL redundant write");quit(4);return
	street.rebuild_window_cache([])
	if not street.window_materials.is_empty():quit(5);return
	house.free()
	print("PASS deduplicated window emission cache and same state suppression")
	quit()
