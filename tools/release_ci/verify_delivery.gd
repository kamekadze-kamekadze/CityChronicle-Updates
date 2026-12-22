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
	u.fallback="https://api.github.com/repos/kamekadze-kamekadze/CityChronicle-Updates/contents/update-v2.json?ref="+branch.uri_encode()
	var backup=await u.read_version(u.fallback)
	if backup.get("code")!=expected_code or backup.get("sha256")!=expected_digest:
		printerr("FAIL reserve signed manifest");quit(2);return
	await u.check()
	if u.meta.get("code")!=expected_code or not u.valid_file() or u.action.text!="Установить обновление":
		printerr("FAIL updater ",u.report.text," / ",u.action.text);quit(3);return
	print("PASS old official actual updater fetched signed APK from ",branch);quit()
