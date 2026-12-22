extends RefCounted
## Presentation readiness only: the world, network, saves and NPC simulation
## continue while the existing creation budget fills the visible actor set.
## Experimental launch flag; does not alter quality, radius or registry.
const MAX_TICKS:=32
const MAX_WALL_MS:=12000
var active:=false
var phase:="loading"
var result:=""
var ticks:=0
var settled:=0
var elapsed_ms:=0
var start_ms:=0
var last_sequence:=-1
var layer:CanvasLayer
var label:Label
var backdrop:ColorRect
var render_viewport:Viewport
var render_token:int
var render_warming:=false
const HiddenCityLease0492=preload("res://viewport_disable_3d_0492.gd")

func _covers_viewport()->bool:
	if not active or render_warming or not is_instance_valid(layer) or not layer.visible:return false
	if not is_instance_valid(backdrop) or not backdrop.is_visible_in_tree() or backdrop.material!=null:return false
	if backdrop.color.a!=1.0 or backdrop.modulate.a!=1.0 or backdrop.self_modulate.a!=1.0:return false
	var viewport:=backdrop.get_viewport()
	if viewport!=backdrop.get_tree().root:return false
	var transform:=backdrop.get_global_transform_with_canvas()
	if not is_zero_approx(transform.x.y) or not is_zero_approx(transform.y.x) or transform.x.x<=0.0 or transform.y.y<=0.0:return false
	var target:=backdrop.get_viewport_rect()
	return target.size.x>0.0 and target.size.y>0.0 and (transform*Rect2(Vector2.ZERO,backdrop.size)).encloses(target)

func _release_hidden_city()->void:
	if is_instance_valid(render_viewport):HiddenCityLease0492.release(render_viewport,render_token)
	render_viewport=null

func _release_exiting_layer(token:int)->void:
	# A queued old layer may exit after a new transition began in the
	# same frame. Its callback must not release the new owner's lease.
	if render_token==token:_release_hidden_city()

func _refresh_hidden_city()->void:
	if not _covers_viewport():
		_release_hidden_city()
		return
	var viewport:=backdrop.get_viewport()
	if render_viewport==viewport:return
	_release_hidden_city()
	render_viewport=viewport
	render_token=layer.get_instance_id()
	HiddenCityLease0492.acquire(viewport,render_token)


static func requested()->bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-crowd-entry-049")

func begin(game,reason:String)->void:
	if active or not requested() or not game.original_street_049.active:return
	phase=reason
	active=true
	render_warming=false
	result=""
	ticks=0
	settled=0
	elapsed_ms=0
	start_ms=Time.get_ticks_msec()
	last_sequence=game.boulevard.crowd.visual_sequence
	layer=CanvasLayer.new()
	layer.name="OriginalCrowdEntry049"
	layer.layer=126
	game.add_child(layer)
	backdrop=ColorRect.new()
	backdrop.color=Color("#101d26")
	backdrop.mouse_filter=Control.MOUSE_FILTER_STOP
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label=Label.new()
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",24)
	backdrop.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.text="Готовим жителей города…"
	game.clear_world_touch()
	backdrop.visibility_changed.connect(_refresh_hidden_city)
	backdrop.item_rect_changed.connect(_refresh_hidden_city)
	layer.visibility_changed.connect(_refresh_hidden_city)
	layer.tree_exiting.connect(_release_exiting_layer.bind(layer.get_instance_id()))
	_refresh_hidden_city()
	_refresh_hidden_city.call_deferred()

func finish(outcome:String)->void:
	if not active:return
	elapsed_ms=Time.get_ticks_msec()-start_ms
	active=false
	_release_hidden_city()
	result=outcome
	if is_instance_valid(layer):
		layer.hide()
		layer.queue_free()
	layer=null
	label=null
	backdrop=null

func observe(game)->void:
	if not active:return
	_refresh_hidden_city()
	if not game.running or game.me.is_empty():
		finish("cancelled")
		return
	if is_instance_valid(game.home_view):
		finish("interior")
		return
	var crowd=game.boulevard.crowd
	if crowd.visual_sequence!=last_sequence:
		last_sequence=crowd.visual_sequence
		ticks+=1
		var count:int=crowd.visible_ids.size()
		var ready:bool=crowd.authoritative and crowd.professional_pending==0 and crowd.professional_visible==count and crowd.professional_upgrade_pending==0
		settled=settled+1 if ready else 0
		# Resume rendering on the first settled tick while the loading
		# layer remains visible. The mandatory second settled tick then
		# permits at least a rendering opportunity before gameplay display.
		# Do not force another suspend/resume if readiness fluctuates.
		if settled==1 and not render_warming:
			render_warming=true
			_release_hidden_city()
		label.text="Готовим жителей города…  %d/%d" % [crowd.professional_visible,count]
		if settled>=2:
			finish("ready")
			return
	if ticks>=MAX_TICKS or Time.get_ticks_msec()-start_ms>=MAX_WALL_MS:
		# Never trap a player or silently pretend that failed models were prepared.
		finish("timeout")
		game.activity_feed.push("Графика","Не все модели жителей подготовлены. Диагностика записана.")
		game.message.text="Не все модели жителей подготовлены. Диагностика записана."
		preload("res://perf/performance_monitor.gd").marker(&"npc_visual_entry_timeout")
