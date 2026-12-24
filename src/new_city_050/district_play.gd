extends Node3D
## Stage 1–5 private slice. Movement and auto-route use the same wall/door/boarding paths.
signal phase_changed(name:String)
const Plan=preload("res://new_city_050/district_plan.gd")
const Transport=preload("res://new_city_050/transport.gd")
const PROFESSIONAL_PATH="res://professional_character_049.gd"
const Appearance=preload("res://character_appearance.gd")
const WALK:=2.1
const RUN:=4.4
var district
var transport=Transport.new()
var player:=Node3D.new()
var viewpoint:=Camera3D.new()
var avatar:Node3D
var motion:AnimationPlayer
var phase:="street"
var auto_route:=false
var route_step:=0
var route_loops:=0
var _visits:Dictionary={}
var route_error:=""
var _stage_since_ms:=0
var _last_route_step:=-1
var _record_route:=false
var route_wait:=0.0
var cafe_count:=0
var travelled:=0.0
var velocity:=Vector3.ZERO
var yaw:=-.27
var pitch:=.34
var running:=false
var _anchors:=Plan.anchors()
var _walls:=Plan.obstacles()
var _move_touch:=-1
var _look_touch:=-1
var _stick:=Vector2.ZERO
var _mouse_look:=false
var _ui_time:=0.0
var _queued_enter:=false
var _message:=""
var _message_until:=0.0
var _time:=0.0
var _hud:=Control.new()
var _layer:=CanvasLayer.new()
var _status:=Label.new()
var _context:Button
var _phone:=PanelContainer.new()
var _phone_title:=Label.new()
var _phone_rows:=VBoxContainer.new()
var _run_button:Button
var _pad:Stick
var _clip:=""
var _probe:=false
var _probe_events:Array[Dictionary]=[]
var _probe_dropped:=0
var _probe_ticks:=0
var _max_us:=PackedInt64Array([0,0,0,0,0])
var _last_us:=PackedInt64Array([0,0,0,0,0])
const _STAGES=["transport_tick","rider_enter","movement_avatar","camera","hud"]

func configure_probe(enabled:bool)->void:
	_probe=enabled
	_probe_events.clear()
	_probe_dropped=0
	_probe_ticks=0
	_max_us.fill(0)
	_last_us.fill(0)
	transport.configure_probe(enabled)

func probe_snapshot()->Dictionary:
	return {"enabled":_probe,"ticks":_probe_ticks,"last_us":Array(_last_us),"max_us":Array(_max_us),"stages":_STAGES,"dropped":_probe_dropped,"transport":transport.probe_snapshot()}

func drain_events()->Array[Dictionary]:
	var out:=_probe_events
	_probe_events=[]
	out.append_array(transport.drain_events())
	return out

