extends SceneTree
const Pro=preload("res://professional_character_049.gd")
const D=preload("res://professional_details_049.gd")
const A=preload("res://character_appearance.gd")
func _initialize():
	var c:Dictionary={}
	for kind in ["glasses","hat_1","hat_2","hat_3"]:
		var path:String=D.PREPARED_HEADWEAR_0496+kind+".res"
		if not ResourceLoader.exists(path):printerr("FAIL missing headwear ",kind);quit(1);return
		c.merge(load(path).get("template"))
	var count:=0
	for sex in [0,1]:
		for age in [11,32,69]:
			var look:=A.decode(0,[sex,0,0,0,0,0,0,0],A.DEFAULT_PALETTE,age)
			for lod in [0,1]:
				var m:=Pro._resource(lod,look).instantiate() as Node3D
				var rig:=m.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
				var prefix:=Pro.variant_key(look)+":"+str(lod)
				for style in [1,2,3]:
					var expected:=D.hat_mesh(m,rig,style)
					var actual:Mesh=c.get(prefix+":hat:"+str(style))
					if actual==null or expected.surface_get_arrays(0)!=actual.surface_get_arrays(0):m.free();printerr("FAIL hat ",prefix," ",style);quit(2);return
					count+=1
				var eyeglasses:=D.glasses(rig)
				var baked:Array=c.get(prefix+":glasses",[])
				if baked.size()!=2 or eyeglasses[0].surface_get_arrays(0)!=baked[0].surface_get_arrays(0) or eyeglasses[1].surface_get_arrays(0)!=baked[1].surface_get_arrays(0):m.free();printerr("FAIL glasses ",prefix);quit(3);return
				count+=1;m.free()
	print("PREPARED_HEADWEAR_0496 ",count)
	quit()
