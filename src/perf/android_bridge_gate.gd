extends RefCounted
## JavaClassWrapper stores its class cache and last exception on the singleton.
## Serialize application-owned bridge sequences, including UI callbacks.
static var mutex := Mutex.new()

## For existing report viewer calls, OK still means queued, not dispatched.
static func queue_intent_locked(runtime: Object, activity: Object, intent: Object) -> Error:
	return queue_intent_result_locked(runtime, activity, intent, null, Callable(), Engine.get_singleton("JavaClassWrapper") if Engine.has_singleton("JavaClassWrapper") else null)

## The caller holds the mutex. Completion is delivered once, deferred to Godot's
## main thread, after startActivity returns or after an explicit dispatch error.
## Fallback is another *system installer* intent only; no external downloads.
static func queue_intent_result_locked(runtime: Object, activity: Object, intent: Object, fallback: Object, completion: Callable, java: Object) -> Error:
	var request := IntentRequest.new()
	request.lock = mutex
	request.runtime = runtime
	request.activity = activity
	request.intent = intent
	request.fallback = fallback
	request.completion = completion
	request.java = java
	return request.queue_locked()

class IntentRequest extends RefCounted:
	const MAX_RETRIES := 40
	var lock: Mutex
	var runtime: Object
	var activity: Object
	var intent: Object
	var fallback: Object
	var completion: Callable
	var java: Object
	var retries := 0
	var done := false

	func queue_locked() -> Error:
		print("INSTALL_QA GATE valid=",is_instance_valid(runtime),"/",is_instance_valid(activity),"/",is_instance_valid(intent)," runtime=",runtime)
		if not is_instance_valid(runtime) or not is_instance_valid(activity) or not is_instance_valid(intent):
			return ERR_UNAVAILABLE
		print("INSTALL_QA GATE runtime.has_method=",runtime.has_method("createRunnableFromGodotCallable")," methods=",runtime.get_method_list())
		if not runtime.has_method("createRunnableFromGodotCallable"):
			return ERR_UNAVAILABLE
		# Capture the request so its lifetime covers Java's queued callback.
		var request := self
		var runnable = runtime.createRunnableFromGodotCallable(func(): request._dispatch_ui())
		print("INSTALL_QA GATE runnable=",runnable)
		if runnable == null:
			return ERR_UNAVAILABLE
		activity.runOnUiThread(runnable)
		var queue_exception = java.get_exception() if is_instance_valid(java) else null
		print("INSTALL_QA GATE queue exception=",queue_exception)
		if queue_exception != null:
			print("INSTALL_QA GATE exception detail=",queue_exception.toString())
			return ERR_CANT_OPEN
		return OK

	func _finish(status: Error) -> void:
		if done: return
		done = true
		if completion.is_valid():
			completion.call_deferred(status)

	func _dispatch_ui() -> void:
		if done: return
		if not lock.try_lock():
			# Never block Android's UI thread or access SceneTree here.
			var request := self
			var deferred := func(): request._retry_main()
			deferred.call_deferred()
			return
		var status := ERR_UNAVAILABLE
		if is_instance_valid(activity) and is_instance_valid(intent):
			activity.startActivity(intent)
			status = ERR_CANT_OPEN if is_instance_valid(java) and java.get_exception() != null else OK
			if status != OK and is_instance_valid(fallback):
				activity.startActivity(fallback)
				status = ERR_CANT_OPEN if is_instance_valid(java) and java.get_exception() != null else OK
		lock.unlock()
		_finish(status)

	func _retry_main() -> void:
		if done: return
		if retries >= MAX_RETRIES:
			_finish(ERR_BUSY)
			return
		retries += 1
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			_finish(ERR_UNAVAILABLE)
			return
		var request := self
		tree.create_timer(0.075, true, false, true).timeout.connect(func():
			if request.done: return
			if lock.try_lock():
				var result := request.queue_locked()
				lock.unlock()
				if result != OK: request._finish(result)
			else:
				request._retry_main()
		, CONNECT_ONE_SHOT)
