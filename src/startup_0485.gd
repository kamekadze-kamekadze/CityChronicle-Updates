extends Control
## Does not preload the world or reference any of its classes. Keep the launch UI
## alive while the engine reads and compiles reachable resources on its loader.
const WORLD := "res://main.tscn"
var label: Label
var progress: Array = []
var shown := -1
var requested := false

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
	var err := ResourceLoader.load_threaded_request(WORLD, "PackedScene", false)
	requested = err in [OK, ERR_BUSY]
	if not requested: _failed()

func _process(_dt: float) -> void:
	if not requested: return
	match ResourceLoader.load_threaded_get_status(WORLD, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var percent := roundi(float(progress[0]) * 100.0) if not progress.is_empty() else 0
			if percent != shown:
				shown = percent
				label.text = "Загрузка города…  %d%%" % percent
		ResourceLoader.THREAD_LOAD_LOADED:
			requested = false
			var packed := ResourceLoader.load_threaded_get(WORLD) as PackedScene
			if packed == null or get_tree().change_scene_to_packed(packed) != OK: _failed()
		_:
			_failed()

func _failed() -> void:
	requested = false
	label.text = "Не удалось загрузить город. Перезапусти игру."


func performance_context() -> Dictionary:
	return {"location":"Запуск приложения","phase":"startup","profile":"","action":"","scene":"main","npc_registry":176}