func _trace(kind:String,start:int,end:int,extra:Dictionary={})->void:
	if _probe_events.size()>=128:
		_probe_dropped+=1
		return
	var row:Dictionary={"source":"play","kind":kind,"start_us":start,"end_us":end,"duration_us":end-start,"frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),"phase":phase,"position":[player.position.x,player.position.y,player.position.z],"route_step":route_step}
	row.merge(extra)
	_probe_events.append(row)

func _stage(i:int,start:int)->int:
	var now:=Time.get_ticks_usec()
	var cost:=now-start
	_last_us[i]=cost
	_max_us[i]=maxi(_max_us[i],cost)
	if cost>=2000:_trace(_STAGES[i],start,now)
	return now

class Stick extends Control:
	var input_axis:=Vector2.ZERO
	func _draw()->void:
		var mid:=size*.5
		var r:=minf(mid.x,mid.y)-3
		draw_circle(mid,r,Color(.04,.09,.11,.6),true,-1,true)
		draw_arc(mid,r,0,TAU,64,Color(.52,.82,.76,.7),2,true)
		draw_circle(mid+input_axis*r*.60,r*.31,Color(.67,.88,.82,.85),true,-1,true)
		for a in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var end:Vector2=mid+a*r*.85
			draw_line(end-a*r*.09+a.orthogonal()*r*.08,end,Color(.8,.95,.9,.75),2,true)
			draw_line(end,end-a*r*.09-a.orthogonal()*r*.08,Color(.8,.95,.9,.75),2,true)

func setup(owner_district,render_models:bool=true)->void:
	district=owner_district
	add_child(transport)
	transport.setup(render_models)
	add_child(player)
	player.position=_anchors.spawn
	if render_models:
		var creator:Script=load(PROFESSIONAL_PATH)
		avatar=creator.create(0,Appearance.decode(1,[1,0,1,1,0,0,0]),true)
	if avatar:
		player.add_child(avatar)
		motion=avatar.get_node_or_null("ProfessionalMotion049") as AnimationPlayer
	_animate(Vector3.ZERO,false,0)
	add_child(viewpoint)
	viewpoint.fov=66
	viewpoint.near=.07
	viewpoint.far=240
	viewpoint.make_current()
	_build_hud()
	_camera()
	get_viewport().size_changed.connect(_fit_ui)
	_fit_ui()
	_update_hud()

func get_camera()->Camera3D:return viewpoint
func get_focus()->Vector3:return player.position
func get_velocity()->Vector3:return velocity
func focus_position()->Vector3:return get_focus()
func is_inside()->bool:return phase=="interior"

func _phase(s:String)->void:
	if s!=phase:
		if _probe:
			var now:=Time.get_ticks_usec()
			_trace("phase_changed",now,now,{"to":s})
		phase=s
		phase_changed.emit(phase)

func location_phase()->String:
	if phase=="interior":return "cafe"
	if phase in ["taxi","bus"]:return phase
	if player.position.z>=29:return "waterfront"
	if player.position.z>=13 and player.position.x>=18:return "park"
	return "street"

func _route_watch()->void:
	var tag:=location_phase()
	if not _visits.has(tag):_visits[tag]=true
	var now:=Time.get_ticks_msec()
	if _last_route_step!=route_step:
		_stage_since_ms=now
		_last_route_step=route_step
	elif now-_stage_since_ms>90000 and route_error.is_empty():
		route_error="Этап %d не завершился за 90 с: %s"%( [route_step,transport.player_hint()] )

func diagnostics()->Dictionary:
	return {"phase":phase,"location":location_phase(),"visits":_visits.duplicate(),"route_error":route_error,"stalled_s":(Time.get_ticks_msec()-_stage_since_ms)/1000.0 if _record_route else 0.0,"route_complete_sample":route_loops>0 and _visits.size()==6 and route_error.is_empty(),"walked_m":snappedf(travelled,.01),"auto_route":auto_route,"route_step":route_step,"route_loops":route_loops,"cafe_entries":cafe_count,"ride_state":transport.trip_state(Transport.PLAYER),"rides_completed":transport.completed,"payments":transport.payments,"fare_total":transport.fare_total,"wallet":transport.wallet,"transport_tickets":transport.jobs.size(),"player_professional_rig":motion!=null}
func get_snapshot()->Dictionary:return diagnostics()

func _msg(s:String)->void:
	_message=s
	_message_until=_time+3.0

func _interaction()->void:
	if _phone.visible:
		_phone.hide()
		return
	if phase=="interior":
		if player.position.distance_to(district.cafe.doorway())>4.6:
			_msg("Выход у стеклянной двери")
			return
		player.position=district.cafe.exit_to_street()
		district.stream.set_interior(false)
		_phase("street")
		yaw=PI
		return
	if phase!="street":return
	if transport.trip_state(Transport.PLAYER)=="waiting":
		if not transport.board_player(player.position):_msg(transport.player_hint())
		else:_phase(str(transport.jobs[Transport.PLAYER].kind))
		return
	if player.position.distance_to(district.cafe.doorway())<=2.8:
		_queued_enter=true
		_try_enter()
		return
	var i:=Transport.nearest_stop(player.position)
	if Transport.at_stop(player.position,i):
		transport.request(Transport.PLAYER,"bus",i,1-i)
		transport.board_player(player.position)
		if transport.trip_state(Transport.PLAYER)=="riding":_phase("bus")
		else:_msg("Маршрут 07 • ожидание у остановки")
	else:_msg("Подойдите к кафе или остановке. Такси доступно в телефоне.")

func _try_enter()->void:
	if not _queued_enter:return
	if phase!="street" or player.position.distance_to(district.cafe.doorway())>2.8:
		_queued_enter=false
		return
	district.cafe.preload_near(player.position)
	if not district.cafe.ready_for_entry():
		_msg("Готовим интерьер кафе…")
		return
	player.position=district.cafe.enter()
	district.stream.set_interior(true)
	cafe_count+=1
	_queued_enter=false
	_phase("interior")
	yaw=.25

func _physics_process(delta:float)->void:
	if district==null:return
	var t0:=Time.get_ticks_usec() if _probe else 0
	_time+=delta
	transport.night=bool(district.night)
	transport.tick(delta)
	if _probe:t0=_stage(0,t0)
	var before:=player.position
	var ride=transport.rider_position(Transport.PLAYER)
	if ride is Vector3:
		player.position=ride
		_phase(str(transport.jobs[Transport.PLAYER].kind))
	else:
		var drop=transport.consume_arrival(Transport.PLAYER)
		if drop is Vector3:
			player.position=drop
			_phase("street")
			_msg("Прибыли • поездка завершена")
	_try_enter()
	if _probe:t0=_stage(1,t0)
	var direction:=Vector3.ZERO
	var fast:=running or Input.is_physical_key_pressed(KEY_SHIFT)
	if auto_route:
		direction=_auto_direction(delta)
		_route_watch()
		fast=true
	elif phase in ["street","interior"] and not _phone.visible:
		var axis:=_stick+Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		axis=axis.limit_length(1.0)
		direction=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw)
	if phase in ["street","interior"]:
		var start:=player.position
		_walk(direction*(RUN if fast and not is_inside() else WALK)*delta)
		var displacement:=player.position-start
		travelled+=displacement.length()
		_animate(displacement,fast and not is_inside(),delta)
	if avatar:avatar.visible=phase=="street"
	velocity=(player.position-before)/maxf(delta,.0001)
	if velocity.length()>15:velocity=Vector3.ZERO # a doorway is not a prediction of outdoor travel
	if _probe:t0=_stage(2,t0)
	_camera()
	if _probe:t0=_stage(3,t0)
	_ui_time+=delta
	if _ui_time>.2:
		_ui_time=0
		_update_hud()
	if _probe:
		_stage(4,t0)
		_probe_ticks+=1

