extends SceneTree
const Pro=preload("res://professional_character_049.gd")
const D=preload("res://professional_details_049.gd")
const A=preload("res://character_appearance.gd")
func _initialize():
	for sex in [0,1]:
		for age in [11,32,69]:
			var look:=A.decode(0,[sex,0,0,0,0,0,0,0],A.DEFAULT_PALETTE,age)
			var models:Array=[]
			var bounds:Array=[]
			for lod in [0,1]:
				var m:=Pro._resource(lod,look).instantiate() as Node3D
				var rig:=m.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
				bounds.append(D.head_bounds(m,rig));models.append(m)
			print(Pro.variant_key(look)," bounds exact=",bounds[0]==bounds[1]," bounds=",bounds)
			for m in models:m.free()
	quit()
