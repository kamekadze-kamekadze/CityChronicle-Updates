extends SceneTree
const Pacing = preload("res://npc_animation_pacing_0491.gd")
const Visual = preload("res://character_visual.gd")
func _initialize() -> void:
	call_deferred("run")
func make_player() -> AnimationPlayer:
	var n := AnimationPlayer.new()
	root.add_child(n)
	n.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib := AnimationLibrary.new()
	var anim := Animation.new()
	anim.length = 10.0
	anim.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("walk",anim)
	n.add_animation_library("",lib)
	n.play("walk")
	n.advance(0.0)
	return n
func run():
	var full := make_player()
	var far := make_player()
	var p := Pacing.new()
	for i in 120:
		full.advance(1.0/60.0)
		p.advance(far,1.0/60.0,true)
	# flush at boundary, then change ratio exactly like the production code.
	p.flush(far)
	if absf(full.current_animation_position-far.current_animation_position)>0.0001 or p.evaluations!=60:
		printerr("FAIL pacing ",full.current_animation_position," ",far.current_animation_position," ",p.evaluations)
		quit(1);return
	for i in 40:
		var ratio := 0.5 if i<13 else 1.5
		if far.speed_scale != ratio: p.flush(far)
		full.speed_scale=ratio
		far.speed_scale=ratio
		full.advance(1.0/60.0)
		p.advance(far,1.0/60.0,true)
	p.flush(far)
	if absf(full.current_animation_position-far.current_animation_position)>0.0001:
		printerr("FAIL playback ratio ",full.current_animation_position," ",far.current_animation_position)
		quit(2);return
	var visual := Visual.new()
	var transition := make_player()
	visual.animation = transition
	visual.clip = "walk"
	visual.animation_pacing.advance(transition, 1.0/60.0, true)
	if not visual.has_method("_locomotion_resume_phase"):
		printerr("FAIL no phase-safe handoff")
		visual.free(); quit(3);return
	var phase: float = visual.call("_locomotion_resume_phase","run",-1.0)
	if absf(phase-(1.0/600.0))>0.000001 or visual.animation_pacing.pending!=0.0:
		printerr("FAIL pending phase on run handoff ",phase)
		visual.free();quit(4);return
	visual.free()
	print("PASS far pacing 60 evaluations vs 120 frames; exact accumulated playback across ratio changes and pending locomotion handoff")
	quit(0)
