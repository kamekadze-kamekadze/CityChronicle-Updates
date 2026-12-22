extends SceneTree
## Development command: Godot 4.7.2 --headless --path src --script
## ../tools/bake_professional_motion_049.gd -- --write-professional-motion
## Rebuild the shared library from original GLBs. Never run per resident.
const Baker=preload("res://character_animation_bake_049.gd")
func _initialize(): call_deferred("run")
func run():
	if not "--write-professional-motion" in OS.get_cmdline_user_args():
		printerr("Explicit developer build flag required.")
		quit(2)
		return
	var source:= (load("res://assets/characters/citizen_lod0.glb") as PackedScene).instantiate() as Node3D
	var target:= (load("res://benchmark/character483_assets/arianna_483.glb") as PackedScene).instantiate() as Node3D
	root.add_child(source);root.add_child(target)
	var library:=Baker.build(source,target,240)
	if library==null:quit(3);return
	var path:="res://assets/characters/arianna_483_motion.res"
	var result:=ResourceSaver.save(library,path,ResourceSaver.FLAG_COMPRESS)
	print("MOTION_LIBRARY ",result," clips=",library.get_animation_list()," bytes=",FileAccess.get_file_as_bytes(path).size()," Godot=",Engine.get_version_info().string)
	source.free();target.free()
	quit(0 if result==OK else 4)
