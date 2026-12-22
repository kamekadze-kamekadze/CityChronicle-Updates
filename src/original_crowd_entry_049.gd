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

static func requested()->bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-crowd-entry-049")

func begin(game,reason:String)->void:
	if active or not requested() or not game.original_street_049.active:return
	phase=reason
	active=true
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
	var backdrop:=ColorRect.new()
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

func finish(outcome:String)->void:
	if not active:return
	elapsed_ms=Time.get_ticks_msec()-start_ms
	active=false
	result=outcome
	if is_instance_valid(layer):
		layer.hide()
		layer.queue_free()
	layer=null
	label=null

func observe(game)->void:
	if not active:return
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
