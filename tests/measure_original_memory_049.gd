extends SceneTree
func _initialize():run.call_deferred()
func memory()->Dictionary:
	var result:Dictionary={}
	# Linux procfs files have stat size zero; FileAccess.get_file_as_string
	# may return empty. Use local cat on this process's known PID only.
	var out:Array=[]
	var pid:=str(OS.get_process_id())
	var rc:=OS.execute("/bin/cat",["/proc/"+pid+"/status"],out)
	if rc!=0 or out.is_empty():return {"available":false,"reason":"procfs unavailable"}
	for line in str(out[0]).split("\n"):
		if line.begins_with("VmRSS:") or line.begins_with("VmHWM:"):
			var fields:=line.split(":",false)
			result[fields[0]+"_kib"]=int(fields[1].strip_edges().get_slice(" ",0))
	out.clear()
	rc=OS.execute("/bin/cat",["/proc/"+pid+"/smaps_rollup"],out)
	for line in (str(out[0]).split("\n") if rc==0 and not out.is_empty() else []):
		if line.begins_with("Pss:"):
			result["Pss_kib"]=int(line.get_slice(":",1).strip_edges().get_slice(" ",0))
	return result
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	var t:=Time.get_ticks_usec()
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var boot_us:=Time.get_ticks_usec()-t
	game.open_world(false)
	for i in 8:await process_frame
	print("OPT_MEMORY rendering=",RenderingServer.get_current_rendering_method()," headless=",DisplayServer.get_name()=="headless"," boot_us=",boot_us," memory=",memory()," sky_lod=",game.original_street_049.skyline_lod.active," npc=",game.host_server.world.npc_047.agents.size())
	quit()
