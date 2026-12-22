extends RefCounted
## Godot 4.7.2 JavaClassWrapper stores its class cache and latest exception on
## the singleton, not per-thread. Serialize application-owned bridge sequences.
static var mutex := Mutex.new()

## The caller holds mutex. OK means the Android UI callback was queued, not
## that a viewer, share target, or installer accepted the intent.
static func queue_intent_locked(runtime: Object, activity: Object, intent: Object) -> Error:
	var request := IntentRequest.new()
	request.lock = mutex
	request.runtime = runtime
	request.activity = activity
	request.intent = intent
	return request.queue_locked()

class IntentRequest extends RefCounted:
	const MAX_RETRIES := 40
	var lock: Mutex
	var runtime: Object
	var activity: Object
	var intent: Object
	var retries := 0

	func queue_locked() -> Error:
		if not runtime.has_method("createRunnableFromGodotCallable"):
			return ERR_UNAVAILABLE
		# Capture the request itself so its lifetime covers Java's queued callback.
		var request := self
		var runnable = runtime.createRunnableFromGodotCallable(func(): request._dispatch_ui())
		if runnable == null:
			return ERR_UNAVAILABLE
		activity.runOnUiThread(runnable)
		return OK

	func _dispatch_ui() -> void:
		if not lock.try_lock():
			# Never block Android's UI thread or access SceneTree here.
			var request := self
			var deferred := func(): request._retry_main()
			deferred.call_deferred()
			return
		activity.startActivity(intent)
		lock.unlock()

	func _retry_main() -> void:
		if retries >= MAX_RETRIES:
			return
		retries += 1
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			return
		var request := self
		tree.create_timer(0.075, true, false, true).timeout.connect(func():
			if lock.try_lock():
				request.queue_locked()
				lock.unlock()
			else:
				request._retry_main()
		, CONNECT_ONE_SHOT)
