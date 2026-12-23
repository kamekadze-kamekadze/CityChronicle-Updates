extends Node3D
const Telemetry = preload("res://perf/performance_monitor.gd")
const Fashion = preload("res://fashion.gd")
const CharacterAppearance = preload("res://character_appearance.gd")
const CharacterVisual = preload("res://character_visual.gd")

const Life = preload("res://life.gd")
var district = preload("res://district.gd").new()
var original_street_049 = preload("res://original_street_049.gd").new()
var original_entry_gate_049=preload("res://original_crowd_entry_049.gd").new()
var original_entry_last_focus:=Vector3.INF
var tools_bar = HBoxContainer.new()
var panel = VBoxContainer.new()
var bars = {}
var cafe_label
var coffee_employee = preload("res://coffee_shift_visual_0463.gd").new()
var cafe_public_anna: Node3D
const City = preload("res://city.gd")
var landscape = preload("res://landscape.gd").new()
var boulevard = preload("res://boulevard.gd").new()
var touch_points = {}
var gesture = false
var tracking = true
var portrait = preload("res://portrait.gd").new()
var calendar = Label.new()
var upcoming = HBoxContainer.new()
var queue_key = ""
var active_ring
var latest = {}
var world_snapshot_revision := 0
var sprint = false
var jogging = false
var link
var info_until = 0
var relay = LineEdit.new()
var host_server
var info = Label.new()
var camera = Camera3D.new()
var http = HTTPRequest.new()
const NetworkSession = preload("res://network_session.gd")
const RelayLink = preload("res://link.gd")
var session = NetworkSession.new()
var connection_bar = HBoxContainer.new()
var connection_label = Label.new()
var cancel_connection = Button.new()
var relay_host = false
var ui = CanvasLayer.new()
var page = "main"
var menu_animation: Tween
var pages = {}
var updater = preload("res://updates.gd").new()
var speed = Button.new()
var voted = false
var sensitivity = 1.0
const Interface = preload("res://interface_theme.gd")
var interface_theme: Theme
var menu_frame := PanelContainer.new()
var menu_scroll := ScrollContainer.new()
var reduced_motion := false
var text_scale := 100
var activity_feed = preload("res://activity_feed.gd").new()
var previous_notice_seq := -1
var last_mail_id := ""
var update_seen := false
var character_name := Label.new()
var character_details := Label.new()
var menu = VBoxContainer.new()
var bar = HBoxContainer.new()
var actions = VBoxContainer.new()
var hud_right = HBoxContainer.new()
var quick = HBoxContainer.new()
var extra = VBoxContainer.new()
var street_btn
var visit_target = 0
var action_btn
var update_btn
var play_btn: Button
var solo_btn: Button
var title = Label.new()
var notice_time = 0.0
var notice_text = ""
var toast = Label.new()
var graphics_settings = preload("res://graphics_settings.gd").new()
var distant_decor: Array[GeometryInstance3D] = []
var page_names = {"interface": "Интерфейс", "controls": "Управление", "about": "Об игре", "graphics": "Графика", "network": "Сетевая игра", "host": "Создать игру", "join": "Подключение", "solo": "Одиночная игра", "options": "Настройки", "web": "Через интернет", "backups": "Копии мира", "updates": "Обновления"}
var status = Label.new()
var message = Label.new()
var address = LineEdit.new()
var invite = LineEdit.new()
var nickname = LineEdit.new()
var look = OptionButton.new()
var capital = OptionButton.new()
var profile = ConfigFile.new()
var me = {}
var queue = []
var mobile = null
var riding = null
var ride_from = ""
var pending = {}
var running = false
var delay = 0.0
var people = {}
var roads = preload("res://paths.gd").new()
var marker
var press = null
var dragged = false
var spots = {"square": Vector3(0, 0, 2), "home": Vector3(6, 0, -1), "cafe": Vector3(-6, 0, -1)}
var palette = ["ef774e", "36aaab", "805fb4"]
var yaw = 0.0
var pitch = 0.56
var focus = Vector3.ZERO
var world_presentation = preload("res://world_presentation_0494.gd").new()
const Housing = preload("res://housing.gd")
const SERVICE_STEPS = ["coffee_counter", "take_cup", "coffee_table", "place_cup", "serve"]
var handling = preload("res://handling.gd").new()
var domestic = preload("res://domestic.gd").new()
var apartment = []
var tutorial = true
const StaticVisuals = preload("res://static_visual_batch.gd")
const CityArt = preload("res://city_art_049.gd")
var city_trees: Array = []
var city_benches: Array = []
const SkyLight = preload("res://visual_lighting_048.gd")
const Surfaces = preload("res://surface_library_048.gd")
const RenderScale = preload("res://render_scale_048.gd")
var render_scale := RenderScale.new()
var visual_backdrop: MeshInstance3D
var box_geometry := BoxMesh.new()
var cylinder_geometry := CylinderMesh.new()

func block(parent, pos, size3, color, round_shape = false, shared_material: Material = null):
	var obj = MeshInstance3D.new()
	obj.mesh = cylinder_geometry if round_shape else box_geometry
	obj.scale = size3 * Vector3(1, 0.5 if round_shape else 1, 1)
	obj.position = pos
	if shared_material:
		obj.material_override = shared_material
	else:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		obj.material_override = mat
	parent.add_child(obj)
	return obj

func caption(parent, pos, txt):
	var l = Label3D.new()
	l.text = txt
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	l.font_size = 72
	l.outline_size = 16
	l.pixel_size = 0.006
	l.visibility_range_begin = 7.0 if parent == self else 4.0
	parent.add_child(l)

func rounded(parent, pos, dims, color):
	var obj = block(parent, pos, dims, color)
	var sphere = SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 7
	obj.mesh = sphere
	return obj

func citizen_style(i):
	var base = preload("res://residents.gd").style(i)
	var outfits = latest.get("fashion", [])
	return Fashion.dressed(base, outfits[i]) if i >= 0 and i < outfits.size() else base

func character_key(player: Dictionary, minute: int) -> String:
	return str([str(player.get("name", "")), Life.safe_index(player.get("look"), palette.size()),
		Life.safe_style(player.get("style")), CharacterAppearance.band(CharacterAppearance.years(player, minute)), player.get("work_uniform", "")])

func person(n, i, style = [0, 0, 0, 0], years: int = 24, uniform: String = ""):
	i = Life.safe_index(i, palette.size())
	style = Life.safe_style(style)
	var fit = style[6]
	var face = style[5]
	var cloth = [palette[i], "47b99d", "ab415e", "45539c"][fit]
	var shoes = ["342f32", "fff6ed", "673e27", "f1b550"][fit]
	var outfit = Fashion.code(style)
	var top = Fashion.slot(outfit, 0)
	var hat = Fashion.slot(outfit, 3)
	var boot = Fashion.slot(outfit, 2)
	cloth = Fashion.tint(outfit, 0, cloth)
	shoes = Fashion.tint(outfit, 2, shoes)
	var pants = Fashion.tint(outfit, 1, "26394a")
	var skin = Life.SKIN[int(style[3])]
	var hair = Life.HAIR[int(style[2])]
	var body = Node3D.new()
	body.set_meta("mobile", true)
	add_child(body)
	for x in [-0.14, 0.14]:
		var hip = Node3D.new()
		body.add_child(hip)
		hip.position = Vector3(x, 0.67, 0)
		rounded(hip, Vector3(0, - 0.17, 0), Vector3(0.245, 0.48, 0.28), pants)
		var knee = Node3D.new()
		hip.add_child(knee)
		knee.position = Vector3(0, - 0.34, 0)
		rounded(knee, Vector3(0, - 0.13, 0), Vector3(0.22, 0.39, 0.24), pants)
		rounded(knee, Vector3(0, - 0.27, 0.04), Vector3(0.24, 0.17, 0.39), shoes)
		if boot: rounded(knee, Vector3(0, - 0.333, 0.045), Vector3(0.25, 0.058, 0.404), "fff5df" if boot != 2 else "362524")
		if boot == 2: rounded(knee, Vector3(0, - 0.17, 0), Vector3(0.26, 0.21, 0.28), shoes)
		if Fashion.slot(outfit, 1) == 2: rounded(hip, Vector3(sign(x) * 0.109, - 0.21, 0), Vector3(0.09, 0.2, 0.23), "475739")
		var shoulder = Node3D.new()
		body.add_child(shoulder)
		shoulder.position = Vector3(sign(x) * 0.34, 1.25, 0)
		rounded(shoulder, Vector3(0, - 0.22, 0), Vector3(0.2, 0.59, 0.24), cloth)
		rounded(shoulder, Vector3(0, - 0.52, 0), Vector3(0.15, 0.19, 0.19), skin)
	rounded(body, Vector3(0, 0.94, 0), Vector3(0.68, 0.91, 0.44), cloth)
	rounded(body, Vector3(0, 1.52, 0), Vector3(0.51, 0.53, 0.49), skin)
	rounded(body, Vector3(0, 1.77, 0), Vector3(0.55, 0.32, 0.54), hair)
	for side in [-1, 1]:
		rounded(body, Vector3(side * 0.1, 1.54, 0.227), Vector3(0.052, 0.055, 0.027), "292731")
		rounded(body, Vector3(side * 0.239, 1.51, 0), Vector3(0.058, 0.11, 0.09), skin)
		if style[1] == 1: rounded(body, Vector3(side * 0.222, 1.48, - 0.08), Vector3(0.109, 0.53, 0.32), hair)
	if style[1] == 2: rounded(body, Vector3(0, 1.91, - 0.09), Vector3(0.31, 0.28, 0.31), hair)
	rounded(body, Vector3(0, 1.416, 0.224), Vector3(0.116, 0.028, 0.04), "984d46")
	rounded(body, Vector3(0, 1.28, 0), Vector3(0.34, 0.11, 0.42), "fff0cc")
	rounded(body, Vector3(0, 0.72, 0), Vector3(0.56, 0.12, 0.39), "394a54")
	if style[0] == 1:
		rounded(body, Vector3(0, 0.67, 0), Vector3(0.69, 0.19, 0.44), cloth)
	rounded(body, Vector3(0, 1.49, 0.245), Vector3(0.074, 0.082, 0.06), skin)
	rounded(body, Vector3( - 0.102, 1.69, 0.174), Vector3(0.29, 0.15, 0.16), hair)
	for y in [0.85, 1.01, 1.16]:
		rounded(body, Vector3(0, y, 0.208), Vector3(0.04, 0.042, 0.036), "fff2c9")
	body.scale = CharacterAppearance.body_scale(style)
	for side in [-1, 1]:
		rounded(body, Vector3(side * 0.103, 1.59, 0.224), Vector3(0.09, 0.016, 0.025), hair)
		if face == 1: rounded(body, Vector3(side * 0.104, 1.54, 0.249), Vector3(0.153, 0.092, 0.021), "345367")
		if face == 2: rounded(body, Vector3(side * 0.128, 1.475, 0.208), Vector3(0.063, 0.029, 0.023), "d07b66")
	if hat:
		var color = Fashion.tint(outfit, 3, "")
		rounded(body, Vector3(0, 1.86, 0), Vector3(0.62, 0.34, 0.62), color)
		if hat == 1: rounded(body, Vector3(0, 1.79, 0.29), Vector3(0.52, 0.06, 0.39), color)
		if hat == 2:
			rounded(body, Vector3(0, 2.06, 0), Vector3(0.16, 0.16, 0.16), "fff0d7")
			rounded(body, Vector3(0, 1.79, 0), Vector3(0.65, 0.16, 0.65), "852240")
		if hat == 3: rounded(body, Vector3(0, 1.8, 0), Vector3(0.84, 0.09, 0.84), color)
	if top == 1: rounded(body, Vector3(0, 1.1, 0), Vector3(0.68, 0.1, 0.451), "fff0db")
	if top == 2:
		rounded(body, Vector3(0, 1.24, - 0.15), Vector3(0.67, 0.42, 0.42), cloth)
		rounded(body, Vector3(0, 0.86, 0.19), Vector3(0.42, 0.19, 0.11), "106379")
	if top == 3:
		rounded(body, Vector3(0, 0.97, 0.22), Vector3(0.04, 0.59, 0.044), "323856")
		for side in [-1, 1]: rounded(body, Vector3(0.16 * side, 1.08, 0.19), Vector3(0.18, 0.13, 0.07), "b96a20")
	if not top and fit == 2: rounded(body, Vector3(0, 1.2, 0.18), Vector3(0.52, 0.17, 0.2), "efb556")
	if not top and fit == 3: rounded(body, Vector3(0, 1.01, 0.213), Vector3(0.042, 0.51, 0.035), "e8edff")
	var visual := CharacterVisual.new()
	var legacy: Array[Node3D] = []
	for child in body.get_children(): legacy.append(child)
	var description := CharacterAppearance.decode(i, style, palette, years)
	CharacterAppearance.work_clothes(description, uniform)
	if original_street_049.enabled(): body.set_meta("qa_professional_049",true)
	visual.setup(description, graphics_settings, legacy)
	body.add_child(visual)
	caption(body, Vector3(0, 2.25, 0), n)
	return body

