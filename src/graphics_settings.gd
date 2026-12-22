extends RefCounted
signal changed
const PATH = "user://graphics.cfg"
# Indices into FIELDS. Client-side only: no use by host, saves or wire protocol.
const FIELDS = {
	"fps": ["Ограничение FPS", ["30", "60", "90", "120"], [30, 60, 90, 120], "30 кадров снижают нагрузку и расход батареи."],
	"scale": ["Разрешение 3D", ["60%", "70%", "85%", "100%"], [60, 70, 85, 100], "Масштаб 3D-сцены. Текст и HUD остаются чёткими."],
	"msaa": ["Сглаживание", ["Выкл.", "2×", "4×"], [0, 1, 2], "Сглаживает края 3D-моделей, но повышает нагрузку."],
	"shadows": ["Тени солнца", ["Выкл.", "Средние", "Высокие"], [0, 1, 2], "Меняет качество и число каскадов теней."],
	"shadow_distance": ["Дальность теней", ["22 м", "45 м", "65 м", "100 м"], [22, 45, 65, 100], "Влияет на тени солнца, когда они включены."],
	"decor": ["Дальний декор", ["24 м", "43 м", "Без ограничения"], [24, 43, 0], "Ограничивает дальность крон в городе. Стволы и препятствия остаются."],
	"crowd": ["Дальние прохожие", ["Мало", "Средне", "Все"], [0, 10, 64], "Меняет число дальних моделей. Жители рядом, диалоги и жизнь города сохраняются."],
	"weather": ["Дождь", ["Выкл.", "Облегчённый", "Полный"], [0, 180, 560], "Меняет только число частиц дождя, а не погоду."],
	"textures": ["Материалы", ["Упрощённые", "С текстурами", "Чёткие под углом", "Детальные карты"], [0, 1, 2, 3], "Детализация новых покрытий города и интерьера."],
	"lighting": ["Освещение", ["Облегчённое", "Сбалансированное", "Расширенное"], [0, 1, 2], "Бюджет ночных фонарей; освещённые окна остаются."],
	"atmosphere": ["Атмосфера", ["Плоское небо", "Небо и дымка", "Небо, дымка и облака"], [0, 1, 2], "Меняет дальнее освещение и визуальный слой неба, не погоду мира."],
	"distance": ["Дальность камеры", ["98 м", "124 м", "145 м", "165 м"], [98, 124, 145, 165], "Не меняет препятствия, маршруты и постоянных жителей."],
	"adaptive": ["Адаптивное разрешение", ["Выкл.", "Вкл."], [0, 1], "Только при включении: снижает разрешение 3D при длительной нагрузке GPU (если замер недоступен — по времени кадра); UI остаётся чётким."],
}
const PRESETS = {
	"extreme": {"fps": 60, "scale": 100, "msaa": 2, "shadows": 2, "shadow_distance": 100, "decor": 0, "crowd": 64, "weather": 560, "textures": 3, "lighting": 2, "atmosphere": 2, "distance": 165, "adaptive": 0},
	"minimum": {"fps": 30, "scale": 60, "msaa": 0, "shadows": 0, "shadow_distance": 22, "decor": 24, "crowd": 0, "weather": 0, "textures": 0, "lighting": 0, "atmosphere": 0, "distance": 98, "adaptive": 1},
	"ultra": {"fps": 60, "scale": 100, "msaa": 2, "shadows": 2, "shadow_distance": 100, "decor": 0, "crowd": 64, "weather": 560, "textures": 2, "lighting": 2, "atmosphere": 2, "distance": 165, "adaptive": 0},
	"low": {"fps": 30, "scale": 70, "msaa": 0, "shadows": 0, "shadow_distance": 22, "decor": 24, "crowd": 0, "weather": 0, "textures": 1, "lighting": 0, "atmosphere": 0, "distance": 124, "adaptive": 0},
	"medium": {"fps": 60, "scale": 85, "msaa": 0, "shadows": 1, "shadow_distance": 45, "decor": 43, "crowd": 10, "weather": 180, "textures": 1, "lighting": 1, "atmosphere": 1, "distance": 145, "adaptive": 0},
	"high": {"fps": 60, "scale": 100, "msaa": 1, "shadows": 2, "shadow_distance": 65, "decor": 0, "crowd": 64, "weather": 560, "textures": 2, "lighting": 2, "atmosphere": 2, "distance": 165, "adaptive": 0},
}
var mode := "medium"
var values: Dictionary = PRESETS.medium.duplicate()
var last_error := OK

func read(legacy: ConfigFile = null):
	mode = "medium"
	values = PRESETS.medium.duplicate()
	var data := ConfigFile.new()
	var result := data.load(PATH)
	if result == ERR_FILE_NOT_FOUND and legacy != null:
		var old = legacy.get_value("settings", "quality", 1)
		if typeof(old) == TYPE_INT and old in [0, 2, 3]:
			mode = "low" if old == 0 else "high"
		values = PRESETS[mode].duplicate()
		if legacy.get_value("settings", "shadows", true) == false or old == 3:
			mode = "custom"
			if legacy.get_value("settings", "shadows", true) == false:
				values.shadows = 0
			if old == 3: values.msaa = 2
	elif result == OK:
		var saved = data.get_value("graphics", "mode", "medium")
		if typeof(saved) == TYPE_STRING and (saved in PRESETS or saved == "custom"):
			mode = saved
		values = PRESETS.get(mode, PRESETS.medium).duplicate()
		if mode == "custom":
			for key in FIELDS:
				var value = data.get_value("graphics", key, values[key])
				if typeof(value) == TYPE_INT and value in FIELDS[key][2]:
					values[key] = value

func choose(preset: String):
	if preset in PRESETS:
		mode = preset
		values = PRESETS[preset].duplicate()
	elif preset == "custom":
		mode = preset
	else:
		return
	save()

func set_custom(key: String, value: int):
	if not key in FIELDS or not value in FIELDS[key][2] or (key == "fps" and not supports_fps(value)):
		return
	mode = "custom"
	values[key] = value
	save()

func save():
	var data := ConfigFile.new()
	data.set_value("graphics", "mode", mode)
	for key in values:
		data.set_value("graphics", key, values[key])
	last_error = data.save(PATH)
	changed.emit()

func supports_fps(cap: int) -> bool:
	if cap in [30, 60]: return true
	return cap in [90, 120] and DisplayServer.get_name() != "headless" and DisplayServer.screen_get_refresh_rate() >= cap - 0.5

func effective_fps() -> int:
	return int(values.fps) if supports_fps(int(values.fps)) else 60
