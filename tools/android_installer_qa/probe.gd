extends "res://updates.gd"

var last_report := ""
func _ready():
	# Isolated QA fixture only: base press/verification/installer code is unchanged.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(report)
	add_child(action)
	report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action.text = "Install verified test update"
	action.custom_minimum_size.y = 150
	action.pressed.connect(pressed)
	var source := FileAccess.open("res://fixture.bin", FileAccess.READ)
	if source == null:
		printerr("INSTALL_QA fixture missing")
		return
	var out := FileAccess.open(APK,FileAccess.WRITE)
	while source.get_position() < source.get_length():
		out.store_buffer(source.get_buffer(mini(1048576,source.get_length()-source.get_position())))
	out.close()
	source.close()
	var fixture := JSON.parse_string(FileAccess.get_file_as_string("res://fixture.json"))
	meta = fixture
	if not valid_file():
		printerr("INSTALL_QA fixture verification failed")
		return
	report.text = "Installer QA ready"
	await get_tree().process_frame
	print("INSTALL_QA READY rect=",action.get_global_rect()," viewport=",get_viewport_rect().size)
func _process(dt):
	super._process(dt)
	if last_report != report.text:
		last_report = report.text
		print("INSTALL_QA REPORT ",report.text)
