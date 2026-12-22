extends Control
## Does not preload the world or reference any of its classes. Keep the launch UI
## alive while the engine reads and compiles reachable resources on its loader.
const Telemetry = preload("res://perf/performance_monitor.gd")
const GraphicsPack = preload("res://graphics_pack_049.gd")
const WORLD := "res://main.tscn"
var label: Label
var pack: Node
var retry: Button
var progress: Array = []
var shown := -1
var requested := false
var started_usec := 0
var resource_job := {"active":0,"queued":0,"requests":0,"completed":0,"errors":0,"wait_usec":0,"loaded":0}

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#101d26")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",24)
	add_child(label)
	label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	label.text = "Загрузка города…"
	await get_tree().process_frame
	pack = GraphicsPack.new()
	add_child(pack)
	await _prepare_graphics()

func _prepare_graphics() -> void:
	if is_instance_valid(retry): retry.hide()
	if not await pack.ensure_ready(label):
		label.text = pack.last_error + "\n\n"
		if not is_instance_valid(retry):
			retry = Button.new()
			retry.text = "Повторить загрузку"
			add_child(retry)
			retry.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
			retry.position -= Vector2(100, 90)
			retry.custom_minimum_size = Vector2(200, 54)
			retry.pressed.connect(_prepare_graphics)
		retry.show()
		return
	label.text = "Загрузка города…"
	Telemetry.marker(&"load_resources")
	started_usec = Time.get_ticks_usec()
	resource_job.requests += 1
	var span := Telemetry.span_start()
	var err := ResourceLoader.load_threaded_request(WORLD, "PackedScene", false)
	Telemetry.span_end(&"resource_request",span)
	requested = err in [OK, ERR_BUSY]
	resource_job.active = 1 if requested else 0
	if not requested: _failed()

func _process(_dt: float) -> void:
	if not requested: return
	resource_job.wait_usec = Time.get_ticks_usec()-started_usec
	match ResourceLoader.load_threaded_get_status(WORLD, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var percent := roundi(float(progress[0]) * 100.0) if not progress.is_empty() else 0
			if percent != shown:
				shown = percent
				label.text = "Загрузка города…  %d%%" % percent
		ResourceLoader.THREAD_LOAD_LOADED:
			requested = false
			resource_job.active = 0
			var ready := Telemetry.span_start()
			var packed := ResourceLoader.load_threaded_get(WORLD) as PackedScene
			Telemetry.span_end(&"resource_ready",ready)
			if packed == null:
				_failed()
				return
			resource_job.completed += 1
			resource_job.loaded += 1
			get_tree().root.set_meta("citychronicle_startup_resource_job",resource_job.duplicate())
			var attach := Telemetry.span_start()
			var error := get_tree().change_scene_to_packed(packed)
			Telemetry.span_end(&"scene_attach",attach)
			if error != OK: _failed()
		_:
			_failed()

func _failed() -> void:
	requested = false
	resource_job.active = 0
	resource_job.errors += 1
	label.text = "Не удалось загрузить город. Перезапусти игру."


func performance_context() -> Dictionary:
	return {"location":"Запуск приложения","phase":"startup","profile":"","action":"","scene":"main","npc_registry":176,"resource_diagnostics":resource_job.duplicate()}
