extends SceneTree
## Run in separate processes with identical 250ms lead time. Finite integration microbenchmark, not gameplay FPS.
const Crowd=preload("res://crowd.gd")
const Appearance=preload("res://character_appearance.gd")
class Settings:
	var mode:="extreme"
	var values:={"shadows":2}
class Flag:
	func enabled():return true
class Fixture extends Node3D:
	var graphics_settings=Settings.new()
	var original_street_049=Flag.new()
	var camera=Camera3D.new()
var errors:Array=[]
func ck(ok:bool,s:String):
	if not ok:errors.append(s)
func _initialize():run.call_deferred()
func run():
	var game=Fixture.new();root.add_child(game);game.add_child(game.camera);game.camera.current=true
	game.camera.position=Vector3(0,1.5,5)
	var candidate:bool="--npc-prefetch-B" in OS.get_cmdline_user_args()
	var crowd=Crowd.new();crowd.configure_live_probe(candidate)
	var look:=Appearance.decode(12,[0,1,1,1,1,0,0,0],Appearance.DEFAULT_PALETTE,32)
	look.hair_shape=1;look.hat=0;look.shoe_shape=2;look.face=1;look.top_shape=2
	look.profile=[12,look.style,32]
	var t:=Time.get_ticks_usec()
	var mem_setup:=OS.get_static_memory_usage()
	var prep_ready:Variant=null
	while Time.get_ticks_usec()-t<250000:
		if candidate and prep_ready==null:
			crowd.rig_prefetch.poll()
			if crowd.rig_prefetch.ready(look):prep_ready=Time.get_ticks_usec()-t
		await process_frame
	var mem_approach:=OS.get_static_memory_usage()
	var prep:=Time.get_ticks_usec()-t
	if candidate:ck(crowd.rig_prefetch.completed>=2 and crowd.rig_prefetch.pending.is_empty(),"asset prefetch did not settle within test window")
	var structures:Array=[]
	for i in 5:
		crowd.create_budget=2;crowd.create_spent_usec=0
		var description:=look.duplicate(true)
		if i==3:
			crowd._retain(4,crowd.modern[4]);crowd.modern.erase(4)
		if i==4:
			description.profile=[13,look.style,32];description.top=Color("8f1944")
			Appearance.work_clothes(description,"barista")
		var far:bool=i!=2 and i!=3
		var ok:bool=crowd.detailed_person(game,4,Vector3(.5,0,0),.1,true,1.6,description,.2,far)
		ck(ok and crowd.modern.has(4) and crowd.modern[4].visual.professional_active,"not professional at %s"%i)
		var signature:Array=[]
		var rig=crowd.modern[4].visual
		for mi in rig.model.find_children("*","MeshInstance3D",true,false):
			var surfaces:Array=[]
			for si in mi.mesh.get_surface_count():
				var mat=mi.get_active_material(si)
				surfaces.append([mi.mesh.surface_get_array_len(si),mi.mesh.surface_get_array_index_len(si),str(mat.albedo_color) if mat is StandardMaterial3D else "shader"])
			signature.append([str(mi.name),int(mi.cast_shadow),surfaces])
		structures.append(JSON.stringify(signature).sha256_text())
		if i==4:ck(rig.model.has_node("ProfessionalUniform"),"lost wardrobe")
		await process_frame
	if candidate:
		# Inject a retained-null professional PackedScene first. The stock loader
		# creates a structurally valid compatibility rig: this must not replace the
		# currently visible professional rig. Then restore and retry once.
		var old_actor=crowd.modern[4].actor
		var cold:=look.duplicate(true)
		cold.profile=[14,look.style,32]
		var pro=preload("res://professional_character_049.gd")
		var path:String=pro.VARIANTS+pro.variant_key(cold)+"/arianna_483_lod.glb"
		var keep=pro.models[path]
		pro.models[path]=null
		crowd.create_budget=2;crowd.create_spent_usec=0
		crowd.detailed_person(game,4,Vector3(.5,0,0),.1,true,1.6,cold,.2,true)
		ck(crowd.modern[4].actor==old_actor and crowd.modern[4].visual.professional_active and old_actor.visible,"failed replacement hid original")
		var n:int=crowd.rig_trace.total
		crowd.create_budget=2;crowd.create_spent_usec=0
		crowd.detailed_person(game,4,Vector3(.5,0,0),.1,true,1.6,cold,.2,true)
		ck(crowd.rig_trace.total==n,"failed look retried immediately")
		pro.models[path]=keep
		crowd.age+=1.1
		crowd.create_budget=2;crowd.create_spent_usec=0
		crowd.detailed_person(game,4,Vector3(.5,0,0),.1,true,1.6,cold,.2,true)
		ck(crowd.modern[4].actor!=old_actor and crowd.modern[4].visual.professional_active and crowd.modern[4].profile==cold.profile,"retry did not commit replacement")
	var report:Dictionary=crowd.snapshot_live_probe()
	var stages:Dictionary={}
	var events:Dictionary={}
	for row in report.events:
		events[row.reason]=true
		ck(int(row.frame)>=0 and int(row.wall_us)>0,"invalid frame/total")
		for label in row.stages_us:stages[label]=true
	for label in ["clothing_details","materials","refresh_now","skeleton_bind","resource_load","instantiate","rig_scene_attach","animation_validation_setup"]:
		ck(stages.has(label),"missing "+label)
	for event in ["new_instance","existing_refresh","appearance_change","retained_reactivated"]:
		ck(events.has(event),"missing event "+event)
	if candidate:ck(report.prefetch.pending_peak<=2 and report.prefetch.held<=8,"prefetch cap")
	print("NPC_LIVE_PROBE ",JSON.stringify({"candidate":candidate,"events":report.events,"prep_wall_us":prep,"preparation_ready_us":prep_ready,"process_to_setup_us":t,"mem_setup":mem_setup,"mem_approach":mem_approach,"structures":structures,"memory":OS.get_static_memory_usage(),"prefetch":report.prefetch,"errors":errors}))
	game.free()
	quit(0 if errors.is_empty() else 2)
