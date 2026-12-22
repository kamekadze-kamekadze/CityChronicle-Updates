extends SceneTree

const SERVICE := "res://perf/android_report_storage.gd"
const Gate = preload("res://perf/android_bridge_gate.gd")

class SimulatedRunnable:
	extends RefCounted
	var callback: Callable

class SimulatedRuntime:
	extends RefCounted
	func createRunnableFromGodotCallable(callback: Callable) -> Object:
		var runnable := SimulatedRunnable.new()
		runnable.callback = callback
		return runnable

class SimulatedActivity:
	extends RefCounted
	var dispatched := 0
	func runOnUiThread(runnable: SimulatedRunnable) -> void:
		# Force a synchronous callback while the caller still holds the mutex.
		runnable.callback.call()
	func startActivity(_intent: Object) -> void:
		dispatched += 1

# This isolates the GDScript write-error flow; does not emulate Android.
class SimulatedJava:
	extends RefCounted
	var failed := false
	func get_exception() -> Variant:
		return "IOException: ENOSPC" if failed else null

class SimulatedNoSpaceOutput:
	extends RefCounted
	var bridge: SimulatedJava
	var closed := false
	func write(_bytes: PackedByteArray) -> void:
		bridge.failed = true
	func close() -> void:
		closed = true
		bridge.failed = false

class SimulatedResolver:
	extends RefCounted
	var stream: SimulatedNoSpaceOutput
	func openOutputStream(_uri: Object, _mode: String) -> Object:
		return stream

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not ResourceLoader.exists(SERVICE):
		push_error("Missing Android report storage service.")
		quit(1)
		return
	var service: GDScript = load(SERVICE)
	var folder := "user://performance/exports/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var file_path := folder.path_join("CityChronicle-0.4.8.6-Performance-fixture.html")
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	file.store_string("<!doctype html><html lang='ru'>Проверка</html>")
	file.close()
	var found: Dictionary = service.save(file_path)
	var pass_result: bool = not found.ok and found.error == ERR_UNAVAILABLE and found.get("uri", "") == ""
	pass_result = pass_result and service.save(ProjectSettings.globalize_path(file_path)).error == ERR_UNAVAILABLE
	pass_result = pass_result and service.open(file_path) == ERR_UNAVAILABLE
	pass_result = pass_result and service.share(file_path) == ERR_UNAVAILABLE
	pass_result = pass_result and service.save(folder.path_join("../CityChronicle-0.4.8.6-Performance-outside.html")).error == ERR_INVALID_PARAMETER
	pass_result = pass_result and service.save(folder.path_join("example.txt")).error == ERR_INVALID_PARAMETER
	pass_result = pass_result and service.save(folder.path_join("CityChronicle-missing.html")).error == ERR_FILE_NOT_FOUND
	pass_result = pass_result and service.open(file_path, "file:///sdcard/secret.html") == ERR_INVALID_PARAMETER
	var bridge := SimulatedJava.new()
	var stream := SimulatedNoSpaceOutput.new()
	stream.bridge = bridge
	var resolver := SimulatedResolver.new()
	resolver.stream = stream
	var source := FileAccess.open(file_path, FileAccess.READ)
	var result: int = service._copy_to_uri(bridge, resolver, RefCounted.new(), source, source.get_length())
	pass_result = pass_result and result == ERR_FILE_CANT_WRITE and stream.closed
	source.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
	# A real Android queued callback is asynchronous. Forcing synchronous
	# re-entry verifies we don't deadlock and only dispatch one intent.
	var activity := SimulatedActivity.new()
	Gate.mutex.lock()
	var queued := Gate.queue_intent_locked(SimulatedRuntime.new(), activity, RefCounted.new())
	Gate.mutex.unlock()
	pass_result = pass_result and queued == OK and activity.dispatched == 0
	# A retry path may legitimately queue to Java synchronously in this fake,
	# unlike real Android where it is enqueued to a separate UI thread.
	print("android_report_storage_0486: ", "PASS (desktop boundary only)" if pass_result else "FAIL")
	quit(0 if pass_result else 1)
