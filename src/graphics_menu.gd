extends VBoxContainer
const Graphics = preload("res://graphics_settings.gd")
const MODES = ["minimum", "low", "medium", "high", "ultra", "extreme", "custom"]
var settings: Graphics
var preset := OptionButton.new()
var details := VBoxContainer.new()
var fields := {}
var options := {}
var feedback := Label.new()
var scroll := ScrollContainer.new()
var measurement := Button.new()

func build(profile: Graphics):
	settings = profile
	for title in ["Минимальный", "Низкий", "Средний", "Высокий", "Ультра", "Экстремальный", "Пользовательский"]: preset.add_item(title)
	preset.custom_minimum_size.y = 46
	add_child(preset)
	preset.item_selected.connect(func(i): settings.choose(MODES[i]))
	measurement.text = "Оценить плавность"
	measurement.custom_minimum_size.y = 44
	measurement.pressed.connect(estimate)
	add_child(measurement)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(feedback)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.add_child(details)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in Graphics.FIELDS:
		var field: Array = Graphics.FIELDS[key]
		var label := Label.new()
		label.text = field[0]
		details.add_child(label)
		var option := OptionButton.new()
		var offered := []
		for i in range(field[1].size()):
			var value: int = field[2][i]
			if key == "fps" and not settings.supports_fps(value): continue
			offered.append(value)
			option.add_item(field[1][i])
		options[key] = offered
		option.custom_minimum_size.y = 45
		details.add_child(option)
		fields[key] = option
		option.item_selected.connect(func(i): settings.set_custom(key, offered[i]))
		var hint := Label.new()
		hint.text = field[3]
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", 14)
		details.add_child(hint)
	var reset := Button.new()
	reset.text = "По умолчанию"
	reset.custom_minimum_size.y = 44
	reset.pressed.connect(func(): settings.choose("medium"))
	add_child(reset)
	get_viewport().size_changed.connect(resize_fields)
	settings.changed.connect(sync)
	resize_fields()
	sync()

func resize_fields():
	scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 355, 72, 420)

func sync():
	preset.select(MODES.find(settings.mode))
	scroll.visible = settings.mode == "custom"
	for key in fields:
		fields[key].select(options[key].find(settings.effective_fps() if key == "fps" else settings.values[key]))
	feedback.text = "Не удалось записать настройки." if settings.last_error != OK else ("Экстремальный: повышенная нагрузка на память и GPU." if settings.mode == "extreme" else "")

func estimate():
	measurement.disabled = true
	var start_mode := settings.values.duplicate()
	feedback.text = "Замер 3 секунды…"
	var start := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec() - start < 3000000:
		await get_tree().process_frame
		if not is_visible_in_tree() or settings.values != start_mode:
			measurement.disabled = false
			feedback.text = ""
			return
		frames += 1
	var elapsed := (Time.get_ticks_usec() - start) / 1000000.0
	var fps := frames / elapsed
	if start_mode.fps == 30 and fps >= 28:
		feedback.text = "В меню: %.0f FPS при лимите 30. Для сравнения попробуйте средний профиль." % fps
	else:
		feedback.text = "В меню: %.0f FPS. Попробуйте %s. В игре нагрузка выше." % [fps, "низкий" if fps < 34 else "средний"]
	measurement.disabled = false
