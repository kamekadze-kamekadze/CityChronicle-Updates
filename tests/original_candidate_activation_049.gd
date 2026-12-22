extends SceneTree
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:errors+=1;printerr("FAIL ",label)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	var expected:bool="--city-graphics-candidate-049" in OS.get_cmdline_user_args()
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	check(game.original_street_049.active==expected,"unified activation controls main graphics")
	check(game.original_street_049.skyline_lod.active==expected,"unified skyline")
	check(game.boulevard.crowd.prewarm_requested()==expected,"unified prewarm")
	check(game.original_entry_gate_049.requested()==expected,"unified entry")
	check(game.landscape.refinement_requested()==expected,"unified landscape")
	check(preload("res://professional_crowd_pack_049.gd").requested()==expected,"unified professional pack")
	check(not game.original_street_049.shadow_pack.requested() and not game.original_street_049.closed_cull.requested(),"unsafe experiments remain opt-in")
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"registry")
	print("CANDIDATE_ACTIVATION expected=",expected," active=",game.original_street_049.active," errors=",errors)
	quit(4 if errors else 0)
