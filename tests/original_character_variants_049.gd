extends SceneTree
const Pro=preload("res://professional_character_049.gd")
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:failures+=1;printerr("FAIL ",label)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false
	game.open_world(false)
	var host=game.host_server
	var owner:String=host.owner
	var p:Dictionary=host.world.players[owner]
	var id:int=p.id
	var variants:Dictionary={}
	for sex in [0,1]:
		for age in [8,16,24,65]:
			p.age=age;p.since=int(game.latest.minutes)
			p.style=[sex,0,(sex+age)%4,(age+sex)%4,0,0,0,0]
			p.look=age%3
			game.show_world(host.request({"key":owner}))
			await process_frame
			var actor:Node3D=game.people[id]
			var v=actor.get_node("CharacterVisual")
			v.override_level=0;v.refresh_now()
			var look:Dictionary=v.look
			var key:=Pro.variant_key(look)
			check(v.professional_active,"actual main player uses professional "+key)
			if not v.professional_active:continue
			var rig:=v.model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
			check(rig.get_bone_count()==48,"48-bone source "+key)
			check(v.model.get_meta("professional_049_variant")==key,"matching sex/age "+key)
			variants[key]=true
			v.explicit_motion="walk";v.explicit_speed=1.65
			v._process(.11)
			check(v.clip=="walk","walk clip "+key)
			var phase:float=v.animation.current_animation_position/v.animation.current_animation_length
			v.override_level=1;v.refresh_now()
			check(v.professional_active and v.lod==1 and v.clip=="walk","professional LOD "+key)
			check(absf(v.animation.current_animation_position/v.animation.current_animation_length-phase)<.001,"phase continuity "+key)
			actor.set_meta("character_pose","sit")
			actor.set_meta("character_action","chair")
			actor.set_meta("character_seat_height",.55)
			check(v.set_pose_now(.12),"sit actual pose "+key)
			print("CITY_ACTOR ",key," sex=",look.sex," band=",look.band," hair=",look.hair," eyes=",look.eyes," npc=",host.world.npc_047.agents.size()," actor_id=",id)
			actor.set_meta("character_pose","")
			actor.set_meta("character_action","")
			check(int(game.me.id)==id,"existing identity retained")
	check(variants.size()==6,"six professional anatomy bases exercised")
	check(host.world.npc_047.agents.size()==176,"registry unchanged")
	print("CITY_CHARACTER_VARIANTS_DONE bases=",variants.size()," cases=8 failures=",failures)
	quit(5 if failures else 0)