func street():
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 46
	camera.far = 165
	camera.near = 0.1
	camera.size = 15
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -32, 0)
	light.name = "Sun"
	light.shadow_enabled = true
	add_child(light)
	var env = Environment.new()
	visual_backdrop = SkyLight.configure_exterior(env, camera)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("aedbe2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.65
	camera.environment = env
	block(self, Vector3(0, - 0.22, 0), Vector3(60, 0.3, 31), "73955f")
	block(self, Vector3(0, - 0.06, 0), Vector3(23, 0.1, 12), "d6c4a9", false, Surfaces.surface("stone", Color("b2aca0"), "concrete"))
	for x in range(-11, 12):
		block(self, Vector3(x, - 0.009, 2.98), Vector3(0.018, 0.004, 6), "c2af94")
	for z in range(1, 7):
		block(self, Vector3(0, - 0.009, z), Vector3(23, 0.004, 0.018), "c2af94")
	for x in [-6, 6]:
		var shell_start := get_child_count()
		var wall = "ce7156" if x < 0 else "699798"
		var floor_tile = block(self, Vector3(x, 0.04, -2), Vector3(8, 0.1, 6), "bb916e")
		var rear = block(self, Vector3(x, 2, -5), Vector3(8, 4, 0.25), wall, false, Surfaces.surface("brick", Color("b18470"), "brick") if x < 0 else null)
		if x > 0: apartment = [floor_tile, rear]
		block(self, Vector3(x, 4, -5), Vector3(8.4, 0.25, 0.65), "fff0cb")
		for s in [-1, 1]:
			var side_wall = block(self, Vector3(x + s * 3.9, 1.45, -2), Vector3(0.2, 3, 6), wall)
			if x > 0: apartment.append(side_wall)
			block(self, Vector3(x + s * 2.4, 2, -4.8), Vector3(1.65, 2, 0.2), "a5dce2")
		caption(self, Vector3(x, 3.3, -4.6), "КАФЕ  •  ЛИПА" if x < 0 else "ДОМ  •  7")
		if x > 0: district.sign_label = get_child(-1)
		else: cafe_label = get_child(-1)
		for shell_node in get_children().slice(shell_start):
			if shell_node is MeshInstance3D: shell_node.set_meta("original_street_shell", "home" if x > 0 else "cafe")
	block(self, Vector3(-7, 0.6, -2.7), Vector3(4, 1.2, 0.85), "76402c").set_meta("original_street_shell","cafe")
	cafe_public_anna = person("Анна", 1)
	cafe_public_anna.position = Vector3(-7, 0.1, -3.65)
	block(self, Vector3(-3.5, 0.52, -1.8), Vector3(1.55, 1, 1.55), "f9d496", true).set_meta("original_street_shell","cafe")
	caption(self, Vector3(-3.5, 1.4, -1.8), "3")
	block(self, Vector3(7, 0.42, -3), Vector3(3, 0.75, 2), "fff1d9").set_meta("original_street_shell","home")
	block(self, Vector3(7, 0.82, -2.6), Vector3(3, 0.15, 1.25), "5499ad").set_meta("original_street_shell","home")
	var street_leaves := SphereMesh.new()
	street_leaves.radial_segments = 9
	street_leaves.rings = 5
	for x in [-12, -9, -3, 3, 9, 12]:
		var trunk = block(self, Vector3(x, 1, 5), Vector3(0.3, 2, 0.3), "795539")
		trunk.set_meta("city_tree_legacy",true)
		city_trees.append(Vector3(x,0,5))
		for off in [Vector3( - 0.46, 2.3, 0.15), Vector3(0.5, 2.42, 0), Vector3(0, 3.06, 0)]:
			var canopy = block(self, Vector3(x, 0, 5) + off, Vector3(1.82, 1.93, 1.72), "498252" if off.y < 3 else "6a994d")
			canopy.mesh = street_leaves
			canopy.set_meta("distant_decor", true)
			canopy.set_meta("city_tree_legacy",true)
			canopy.scale.y = 0.98
	block(self, Vector3(0, 0.45, -2), Vector3(3, 0.9, 3), "fff5df", true)
	block(self, Vector3(0, 0.91, -2), Vector3(2.7, 0.08, 2.7), "49aebd", true)
	block(self, Vector3(0, 0.38, 4), Vector3(3, 0.75, 0.65), "945538", false, Surfaces.surface("wood", Color("9f795a"), "wood")).set_meta("original_street_marking",true)

func button(parent, txt, fn):
	var b = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(78, 48)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

var boot_ready := false
var boot_layer: CanvasLayer
var boot_progress: Label
var boot_resource_job := {"active":0,"queued":0,"requests":0,"completed":0,"errors":0,"wait_usec":0,"loaded":0}
var boot_stage_usec: Dictionary = {}
var boot_3d_suspended := false
var boot_previous_disable_3d := false
var boot_prewarm: Array[PackedScene] = []

func _boot_budgeted() -> bool:
	return not "--legacy-boot-0491" in OS.get_cmdline_user_args()

func _boot_stage_done(key: String, started: int) -> void:
	boot_stage_usec[key] = Time.get_ticks_usec()-started
	if key.begins_with("professional_") and key != "professional_install_total" or key.begins_with("boulevard_") and not key.ends_with("_batch"):
		Telemetry.span_end(&"scene_attach",started)

func _boot_prewarm_professional() -> void:
	# Only repeat-use PackedScenes or first-install buildings. Retain the
	# loader cache for installation, never across gameplay or profile changes.
	var paths := [
		"res://benchmark/architecture483_assets/house.glb",
		"res://benchmark/architecture483_assets/cafe.glb",
		"res://benchmark/architecture483_assets/street.glb",
		"res://assets/city_original_049/residential_2.glb",
		"res://assets/city_original_049/residential_3.glb",
		"res://assets/city_original_049/street_lamp.glb",
		"res://assets/city_original_049/pine_near_049.glb",
		"res://assets/city_original_049/pine_far_049.glb"]
	boot_resource_job.queued=paths.size()
	for path in paths:
		boot_resource_job.queued -= 1
		if not ResourceLoader.exists(path, "PackedScene"): continue
		var started := Time.get_ticks_usec()
		boot_resource_job.requests += 1
		var err := ResourceLoader.load_threaded_request(path,"PackedScene",false)
		if err not in [OK,ERR_BUSY]:
			boot_resource_job.errors += 1
			continue
		boot_resource_job.active = 1
		var status := ResourceLoader.load_threaded_get_status(path)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(path)
		boot_resource_job.active = 0
		boot_resource_job.wait_usec += Time.get_ticks_usec()-started
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(path) as PackedScene
			if packed != null:
				boot_prewarm.append(packed)
				boot_resource_job.loaded += 1
				boot_resource_job.completed += 1
			else: boot_resource_job.errors += 1
		else: boot_resource_job.errors += 1


func _ready():
	Telemetry.marker(&"load_resources")
	var previous_job: Variant = get_tree().root.get_meta("citychronicle_startup_resource_job") if get_tree().root.has_meta("citychronicle_startup_resource_job") else null
	if previous_job is Dictionary:
		boot_resource_job.merge(previous_job,true)
		get_tree().root.remove_meta("citychronicle_startup_resource_job")
	var staged := DisplayServer.get_name() != "headless" or "--staged-startup" in OS.get_cmdline_user_args()
	if staged:
		if _boot_budgeted():
			# Opaque full-screen progress UI is the only visible output until
			# the world is complete. Skip loading-time GPU passes entirely.
			boot_previous_disable_3d = get_viewport().disable_3d
			get_viewport().disable_3d = true
			boot_3d_suspended = true
		boot_layer = CanvasLayer.new()
		boot_layer.layer = 125
		add_child(boot_layer)
		var screen_fill := ColorRect.new()
		screen_fill.color = Color("#101d26")
		boot_layer.add_child(screen_fill)
		screen_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		boot_progress = Label.new()
		boot_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boot_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		boot_progress.add_theme_font_size_override("font_size", 24)
		screen_fill.add_child(boot_progress)
		boot_progress.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		boot_progress.text = "Готовим город…  1/7"
		await _boot_frame()
		for i in CharacterVisual.PATHS.size():
			if CharacterVisual.scenes.has(i): continue
			var path: String = CharacterVisual.PATHS[i]
			var started_job := Time.get_ticks_usec()
			var previous_wait: int = boot_resource_job.wait_usec
			boot_resource_job.requests += 1
			var requested := Telemetry.span_start()
			var err := ResourceLoader.load_threaded_request(path, "PackedScene", false)
			Telemetry.span_end(&"resource_request", requested)
			if err != OK and err != ERR_BUSY:
				boot_resource_job.errors += 1
				continue
			boot_resource_job.active = 1
			var status := ResourceLoader.load_threaded_get_status(path)
			while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
				boot_resource_job.wait_usec = previous_wait+Time.get_ticks_usec()-started_job
				status = ResourceLoader.load_threaded_get_status(path)
			boot_resource_job.active = 0
			boot_resource_job.wait_usec = previous_wait+Time.get_ticks_usec()-started_job
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				var loaded := Telemetry.span_start()
				var packed := ResourceLoader.load_threaded_get(path) as PackedScene
				if packed != null:
					CharacterVisual.scenes[i] = packed
					boot_resource_job.loaded += 1
					boot_resource_job.completed += 1
				else: boot_resource_job.errors += 1
				Telemetry.span_end(&"resource_ready", loaded)
			else: boot_resource_job.errors += 1
	await _ready_profiled(staged)
	boot_ready = true
	if boot_3d_suspended:
		get_viewport().disable_3d = boot_previous_disable_3d
		boot_3d_suspended = false
	if is_instance_valid(boot_layer): boot_layer.queue_free()

func _exit_tree() -> void:
	# Also restore the prior state if the stage is abandoned by a scene change.
	if boot_3d_suspended and is_instance_valid(get_viewport()):
		get_viewport().disable_3d = boot_previous_disable_3d
		boot_3d_suspended = false

func _boot_frame() -> void:
	# Wait two process boundaries, letting the progress overlay draw before the next stage.
	await get_tree().process_frame
	await get_tree().process_frame

func _ready_profiled(staged := false):
	var stage := Telemetry.span_start()
	var measured := Time.get_ticks_usec()
	street()
	_boot_stage_done("street", measured)
	Telemetry.span_end(&"scene_attach", stage)
	if staged:
		boot_progress.text = "Готовим районы…  2/7"
		await _boot_frame()
	var street_decor = get_children()
	stage = Telemetry.span_start()
	measured = Time.get_ticks_usec()
	district.build(self)
	_boot_stage_done("district", measured)
	Telemetry.span_end(&"scene_attach", stage)
	if staged:
		boot_progress.text = "Готовим улицы и транспорт…  3/7"
		await _boot_frame()
	stage = Telemetry.span_start()
	measured = Time.get_ticks_usec()
	if staged and _boot_budgeted():
		await boulevard.build(self,true)
		stage = 0 # Substages record only synchronous work, not frame waits.
	else:
		boulevard.build(self)
	_boot_stage_done("boulevard", measured)
	Telemetry.span_end(&"scene_attach", stage)
	if staged:
		boot_progress.text = "Готовим дома…  4/7"
		await _boot_frame()
	stage = Telemetry.span_start()
	measured = Time.get_ticks_usec()
	landscape.build(self)
	for house in landscape.houses:
		var pos = landscape.houses[house]
		var number = Housing.X.find(int(pos.x)) + 1
		for side in [-1, 1]:
			var sign = Label3D.new()
			sign.text = "№ " + str(number)
			sign.position = Vector3(pos.x, 2.62, pos.z + side * 1.96)
			sign.rotation.y = PI if side < 0 else 0.0
			sign.font_size = 68
			sign.outline_size = 15
			sign.pixel_size = 0.009
			sign.visibility_range_end = 44
			house.add_child(sign)
	_boot_stage_done("landscape", measured)
	Telemetry.span_end(&"scene_attach", stage)
	if staged:
		boot_progress.text = "Готовим маршруты…  5/7"
		await _boot_frame()
	stage = Telemetry.span_start()
	measured = Time.get_ticks_usec()
	roads.index_scene(self)
	_boot_stage_done("navigation_index", measured)
	Telemetry.span_end(&"navigation_initialize", stage)
	if staged and _boot_budgeted():
		boot_progress.text = "Готовим профессиональные модели…  5/7"
		await _boot_frame()
		if original_street_049.enabled() and not "--no-boot-prewarm-0491" in OS.get_cmdline_user_args():
			await _boot_prewarm_professional()
	stage = Telemetry.span_start()
	for node in get_children():
		if node.has_meta("city_tree_legacy") or node.has_meta("city_bench_legacy"): node.hide()
	var installed_original := false
	if original_street_049.enabled():
		measured = Time.get_ticks_usec()
		if staged and _boot_budgeted():
			installed_original = await original_street_049.install_staged(self)
			stage = Telemetry.span_start() # Remaining visual setup only.
		else:
			installed_original = original_street_049.install(self)
		_boot_stage_done("professional_install_total", measured)
	boot_prewarm.clear()
	if installed_original:
		if staged and _boot_budgeted():
			await _boot_frame()
			stage = Telemetry.span_start()
		var farther_trees: Array = []
		for t in city_trees:
			if not (is_equal_approx(t.z,5.0) and int(t.x) in [-12,-9,-3,3,9,12]): farther_trees.append(t)
		if not original_street_049.install_trees(self,farther_trees): CityArt.trees(self,farther_trees)
		if original_street_049.closed_cull.requested():original_street_049.closed_cull.install(self)
		if original_street_049.shadow_pack.requested():original_street_049.shadow_pack.install(original_street_049)
		if not original_street_049.extended_street_ready:
			for bench in city_benches:
				CityArt.fitted(self,"bench",bench[0],Vector3(2.25,1.15,.78),bench[1])
	else:
		CityArt.trees(self,city_trees)
		for bench in city_benches: CityArt.fitted(self,"bench",bench[0],Vector3(2.25,1.15,.78),bench[1])
		district.add_city_art()
		CityArt.fitted(self,"espresso",Vector3(-6.0,1.21,-2.70),Vector3(1.04,.63,.70))
	Telemetry.span_end(&"scene_attach", stage)
	if staged:
		boot_progress.text = "Готовим отрисовку…  6/7"
		await _boot_frame()
	stage = Telemetry.span_start()
	# Navigation sees all original individual AABBs. Only visual ownership changes.
	measured = Time.get_ticks_usec()
	StaticVisuals.bake(self, street_decor, apartment, 16.0)
	_boot_stage_done("street_batch", measured)
	Telemetry.span_end(&"scene_attach", stage)
	if staged and _boot_budgeted(): await _boot_frame()
	stage = Telemetry.span_start()
	measured = Time.get_ticks_usec()
	district.bake_scenery(self)
	_boot_stage_done("district_batch", measured)
	Telemetry.span_end(&"scene_attach", stage)
	if staged and _boot_budgeted(): await _boot_frame()
	stage = Telemetry.span_start()
	measured = Time.get_ticks_usec()
	boulevard.bake_scenery()
	if installed_original and not (DisplayServer.get_name() == "headless" and "--no-legacy-retire-0494" in OS.get_cmdline_user_args()):
		original_street_049.retire_permanent_legacy_visuals(self)
	_boot_stage_done("boulevard_batch", measured)
	Telemetry.span_end(&"scene_attach", stage)
	if staged:
		await _boot_frame()
		stage = Telemetry.span_start()
		boulevard.crowd.init_visuals(self)
		boulevard.crowd.ready = true
		boulevard.crowd.node.hide()
		Telemetry.span_end(&"npc_initialize", stage)
		boot_progress.text = "Готовим интерфейс…  7/7"
		await _boot_frame()
	for node in get_children():
		if node is GeometryInstance3D and node.has_meta("distant_decor"): distant_decor.append(node)
	handling.build(self)
	district.update(self, 480, "")
	marker = block(self, Vector3.ZERO, Vector3(0.62, 0.03, 0.62), "ffcf42", true)
	marker.hide()
	add_child(http)
	http.timeout = 4
	http.body_size_limit = NetworkSession.MAX_BODY_BYTES
	http.request_completed.connect(reply)
	add_child(ui)
	interface_theme = Interface.build()
	var theme := interface_theme
	ui.add_child(menu_frame)
	menu_frame.theme = theme
	menu_frame.add_child(menu_scroll)
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.add_child(menu)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.theme = theme
	menu.add_theme_constant_override("separation", 10)
	for box in [bar, actions, message, quick, extra, hud_right, toast]:
		ui.add_child(box)
		box.theme = theme
	get_tree().quit_on_go_back = false
	bar.position = Vector2(22, 18)
	var hud_card := PanelContainer.new()
	hud_card.add_theme_stylebox_override("panel", Interface.card(Color("#132731ED"), 17, 7))
	bar.add_child(hud_card)
	var hud_values := VBoxContainer.new()
	hud_card.add_child(hud_values)
	hud_values.add_theme_constant_override("separation", 0)
	for value in [status, calendar]:
		hud_values.add_child(value)
		value.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_theme_font_size_override("font_size", 20)
	status.add_theme_color_override("font_color", Interface.GOLD)
	calendar.add_theme_font_size_override("font_size", 14)
	calendar.add_theme_color_override("font_color", Interface.DIM)
	speed.custom_minimum_size = Vector2(118, 48)
	speed.pressed.connect( func(): command("normal" if voted else "fast"))
	hud_right.add_child(speed)
	button(hud_right, "Меню", toggle_extra)
	button(extra, "Обучение", guide)
	button(extra, "Жильё", listings)
	button(extra, "К персонажу", center_player)
	button(extra, "Уведомления", open_notifications)
	button(extra, "Внешность", wardrobe)
	button(extra, "Приблизить", zoom.bind(-2))
	button(extra, "Отдалить", zoom.bind(2))
	button(extra, "В главное меню", exit_world)
	extra.hide()
	hud_right.hide()
	quick.hide()
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	message.position = Vector2(22, 78)
	toast.position = Vector2(22, 128)
	toast.hide()
	bar.visibility_changed.connect( func():
		hud_right.visible = bar.visible
		quick.visible = bar.visible
		if not bar.visible:
			extra.hide()
			actions.hide()
			toast.hide())
	profile.load("user://local.cfg")
	reduced_motion = profile.get_value("ui", "reduced_motion", false) == true
	var saved_scale = profile.get_value("ui", "text_scale", 100)
	if typeof(saved_scale) == TYPE_INT and saved_scale in [100, 110, 120]: text_scale = saved_scale
	interface_theme.default_font_size = roundi(17 * text_scale / 100.0)
	sensitivity = profile.get_value("settings", "sensitivity", 1.0)
	tutorial = profile.get_value("settings", "tutorial", true)
	graphics_settings.read(profile)
	graphics_settings.changed.connect(apply_graphics)
	apply_graphics()
	camera.size = profile.get_value("settings", "zoom", 15.0)

	title.text = "Городская хроника"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color("ffe3af"))
	menu.add_child(title)
	for id in ["main", "network", "solo", "host", "join", "web", "options", "controls", "interface", "about", "graphics", "backups", "updates"]:
		var box = VBoxContainer.new()
		box.add_theme_constant_override("separation", 9)
		menu.add_child(box)
		pages[id] = box
	var home = pages.main
	var intro = note(home, "СИМУЛЯТОР ЖИЗНИ    /    " + updater.VERSION)
	intro.add_theme_color_override("font_color", Interface.MINT)
	home.add_theme_constant_override("separation", 8)
	play_btn = button(home, "", play_current_world)
	var play = play_btn
	play.add_theme_stylebox_override("normal", Interface.card(Interface.GOLD))
	play.add_theme_stylebox_override("hover", Interface.card(Interface.GOLD.lightened(0.15)))
	play.add_theme_stylebox_override("pressed", Interface.card(Interface.GOLD.darkened(0.12)))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		play.add_theme_color_override(key, Interface.INK)
	button(home, "Одиночная игра и копии", screen.bind("solo"))
	button(home, "Мультиплеер", screen.bind("network"))
	button(home, "Настройки", screen.bind("options"))
	button(home, "Тест графики нового поколения", func(): get_tree().change_scene_to_file("res://benchmark/benchmark_481.tscn"))
	update_btn = button(home, "Проверить обновления", screen.bind("updates"))
	button(home, "Об игре", screen.bind("about"))
	if not OS.has_feature("android"):
		button(home, "Выйти", get_tree().quit)
	pages.updates.add_child(updater)
	button(pages.updates, "Назад", back)
	var net = pages.network
	note(net, "Сетевая игра  /  до пяти игроков")
	button(net, "Создать игру по Wi-Fi", screen.bind("host"))
	button(net, "Подключиться по Wi-Fi", screen.bind("join"))
	button(net, "Интернет • тестовый режим", screen.bind("web"))
	address.text = profile.get_value("net", "address", "")
	address.placeholder_text = "Адрес с телефона хозяина"
	invite.placeholder_text = "Код приглашения"
	nickname.placeholder_text = "Имя персонажа"
	nickname.max_length = 18
	nickname.text = profile.get_value("net", "name", "")
	for v in ["Терракота", "Бирюза", "Сирень"]: look.add_item(v)
	for v in preload("res://price_config.gd").load_prices().start: capital.add_item("На старте • %d ₽" % v, int(v))
	relay.placeholder_text = "Сервер связи • wss://"
	relay.text = profile.get_value("net", "relay", "")
	for f in [nickname, look, capital, invite, relay, address]:
		f.custom_minimum_size.y = 46
		pages.solo.add_child(f)
	note(pages.solo, "Ваш квартал • без подключений")
	solo_btn = button(pages.solo, "", open_world.bind(false))
	button(pages.solo, "Резервные копии", screen.bind("backups"))
	note(pages.host, "Ваш квартал • общая сеть Wi-Fi")
	button(pages.host, "Открыть квартал для друзей", open_world)
	note(pages.join, "В гостях • общая сеть Wi-Fi")
	button(pages.join, "Подключиться", login)
	note(pages.web, "Нужен отдельный сервер связи")
	button(pages.web, "Создать интернет-игру", internet.bind(true))
	button(pages.web, "Войти по коду", internet.bind(false))
	var options = pages.options
	button(options, "Графика", screen.bind("graphics"))
	button(options, "Производительность", open_performance)
	button(options, "Управление", screen.bind("controls"))
	button(options, "Интерфейс", screen.bind("interface"))
	button(options, "Подключение и сеть", screen.bind("network"))
	button(options, "Об игре", screen.bind("about"))
	var motion := CheckButton.new()
	motion.text = "Уменьшить анимацию интерфейса"
	motion.custom_minimum_size.y = 48
	motion.set_pressed_no_signal(reduced_motion)
	motion.toggled.connect(setting.bind("reduced_motion"))
	pages.interface.add_child(motion)
	note(pages.interface, "Отключает переходы меню и смартфона. Не меняет скорость игры.")
	var text_size := OptionButton.new()
	for choice in [100, 110, 120]: text_size.add_item("%d%%" % choice, choice)
	text_size.select(text_size.get_item_index(text_scale))
	text_size.custom_minimum_size.y = 48
	note(pages.interface, "Размер основного текста")
	pages.interface.add_child(text_size)
	text_size.item_selected.connect(func(i): setting(text_size.get_item_id(i), "text_scale"))
	button(pages.interface, "По умолчанию", func():
		motion.button_pressed = false
		text_size.select(0)
		setting(100, "text_scale"))
	note(pages.about, "Городская хроника
Версия %s (код %d)
Симулятор жизни в городе" % [updater.VERSION, updater.CODE])
	note(pages.about, "Сохранения и резервные копии хранятся на устройстве.")
	button(pages.about, "Проверить обновления", screen.bind("updates"))
	var controls = pages.controls
	note(controls, "Касание — идти. Смахивание — повернуть камеру. Два пальца — приблизить.")
	var tutorial_toggle := CheckButton.new()
	tutorial_toggle.text = "Обучение при входе"
	tutorial_toggle.custom_minimum_size.y = 50
	tutorial_toggle.button_pressed = tutorial
	tutorial_toggle.toggled.connect(setting.bind("tutorial"))
	controls.add_child(tutorial_toggle)
	for entry in [["sensitivity", "Чувствительность камеры", 0.4, 2.0, 0.1, sensitivity], ["zoom", "Начальный масштаб камеры", 10, 24, 1, camera.size]]:
		note(controls, entry[1])
		var slider = HSlider.new()
		slider.min_value = entry[2]
		slider.max_value = entry[3]
		slider.step = entry[4]
		slider.value = entry[5]
		slider.custom_minimum_size.y = 40
		slider.value_changed.connect(setting.bind(entry[0]))
		controls.add_child(slider)
	for id in ["network", "solo", "host", "join", "web", "options", "controls", "interface", "about"]:
		button(pages[id], "Назад", back)
	ui.add_child(info)
	info.position = Vector2(22, 128)
	info.theme = theme
	info.hide()
	ui.add_child(connection_bar)
	connection_bar.theme = theme
	connection_bar.add_child(connection_label)
	connection_label.add_theme_font_size_override("font_size", 16)
	connection_bar.add_child(cancel_connection)
	cancel_connection.text = "В меню"
	cancel_connection.custom_minimum_size.y = 44
	cancel_connection.pressed.connect(leave_connection)
	connection_bar.hide()
	menu.add_child(Label.new())
	bar.hide()
	message.hide()
	setup_life(theme)
	get_viewport().size_changed.connect(position_hud)
	for widget in [bar, hud_right, quick, tools_bar, panel, extra, actions, upcoming]:
		widget.minimum_size_changed.connect(queue_interface_layout)
		widget.resized.connect(queue_interface_layout)
	for widget in [bar, panel, actions]:
		widget.visibility_changed.connect(queue_interface_layout)
	position_hud()
	actions.hide()
	screen("main")

func note(parent, txt):
	var label = Label.new()
	label.text = txt
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	label.add_theme_color_override("font_color", Color("b8ded3"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func setting(value, key):
	profile.set_value("ui" if key in ["reduced_motion", "text_scale"] else "settings", key, value)
	profile.save("user://local.cfg")
	match key:
		"reduced_motion": reduced_motion = value
		"text_scale":
			text_scale = value
			interface_theme.default_font_size = roundi(17 * text_scale / 100.0)
			queue_interface_layout()
		"tutorial": tutorial = value
		"sensitivity": sensitivity = value
		"zoom": camera.size = value

func play_current_world():
	if FileAccess.file_exists("user://quarter.json"): open_world(false)
	else: screen("solo")

func refresh_save_buttons():
	var existing := FileAccess.file_exists("user://quarter.json")
	play_btn.text = "Продолжить игру" if existing else "Создать первый мир"
	solo_btn.text = "Продолжить" if existing else "Начать игру"

func screen(id):
	if id in ["main", "solo"]: refresh_save_buttons()
	if id == "graphics" and pages.graphics.get_child_count() == 0:
		var graphics_menu = preload("res://graphics_menu.gd").new()
		pages.graphics.add_child(graphics_menu)
		graphics_menu.build(graphics_settings)
		button(pages.graphics, "Назад", back)
	page = id
	menu_scroll.set_deferred("scroll_vertical", 0)
	if menu_animation and menu_animation.is_valid(): menu_animation.kill()
	menu.modulate.a = 1.0 if reduced_motion else 0.75
	if not reduced_motion:
		menu_animation = create_tween()
		menu_animation.tween_property(menu, "modulate:a", 1.0, 0.14)
	title.text = "Городская\nхроника" if id == "main" else page_names.get(id, "Меню")
	title.add_theme_font_size_override("font_size", 43 if id == "main" else 30)
	title.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	menu.get_child(-1).text = ""
	for k in pages: pages[k].visible = k == id
	if id == "backups": list_backups()
	if id in ["solo", "host", "join", "web"]:
		var index = 1
		for f in [nickname, look, capital, address, relay, invite]:
			if f.get_parent() != pages[id]: f.reparent(pages[id], false)
			pages[id].move_child(f, index)
			index += 1
			f.visible = not (id in ["solo", "host"] and FileAccess.file_exists("user://quarter.json"))
			if f == address: f.visible = id == "join"
			if f == relay: f.visible = id == "web"
			if f == invite: f.visible = id in ["join", "web"]

func back():
	if is_instance_valid(Telemetry.active) and Telemetry.active.close_settings(): return
	var history = ui.get_node_or_null("ActivityHistory")
	if history and history.visible:
		history.hide()
		return
	if session.active() and (session.attempts > 0 or me.is_empty()):
		leave_connection()
		return
	if is_instance_valid(conversation) and conversation.visible:
		conversation.hide()
		return
	if is_instance_valid(mobile) and mobile.visible:
		mobile.shell.back()
		return
	if is_instance_valid(home_view) and home_view.cancel_local_task(): return
	if running:
		if me.is_empty(): get_tree().reload_current_scene.call_deferred()
		else: exit_world()
	elif page != "main":
		screen("network" if page in ["host", "join", "web"] else ("solo" if page == "backups" else ("options" if page in ["graphics", "interface", "controls"] else "main")))
	else: get_tree().quit()

func exit_world():
	if ui.has_node("ExitWorld"): return
	var box = ConfirmationDialog.new()
	box.name = "ExitWorld"
	box.title = "Главное меню"
	ui.add_child(box)
	box.dialog_text = "Сохранить мир и выйти в меню?\nГости будут отключены." if host_server else "Выйти в главное меню?"
	if is_instance_valid(home_view):
		if host_server:
			box.dialog_text = "Сохранить игру и выйти в главное меню?\nПерсонаж останется в квартире."
			if host_server.online.size() > 1: box.dialog_text += "\nГости будут отключены."
		if home_view.item != "" or home_view.run_start != null:
			box.dialog_text += "\nНеподтверждённое размещение не сохранится."
	box.ok_button_text = "В меню"
	box.cancel_button_text = "Остаться"
	box.confirmed.connect( func():
		if host_server and is_instance_valid(home_view) and not queue.is_empty():
			home_view.note.text = "Дождитесь завершения действия и нажмите «Меню» снова"
			return
		if host_server and not host_server.primary_uncertain and not host_server.save():
			message.text = "Не удалось сохранить мир"
			if is_instance_valid(home_view): home_view.note.text = message.text
			return
		if link: link.socket.close()
		if host_server: host_server.listener.stop()
		get_tree().reload_current_scene.call_deferred())
	box.visibility_changed.connect( func():
		if not box.visible: box.queue_free())
	box.popup_centered(Vector2i(540, 224))

func internet(create):
	if running: return
	var url = relay.text.strip_edges()
	if url.is_empty():
		failure("Сервер связи пока не подключён")
		return
	if not create and invite.text.strip_edges().length() != 12:
		failure("Введите код из 12 символов")
		return
	link = RelayLink.new()
	var room = invite.text.strip_edges().to_lower()
	link.start(url, room)
	if link.error and (create or not link.disconnected):
		failure(link.error)
		link = null
		return
	profile.set_value("net", "relay", url)
	if create:
		relay_host = true
		open_world()
		if not running:
			relay_host = false
			link = null
			return
		info.text = "Подключение к серверу связи…"
	else:
		var key = profile.get_value("guests", url.sha256_text(), "")
		if key == "": key = Crypto.new().generate_random_bytes(24).hex_encode()
		profile.set_value("guests", url.sha256_text(), key)
		profile.save("user://local.cfg")
		pending = {"key": key, "name": nickname.text, "start": capital.get_selected_id(), "look": look.selected}
		session.begin("relay", url, room)
		running = true
		delay = 0

func open_world(lan = true):
	if running or not boot_ready: return
	var key = profile.get_value("local", "owner", "")
	if key == "":
		key = Crypto.new().generate_random_bytes(24).hex_encode()
		profile.set_value("local", "owner", key)
	profile.set_value("net", "name", nickname.text)
	profile.save("user://local.cfg")
	host_server = preload("res://host.gd").new(roads)
	host_server.async_location_commands = not lan and not relay_host and link == null
	Telemetry.marker(&"load_world")
	Telemetry.phase("loading",0.8)
	var load_started := Telemetry.span_start()
	var error = host_server.start(key, lan and link == null)
	Telemetry.span_end(&"world_load",load_started)
	if error:
		host_server = null
		if error.contains("сохранен") or error.contains("Файл мира") or error.contains("прежнего мира"):
			screen("backups")
		failure(error)
		return
	var addresses = []
	for ip in IP.get_local_addresses():
		if ip.contains(":"): continue
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			addresses.append(ip)
	info.text = "Для друга   •   " + (", ".join(addresses) if addresses else "IPv4 из настроек Wi-Fi") + "   •   Код " + host_server.code
	info.visible = lan or link != null
	info_until = Time.get_ticks_msec() + 16000
	pending = {"key": key, "name": nickname.text, "start": float(capital.get_selected_id()), "look": float(look.selected)}
	running = true
	if original_entry_gate_049.requested() and original_street_049.active:pending.npc_view_047=true
	show_world(host_server.request(pending))

func _notification(what):
	if boot_ready and what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]: clear_world_touch()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and boot_ready: back()
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and host_server:
		host_server.save()

func login():
	if running: return
	var host = address.text.strip_edges()
	if host == "":
		failure("Введите адрес хозяина")
		return
	if not host.contains(":"): host += ":8787"
	invite.text = invite.text.strip_edges().to_lower()
	if not profile.has_section_key("keys", host):
		profile.set_value("keys", host, Crypto.new().generate_random_bytes(24).hex_encode())
	profile.set_value("net", "address", host)
	profile.set_value("net", "name", nickname.text)
	profile.save("user://local.cfg")
	pending = {"key": profile.get_value("keys", host), "name": nickname.text, "invite": invite.text.strip_edges(), "start": capital.get_selected_id(), "look": look.selected}
	Telemetry.marker(&"network")
	Telemetry.phase("loading",0.8)
	session.begin("lan", host)
	running = true
	delay = 0

var cottages = preload("res://cottages.gd").new()
var home_view
func sync_apartment():
	var perf_started := Telemetry.span_start()
	_sync_apartment_profiled()
	Telemetry.span_end(&"transition", perf_started)

func _sync_apartment_profiled():
	var inside = not me.is_empty() and me.place == "home" and me.room > 0 and running
	if is_instance_valid(home_view):
		if inside and home_view.n == me.room: return
		if not inside and running:original_entry_gate_049.begin(self,"transition")
		var remove_started := Telemetry.span_start()
		home_view.hide()
		home_view.queue_free()
		Telemetry.span_end(&"despawn",remove_started)
		home_view = null
	if inside and not moving() and queue.is_empty():
		var spawn_started := Telemetry.span_start()
		home_view = preload("res://apartment.gd").new()
		ui.add_child(home_view)
		home_view.start(self)
		Telemetry.span_end(&"spawn",spawn_started)
		press = null
		touch_points.clear()
		gesture = false

func _process(dt):
	if not boot_ready: return
	if is_processing(): sync_apartment()
	if graphics_settings.values.adaptive and running and not is_instance_valid(home_view):
		var timing := Telemetry.adaptive_timing()
		var cpu: Variant = timing.get("process_ms")
		for key in ["render_cpu_ms", "physics_ms"]:
			var value: Variant = timing.get(key)
			if value != null: cpu = maxf(float(cpu) if cpu != null else 0.0,float(value))
		var target := render_scale.observe_metrics(dt if not timing.is_empty() else 0.0, timing.get("render_gpu_ms"), cpu, timing.get("thermal_status"), timing.get("low_memory") == true)
		if not is_equal_approx(get_viewport().scaling_3d_scale, target):
			get_viewport().scaling_3d_scale = target
	var actor = people.get(me.get("id", -1))
	if actor and tracking:
		var pos = actor.position
		var target = Vector3(pos.x, roads.floor_y(pos.z, pos.x) - 0.1, pos.z)
		if absf(pos.x) < 9 and pos.z < 4 and pos.z >= -5: target = Vector3(pos.x * 0.8, 0.7, pos.z * 0.72)
		elif pos.z < -5: target.y = 1.05
		elif pos.z > 12: target.z += 1.1
		focus = focus.lerp(target, 1.0 - exp( - dt * 6))
	if original_entry_gate_049.requested() and original_street_049.active:
		if running and not me.is_empty() and not is_instance_valid(home_view) and original_entry_last_focus!=Vector3.INF and original_entry_last_focus.distance_squared_to(focus)>=324.0:
			original_entry_gate_049.begin(self,"transition")
		original_entry_last_focus=focus if running else Vector3.INF
	boulevard.tick(dt, focus, actor, me.get("place", ""))
	original_entry_gate_049.observe(self)
	landscape.update()
	if not running or me.get("place", "") != "cafe":
		if is_instance_valid(coffee_employee.actor): coffee_employee.clear()
	else:
		coffee_employee.tick(dt)
	if not running:
		if updater.manual.visible:
			update_btn.text = "Обновление доступно  ›"
			if not update_seen:
				update_seen = true
				activity_feed.push("Обновление", "Доступна новая версия игры")
		elif updater.busy: update_btn.text = updater.action.text
		else: update_btn.text = "Проверить обновления"
		var spin = 0.34 + 0.14 * sin(Time.get_ticks_msec() * 0.00012)
		camera.position = Vector3(4 + sin(spin) * 20, 8.8, cos(spin) * 20)
		camera.look_at(Vector3(1, 2.15, 1.7))
		if original_street_049.active:original_street_049.skyline_lod.update(camera.global_position)
		return
	var angle = maxf(pitch, 0.54 if me.get("place", "") in ["home", "cafe", "bank", "market", "clinic", "bakery"] else 0.12)
	var orbit = Vector3(sin(yaw) * cos(angle), sin(angle), cos(yaw) * cos(angle))
	camera.position = focus + orbit * camera.size * 1.13
	camera.look_at(focus)
	if original_street_049.active:original_street_049.skyline_lod.update(camera.global_position)
	landscape.clear_view(focus, camera.position)
	cottages.visibility(focus, camera.position)
	if actor:
		var label = actor.get_child(-1)
		if label is Label3D:
			label.visible = camera.size > 7.5
			label.pixel_size = minf(0.005, camera.size * 0.0004)
	if message.text != notice_text:
		notice_text = message.text
		notice_time = 3.2
	notice_time -= dt
	message.visible = notice_time > 0 and not me.is_empty() and not (is_instance_valid(conversation) and conversation.visible)
	if info.visible and Time.get_ticks_msec() > info_until and not extra.visible: info.hide()
	walk(dt)
	if actor:
		var prop_pose: bool = handling.carrying or handling.timer > 0 or (not queue.is_empty() and queue[0] in ["take_cup", "place_cup"] and not moving())
		var pose: String = str(actor.get_meta("pose", ""))
		var action: String = domestic.action
		if moving(): pose = ""
		if domestic.action not in ["", "talk", "shift"]: pose = "domestic"
		if prop_pose: pose = "prop"
		if pose == "" and action == "" and phone_gesture_active():
			pose = "domestic"
			action = "phone"
		actor.set_meta("character_pose", pose if pose in ["domestic", "prop", "sit", "sleep"] else "")
		actor.set_meta("character_action", action)
		actor.set_meta("character_talk", domestic.action in ["talk", "shift"] or (is_instance_valid(conversation) and conversation.visible))
	street_prompt(actor)
	var motion_started := Telemetry.span_start()
	domestic.animate(self, actor, dt)
	handling.tick(self, actor, dt)
	Telemetry.span_end(&"animation",motion_started)
	if actor:
		for id in district.roofs:
			var x = City.PLACES[id][1].x
			var inside = actor.position.z >= -5.3 and actor.position.z < 1.85 and absf(actor.position.x - x) < 4.5
			var cover = AABB(Vector3(x - 4.3, 2.92, -5.7 if id == "home" else -5.3), Vector3(8.6, 12.7 if id == "home" else 0.5, 7.6 if id == "home" else 6.8))
			var obstructed = not cover.has_point(focus) and cover.intersects_segment(focus, camera.position)
			if original_street_049.active and id == "cafe":
				district.roofs[id].visible = true
				original_street_049.cafe_cutaway(inside or obstructed)
			elif original_street_049.active and id == "home":
				# A full original facade must not pop out of view outdoors.
				district.roofs[id].visible = not inside
			else:
				district.roofs[id].visible = not inside and not obstructed
		for id in boulevard.fronts:
			var inside_shop:bool=actor.position.z > 14.1 and actor.position.z < 21.2 and absf(actor.position.x - City.PLACES[id][1].x) < 4.4
			if inside_shop:boulevard.fronts[id].hide()
			if original_street_049.active:
				original_street_049.commercial_cutaway(id,inside_shop or me.get("place","")==id)
	if actor and not me.is_empty():
		var transit_started := Telemetry.span_start()
		transit(actor)
		Telemetry.span_end(&"transport",transit_started)
	if host_server: host_server.tick(dt)
	update_connection_status()
	if session.active() and not session.ready(Time.get_ticks_msec()): return
	if session.mode == "relay" and not link:
		link = RelayLink.new()
		link.start(session.endpoint, session.room)
	if link:
		var poll_started := Telemetry.span_start()
		link.poll(self)
		Telemetry.span_end(&"network",poll_started)
		if link.error:
			var reason = link.error
			var disconnected = link.disconnected
			link.socket.close()
			link = null
			if host_server:
				info.text = reason + " • Игра продолжается локально"
			else:
				if disconnected: network_retry("Связь с комнатой прервана")
				else: show_world({"error": reason})
				return
		elif not host_server and ( not link.ready or link.waiting): return
	delay -= dt
	if delay > 0 or http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED: return
	pending.npc_view_047 = true
	if is_instance_valid(mobile) and mobile.visible: pending.npc_contacts_047 = true
	else: pending.erase("npc_contacts_047")
	if is_instance_valid(mobile) and mobile.visible and mobile.wants_company_snapshot(): pending.company_0463 = true
	else: pending.erase("company_0463")
	if not queue.is_empty() and not queue[0] in ["take_cup", "place_cup"] and not pending.has("seq") and not moving() and ((queue[0] != "ride" and not queue[0].begins_with("taxi:")) or ride_from == "arrived"):
		pending.seq = int(me.seq) + 1
		pending.action = queue[0]
		if pending.action == "coffee_counter": pending.action = "go:-22:-6"
		elif pending.action == "coffee_table": pending.action = "go:-16:-2"
	delay = 0.7
	if host_server:
		var response: Dictionary = host_server.request(pending)
		if response.get("save_pending", false):
			delay = minf(delay, 0.08)
			# Keep the last confirmed UI state; retry the unchanged pending command.
			return
		show_world(response)
		if not host_server.save_error.is_empty(): message.text = host_server.save_error
		return
	if session.mode == "relay":
		if link and link.send(pending): session.sent(Time.get_ticks_msec())
		else: network_retry("Нет связи с комнатой")
		return
	if session.mode == "lan":
		if http.request("http://" + session.endpoint, [], HTTPClient.METHOD_POST, JSON.stringify(pending)) == OK:
			session.sent(Time.get_ticks_msec())
		else: network_retry("Нет связи с хозяином")

func leave_connection():
	session.stop()
	running = false
	http.cancel_request()
	if link:
		link.socket.close()
		link = null
	connection_bar.hide()
	get_tree().reload_current_scene.call_deferred()

func update_connection_status():
	var visible_status = session.active() or (host_server and (host_server.listener.is_listening() or relay_host))
	connection_bar.visible = visible_status
	if not visible_status: return
	cancel_connection.visible = session.active() and (me.is_empty() or session.attempts > 0)
	var status_text: String
	if session.attempts > 0:
		var seconds = maxi(1, ceili((session.retry_at - Time.get_ticks_msec()) / 1000.0))
		status_text = "%s · повтор через %d с" % [session.reason, seconds] if not session.ready(Time.get_ticks_msec()) else "Восстанавливаем связь…"
	elif session.active() and me.is_empty():
		status_text = "Подключение…"
	elif relay_host and not link:
		status_text = "Ретранслятор отключён · локальная игра"
	else:
		var count = latest.get("players", []).size()
		status_text = "Игроков: %d/5" % count
		if session.latency_ms >= 0: status_text += " · %d мс" % session.latency_ms
	if connection_label.text != status_text:
		connection_label.text = status_text
		connection_bar.reset_size()
	var safe := Interface.safe_region(get_viewport())
	connection_bar.position = Vector2(safe.position.x + maxf(10, (safe.size.x - connection_bar.size.x) * 0.5), safe.position.y + 76)

func network_retry(status_text):
	if not session.active(): return
	activity_feed.push("Сеть", status_text)
	session.retry(Time.get_ticks_msec(), status_text)
	delay = 0.0
	update_connection_status()

func failure(s):
	activity_feed.push("Ошибка", str(s))
	if me.is_empty():
		menu.get_child(-1).text = s
		running = false
	else: message.text = s

func reply(result, code, _headers, body):
	if not running or session.mode != "lan": return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		network_retry("Нет ответа хозяина")
		return
	receive_network(JSON.parse_string(body.get_string_from_utf8()))

func receive_network(data):
	if not running or not session.active(): return
	if data is Dictionary and data.get("error") is String:
		show_world(data)
		return
	if me.is_empty() and not pending.has("seq") and data is Dictionary and data.get("join_pending") == true and data.get("me") == null:
		network_retry("Хозяин сохраняет мир")
		return
	if not NetworkSession.valid_snapshot(data):
		network_retry("Неверный ответ хозяина")
		return
	if not me.is_empty() and data.me.id != me.id:
		show_world({"error": "Ответ пришёл из другого мира. Проверьте приглашение"})
		return
	var epoch = data.get("world_epoch", "")
	if pending.has("world_epoch") and epoch != pending.world_epoch:
		show_world({"error": "Мир изменился. Подключитесь заново с новым приглашением."})
		return
	if preload("res://world_save.gd").guid(epoch): pending.world_epoch = epoch
	session.accept(Time.get_ticks_msec())
	pending.resume = true
	show_world(data)

var company_transfer_notice := ""

func notify_company_transfer(d: Dictionary, acknowledgement: String) -> void:
	if not is_instance_valid(mobile) or not pending.has("seq"): return
	var action := str(pending.get("action",""))
	if not action.begins_with("business3:transfer:"): return
	var seq := int(pending.seq)
	var state := "unknown"
	var detail := "Не удалось подтвердить перевод. Проверьте историю перед повтором."
	if acknowledgement == "rejected":
		state = "declined"
		detail = "Перевод не выполнен: не удалось сохранить мир. Остатки не изменились."
	elif acknowledgement == "confirmed":
		var result = d.get("company_transfer_0465", {})
		if result is Dictionary and result.get("seq") == seq and result.get("action") == action and result.get("state") in ["success", "declined"]:
			state = result.state
			detail = str(result.get("detail",detail))
	company_transfer_notice = detail
	mobile.note_company_transfer_result(action,seq,state,detail)

func show_world(d):
	if is_instance_valid(mail_banner): mail_banner.hide()
	if d.has("error"):
		original_entry_gate_049.finish("cancelled")
		var transfer_awaiting := str(pending.get("action","")).begins_with("business3:transfer:")
		notify_company_transfer(d,"error")
		if host_server and host_server.primary_uncertain:
			if link: link.socket.close()
			host_server.listener.stop()
			host_server = null
			link = null
		if session.active():
			session.stop()
			connection_bar.hide()
			http.cancel_request()
			if link:
				link.socket.close()
				link = null
			pending.clear()
		if not me.is_empty():
			menu_frame.show()
			menu.show()
			tools_bar.hide()
			upcoming.hide()
			panel.hide()
			bar.hide()
			actions.hide()
			message.hide()
			boulevard.north_drop = ""
			boulevard.cab = null
			if is_instance_valid(mobile): mobile.hide()
			if is_instance_valid(conversation): conversation.hide()
			riding = null
			ride_from = ""
			me = {}
			visit_target = 0
			street_btn.hide()
			queue.clear()
			world_presentation.clear()
		var reason := str(d.error)
		if transfer_awaiting and not company_transfer_notice.is_empty(): reason += "\n" + company_transfer_notice
		failure(reason)
		return
	if me.is_empty():original_entry_gate_049.begin(self,"loading")
	menu.hide()
	menu_frame.hide()
	bar.show()
	latest = d
	world_snapshot_revision += 1
	if d.has("labor_market"): pending.erase("labor_market")
	cottages.sync(self)
	if me.is_empty() or me.get("place") != d.me.get("place") or me.get("room") != d.me.get("room"):
		Telemetry.marker(&"switch_location")
		if not me.is_empty(): Telemetry.phase("transition",0.45)
	me = d.me
	cafe_public_anna.visible = bool(d.get("cafe_public_anna_0464", true))
	coffee_employee.sync(self, me.get("place", ""), d.get("business_worker_0463", {}), graphics_settings)
	mail_notification()
	Life.prepare(me)
	portrait.configure(me, palette, int(latest.get("minutes", 0)))
	update_character_details(me)
	var seq := int(me.get("seq", -1))
	if seq != previous_notice_seq and not str(me.get("msg", "")).is_empty():
		activity_feed.push("Квартал", str(me.msg))
	previous_notice_seq = seq
	tools_bar.show()
	upcoming.show()
	var acknowledgement = NetworkSession.acknowledgement(pending, d)
	if not acknowledgement.is_empty(): notify_company_transfer(d,acknowledgement)
	if acknowledgement == "gap":
		queue.clear()
		pending.erase("seq")
		pending.erase("action")
		me.msg = "Мир загружен из более ранней копии. Очередь действий отменена."
	elif acknowledgement == "rejected":
		queue.pop_front()
		pending.erase("seq")
		pending.erase("action")
	elif acknowledgement == "confirmed":
		if pending.action == "shift" and me.shift and people.has(me.id): handling.reset(people[me.id])
		domestic.begin(self, pending.action)
		if pending.action.begins_with("taxi:"):
			boulevard.north_drop = ""
			boulevard.cab = null
			if me.msg.begins_with("Такси прибыло"): queue.insert(1, pending.action.get_slice(":", 1))
			riding = null
			ride_from = ""
		if pending.action.begins_with("business3:pickup:") and str(me.msg) != "Заказ принят у стойки":
			if people.has(me.id): handling.reset(people[me.id])
			queue.resize(1)
		if pending.action == "ride":
			ride_from = ""
			riding = null
		queue.pop_front()
		pending.erase("seq")
		pending.erase("action")
	voted = d.get("voted", false)
	speed.visible = d.has("votes")
	speed.text = "×3 → ×1" if d.get("fast", false) else ("Отозвать" if voted else "За ×3") + " %d/%d" % [d.get("votes", 0), d.players.size()]
	var m = int(d.minutes)
	panel.position.x = 22
	if me.room and me.place == "home": district.sign_label.text = "КВАРТИРА  •  %d" % me.room
	else: district.sign_label.text = "ДОМ  •  7"
	district.update(self, m, me.place)
	var finish = int(me.finish)
	apartment[0].material_override.albedo_color = Color(Housing.BOARDS[finish])
	for wall in apartment.slice(1): wall.material_override.albedo_color = Color(Housing.PAINT[finish])
	district.rug.material_override.albedo_color = Color(Housing.PAINT[finish]).darkened(0.32)
	if me.room and me.place == "home": district.sign_label.text = Housing.unit(me.room)
	calendar.text = "День %d • %s • %s" % [m / 1440 + 1, ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"][m / 1440 % 7], district.weather]
	for k in bars:
		var score = 100 - me[k] if k == "hunger" else me[k]
		bars[k].value = score
		bars[k].modulate = Color("ff9775") if score < 30 else Color.WHITE
	update_queue()
	status.text = "%d ₽   ·   %02d:%02d" % [me.cash, m / 60 % 24, m % 60]
	if d.players.size() == 1: speed.text = "Обычное ×1" if d.get("fast", false) else "Ускорить ×3"
	action_btn.tooltip_text = Housing.address(me.porch) if me.place == "porch" else (("Дом" if me.room >= 30 else "Квартира") if me.place == "home" and me.room else City.PLACES.get(me.place, ["Улица"])[0])
	message.text = me.msg
	var present_players := {}
	var marker_needed := false
	for p in d.players:
		present_players[p.id]=true
		var years := CharacterAppearance.years(p, m)
		var appearance := character_key(p, m)
		var prev = people.get(p.id)
		if not prev or prev.get_meta("appearance") != appearance:
			var replacement := person(p.name, p.get("look"), p.get("style"), years, str(p.get("work_uniform", ""))) as Node3D
			if prev:
				# A visual refresh is not a move. Preserve live route and position.
				replacement.position = prev.position
				replacement.rotation = prev.rotation
				for key in prev.get_meta_list():
					if key != "appearance": replacement.set_meta(key, prev.get_meta(key))
				var previous_rig = prev.get_node_or_null("CharacterVisual")
				var new_rig = replacement.get_node_or_null("CharacterVisual")
				if previous_rig and new_rig and previous_rig.clip in ["walk", "run"] and previous_rig.animation:
					var length: float = previous_rig.animation.current_animation_length
					if length > 0.0: new_rig.explicit_phase = previous_rig.animation.current_animation_position / length
				prev.queue_free()
			people[p.id] = replacement
			replacement.set_meta("appearance", appearance)
		var actor = people[p.id]
		var desired_visible:bool = not (p.place == "home" and p.room and (p.room != me.room or me.place != "home"))
		if p.id==me.id and riding:desired_visible=false
		if actor.visible != desired_visible: actor.visible=desired_visible
		var goal = world_presentation.target(roads,p)
		var old_position:Vector3=actor.position
		var had_goal:bool=actor.has_meta("goal")
		if not actor.has_meta("goal"):
			actor.position = roads.point(goal)
			actor.set_meta("path", [])
		elif actor.get_meta("goal") != goal and (p.msg == "Квартира освобождена" or p.msg.begins_with("Ключи получены") or p.msg.begins_with("Вход •") or (actor.get_meta("place", "") == "home" and p.place == "porch" and Housing.building(actor.get_meta("last_room", p.room)) == p.porch) or p.msg.begins_with("Такси прибыло") or (p.place in City.LINES.values() and p.msg.begins_with("Вы вышли"))):
			actor.set_meta("path", [])
			actor.position = roads.point(goal)
		elif actor.get_meta("goal") != goal:
			if actor.get_meta("pose", "") in ["sleep", "sit"]: actor.position = roads.point(actor.get_meta("goal"))
			actor.position.y = roads.floor_y(actor.position.z, actor.position.x)
			actor.rotation.x = 0
			actor.set_meta("path", roads.route(actor.position, goal))
		if p.id==me.id and original_entry_gate_049.requested() and original_street_049.active and (not had_goal or old_position.distance_squared_to(actor.position)>=144.0):
			if had_goal:original_entry_gate_049.begin(self,"transition")
			if tracking:focus=actor.position
		if p.id == me.id and actor.get_meta("place", "") != p.place and (p.place == "home" or p.place == "porch") and actor.get_meta("path").is_empty():
			tracking = true
			focus = actor.position
		actor.set_meta("place", p.place)
		actor.set_meta("last_room", p.room)
		actor.set_meta("goal", goal)
		actor.set_meta("pose", p.get("pose", ""))
		if p.id != me.id:
			actor.set_meta("character_pose", p.get("pose", "") if actor.get_meta("path").is_empty() else "")
		if p.id == me.id and riding:
			actor.hide()
			continue
		if actor.get_meta("path").is_empty() and not (p.id == me.id and domestic.action != ""): posture(actor)
		if p.id == me.id: active_ring.position = actor.position + Vector3.UP * 0.03
		if p.id == me.id and not actor.get_meta("path").is_empty():
			marker.position = roads.point(goal) + Vector3.UP * 0.02
			marker_needed=true
			message.text = "Несу кофе к столику №3" if handling.carrying else "Иду • " + me.msg
	for id in people:
		if not present_players.has(id) and people[id].visible:people[id].hide()
	if marker.visible!=marker_needed:marker.visible=marker_needed
	var sig = [me.place, me.room, me.get("porch", 0), me.shift, d.occupied, d.get("estate", {}), tutorial, me.get("savings", 0), me.stock, d.get("cafe_public_anna_0464", true), d.get("business_worker_0463", {}).get("id", 0)]
	if world_presentation.refresh_needed(sig):
		actions.hide()
		refresh(d)

func update_character_details(player: Dictionary):
	character_name.text = str(player.get("name", "Персонаж"))
	var minutes := int(latest.get("minutes", 0))
	var age_value = player.get("age", 24)
	var since = player.get("since", minutes)
	var age_data := {"age": int(age_value) if age_value is int or age_value is float else 24,
		"since": int(since) if since is int or since is float else minutes}
	var years: int = preload("res://community.gd").age(age_data, minutes)
	var room: int = player.get("room", 0)
	var home_label: String = Housing.unit(room) if room else "Нет выбранного жилья"
	var household = player.get("household", {})
	var relationship := "Не в браке"
	if household is Dictionary and not household.is_empty():
		var stage = household.get("stage", 0)
		relationship = "В браке" if (stage is int or stage is float) and stage >= 3 else "Есть партнёр"
	var employment := "Нет активной работы"
	if player.get("shift", false): employment = "Смена в кафе"
	elif player.has("contract"): employment = "Выполняет заказ"
	character_details.text = "%d лет · %d ₽
%s
%s · %s" % [years, int(player.get("cash", 0)), home_label, relationship, employment]

func open_mobile():
	if is_instance_valid(mobile) and mobile.visible: return
	Telemetry.marker(&"open_phone")
	clear_world_touch()
	actions.hide()
	extra.hide()
	panel.hide()
	mobile = preload("res://mobile.gd").new()
	mobile.launch(self)

func order_taxi(id):
	if not queue.is_empty() or moving() or not City.TAXI.has(id): return
	var x = people[me.id].position.x
	var origin = City.TAXI.square
	if id in City.NORTH or id == "gallery":
		if people[me.id].position.z < -5:
			command(id)
			return
	for curb in City.TAXI.values():
		if absf(curb - x) < absf(origin - x): origin = curb
	if origin == City.TAXI[id] and not (id in City.NORTH or id == "gallery"):
		command(id)
		message.text = "Уже рядом • идём пешком"
		return
	command("go:%d:%d" % [origin * 4, 50 if City.TAXI[id] > origin and not (id in City.NORTH or id == "gallery") else 20])
	command("taxi:" + id)

func taxi_trip(actor):
	notice_time = 2
	if ride_from == "arrived":
		actor.hide()
		return
	var id = queue[0].get_slice(":", 1)
	var end_x = City.TAXI[id]
	var start_x = actor.position.x
	if not riding:
		var dir = -1 if id in City.NORTH or id == "gallery" else signf(end_x - start_x)
		if not me.has("tx") or me.tx != start_x * 4 or dir == 0 or me.tz != (50 if dir > 0 else 20):
			queue.pop_front()
			boulevard.north_drop = ""
			boulevard.cab = null
			update_queue()
			message.text = "Заказ отменён • выберите адрес заново"
			return
		message.text = "Ожидаем такси • отмена по ×"
		if not boulevard.cab:
			var nearest = INF
			for car in boulevard.cars:
				if not car.has_meta("taxi") or car.has_meta("turn"): continue
				if not is_equal_approx(car.position.z, 9.8 if dir > 0 else 7.65): continue
				var distance = dir * (start_x - car.position.x)
				if distance >= 0 and distance < nearest:
					nearest = distance
					boulevard.cab = car
					boulevard.cab_target = start_x
		if boulevard.cab and boulevard.cab.position.x == start_x:
			riding = boulevard.cab
			if original_street_049.active: original_street_049.taxi_stop(riding)
			boulevard.cab_target = end_x
			if id in City.NORTH or id == "gallery": boulevard.north_drop = id
			tracking = true
			queue_key = ""
			update_queue()
	if riding:
		actor.hide()
		actor.position = riding.position
		active_ring.position = riding.position + Vector3.UP * 1.65
		message.text = "Такси • " + City.PLACES[id][0]
		var at_stop = absf(riding.position.x - end_x) < 0.001
		if id == "gallery": at_stop = is_equal_approx(riding.position.z, -13)
		elif id in City.NORTH: at_stop = at_stop and is_equal_approx(riding.position.z, -23)
		if at_stop:
			if original_street_049.active: original_street_049.taxi_stop(riding)
			ride_from = "arrived"
			delay = 0

func transit(actor):
	if not queue.is_empty() and queue[0].begins_with("taxi:") and not moving():
		taxi_trip(actor)
		return
	if queue.is_empty() or queue[0] != "ride" or moving(): return
	if ride_from == "arrived":
		actor.hide()
		return
	if not City.LINES.has(me.place):
		queue.pop_front()
		update_queue()
		return
	var origin = City.PLACES[me.place][1]
	var destination = City.LINES[me.place]
	var lane = 9.8 if origin.x < 0 else 7.65
	notice_time = 2
	if not riding:
		message.text = "Ждём автобус • отмена по ×"
		for car in boulevard.cars:
			if car.get_meta("wait", 0.0) > 0 and is_equal_approx(car.position.z, lane) and car.position.x == origin.x:
				riding = car
				ride_from = me.place
				tracking = true
				queue_key = ""
				update_queue()
				break
	if riding:
		actor.hide()
		actor.position = riding.position
		active_ring.position = riding.position + Vector3.UP * 2.15
		message.text = "В автобусе • " + City.PLACES[destination][0]
		if riding.position.x == City.PLACES[destination][1].x and riding.get_meta("wait") > 0:
			ride_from = "arrived"
			delay = 0

func take_bus(id):
	if queue_slots() > 4 or riding: return
	command(id)
	command("ride")

func career_coffee(step: int):
	if step not in [0, 1] or not queue.is_empty() or moving(): return
	if step == 0:
		queue.append_array(["coffee_counter", "take_cup", "career:task:0"])
	else:
		# After reconnect there may be no local cup state; replay pickup visually.
		if not handling.carrying: queue.append_array(["coffee_counter", "take_cup"])
		queue.append_array(["coffee_table", "place_cup", "career:task:1"])
	actions.hide()
	tracking = true
	update_queue()
	delay = 0

func business_shift(employer: int) -> void:
	if me.get("place","") != "cafe" or not queue.is_empty():
		message.text = "Подойдите к кафе и завершите текущие действия"
		return
	queue.append_array(["coffee_counter","take_cup","business3:pickup:%d" % employer,"coffee_table","place_cup","business3:work:%d" % employer])
	actions.hide()
	tracking = true
	update_queue()
	delay = 0

func command(a):
	visit_target = 0
	if a == "serve":
		if queue_slots() >= 6 or queue.has("serve"):
			message.text = "Сначала завершите предыдущие действия"
			return
		for step in SERVICE_STEPS:
			queue.append(step)
		actions.hide()
		tracking = true
		update_queue()
		delay = 0
		return
	if not me.is_empty() and me.place == "home" and me.room > 5 and queue.is_empty():
		var outside = City.PLACES.has(a) and a != "home" or a.begins_with("porch:") or a == "old_lobby"
		if a.begins_with("go:"):
			outside = City.place_at(Vector2(int(a.get_slice(":", 1)), int(a.get_slice(":", 2))) / 4) != "home"
		if outside: command("leave_flat")
	if a == "summit" and me.get("place", "") == "peak":
		tracking = true
		yaw = 1.18
		pitch = 0.36
		camera.size = 13
	if a == "view" and me.get("place", "") == "vista":
		tracking = true
		yaw = 0.32
		pitch = 0.31
		camera.size = 11
	actions.hide()
	if a == "north_loop":
		if moving() or not queue.is_empty() or not me.place in ["linden", "dawn"]:
			message.text = "Дождитесь завершения маршрута"
			return
		jogging = true
		var start_x = City.NORTH[me.place]
		for point in [Vector2(start_x, -13), Vector2( - start_x, -13), Vector2( - start_x, -20), Vector2(start_x, -20)]:
			var cell = roads.nearest(point)
			command("go:%d:%d" % [cell.x, cell.y])
		return
	if a == "walk_park":
		if not queue.is_empty() or moving():
			message.text = "Дождитесь завершения маршрута"
			return
		for stop in [Vector2(-6.5, 15), Vector2(-6.5, 22.5), Vector2(6.5, 22.5), Vector2(6.5, 15), Vector2(0, 15)]:
			var cell = roads.nearest(stop)
			command("go:%d:%d" % [cell.x, cell.y])
	if City.PLACES.has(a) or a.begins_with("go:"): tracking = true
	if queue_slots() < 6:
		queue.append(a)
		update_queue()
		delay = 0

func refresh(d):
	var perf_started := Telemetry.span_start()
	_refresh_profiled(d)
	Telemetry.span_end(&"ui", perf_started)

func _refresh_profiled(d):
	for b in actions.get_children():
		actions.remove_child(b)
		b.queue_free()
	if tutorial:
		setting(false, "tutorial")
		guide.call_deferred()
	if me.place in ["linden", "dawn"]:
		button(actions, "Пробежать круг • 82 м", command.bind("north_loop"))
	if me.place in City.LINES:
		button(actions, "Сесть в автобус • бесплатно", command.bind("ride"))
	if me.place in City.LINES.values():
		button(actions, "Обратный автобус", take_bus.bind("east_bus" if me.place == "east_exit" else "west_bus"))
	if me.place == "lobby":
		for n in units(0): unit_button(n, d)
	if me.place == "porch":
		var building = int(me.porch)
		for n in units(building):
			if me.room == n:
				button(actions, "Войти в дом" if n >= 30 else "Войти • этаж %d" % Housing.floor_no(n), command.bind("enter_flat"))
			elif n >= 30:
				var lot = d.estate.get(str(n), {})
				if lot.get("owner", -1) == me.id and lot.has("tiles") and not lot.has("lease") and not d.occupied.has(float(n)):
					button(actions, "Войти в дом", command.bind("estate:visit:" + str(n)))
				button(actions, Housing.unit(n), real_estate.bind(n, false))
			else:
				unit_button(n, d)
		button(actions, "Другие дома", listings)
	if me.place in City.NORTH: button(actions, "Жилые дома", listings)
	if me.place == "street":
		button(actions, "Открыть карту", show_map)
		button(actions, "На площадь", command.bind("square"))
	if City.SERVICES.has(me.place):
		var line = Label.new()
		line.text = City.PLACES[me.place][0]
		if me.place == "bank": line.text = "Счёт %d ₽" % me.get("savings", 0)
		if me.place == "market": button(actions, "Строймагазин", open_supplies)
		if me.place == "market": line.text = "Порций %d/6" % me.stock
		actions.add_child(line)
		for key in City.SERVICES[me.place]:
			var txt = City.SERVICES[me.place][key]
			if d.prices.has(key): txt += " %d ₽" % d.prices[key]
			var b = button(actions, txt, command.bind(key))
			b.add_theme_font_size_override("font_size", 18)
	if me.place in ["yard", "square", "park", "lilac"]: button(actions, "Соседи", residents)
	if me.place == "atelier": button(actions, "Магазин одежды", func():
		open_mobile()
		mobile.boutique())
	if me.place == "square": button(actions, "Скамейка", approach.bind("bench", "bench"))
	if me.place == "cafe":
		if me.shift: button(actions, "Подать кофе • стол 3", approach.bind("table", "serve"))
		else: button(actions, ("%s • смена +%d ₽" % ["Анна" if cafe_public_anna.visible else "Стойка кафе", d.prices.pay]), approach.bind("anna", "shift"))
		if cafe_public_anna.visible: button(actions, "Анна", interact.bind("anna"))
		button(actions, "Обед %d ₽" % d.prices.food, approach.bind("table", "food"))
	if me.place == "home":
		if me.room:
			button(actions, "Квартира и мебель", real_estate.bind(int(me.room), true))
			button(actions, "Предметы и интерьер", furnishing)
			button(actions, "Приготовить еду", interact.bind("stove"))
			button(actions, "Лечь спать", approach.bind("bed", "rest"))
			if me.room > 5: button(actions, "Выйти во двор", command.bind("leave_flat"))
		else:
			for i in range(1, 6): unit_button(i, d)


func unit_button(n, d):
	var rec = d.get("estate", {}).get(str(n), {})
	var info = "%d ₽" % Housing.fee(n, d.prices)
	if d.occupied.has(float(n)): info = "занято"
	elif rec.get("owner", -1) == me.id: info = "ваша"
	elif not rec.is_empty() and not rec.listed: info = "не сдаётся"
	button(actions, "Этаж %d • " % Housing.floor_no(n) + info, real_estate.bind(n, false))

func real_estate(n = 0, live = false):
	actions.hide()
	extra.hide()
	panel.hide()
	preload("res://estate.gd").new().launch(self, n, live)

func zoom(delta):
	camera.size = clamp(camera.size + delta, 3.5, 32)

func moving():
	return domestic.action != "" or ( not me.is_empty() and people.has(me.id) and not people[me.id].get_meta("path", []).is_empty())

func phone_gesture_active() -> bool:
	return is_instance_valid(mobile) and mobile.visible and not moving()

func publish_character_motion(actor: Node3D, origin: Vector3, dt: float, running := false) -> void:
	# Sample the route step, not snapshot snaps, floor adjustments or furniture anchors.
	var visual = actor.get_node_or_null("CharacterVisual")
	if visual == null: return
	var displacement := actor.position - origin
	var travel := Vector2(displacement.x, displacement.z).length()
	visual.set_motion_sample(travel / maxf(dt, 0.0001), travel > 0.0001, running)

func walk(dt):
	if jogging and queue.is_empty() and not moving(): jogging = false
	for actor in people.values():
		if not actor.visible and not actor.has_meta("goal"): continue
		var path = actor.get_meta("path", [])
		if path.is_empty():
			publish_character_motion(actor, actor.position, dt)
			continue
		var origin: Vector3 = actor.position
		actor.rotation.x = 0
		actor.position.y = roads.floor_y(actor.position.z, actor.position.x)
		var distance = (5.8 if (sprint or jogging) and actor == people.get(me.id) else 3.4) * dt
		var phase = actor.get_meta("phase", 0.0)
		while distance > 0 and not path.is_empty():
			var gap = path[0] - actor.position
			actor.rotation.y = lerp_angle(actor.rotation.y, atan2(gap.x, gap.z), minf(1, dt * 18))
			var step = minf(distance, gap.length())
			actor.position = actor.position.move_toward(path[0], step)
			phase += step * 4.8
			distance -= step
			if actor.position.distance_to(path[0]) < 0.001: path.pop_front()
		actor.set_meta("phase", phase)
		var running_now = actor == people.get(me.id) and (sprint or jogging)
		publish_character_motion(actor, origin, dt, running_now)
		var swing = 0.0 if path.is_empty() else sin(phase) * (0.74 if running_now else 0.51)
		if running_now and not path.is_empty():
			actor.rotation.x = 0.11
		actor.get_child(0).rotation.x = swing
		actor.get_child(1).rotation.x = - swing * 0.8
		actor.get_child(0).get_child(1).rotation.x = maxf(0, cos(phase)) * (0.72 if sprint or jogging else 0.39)
		actor.get_child(2).get_child(1).rotation.x = maxf(0, - cos(phase)) * (0.72 if sprint or jogging else 0.39)
		actor.get_child(2).rotation.x = - swing
		actor.get_child(3).rotation.x = swing * 0.8
		if actor == people.get(me.id): active_ring.position = actor.position + Vector3.UP * 0.03
		if path.is_empty(): posture(actor)
		if path.is_empty() and actor == people.get(me.id):
			marker.hide()
			delay = 0

func center_player():
	extra.hide()
	tracking = true
	yaw = 0
	pitch = 0.72
	camera.size = profile.get_value("settings", "zoom", 15.0)

func show_map():
	actions.hide()
	extra.hide()
	panel.hide()
	var box = AcceptDialog.new()
	box.title = "Карта города"
	box.borderless = true
	box.get_ok_button().hide()
	box.ok_button_text = "Закрыть"
	ui.add_child(box)
	var chart = preload("res://city_map.gd").new()
	var actor = people[me.id]
	chart.player = Vector2(actor.position.x, actor.position.z)
	chart.route = actor.get_meta("path", []).duplicate()
	for b in range(13):
		var available = []
		for n in units(b):
			if latest.get("estate", {}).has(str(n)): continue
			if latest.occupied.has(float(n)) and me.room != n: continue
			available.append(n)
		chart.offers.append(available)
	box.add_child(chart)
	chart.dismissed.connect(box.hide)
	chart.house.connect( func(b):
		box.hide()
		real_estate(units(b)[0] if chart.offers[b].is_empty() else chart.offers[b][0]))
	chart.destination.connect( func(id):
		box.hide()
		tutorial = false
		refresh(latest)
		if id in City.LINES: take_bus(id)
		else: command(id))
	box.visibility_changed.connect( func():
		if not box.visible: box.queue_free())
	box.popup_centered(Vector2i(1010, 560))

func clear_world_touch():
	touch_points.clear()
	gesture = false
	press = null

func world_modal_active() -> bool:
	if original_entry_gate_049.active:return true
	if is_instance_valid(Telemetry.active) and Telemetry.active.settings_open(): return true
	if me.is_empty() or is_instance_valid(home_view): return true
	for child in ui.get_children():
		if child is Window and child.visible: return true
	return false

func touches_interface(at: Vector2) -> bool:
	for control in [bar, tools_bar, hud_right, quick, upcoming, extra, panel, actions, street_btn, info, connection_bar, mail_banner]:
		if is_instance_valid(control) and control.is_visible_in_tree() and control.get_global_rect().has_point(at):
			return true
	return false

func _input(e):
	if not boot_ready: return
	if world_modal_active():
		if not touch_points.is_empty() or gesture or press != null: clear_world_touch()
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if touches_interface(e.position):
				press = null
				return
			if touch_points.is_empty(): gesture = false
			touch_points[e.index] = e.position
			if touch_points.size() >= 2:
				gesture = true
				press = null
		else: touch_points.erase(e.index)
	elif e is InputEventScreenDrag and touch_points.has(e.index):
		var old = touch_points[e.index]
		touch_points[e.index] = e.position
		if gesture and touch_points.size() == 2:
			var other = touch_points.values()[1 if touch_points.keys()[0] == e.index else 0]
			var previous = old.distance_to(other)
			var now = e.position.distance_to(other)
			if previous > 20 and now > 20: camera.size = clampf(camera.size * previous / now, 3.5, 32)
			var shift = (e.position - old) * 0.5 * camera.size / get_viewport().get_visible_rect().size.y
			focus -= Vector3(shift.x, 0, shift.y / sin(pitch)).rotated(Vector3.UP, yaw)
			focus.x = clampf(focus.x, -60, 94 if focus.z > 45 else 32)
			focus.z = clampf(focus.z, -29, 64)
			focus.y = roads.floor_y(focus.z, focus.x) - 0.1
			tracking = false

func _unhandled_input(e):
	if not boot_ready: return
	if world_modal_active(): return
	if gesture and e is InputEventMouse: return
	if me.is_empty(): return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if touches_interface(e.position): return
			press = e.position
			dragged = false
		elif press != null:
			if not dragged and not touches_interface(e.position) and press.distance_to(e.position) < 12:
				if picked(e.position):
					press = null
					return
				var hit = roads.ground_hit(camera.project_ray_origin(e.position), camera.project_ray_normal(e.position))
				if hit != null and ((absf(hit.x) <= 32 and hit.z >= -29 and hit.z <= 6) or (hit.x >= -60 and hit.x < -29 and hit.z >= 22 and hit.z <= 48) or (absf(hit.x) <= 29 and hit.z >= -5 and hit.z <= 64) or (hit.x > 29 and hit.x <= 95 and absf(hit.z - City.trail(hit.x)) <= 6)):
					var goal = roads.nearest(Vector2(hit.x, hit.z))
					command("go:%d:%d" % [goal.x, goal.y])
			press = null
	elif e is InputEventMouseMotion and press != null and e.button_mask == 1:
		if press.distance_to(e.position) > 12: dragged = true
		if dragged:
			yaw -= e.relative.x * 0.006 * sensitivity
			pitch = clamp(pitch + e.relative.y * 0.005 * sensitivity, 0.12, 1.35)

const WorldSave = preload("res://world_save.gd")
const WorldHost = preload("res://host.gd")

func save_date(stamp):
	if not WorldSave.integer(stamp, 1, 253402300799): return "Дата неизвестна"
	return Time.get_datetime_string_from_unix_time(int(stamp) + Time.get_time_zone_from_system().bias * 60, true).left(16)

func list_backups():
	var box = pages.backups
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var current = WorldSave.read(WorldHost.PATH)
	var head = current.get("world", {})
	if current.status == "ok":
		var time = head.get("_save", {}).get("saved_at", head.get("created", 0))
		note(box, "Сохранено: " + save_date(time))
	elif current.status == "future":
		note(box, "Мир из более новой версии. Файл защищён.")
	elif current.status == "corrupt" or current.status == "io":
		note(box, "Основной файл повреждён или недоступен.")
	else: note(box, "Основного файла нет.")
	note(box, "Автосохранение: каждые 5 секунд в мире")
	var choices = OptionButton.new()
	choices.custom_minimum_size.y = 54
	choices.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(choices)
	var records = []
	var skipped = 0
	var owner = profile.get_value("local", "owner", "")
	for slot in range(WorldHost.BACKUP_COUNT + 3):
		var path = WorldHost.backup_path(slot)
		var copy = WorldSave.read(path)
		if copy.status == "missing": continue
		if copy.status != "ok" or owner.is_empty() or not copy.world.players.has(owner):
			skipped += 1
			continue
		var data = copy.world
		if head.get("version") == 2 and data.version == 2 and head._save.id != data._save.id:
			skipped += 1
			continue
		var player = data.players[owner]
		var minutes = int(data.seconds * 0.8) + 480
		var stamp = data.get("_save", {}).get("saved_at", data.get("created", FileAccess.get_modified_time(path)))
		var kind = "Копия"
		if slot == WorldHost.BACKUP_COUNT: kind = "До отката"
		if path == WorldHost.LAST_PATH: kind = "Предыдущая"
		if path == WorldHost.LEGACY_PATH: kind = "До миграции"
		records.append({"label": kind + " · " + save_date(stamp), "stamp": stamp, "path": path, "digest": WorldSave.digest(copy.bytes), "day": minutes / 1440 + 1,
			"count": data.players.size(), "cash": player.cash, "room": player.room, "rev": data.get("_save", {}).get("revision", 0),
			"verified": data.version == 2})
	records.sort_custom(func(a, b): return a.stamp > b.stamp if a.stamp != b.stamp else a.rev > b.rev)
	if skipped: note(box, "Недоступных или повреждённых копий: %d" % skipped)
	if records.is_empty():
		choices.hide()
		note(box, "Нет пригодных копий. Файлы не изменены." if skipped else "Резервных копий пока нет.")
	else:
		for r in records: choices.add_item(r.label)
		var details = Label.new()
		box.add_child(details)
		var update = func(i):
			var r = records[i]
			details.text = "День %d · Игроков %d · %d ₽\n%s · %s" % [r.day, r.count, r.cash,
				"Кв. %d" % r.room if r.room else "Без жилья", "Контрольная сумма верна" if r.verified else "Старый формат: структура проверена"]
		choices.item_selected.connect(update)
		update.call(0)
		var restore_button = button(box, "Восстановить", func(): confirm_restore(records[choices.selected]))
		restore_button.disabled = current.status in ["future", "io"]
	button(box, "Назад", back)

func confirm_restore(record):
	var box = ConfirmationDialog.new()
	ui.add_child(box)
	box.dialog_text = record.label + "\nПрогресс после даты копии может быть потерян.\nТекущий файл будет сохранён отдельно."
	box.ok_button_text = "Восстановить"
	box.cancel_button_text = "Отмена"
	box.confirmed.connect(func():
		var copy = WorldSave.read(record.path)
		if copy.status != "ok" or WorldSave.digest(copy.bytes) != record.digest:
			failure("Выбранная копия изменилась. Откройте список заново.")
			return
		var store = WorldHost.new()
		var err = store.restore_backup(copy.world, profile.get_value("local", "owner", ""))
		if err:
			failure(err)
			return
		screen("main")
		menu.get_child(-1).text = "Мир восстановлен")
	box.visibility_changed.connect(func():
		if not box.visible: box.queue_free())
	box.popup_centered(Vector2i(540, 210))

func apply_graphics():
	var quality: Dictionary = graphics_settings.values
	var sun: DirectionalLight3D = $Sun
	sun.shadow_enabled = quality.shadows > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality.shadows == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = quality.shadow_distance
	render_scale.configure(quality.scale / 100.0, graphics_settings.effective_fps(), 0.6 if quality.scale > 60 else 0.5)
	get_viewport().scaling_3d_scale = render_scale.scale
	camera.far = quality.distance
	Surfaces.quality(quality.textures)
	cottages.apply_original_quality(self)
	if original_street_049.enabled():
		for preview in find_children("PersistentHousePreview","SubViewportContainer",true,false):
			if preview.has_method("apply_original_quality"):preview.apply_original_quality(self)
	get_viewport().msaa_3d = quality.msaa
	Engine.max_fps = graphics_settings.effective_fps()
	for node in distant_decor:
		node.visibility_range_end = quality.decor
	district.rain_count = quality.weather
	district.clock = -1
	district.update(self, int(latest.get("minutes", 480)), me.get("place", ""))

func setup_life(theme):
	for box in [tools_bar, panel, upcoming]:
		box.theme = theme
		ui.add_child(box)
		box.hide()
	tools_bar.position = Vector2(22, 554)
	portrait.custom_minimum_size = Vector2(60, 56)
	tools_bar.add_child(portrait)
	button(tools_bar, "Телефон", open_mobile)
	button(tools_bar, "Персонаж", toggle_person)
	button(extra, "Производительность", open_performance)
	var run_button = button(tools_bar, "Бег", func(): sprint = not sprint)
	run_button.toggle_mode = true
	street_btn = button(ui, "Квартиры", street_action)
	street_btn.theme = theme
	street_btn.hide()
	action_btn = button(quick, "Действия", toggle_actions)
	action_btn.custom_minimum_size.x = 105
	action_btn.clip_text = true
	var map_button = button(quick, "Карта", show_map)
	var gold = StyleBoxFlat.new()
	gold.bg_color = Color("ffcf88")
	gold.set_corner_radius_all(16)
	gold.content_margin_left = 25
	gold.content_margin_right = 25
	street_btn.add_theme_stylebox_override("normal", gold)
	street_btn.add_theme_color_override("font_color", Color("142b35"))
	map_button.add_theme_stylebox_override("normal", gold)
	map_button.add_theme_color_override("font_color", Color("142b35"))
	panel.add_child(character_name)
	character_name.add_theme_font_size_override("font_size", 22)
	panel.add_child(character_details)
	character_details.add_theme_color_override("font_color", Interface.DIM)
	button(panel, "Изменить внешность", wardrobe)
	upcoming.position = Vector2(22, 474)
	panel.position = Vector2(15, 170)
	for k in Life.NEEDS:
		var row = HBoxContainer.new()
		panel.add_child(row)
		var label = Label.new()
		label.text = Life.NEEDS[k]
		label.custom_minimum_size.x = 155
		row.add_child(label)
		var meter = ProgressBar.new()
		meter.custom_minimum_size = Vector2(151, 30)
		var bg = StyleBoxFlat.new()
		bg.bg_color = Color("102d37")
		bg.set_corner_radius_all(5)
		var fill = bg.duplicate()
		fill.bg_color = Color("266865")
		meter.add_theme_stylebox_override("background", bg)
		meter.add_theme_stylebox_override("fill", fill)
		meter.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(meter)
		bars[k] = meter
	active_ring = MeshInstance3D.new()
	active_ring.mesh = TorusMesh.new()
	active_ring.mesh.inner_radius = 0.45
	active_ring.mesh.outer_radius = 0.51
	active_ring.scale.y = 0.3
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("87ffbe")
	active_ring.material_override = mat
	add_child(active_ring)
	active_ring.visible = false
	tools_bar.visibility_changed.connect( func(): active_ring.visible = tools_bar.visible)

func queue_slots():
	var total = 0
	for a in queue:
		if a == "serve" or not a in SERVICE_STEPS: total += 1
	return total

func update_queue():
	var hash_key = str(queue) + str(pending.has("seq"))
	if hash_key == queue_key: return
	queue_key = hash_key
	for child in upcoming.get_children():
		upcoming.remove_child(child)
		child.queue_free()
	for i in range(queue.size()):
		var a = queue[i]
		if a in SERVICE_STEPS and i > 0 and queue[i - 1] in SERVICE_STEPS: continue
		var label = Life.VERBS.get(a, "Идти" if a.begins_with("go:") else ("Аренда" if a.begins_with("rent") else "Облик"))
		if jogging and a.begins_with("go:"): label = "Бег"
		if a.begins_with("taxi:"): label = "Такси"
		if a == "coffee_counter": label = "К стойке"
		if a == "coffee_table": label = "Несу кофе"
		if a == "take_cup": label = "Взять кофе"
		if a == "place_cup": label = "На стол"
		if a == "old_lobby": label = "Дом №7"
		if a.begins_with("porch:"): label = "Подъезд"
		if a.begins_with("estate:"): label = "Жильё"
		if a.begins_with("community:order:"): label = "Доставка"
		if a.begins_with("finish:"): label = "Отделка"
		if a == "enter_flat": label = "Войти"
		if a == "leave_flat": label = "Выйти"
		if a.begins_with("mobile:"): label = "Банк"
		if a.begins_with("business3:transfer:"): label = "Перевод"
		if a == "ride": label = "В автобусе" if riding else "Автобус"
		if City.PLACES.has(a): label = City.PLACES[a][0]
		for group in City.SERVICES.values():
			if group.has(a): label = group[a]
		var b = button(upcoming, label.left(12) + " ×", cancel_action.bind(i))
		b.add_theme_font_size_override("font_size", 16)
		b.disabled = i == 0 and (pending.has("seq") or riding != null)
		if i == 0 and riding: b.text = "В такси" if boulevard.cab else "В автобусе"

func cancel_action(i):
	if i >= queue.size() or (i == 0 and pending.has("seq")): return
	if i == 0 and riding: return
	if i == queue.size() - 1: visit_target = 0
	var service = queue.find("serve")
	if service >= 0 and queue[i] in SERVICE_STEPS:
		var first = i
		if pending.has("seq"): first = maxi(first, 1)
		for j in range(service, first - 1, -1): queue.remove_at(j)
		handling.reset(people[me.id])
		update_queue()
		return
	if i == 0 and queue[i].begins_with("taxi:"): boulevard.cab = null
	if queue[i].begins_with("go:") and i + 1 < queue.size() and queue[i + 1].begins_with("taxi:"): queue.remove_at(i + 1)
	if queue[i] in City.LINES and i + 1 < queue.size() and queue[i + 1] == "ride": queue.remove_at(i + 1)
	if queue[i].begins_with("go:") and i + 1 < queue.size():
		for spot in Life.SPOTS.values():
			if queue[i + 1] in spot[3]:
				queue.remove_at(i + 1)
				break
	queue.remove_at(i)
	update_queue()

func fitting_room(parent, dimensions):
	var tile = SubViewportContainer.new()
	parent.add_child(tile)
	tile.custom_minimum_size = dimensions
	tile.stretch = true
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport = SubViewport.new()
	tile.add_child(viewport)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	var lens = Camera3D.new()
	lens.name = "PreviewCamera"
	viewport.add_child(lens)
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = 2.4
	lens.position = Vector3(1.45, 1.44, 4)
	lens.look_at(Vector3(0, 1, 0))
	var sun = DirectionalLight3D.new()
	viewport.add_child(sun)
	sun.rotation_degrees = Vector3(-25, 32, 0)
	sun.light_energy = 1.35
	var fill = DirectionalLight3D.new()
	viewport.add_child(fill)
	fill.rotation_degrees = Vector3(-35, -60, 0)
	fill.light_energy = 0.64
	return viewport

func dress(viewport, look, style, years := 24, uniform := ""):
	if viewport.has_node("Model"): viewport.get_node("Model").free()
	var model = person("", int(look), style, years, uniform)
	model.name = "Model"
	model.set_meta("character_preview", true)
	model.reparent(viewport, false)
	var visual = model.get_node_or_null("CharacterVisual")
	if visual: visual.refresh_now()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func wardrobe():
	var existing := ui.get_node_or_null("AppearanceEditor")
	if is_instance_valid(existing):
		existing.grab_focus()
		return
	panel.hide()
	extra.hide()
	var box = ConfirmationDialog.new()
	box.name = "AppearanceEditor"
	box.theme = interface_theme
	box.exclusive = true
	ui.add_child(box)
	box.title = "Внешность"
	box.ok_button_text = "Сохранить"
	box.cancel_button_text = "Отмена"
	var row = HBoxContainer.new()
	box.add_child(row)
	var size := Vector2i(Interface.safe_region(get_viewport()).size)
	var canvas := VBoxContainer.new()
	row.add_child(canvas)
	var preview = fitting_room(canvas, Vector2i(clampi(size.x / 3, 135, 235), clampi(size.y - 235, 135, 300)))
	preview.name = "AppearanceViewport"
	var angle := wardrobe_slider(canvas, "Поворот", "PreviewAngle", -180, 180, 0, 5)
	var zoom := wardrobe_slider(canvas, "Масштаб", "PreviewZoom", 0.85, 1.45, 1.0, 0.05)
	var update_view := func(_value):
		var model := preview.get_node_or_null("Model") as Node3D
		if model == null: return
		model.rotation_degrees.y = angle.value
		preview.get_node("PreviewCamera").size = 2.4 / zoom.value
		preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	angle.value_changed.connect(update_view)
	zoom.value_changed.connect(update_view)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.x = clampi(size.x / 2 - 60, 200, 320)
	row.add_child(scroll)
	var stack = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.theme = menu.theme
	scroll.add_child(stack)
	var fields = []
	var appearance = Life.safe_style(me.get("style"))
	var values = appearance.slice(0, 4)
	values.append(Life.safe_index(me.get("look"), palette.size()))
	values.append_array(appearance.slice(4, 6))
	for choices in [["Мужчина", "Женщина"], ["Короткая стрижка", "Каре", "Пучок"], ["Каштановые волосы", "Рыжие волосы", "Чёрные волосы", "Светлые волосы"], ["Светлая кожа", "Смуглая кожа", "Тёмная кожа", "Фарфоровая кожа"], ["Терракотовая рубашка", "Бирюзовая рубашка", "Сиреневая рубашка"], ["Среднее телосложение", "Высокое и стройное", "Крепкое телосложение"], ["Классика", "Очки", "Румянец"]]:
		var select = OptionButton.new()
		select.custom_minimum_size.y = 54
		for choice in choices: select.add_item(choice)
		select.select(int(values[fields.size()]))
		stack.add_child(select)
		fields.append(select)
	var refresh_model = func(_choice):
		var opts = []
		for field in fields: opts.append(field.selected)
		var shirt = opts[4]
		opts.remove_at(4)
		opts.append(appearance[6])
		dress(preview, shirt, Fashion.dressed(opts, Fashion.code(appearance)), CharacterAppearance.years(me, int(latest.get("minutes", 0))))
		update_view.call(0)
	for field in fields: field.item_selected.connect(refresh_model)
	refresh_model.call(0)
	box.confirmed.connect( func():
		var a = "style"
		for field in fields: a += ":" + str(field.selected)
		command(a))
	box.visibility_changed.connect( func():
		if not box.visible: box.queue_free())
	box.popup_centered(Vector2i(mini(700, size.x - 32), mini(460, size.y - 64)))

func wardrobe_slider(container: Control, caption: String, slider_name: String, least: float, most: float, initial: float, step: float) -> HSlider:
	var label := Label.new()
	label.text = caption
	container.add_child(label)
	var slider := HSlider.new()
	slider.name = slider_name
	slider.tooltip_text = caption
	slider.custom_minimum_size.y = 32
	slider.min_value = least
	slider.max_value = most
	slider.step = step
	slider.value = initial
	container.add_child(slider)
	return slider

func nearby_house(actor):
	if not actor: return 0
	var pos = actor.position
	if absf(pos.z - 60) < 1.6:
		for i in range(4):
			if absf(pos.x - Housing.Market.X[i]) < 2.4: return 9 + i
	if minf(absf(pos.z + 13), absf(pos.z + 20)) > 1.2: return 0
	for i in range(Housing.X.size()):
		if absf(pos.x - Housing.X[i]) <= 2.25: return i + 1
	return 0

func accessible_house(b):
	if b < 9 or b > 12 or me.get("place", "") == "home": return false
	var n = int(b) + 21
	var rec = latest.get("estate", {}).get(str(n), {})
	if not rec.has("tiles") or rec.has("lease"): return false
	return me.room == n or (rec.get("owner", -1) == me.id and not latest.occupied.has(float(n)))

func street_action():
	var b = nearby_house(people.get(me.get("id", -1)))
	if accessible_house(b) and not moving() and queue.is_empty():
		command("estate:visit:" + str(b + 21))
	else:
		browse_nearby()

func browse_nearby():
	if me.get("place", "") == "home" and me.room:
		real_estate(int(me.room), true)
		return
	var b = nearby_house(people.get(me.get("id", -1)))
	if not b or moving() or not queue.is_empty(): return
	var rooms = units(b)
	var selected = rooms[0]
	for n in rooms:
		if not latest.occupied.has(float(n)) and not latest.get("estate", {}).has(str(n)):
			selected = n
			break
	if me.room in rooms: selected = int(me.room)
	real_estate(selected)

func street_prompt(actor):
	if not actor or not bar.visible or moving() or not queue.is_empty():
		street_btn.hide()
		return
	var b = nearby_house(actor)
	if visit_target:
		var requested = visit_target
		visit_target = 0
		if requested == b and not (get_viewport().gui_get_focus_owner() is LineEdit):
			for child in ui.get_children():
				if child is Window and child.visible: return
			browse_nearby()
	var indoors = me.get("place", "") == "home" and me.room > 0
	if ( not b and not indoors) or actions.visible or panel.visible or extra.visible:
		street_btn.hide()
		return
	street_btn.text = ("Дом и мебель" if me.room >= 30 else "Квартира и мебель") if indoors else Housing.address(b) + ("  •  Участок" if b >= 9 else "  •  Квартиры")
	if accessible_house(b): street_btn.text = "Войти в дом  •  " + Housing.address(b)
	street_btn.reset_size()
	street_btn.position = Vector2((get_viewport().get_visible_rect().size.x - street_btn.size.x) / 2, tools_bar.position.y - 66)
	street_btn.show()

func street_hit(pos):
	var start = camera.project_ray_origin(pos)
	var ray = camera.project_ray_normal(pos)
	var best = INF
	var b = 0
	for i in cottages.roots:
		var cottage = cottages.roots[i]
		if not cottage.visible: continue
		var point = AABB(cottage.position - Vector3(4.8, 0, 5), Vector3(9.6, 6, 10)).intersects_ray(start, ray)
		if point != null and start.distance_squared_to(point) < best:
			best = start.distance_squared_to(point)
			b = 9 + i
	for house in landscape.houses:
		if not house.visible: continue
		var p = landscape.houses[house]
		var bounds = AABB(Vector3(p.x - 2.5, 0, p.z - 1.95), Vector3(5, p.y * 2 + 0.12, 3.9))
		var hit = bounds.intersects_ray(start, ray)
		if hit != null and start.distance_squared_to(hit) < best:
			best = start.distance_squared_to(hit)
			b = Housing.X.find(int(p.x)) + 1
	return b

func residents(index = -1):
	open_mobile()
	if index < 0: mobile.neighbours()
	else: mobile.profile(index)

var conversation
func talk_to(id):
	var resident_id := -int(id) - 1 if int(id) < 0 else int(id) + 8
	if latest.get("npc_047",{}).has(str(resident_id)):
		residents(resident_id)
		return
	if is_instance_valid(conversation) and conversation.visible: return
	conversation = preload("res://street_dialog.gd").new()
	conversation.launch(self, id)

func picked(pos):
	var b = street_hit(pos)
	if b:
		var actor = people.get(me.id)
		if not actor: return true
		if nearby_house(actor) == b and not moving() and queue.is_empty():
			browse_nearby()
		elif queue_slots() < 5:
			if b >= 9:
				command("porch:" + str(b))
				visit_target = b
				return true
			var z = -13 if actor.position.z >= -16.5 else -20
			command("go:%d:%d" % [Housing.X[b - 1] * 4, z * 4])
			visit_target = b
		else: message.text = "Дождитесь завершения маршрута"
		return true
	var who = preload("res://street_chat.gd").hit(self, pos)
	if who != null:
		talk_to(who)
		return true
	for id in City.LINES:
		var stop = City.PLACES[id][1]
		var point = Vector3(stop.x, 2.25, 11.7 if stop.x < 0 else 5.8)
		if not camera.is_position_behind(point) and camera.unproject_position(point).distance_to(pos) < 32:
			take_bus(id)
			return true
	for id in City.SHOPS:
		if not boulevard.fronts[id].visible: continue
		var anchor = Vector3(City.PLACES[id][1].x, 2, 18)
		if not camera.is_position_behind(anchor) and camera.unproject_position(anchor).distance_to(pos) < 64:
			command(id)
			return true
	var best = ""
	var radius = 48.0
	for key in Life.SPOTS:
		if key in ["anna", "table"] and me.place != "cafe": continue
		if key in Life.HOUSE_ITEMS and me.place != "home": continue
		var point: Vector3 = Vector3(-7, 1.2, -2.28) if key == "anna" and not cafe_public_anna.visible else Life.SPOTS[key][1]
		var diff = camera.unproject_position(point).distance_to(pos)
		if diff < radius:
			radius = diff
			best = key
	if best == "":
		for k in district.roofs:
			if district.roofs[k].visible and camera.unproject_position(Vector3(6 if k == "home" else -6, 2, 0)).distance_to(pos) < 46:
				command(k)
				return true
		return false
	interact(best)
	return true

func interact(key):
	actions.hide()
	var spot = Life.SPOTS[key]
	if key in Life.HOUSE_ITEMS and not me.room:
		message.text = "Сначала выберите квартиру внизу экрана"
		return
	var box = AcceptDialog.new()
	ui.add_child(box)
	box.title = "Стойка кафе" if key == "anna" and not cafe_public_anna.visible else spot[0]
	box.ok_button_text = "Закрыть"
	var stack = VBoxContainer.new()
	stack.theme = menu.theme
	box.add_child(stack)
	for a in spot[3]:
		if key == "anna" and a == "talk" and not cafe_public_anna.visible: continue
		var label = Life.VERBS[a]
		if latest.prices.has(a): label += " • %d ₽" % latest.prices[a]
		var btn = button(stack, label, select_action.bind(box, key, a))
		btn.disabled = (a == "shift" and me.shift) or (a == "serve" and not me.shift)
	box.visibility_changed.connect( func():
		if not box.visible: box.queue_free())
	box.popup_centered(Vector2i(440, 275))

func select_action(box, key, a):
	box.hide()
	approach(key, a)

func approach(key, a):
	if a == "food": key = "table"
	if a == "serve":
		command(a)
		return
	if a in ["cook", "soup"]: key = "stove"
	if a == "toilet": key = "wc"
	if queue_slots() > 4:
		message.text = "В очереди недостаточно места"
		return
	var cell = roads.nearest(Life.SPOTS[key][2])
	command("go:%d:%d" % [cell.x, cell.y])
	command(a)

func posture(actor):
	var pose = actor.get_meta("pose", "")
	for i in [0, 2]: actor.get_child(i).get_child(1).rotation.x = 0
	actor.position = roads.point(actor.get_meta("goal"))
	actor.rotation.x = 0
	actor.get_child(0).rotation.x = 0
	actor.get_child(2).rotation.x = 0
	if pose == "sit":
		actor.position = Vector3(0, 0.23, 3.85)
		for i in [0, 2]: actor.get_child(i).get_child(1).rotation.x = 1.45
		actor.rotation.y = PI
		actor.get_child(0).rotation.x = -1.45
		actor.get_child(2).rotation.x = -1.45
	elif pose == "sleep":
		actor.rotation.y = 0
		actor.rotation.x = - PI / 2
		actor.position = Vector3(7, 1.23, -2.02)

var layout_queued := false
func queue_interface_layout():
	if layout_queued: return
	layout_queued = true
	position_hud.call_deferred()

func position_hud():
	layout_queued = false
	if not is_inside_tree(): return
	var safe := Interface.safe_region(get_viewport())
	var left := safe.position.x + 12.0
	var top := safe.position.y + 10.0
	var right := safe.end.x - 12.0
	var floor_y := safe.end.y - 12.0
	menu_frame.position = Vector2(left, top)
	menu_frame.size = Vector2(minf(412.0, maxf(140.0, right - left)), maxf(100.0, floor_y - top))
	bar.position = Vector2(left, top)
	hud_right.position = Vector2(maxf(left, right - hud_right.size.x), top)
	quick.position = Vector2(maxf(left, right - quick.size.x), floor_y - quick.size.y)
	tools_bar.position = Vector2(left, floor_y - tools_bar.size.y)
	if tools_bar.position.x + tools_bar.size.x + 6 > quick.position.x:
		quick.position.y = tools_bar.position.y - quick.size.y - 5
	panel.position = Vector2(left, maxf(top + 58.0, tools_bar.position.y - panel.size.y - 8.0))
	extra.position = Vector2(maxf(left, right - extra.size.x), top + 54.0)
	actions.position = Vector2(maxf(left, right - actions.size.x), maxf(top + 54.0, quick.position.y - actions.size.y - 8.0))
	upcoming.position = Vector2(left, maxf(top + 58.0, tools_bar.position.y - upcoming.size.y - 8.0))
	upcoming.visible = bar.visible and not actions.visible and not panel.visible
	message.position = Vector2(left, top + 66.0)
	message.size.x = minf(450.0, maxf(145.0, right - left))
	toast.position = Vector2(left, top + 116.0)
	info.position = Vector2(left, top + 158.0)
	if is_instance_valid(mail_banner):
		mail_banner.position = Vector2(maxf(left, right - mail_banner.size.x), top + 105.0)

func open_notifications():
	if ui.has_node("ActivityHistory"): return
	if is_instance_valid(mobile) and mobile.visible: mobile.hide()
	clear_world_touch()
	var card = sheet("Уведомления")
	var window: Window = card.get_parent()
	window.name = "ActivityHistory"
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var dims: Vector2 = Interface.safe_region(get_viewport()).size
	scroll.custom_minimum_size = Vector2(minf(380.0, dims.x - 50.0), minf(300.0, dims.y - 120.0))
	card.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	if activity_feed.entries.is_empty(): note(rows, "Пока нет событий.")
	for index in range(activity_feed.entries.size() - 1, -1, -1):
		var entry: Dictionary = activity_feed.entries[index]
		note(rows, "%s · %s%s" % [entry.kind, entry.message, " ×%d" % entry.count if entry.count > 1 else ""])
	window.popup_centered()

func toggle_person():
	extra.hide()
	actions.hide()
	panel.visible = not panel.visible

func toggle_extra():
	panel.hide()
	actions.hide()
	extra.visible = not extra.visible
	if host_server and (host_server.listener.is_listening() or link): info.visible = extra.visible

func toggle_actions():
	extra.hide()
	panel.hide()
	actions.visible = not actions.visible

func sheet(title_text):
	extra.hide()
	actions.hide()
	panel.hide()
	var dialog = AcceptDialog.new()
	dialog.title = title_text
	dialog.ok_button_text = "Закрыть"
	ui.add_child(dialog)
	var content = VBoxContainer.new()
	content.theme = menu.theme
	content.add_theme_constant_override("separation", 7)
	dialog.add_child(content)
	dialog.visibility_changed.connect( func():
		if not dialog.visible: dialog.queue_free())
	return content

func guide(step = 0):
	var steps = [
		["Осмотритесь", "Проведите пальцем, чтобы повернуть камеру.\nСведите два пальца для отдаления.\nКоснитесь дорожки, чтобы пойти. Кнопка «Бег» ускоряет шаг."], 
		["Заработайте на жильё", "На карте выберите кафе «Липа». В «Действиях» возьмите\nсмену у Анны и подайте кофе к столику №3.\nЗа смену вы получите %d ₽." % latest.prices.pay], 
		["Снимите квартиру", "Откройте «Телефон» → «Недвижимость».\nВыберите дом и этаж. Проверьте цену на плане квартиры.\nНажмите «Снять» и подтвердите разовую оплату."], 
		["Обживитесь", "Коснитесь плиты, чтобы приготовить еду.\nОткройте «Действия» → «Предметы и интерьер», чтобы\nвыбрать предмет или изменить отделку квартиры."], 
		["Исследуйте город", "В телефоне можно заказать такси. На карте выберите\n«К кафе» или «К банку» для поездки на автобусе.\nПовторить уроки можно в меню игры."]]
	var box = sheet("Первый день   •   %d из %d" % [step + 1, steps.size()])
	var dialog = box.get_parent()
	dialog.ok_button_text = "Пропустить" if step < 4 else "Готово"
	var title_line = Label.new()
	title_line.text = steps[step][0]
	title_line.add_theme_font_size_override("font_size", 25)
	box.add_child(title_line)
	var body_text = Label.new()
	body_text.text = steps[step][1]
	box.add_child(body_text)
	var row = HBoxContainer.new()
	box.add_child(row)
	if step > 0: button(row, "Назад", func(): dialog.hide();guide(step - 1))
	if step < 4: button(row, "Далее", func(): dialog.hide();guide(step + 1))
	else: button(row, "Идти в кафе", func(): dialog.hide();command("cafe"))
	dialog.popup_centered(Vector2i(744, 326))

func listings():
	real_estate()

func units(b):
	if b >= 9: return [b + 21]
	return range(1, 6) if b == 0 else range(6 + (b - 1) * 3, 9 + (b - 1) * 3)

func visit(dialog, b):
	dialog.hide()
	go_building(b)

func go_building(b):
	if b == 0 and me.room > 5:
		command("old_lobby")
	elif b == 0: command("home")
	else:
		command("porch:" + str(b))
		if Housing.building(me.room) == b: command("enter_flat")

func furnishing():
	var box = sheet(Housing.unit(me.room))
	var dialog = box.get_parent()
	var grid = GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for key in Life.HOUSE_ITEMS:
		var b = button(grid, Life.SPOTS[key][0], item_dialog.bind(dialog, key))
		b.custom_minimum_size.x = 196
	var label = Label.new()
	label.text = "Отделка • " + Housing.FINISH[int(me.finish)]
	box.add_child(label)
	var row = HBoxContainer.new()
	box.add_child(row)
	for i in range(4):
		button(row, Housing.FINISH[i], set_finish.bind(dialog, i))
	dialog.popup_centered(Vector2i(652, 342))

func item_dialog(dialog, key):
	dialog.hide()
	interact(key)

func set_finish(dialog, i):
	dialog.hide()
	command("finish:" + str(i))


func open_supplies():
	if not moving() and queue.is_empty(): preload("res://supplies.gd").shop(self)

var mail_banner
var mail_sender = ""
func mail_notification():
	if not is_instance_valid(mail_banner):
		mail_banner = button(ui, "", open_unread)
		mail_banner.theme = interface_theme
		mail_banner.size = Vector2(350, 52)
		mail_banner.clip_text = true
		var panel = StyleBoxFlat.new()
		panel.bg_color = Color("105e57")
		panel.set_corner_radius_all(14)
		mail_banner.add_theme_stylebox_override("normal", panel)
	mail_banner.hide()
	if is_instance_valid(mobile) and mobile.visible: return
	for id in preload("res://messages.gd").ids(me):
		var r = preload("res://messages.gd").contact(me, id)
		if r.get("unread", 0) <= 0: continue
		mail_sender = id
		mail_banner.text = "Сообщение • " + preload("res://messages.gd").title(me, id) + "   ›"
		mail_banner.show()
		var mail_key := "%s:%d" % [id, int(r.get("unread", 0))]
		if last_mail_id != mail_key:
			last_mail_id = mail_key
			activity_feed.push("Почта", mail_banner.text.trim_suffix("   ›"))
		position_hud()
		return
	last_mail_id = ""

func open_unread():
	mail_banner.hide()
	open_mobile()
	mobile.chat(int(mail_sender))

func open_performance() -> void:
	clear_world_touch()
	extra.hide()
	if is_instance_valid(Telemetry.active): Telemetry.active.open_settings()

func performance_startup_ready() -> bool:
	return boot_ready

func performance_feature_state() -> Dictionary:
	return {"professional_city_active":original_street_049.active,"resource_retirement":original_street_049.retired_permanent_visuals_0494>0,"presentation_cache":true,"npc_creation_budget":true,"route_catalog_active":bool(host_server!=null and host_server.npc_routes.catalog_matches)}

func performance_context() -> Dictionary:
	if not boot_ready: return {"location":"Запуск приложения","phase":"startup","profile":graphics_settings.mode,"action":"","scene":"main","npc_registry":176,"resource_diagnostics":boot_resource_job.duplicate()}
	var ctx := {"location":"Главное меню","phase":"menu","profile":graphics_settings.mode,"action":"","scene":"main","npc_registry":preload("res://residents.gd").COUNT,"resource_diagnostics":boot_resource_job.duplicate()}
	ctx.presentation_goal_hits = world_presentation.hits
	ctx.presentation_goal_misses = world_presentation.misses
	ctx.presentation_goal_entries = world_presentation.goals.size()
	ctx.legacy_models_retired = original_street_049.retired_permanent_visuals_0494
	ctx.legacy_glow_retired = original_street_049.retired_glow_materials_0494
	if not running:
		return ctx
	if me.is_empty():
		ctx.location = "Загрузка"
		ctx.phase = "loading"
		return ctx
	ctx.phase = "play"
	ctx.adaptive_render = {"enabled":bool(graphics_settings.values.adaptive),"scale":render_scale.scale,"reason":render_scale.reason,"changes":render_scale.changes}
	# Use only the clock actually applied to district lighting.
	if district.clock >= 0:
		ctx.game_minute_of_day = posmod(int(district.clock),1440)
		ctx.night_factor = SkyLight.sample(int(district.clock),0.0).night
	var place := str(me.get("place",""))
	var label: Array = City.PLACES.get(place, [])
	ctx.location = str(label[0]) if not label.is_empty() else "Улицы"
	var indoors := is_instance_valid(home_view)
	if indoors:
		ctx.location = "Квартира" if int(me.get("room",0)) < 30 else "Жилое помещение"
		ctx.viewport = home_view.flat.view if is_instance_valid(home_view.flat) and is_instance_valid(home_view.flat.view) else get_viewport()
		if home_view.mode != "live":
			ctx.action = "Строительство и мебель"
			ctx.location = "Строительство"
		elif not str(home_view.pending).is_empty() or not str(domestic.action).is_empty(): ctx.action = "Бытовое действие"
	if me.has("commercial_inside"): ctx.location = "Коммерческое помещение"
	if ctx.action.is_empty() and not domestic.action.is_empty(): ctx.action = "Действие персонажа"
	if ctx.action.is_empty() and me.get("shift",false): ctx.action = "Рабочая смена"
	if not queue.is_empty():
		var command_name := str(queue[0]).get_slice(":",0)
		if command_name in ["ride","taxi"]: ctx.location = "Автобус" if command_name == "ride" else "Такси"
		elif command_name in ["go","walk_park"]: ctx.action = "Перемещение"
		elif command_name in ["save","buy","store","work"]: ctx.action = "Игровое действие"
	if is_instance_valid(mobile) and mobile.visible:
		var page_name: String = mobile.page
		ctx.action = "Игровой телефон"
		match page_name:
			"Банк", "Вклад и заём", "Финансовые графики", "Семейные накопления": ctx.location = "Банк"
			"Работа", "Карьера", "История работы": ctx.location = "Работа"
			"Жильё", "Недвижимость", "Рынок недвижимости", "Ипотека": ctx.location = "Недвижимость"
			"Строймагазин", "Строительство": ctx.location = "Строительство"
			"Магазин одежды", "Мебель", "Магазин": ctx.location = "Магазин"
			"Бизнес", "Счета бизнеса", "Перевод бизнеса", "Подтверждение перевода бизнеса": ctx.location = "Бизнес"
			"Такси": ctx.location = "Такси"
			_: ctx.location = "Игровой телефон"
	for child in ui.get_children():
		if child is Window and child.visible:
			var script_path := str(child.get_script().resource_path) if child.get_script() != null else ""
			if script_path.ends_with("commercial_view_0461.gd"):
				ctx.location = "Недвижимость"
				var preview = child.room_preview
				if is_instance_valid(preview) and preview.is_visible_in_tree() and preview.get_child_count() > 0 and preview.get_child(0) is SubViewport:
					ctx.viewport = preview.get_child(0)
	if str(domestic.action) in ["pc","desk","computer"] or indoors and str(home_view.pending).get_slice(":",0) in ["pc","study","game"]: ctx.location = "Компьютер"
	if host_server or session.active():
		ctx.scene = "main" if not session.active() and not relay_host else "multiplayer"
	var crowd = boulevard.crowd
	ctx.npc_budget_deferred=crowd.deferred_due_to_cost
	ctx.npc_creation_spent_usec=crowd.create_spent_usec
	if host_server:
		ctx.route_catalog_hits=host_server.npc_routes.catalog_hits
		ctx.route_catalog_active=host_server.npc_routes.catalog_matches
		var autosave_stats: Variant = host_server.get("autosave_diagnostics")
		if autosave_stats is Dictionary: ctx.autosave_diagnostics = autosave_stats.duplicate()
		var agents: Dictionary = host_server.world.get("npc_047",{}).get("agents",{})
		ctx.npc_active = agents.size()
		var routes := 0
		var at_home := 0
		var asleep := 0
		var working := 0
		var outside := 0
		for a in agents.values():
			if not a is Dictionary: continue
			var traveling: bool = a.get("phase") == "travel"
			var sheltered: bool = bool(a.get("is_inside",false)) and not traveling
			if traveling: routes += 1
			if not sheltered: outside += 1
			if sheltered and a.get("place") == a.get("home"): at_home += 1
			if not traveling and a.get("task") == "sleep": asleep += 1
			if not traveling and a.get("task") == "work": working += 1
		ctx.npc_navigation = routes
		ctx.npc_home = at_home
		ctx.npc_sleep = asleep
		ctx.npc_work = working
		ctx.npc_outside = outside
	else:
		ctx.npc_active = null # client only receives nearby public rows
		ctx.npc_navigation = null
	var named_visible := 0
	var named_animated := 0
	if not indoors:
		for walker in boulevard.walkers:
			if not is_instance_valid(walker) or not walker.is_visible_in_tree(): continue
			named_visible += 1
			var visual = walker.get_node_or_null("CharacterVisual")
			if is_instance_valid(visual) and is_instance_valid(visual.animation) and visual.animation.is_playing():
				named_animated += 1
	ctx.npc_visible = 0 if indoors else crowd.visible_ids.size() + named_visible
	ctx.npc_animated = 0 if indoors else crowd.active_pose_count + named_animated
	ctx.npc_named_visible = named_visible
	ctx.npc_decorative_visible = 0 # no decorative walkers are included here
	# The visual batch is not the complement of the logical population.
	# Sleeping and off-screen residents have no submitted street model.
	var batched: int = 0 if indoors else crowd.batched_person_count
	ctx.npc_batched_visible = batched
	ctx.npc_simplified = batched
	ctx.npc_nearby = 0 if indoors else crowd.nearby.size() + crowd.named_rows.size()
	ctx.npc_pooled = crowd.retained.size()
	ctx.npc_pending_visual = 0 if indoors else crowd.professional_pending
	ctx.npc_prewarm_failed = crowd.prewarm_failed.size()
	# No authoritative resident vehicle-occupancy/occlusion counter exists.
	ctx.npc_in_transport = null
	if original_entry_gate_049.active:
		ctx.phase=original_entry_gate_049.phase
		ctx.location="Подготовка жителей" if ctx.phase=="loading" else "Переход"
		ctx.action="Подготовка профессиональных моделей"
	return ctx
