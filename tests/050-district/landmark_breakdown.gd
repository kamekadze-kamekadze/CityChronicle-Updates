extends SceneTree
const A=preload("res://new_city_050/district_art.gd")
class Probe extends "res://new_city_050/district_art.gd":
	var hold:=false
	var retained:Dictionary={}
	var reused:=0
	var profile:Dictionary={}
	func _shared_finish(base:StandardMaterial3D)->Material:
		var started:=Time.get_ticks_usec()
		var key:=base.get_instance_id()
		var out:Material
		if hold and retained.has(key):
			out=retained[key].finish
			reused+=1
		else:
			out=super._shared_finish(base)
			if hold and retained.size()<32:retained[key]={"base":base,"finish":out}
		profile.materials_us+=Time.get_ticks_usec()-started
		return out
	func timed(path:String,detail:int)->Dictionary:
		profile={"load_us":0,"instantiate_us":0,"decorate_us":0,"materials_us":0,"release_us":0,"surfaces":0}
		var begin:=Time.get_ticks_usec()
		var pack:=load(path) as PackedScene
		profile.load_us=Time.get_ticks_usec()-begin
		if pack==null:return {"error":path}
		begin=Time.get_ticks_usec()
		var result:=pack.instantiate() as Node3D
		profile.instantiate_us=Time.get_ticks_usec()-begin
		begin=Time.get_ticks_usec()
		for child:Node in result.find_children("*","MeshInstance3D",true,false):
			var mi:=child as MeshInstance3D
			if str(mi.name).begins_with("Detail"):
				if detail>0:
					mi.get_parent().remove_child(mi);mi.free();continue
				mi.set_meta("detail_only_050",true)
			for i in mi.mesh.get_surface_count():
				var src:=mi.mesh.surface_get_material(i) as StandardMaterial3D
				if src!=null and Arch.TEXTURED.has(src.resource_name):
					mi.set_surface_override_material(i,_shared_finish(src))
					profile.surfaces+=1
		profile.decorate_us=Time.get_ticks_usec()-begin
		begin=Time.get_ticks_usec();result.free();profile.release_us=Time.get_ticks_usec()-begin
		profile.cache=retained.size();profile.reused=reused;profile.detail=detail
		return profile.duplicate()
func _initialize():run.call_deferred()
func run():
	var candidate:bool="--hold" in OS.get_cmdline_user_args()
	var a:=Probe.new();a.hold=candidate
	var runs:Array=[]
	for i in range(6):
		for path in [A.APT,A.CAFE]:
			var row:=a.timed(path,i%2)
			row.path=path;row.iteration=i;runs.append(row)
		await process_frame
	print("LANDMARK_BREAKDOWN ",JSON.stringify({"candidate":candidate,"runs":runs}))
	quit()
