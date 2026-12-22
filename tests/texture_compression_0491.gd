extends SceneTree
## Asset-level (not a gameplay frame) exact Godot encoder/decoder comparison.
func _initialize():
	for base in ["brick","oak","stone"]:
		var path = "res://benchmark/architecture_assets/%s_base_2048.jpg" % base
		var img = Image.load_from_file(path)
		img.convert(Image.FORMAT_RGBA8)
		img.generate_mipmaps()
		var orig = img.duplicate()
		var before = img.get_data_size()
		var rc = img.compress(Image.COMPRESS_ETC2)
		var after = img.get_data_size()
		var dec = img.decompress()
		if rc != OK or dec != OK or after >= before / 4 or img.get_size() != orig.get_size():
			print("FAIL texture compression ",base);quit(1);return
		img.save_png("user://"+base+"_decoded.png")
		orig.save_png("user://"+base+"_original.png")
		print(base," mip bytes RGBA8=",before," ETC2=",after)
	print("PASS 3 high-resolution albedo textures unchanged dimensions, decoded")
	quit()
