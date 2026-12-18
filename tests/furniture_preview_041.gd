extends SceneTree
const Apartment = preload("res://apartment.gd")
const Flat = preload("res://flat_view.gd")

class ModelHost extends RefCounted:
	func block(parent, pos, size, color, round_shape = false):
		var node = MeshInstance3D.new()
		node.mesh = CylinderMesh.new() if round_shape else BoxMesh.new()
		node.position = pos
		node.scale = size
		node.material_override = StandardMaterial3D.new()
		node.material_override.albedo_color = Color(color)
		parent.add_child(node)
		return node

func _initialize():
	check.call_deferred()

func check():
	var app = Apartment.new()
	var dummy = ModelHost.new()
	app.flat = Flat.new()
	app.flat.game = dummy
	app.add_child(app.bottom)
	app.add_child(app.flat)
	app.flat.add_child(app.flat.stage)
	root.add_child(app)
	var first = app.icon_for("lamp~1")
	var second = app.icon_for("lamp~2")
	var variant = app.icon_for("lamp@1~1")
	app.clear(app.bottom)
	var reopened = app.icon_for("lamp~3")
	var ok = first == second and first != variant and first == reopened
	var current = Button.new()
	app.bottom.add_child(current)
	current.icon = first
	for key in app.I.ITEMS:
		app.icon_for(key)
	app.trim_previews()
	ok = ok and app.previews.size() == app.PREVIEW_CACHE_LIMIT and app.previews.has("lamp")
	root.remove_child(app)
	app.top.free()
	app.deck.free()
	app.note.free()
	app.surface.free()
	app.flat.view.free()
	app.flat.camera.free()
	for node in [app.flat.solid_walls, app.flat.cut_walls, app.flat.rear, app.flat.west, app.flat.east]: node.free()
	app.free()
	await process_frame
	await process_frame
	print("PASS furniture previews" if ok else "FAIL furniture previews")
	quit(0 if ok else 1)
