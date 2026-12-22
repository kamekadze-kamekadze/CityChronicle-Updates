extends SceneTree
const Street=preload("res://original_street_049.gd")
const Arch=preload("res://benchmark/architecture_483.gd")
var errors:=0
func _initialize():run.call_deferred()
func run():
	var blank:=Node3D.new()
	blank.add_child(Label3D.new())
	blank.add_child(OmniLight3D.new())
	if Street.valid_geometry(blank):errors+=1;printerr("FAIL label-only placeholder accepted")
	blank.free()
	for row in [[Arch.build_house(),72588],[Arch.build_cafe(),47282],[Arch.build_street(),90240]]:
		var model:Node3D=row[0]
		if not Street.valid_geometry(model,row[1]):errors+=1;printerr("FAIL approved exact mesh")
		if Street.valid_geometry(model,int(row[1])+1):errors+=1;printerr("FAIL mistyped geometry accepted")
		model.free()
	print("GEOMETRY_PREFLIGHT_DONE errors=",errors)
	quit(4 if errors else 0)