func _animate(displacement:Vector3,fast:bool,dt:float)->void:
	if not avatar or not motion:return
	var moving:=displacement.length_squared()>.000001
	if moving:player.rotation.y=lerp_angle(player.rotation.y,atan2(displacement.x,displacement.z),clampf(dt*14,0,1))
	var label:="run" if moving and fast else ("walk" if moving else "idle")
	if label!=_clip:
		_clip=label
		motion.play(label,.14)
	motion.advance(dt)

func _allowed(p:Vector3)->bool:
	if is_inside():return district.cafe.contains_walk_point(p)
	if p.x< -70 or p.x>70 or p.z< -46 or p.z>36:return false
	for rect:Rect2 in _walls:
		if rect.grow(.28).has_point(Vector2(p.x,p.z)):return false
	return true

func _walk(step:Vector3)->void:
	var p:=player.position
	var x:=p+Vector3(step.x,0,0)
	if _allowed(x):p=x
	var z:=p+Vector3(0,0,step.z)
	if _allowed(z):p=z
	player.position=p

func _camera()->void:
	if is_inside():
		viewpoint.position=player.position+Vector3.UP*1.56
		var look_elevation:=clampf(.28-pitch,-.75,.48)
		var forward:=Vector3(0,sin(look_elevation),-cos(look_elevation)).rotated(Vector3.UP,yaw)
		viewpoint.look_at(viewpoint.position+forward)
		return
	var center:=player.position+Vector3.UP*(1.45 if phase=="street" else 2.35)
	var length:=5.8 if phase=="street" else 10.0
	var outward:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	# Stop camera before a wall when the actor is right next to a facade.
	var reach:=length
	for w:Rect2 in _walls:
		var box:=AABB(Vector3(w.position.x-.12,0,w.position.y-.12),Vector3(w.size.x+.24,12,w.size.y+.24))
		var hit=box.intersects_segment(center,center+outward*reach)
		if hit is Vector3:reach=minf(reach,maxf(.35,center.distance_to(hit)-.15))
	viewpoint.position=center+outward*reach
	viewpoint.look_at(center)

func set_auto_route(enabled:bool)->void:
	auto_route=enabled
	_record_route=enabled
	if enabled:
		_visits.clear()
		route_loops=0
		route_error=""
		_last_route_step=-1
		_stage_since_ms=Time.get_ticks_msec()
		_phone.hide()
		route_step=0
		route_wait=0
		if phase=="street":transport.cancel(Transport.PLAYER)
		_stick=Vector2.ZERO
		if _pad:_pad.input_axis=_stick;_pad.queue_redraw()

func _toward(target:Vector3,arrive:=.45)->Vector3:
	var d:=target-player.position
	d.y=0
	if d.length()<=arrive:
		route_step+=1
		return Vector3.ZERO
	yaw=lerp_angle(yaw,atan2(-d.x,-d.z)+.18,.045)
	return d.normalized()

