extends SceneTree
const Art=preload("res://original_furniture_049.gd")
const I=preload("res://interior.gd")
func _initialize():run.call_deferred()
func run():
	if DisplayServer.get_name()!="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	var direct:bool="--direct" in OS.get_cmdline_user_args()
	var stage:=Node3D.new();root.add_child(stage)
	var rows:Array=[]
	for q in [{"texture_tier":0,"textures":256,"detail":0},{"texture_tier":2,"textures":512,"detail":1},{"texture_tier":4,"textures":1024,"detail":2}]:
		var selected:=OS.get_environment("CC496_TEXTURE_TIER")
		if not selected.is_empty() and int(selected)!=int(q.texture_tier):continue
		var start:=Time.get_ticks_usec()
		for item in ["bed","sofa","chair","fridge","lamp","desk","pc","coffee","wc","shower","table","rug"]:
			for style in [0,2,4]:
				var info:=Art.install(stage,item,I.SIZES[item],q,style,direct)
				if info.is_empty():quit(3);return
		rows.append({"profile":q,"usec":Time.get_ticks_usec()-start,"nodes":stage.get_child_count(),"memory":OS.get_static_memory_usage()})
		for c in stage.get_children():c.free()
	print("FURNITURE_BENCH_0496 ",JSON.stringify({"mode":"direct" if direct else "old","profiles":rows}))
	stage.free();quit()
