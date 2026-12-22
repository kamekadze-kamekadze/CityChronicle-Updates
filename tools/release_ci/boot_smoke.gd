extends SceneTree
func _initialize(): run.call_deferred()
func run():
	if not OS.has_feature("city_graphics_049_candidate") or OS.has_feature("city_graphics_049_split"):
		printerr("Incorrect export features");quit(2);return
	change_scene_to_file("res://startup_0485.tscn")
	var deadline:=Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		var g=current_scene
		if g!=null and g.scene_file_path=="res://main.tscn" and g.boot_ready:
			g.tutorial=false
			g.open_world(false)
			if not g.original_street_049.active or g.original_street_049.skyline_count<65 or g.host_server.world.npc_047.agents.size()!=176:
				printerr("City/registry activation failed");quit(3);return
			if preload("res://updates.gd").CODE>=82:
				var routes=g.host_server.npc_routes
				routes.reset_for(g.host_server.roads)
				if not routes.get("catalog_matches"):
					printerr("Catalog inactive in packaged production graph");quit(5);return
				if int(g.original_street_049.get("retired_permanent_visuals_0494"))<=0:
					printerr("Legacy visual retirement inactive in packaged production graph");quit(6);return
				var report:Dictionary=root.get_node("PerformanceMonitor").report()
				if report.get("build_identity",{}).get("source_commit","").length()!=40 or report.production_features.get("production_graphics")!=true:
					printerr("Build/report identity missing");quit(7);return
				print("PASS packed source identity, catalog and legacy retirement active")
			print("PASS actual APK asset world boot; professional city, 176 NPC");quit();return
	printerr("Boot timeout");quit(4)