func _auto_direction(dt:float)->Vector3:
	# Short continuous circuit. Each ride uses the same order, payment and boarding
	# API as manual input. No warps except the ordinary café threshold.
	match route_step:
		0:
			if is_inside():
				route_step=3
				return Vector3.ZERO
			if phase!="street":return Vector3.ZERO
			return _toward(district.cafe.doorway())
		1:
			if is_inside():route_step=2
			else:_interaction()
		2:
			route_wait+=dt
			yaw+=dt*.38
			if route_wait>=3:route_wait=0;route_step=3
		3:
			if is_inside():
				var toward:Vector3=Plan.CAFE+Vector3(.83,.23,3.0)-player.position
				if toward.length()>0.5:return toward.normalized()
				_interaction()
			else:route_step=4
		4:return _toward(Transport.STOPS[0])
		5:
			if phase=="bus":route_step=6
			else:_interaction()
		6:
			if phase=="street":route_step=7
		7:return _toward(_anchors.park)
		8:return _toward(_anchors.waterfront)
		9:return _toward(Transport.STOPS[1])
		10:
			if phase=="taxi":route_step=11
			elif transport.trip_state(Transport.PLAYER)=="waiting":_interaction()
			else:_call_taxi(1,0)
		11:
			if phase=="street":route_step=12
		12:return _toward(_anchors.spawn)
		_:
			route_loops+=1
			route_step=0
	return Vector3.ZERO

func _call_taxi(origin:int,dest:int)->void:
	if phase!="street" or not Transport.at_stop(player.position,origin):
		_msg("Для посадки подойдите к остановке: "+Transport.TITLES[origin])
	elif transport.request(Transport.PLAYER,"taxi",origin,dest):
		_msg("Такси вызвано. Оплата по прибытии: %d ₽"%Transport.quote("taxi",origin,dest))
	else:_msg("Заказ не принят. Проверьте активную поездку и баланс.")
	_phone.hide()

