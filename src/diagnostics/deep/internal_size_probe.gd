extends CompositorEffect
## Metadata-only, transient outside measured windows; no framebuffer readback.
var _size:=Vector2i.ZERO
var _lock:=Mutex.new()

func _init():
	effect_callback_type=CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT

func _render_callback(_stage:int,data:RenderData):
	var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers:
		var observed:=buffers.get_internal_size()
		_lock.lock()
		_size=observed
		_lock.unlock()

func read()->Vector2i:
	_lock.lock()
	var s:=_size
	_lock.unlock()
	return s

func measure(camera:Camera3D,tree:SceneTree)->Vector2i:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method() not in ["forward_plus","mobile"]:
		return Vector2i.ZERO
	var old:Compositor=camera.compositor
	var wrapper:=Compositor.new()
	var effects:Array[CompositorEffect]=[]
	if old:effects.assign(old.compositor_effects)
	effects.append(self);wrapper.compositor_effects=effects
	camera.compositor=wrapper
	var deadline:=Time.get_ticks_msec()+3000
	for i in 180:
		await tree.process_frame
		if read()!=Vector2i.ZERO or Time.get_ticks_msec()>deadline:break
	camera.compositor=old
	return read()
