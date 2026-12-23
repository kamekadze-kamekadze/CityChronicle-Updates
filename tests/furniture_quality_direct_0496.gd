extends SceneTree
const Art=preload("res://original_furniture_049.gd")
const I=preload("res://interior.gd")
func _initialize():run.call_deferred()
func material_signature(m:StandardMaterial3D)->Array:
	var v:Array=[]
	for p in ["resource_name","albedo_color","metallic","roughness","normal_enabled","normal_scale","texture_filter","emission_enabled","emission_energy_multiplier","cull_mode","transparency","alpha_scissor_threshold"]:
		v.append(m.get(p))
	for p in ["albedo_texture","normal_texture","roughness_texture","metallic_texture"]:
		var t=m.get(p)
		v.append(t.resource_path if t is Resource else "")
	v.append(m.get_meta("initial_color") if m.has_meta("initial_color") else null)
	return v
func signature(stage:Node3D)->Array:
	var result:Array=[]
	for m in stage.find_children("*","MeshInstance3D",true,false):
		result.append([m.transform,m.mesh.get_aabb(),m.mesh.surface_get_array_index_len(0),m.visible,m.cast_shadow,m.get_meta("lod_detail",0),m.get_meta("fixture_shade",false),material_signature(m.material_override)])
	return result
func run():
	if DisplayServer.get_name()!="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	var profiles:=[{"texture_tier":0,"textures":256,"detail":0},{"texture_tier":2,"textures":512,"detail":1},{"texture_tier":4,"textures":1024,"detail":2}]
	var rows:Array=[]
	var cases:Array=[]
	for item in ["bed","sofa","chair","fridge","lamp","desk","pc","coffee","wc","shower","table","rug"]:
		for style in [0,2,4]:cases.append([item,style])
	for repeat in 3:
		var rt:=0;var ct:=0
		for q in profiles:
			for row in cases:
				var a:=Node3D.new();var b:=Node3D.new()
				root.add_child(a);root.add_child(b)
				var old:Dictionary;var new:Dictionary
				for side in ([0,1] if (repeat+int(row[1]))%2==0 else [1,0]):
					var t:=Time.get_ticks_usec()
					if side==0:
						old=Art.install(a,row[0],I.SIZES[row[0]],q,row[1],false);rt+=Time.get_ticks_usec()-t
					else:
						new=Art.install(b,row[0],I.SIZES[row[0]],q,row[1],true);ct+=Time.get_ticks_usec()-t
				if old.is_empty() or old!=new or signature(a)!=signature(b):
					printerr("FAIL furniture parity ",row," profile ",q);a.free();b.free();quit(3);return
				a.free();b.free()
		rows.append({"repeat":repeat,"old_us":rt,"new_us":ct,"cases":cases.size()*profiles.size()})
	print("FURNITURE_QUALITY_DIRECT_0496 ",JSON.stringify(rows))
	quit()