func _skin(color:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=color
	s.set_corner_radius_all(16)
	s.content_margin_left=14
	s.content_margin_right=14
	s.content_margin_top=8
	s.content_margin_bottom=8
	return s

func _button(parent:Control,title:String,callback:Callable)->Button:
	var b:=Button.new()
	b.text=title
	b.focus_mode=Control.FOCUS_NONE
	b.custom_minimum_size=Vector2(82,47)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_stylebox_override("normal",_skin(Color("213d42e8")))
	b.add_theme_stylebox_override("hover",_skin(Color("35585bea")))
	b.add_theme_stylebox_override("pressed",_skin(Color("28675d")))
	parent.add_child(b)
	b.pressed.connect(callback)
	return b

func _anchor(n:Control,ax:float,ay:float,rect:Rect2)->void:
	n.anchor_left=ax;n.anchor_right=ax;n.anchor_top=ay;n.anchor_bottom=ay
	n.offset_left=rect.position.x;n.offset_top=rect.position.y
	n.offset_right=rect.end.x;n.offset_bottom=rect.end.y

func _build_hud()->void:
	_layer.layer=3
	add_child(_layer)
	_layer.add_child(_hud)
	_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_pad=Stick.new()
	_pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_pad.name="WalkingPad"
	_hud.add_child(_pad)
	_anchor(_pad,0,1,Rect2(24,-158,134,134))
	_hud.add_child(_status)
	_anchor(_status,0,1,Rect2(25,-217,650,46))
	_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_status.add_theme_font_size_override("font_size",18)
	_status.add_theme_constant_override("outline_size",6)
	_status.add_theme_color_override("font_outline_color",Color("15272d"))
	_context=_button(_hud,"Действие",_interaction)
	_anchor(_context,1,1,Rect2(-267,-88,244,58))
	_run_button=_button(_hud,"Бег",func():running=not running;_update_hud())
	_anchor(_run_button,1,1,Rect2(-145,-148,122,46))
	var phone_key:=_button(_hud,"Телефон",_toggle_phone)
	_anchor(phone_key,1,1,Rect2(-267,-148,115,46))
	var phone_margin:=MarginContainer.new()
	_phone.add_theme_stylebox_override("panel",_skin(Color("10282bf8")))
	_hud.add_child(_phone)
	_anchor(_phone,.5,.5,Rect2(-188,-164,376,328))
	_phone.add_child(phone_margin)
	phone_margin.add_child(_phone_rows)
	_phone_rows.add_theme_constant_override("separation",9)
	_phone_rows.add_child(_phone_title)
	_phone_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_phone_title.add_theme_font_size_override("font_size",19)
	for i in Transport.STOPS.size():
		var fn:=func(destination:int):
			var from:=Transport.nearest_stop(player.position)
			if from==destination:_msg("Вы у ближайшей остановки назначения");_phone.hide();return
			_call_taxi(from,destination)
		_button(_phone_rows,"Такси → "+Transport.TITLES[i],fn.bind(i))
	_button(_phone_rows,"Отменить ожидание",func():
		if transport.cancel(Transport.PLAYER):_msg("Заказ отменён без списания")
		_phone.hide())
	_button(_phone_rows,"Закрыть",_phone.hide)
	_phone.hide()

func _fit_ui()->void:
	var size:=get_viewport().get_visible_rect().size
	var scale_factor:=clampf(minf(size.y/600.0,size.x/920.0),.40,2.4)
	_layer.scale=Vector2.ONE*scale_factor
	_hud.size=size/scale_factor

func _toggle_phone()->void:
	if _phone.visible:_phone.hide();return
	if auto_route:_msg("В автоматическом маршруте телефон управляется сценарием");return
	_update_phone_times()
	_phone.show()

func _update_phone_times()->void:
	var i:=Transport.nearest_stop(player.position)
	_phone_title.text="Город • Транспорт  /  %d ₽\nАвтобус 07 · билет %d ₽\nЛипа: %d с    Парк: %d с\nТакси: %d ₽ по прибытии"%[transport.wallet,Transport.BUS_FARE,transport.bus_eta_seconds(0),transport.bus_eta_seconds(1),Transport.quote("taxi",i,1-i)]


func _update_hud()->void:
	if not _context.is_inside_tree():return
	if _phone.visible:_update_phone_times()
	var i:=Transport.nearest_stop(player.position)
	var text:="Квартал у воды • %d ₽"%transport.wallet
	if transport.trip_state(Transport.PLAYER)!="":text=transport.player_hint()
	if _message_until>_time:text=_message
	_status.text=text
	_run_button.text="Бег: вкл" if running else "Бег: выкл"
	_context.disabled=auto_route or phase in ["bus","taxi"]
	if phase=="interior":_context.text="Выйти из кафе"
	elif phase in ["bus","taxi"]:_context.text="В пути"
	elif transport.trip_state(Transport.PLAYER)=="waiting":_context.text="Сесть в транспорт"
	elif player.position.distance_to(district.cafe.doorway())<2.8:_context.text="Войти в кафе"
	elif Transport.at_stop(player.position,i):_context.text="Автобус • %d ₽"%Transport.BUS_FARE
	else:_context.text="Действие"

func _input(event:InputEvent)->void:
	if district==null or not is_inside_tree() or auto_route:return
	if event is InputEventScreenTouch and not event.pressed:
		if event.index==_move_touch:
			_move_touch=-1;_stick=Vector2.ZERO;_pad.input_axis=_stick;_pad.queue_redraw()
		if event.index==_look_touch:_look_touch=-1
	elif event is InputEventScreenDrag:
		if event.index==_move_touch:
			var at:Vector2=_pad.get_global_transform_with_canvas().affine_inverse()*event.position
			_stick=((at-_pad.size*.5)/(_pad.size.x*.37)).limit_length(1.0)
			_pad.input_axis=_stick;_pad.queue_redraw()
			get_viewport().set_input_as_handled()
		elif event.index==_look_touch:
			_rotate_view(event.relative)
			get_viewport().set_input_as_handled()

func _rotate_view(relative:Vector2)->void:
	var unit:=1.0/maxf(get_viewport().get_visible_rect().size.y,200.0)
	yaw-=relative.x*unit*2.9
	pitch=clampf(pitch+relative.y*unit*1.7,.09,.97)

func _unhandled_input(event:InputEvent)->void:
	if district==null or auto_route or not is_inside_tree():return
	if event is InputEventScreenTouch and event.pressed and not _phone.visible:
		var at:Vector2=_pad.get_global_transform_with_canvas().affine_inverse()*event.position
		if _move_touch<0 and Rect2(Vector2.ZERO,_pad.size).has_point(at):
			_move_touch=event.index
			_stick=((at-_pad.size*.5)/(_pad.size.x*.37)).limit_length(1.0)
			_pad.input_axis=_stick;_pad.queue_redraw()
		elif _look_touch<0:_look_touch=event.index
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:_interaction()
			KEY_T:_toggle_phone()
			KEY_ESCAPE:_phone.hide()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		_mouse_look=event.pressed
	elif event is InputEventMouseMotion and _mouse_look:
		_rotate_view(event.relative)
