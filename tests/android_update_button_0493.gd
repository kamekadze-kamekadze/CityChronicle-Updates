extends SceneTree
const Updates=preload("res://updates.gd")
func _initialize():run.call_deferred()
func run():
	var update=Updates.new()
	root.add_child(update)
	if FileAccess.file_exists(Updates.APK):quit(2);return
	update.meta={"size":4,"sha256":"0".repeat(64),"version":"9.9.9","code":999}
	update.install()
	if update.busy or update.action.disabled or not update.report.text.contains("SHA-256"):
		printerr("FAIL invalid data must not be installed")
		quit(1);return
	var f=FileAccess.open(Updates.APK,FileAccess.WRITE)
	f.store_string("test"); f.close()
	update.meta.sha256=FileAccess.get_sha256(Updates.APK)
	update.pressed()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Updates.APK))
	if update.busy or update.action.disabled or not update.report.text.contains("только на Android"):
		printerr("FAIL explicit platform error, button restored")
		quit(1);return
	# A late callback must not overwrite a completed UI state or start another operation.
	var previous:String=update.report.text
	update._on_install_result(OK,false,update.install_attempt)
	if update.report.text!=previous:
		printerr("FAIL stale callback")
		quit(1);return
	print("PASS install button validates size+hash, reports unavailable bridge and rejects stale callback")
	quit(0)
