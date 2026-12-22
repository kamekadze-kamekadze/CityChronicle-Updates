extends SceneTree
const Updater = preload("res://updates.gd")
func _initialize() -> void:
	var u = Updater.new()
	u.source = "https://example.test/"
	var sha := "a".repeat(64)
	var d := {"version":"0.4.10","code":79,"size":159409965,"sha256":sha}
	u.meta = d.duplicate()
	if u.download_url() != "https://example.test/CityChronicle.apk?sha256="+sha:
		print("FAIL legacy route")
		u.free(); quit(1); return
	u.meta["delivery"] = "github_release"
	var wanted := "https://github.com/kamekadze-kamekadze/CityChronicle-Updates/releases/download/v0.4.10/CityChronicle.apk"
	if u.download_url() != wanted:
		print("FAIL release route: ",u.download_url())
		u.free(); quit(1); return
	if u.validate_manifest(u.meta).is_empty():
		print("FAIL valid large release manifest"); u.free(); quit(1); return
	for bad in [{"delivery":"raw"},{"delivery":"https://example.test"},{"version":"../../evil"},{"sha256":"z".repeat(64)},{"size":2147483648},{"size":2.5}]:
		var invalid = u.meta.duplicate()
		invalid.merge(bad, true)
		if not u.validate_manifest(invalid).is_empty():
			print("FAIL accepted invalid manifest ", bad); u.free(); quit(1); return
	print("PASS fixed release asset and legacy raw routes, strict signed metadata bounds")
	u.free(); quit()
