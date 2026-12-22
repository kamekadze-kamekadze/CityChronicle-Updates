extends SceneTree
func _initialize():run.call_deferred()
func run():
	var args:=OS.get_cmdline_user_args()
	var expected_code:=int(args[1])
	var expected_digest:=args[2]
	var u=load("res://updates.gd").new()
	root.add_child(u)
	var branch:=args[0]
	u.source="https://raw.githubusercontent.com/kamekadze-kamekadze/CityChronicle-Updates/"+branch+"/"
	var forced_fallback := args.size() >= 4 and args[3] == "fallback"
	if forced_fallback:
		u.source += "__citychronicle_ci_missing_primary__/"
	u.fallback="https://api.github.com/repos/kamekadze-kamekadze/CityChronicle-Updates/contents/update-v2.json?ref="+branch.uri_encode()
	var backup=await u.read_version(u.fallback)
	if backup.get("code")!=expected_code or backup.get("sha256")!=expected_digest:
		printerr("FAIL reserve signed manifest");quit(2);return
	if FileAccess.file_exists(u.APK):
		printerr("FAIL nonempty update test profile");quit(4);return
	if forced_fallback:
		var broken=await u.read_version(u.source+"update-v2.json")
		if not broken.is_empty():
			printerr("FAIL forced primary unexpectedly valid");quit(5);return
	await u.check()
	if u.meta.get("code")!=expected_code or not u.valid_file() or u.action.text!="Установить обновление":
		printerr("FAIL updater ",u.report.text," / ",u.action.text);quit(3);return
	if forced_fallback and not u.verified_version:
		printerr("FAIL fallback not selected");quit(6);return
	print("PASS old official actual updater fetched signed APK from ",branch," fallback_forced=",forced_fallback);quit()
