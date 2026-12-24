extends RefCounted
const PREFIX=preload("res://diagnostics/deep/cafe_static_prefix.gd")
const FACTORS:=["stock","cafe_candidate","exterior_shadows","exterior_color","cafe_lights","cafe_glass","cafe_transparency","cafe_reflections"]
const OFF:=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const ON:=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const ONLY:=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
var game
var cafe:Node3D
var inventory:Dictionary={}
var mutations:Array=[]
var info:Dictionary={}
var prefix
var targets:Dictionary={}

func setup(g)->Dictionary:
	restore();game=g;targets.clear();inventory.clear()
	if g==null or not g.is_inside_tree() or g.get("original_street_049")==null or not g.original_street_049.active or g.me.get("place","")!="cafe":
		inventory={"ready":false,"reason":"not in professional cafe"};return inventory
	cafe=g.original_street_049.cafe
	if not is_instance_valid(cafe) or not cafe.is_visible_in_tree():inventory={"ready":false,"reason":"cafe hidden"};return inventory
	for f in FACTORS:targets[f]=[]
	var s=g.original_street_049
	var roots:Array=[s.house,s.setting]
	roots.append_array(s.residential);roots.append_array(s.commercial_shops.values());roots.append_array(s.street_modules);roots.append_array(s.street_trees)
	if s.landscape_art:
		roots.append_array(s.landscape_art.buildings);roots.append_array([s.landscape_art.garden,s.landscape_art.trail,s.landscape_art.forest])
	var ext:Dictionary={}
	for p in roots:
		if is_instance_valid(p) and p!=cafe:ext[p]=true
	var ext_count:=0;var cafe_count:=0;var mixed:=0
	for n in g.find_children("*","GeometryInstance3D",true,false):
		if not n.is_visible_in_tree() or not n is MeshInstance3D and not n is MultiMeshInstance3D or n.get_world_3d()!=cafe.get_world_3d():continue
		if cafe.is_ancestor_of(n):
			cafe_count+=1
			if not n is MeshInstance3D or not n.mesh or n.get_child_count()!=0 or n.mesh.get_surface_count()==0:continue
			var trans:=true;var glass:=true
			for k in n.mesh.get_surface_count():
				var m=n.get_active_material(k)
				if not m is StandardMaterial3D or m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:trans=false;glass=false;break
				var label:=str(m.resource_name).to_lower()
				if "glass" not in label and "glaz" not in label and label!="clear" and "glaz" not in str(n.name).to_lower():glass=false
			if trans:targets.cafe_transparency.append([n,"visible",false])
			if glass:targets.cafe_glass.append([n,"visible",false])
			continue
		var p=n.get_parent()
		while p and p!=g and not ext.has(p):p=p.get_parent()
		if not ext.has(p):continue
		ext_count+=1
		if n.get_child_count()!=0:mixed+=1;continue
		match n.cast_shadow:
			OFF:targets.exterior_color.append([n,"visible",false])
			ONLY:targets.exterior_shadows.append([n,"visible",false])
			ON:
				targets.exterior_color.append([n,"cast_shadow",ONLY]);targets.exterior_shadows.append([n,"cast_shadow",OFF])
			_:targets.exterior_shadows.append([n,"cast_shadow",OFF])
	var lamps:=cafe.find_children("*","Light3D",true,false)
	for l in lamps:
		if l.is_visible_in_tree() and l.light_energy>0:targets.cafe_lights.append([l,"light_energy",0.0])
	for p in g.find_children("*","ReflectionProbe",true,false):
		if p.is_visible_in_tree() and p.get_world_3d()==cafe.get_world_3d():targets.cafe_reflections.append([p,"visible",false])
	var counts:Dictionary={}
	for k in FACTORS:counts[k]=targets[k].size()
	inventory={"ready":true,"local_targets":counts,"cafe_meshes_visible_in_tree":cafe_count,"cafe_authored_lights":lamps.size(),"external_static_meshes_visible_in_tree":ext_count,"mixed_ext_nodes_skipped":mixed,"cutaway":cafe.get_meta("original_049_cutaway",false),"reflection_scope":"Active local reflection probes only, not sky or material specular; no target means unavailable.","exterior_scope":"Visible professional building/street/vegetation leaves; excludes cafe, NPC, vehicles, terrain and unrelated batches. Not all geometry outside the cafe is invisible.","per_factor_gpu_ms":null}
	return inventory.duplicate(true)

func apply(id:String)->Dictionary:
	restore()
	info={"id":id,"ready":false,"affected":0,"kind":"diagnostic_ablation_not_optimization","reason":"","inventory":inventory.duplicate(true)}
	if not inventory.get("ready",false) or id not in FACTORS or not is_instance_valid(cafe) or game.me.get("place","")!="cafe":
		info.reason="missing cafe or unsupported factor";return diagnostics()
	if id=="stock":info.ready=true;info.kind="stock";return diagnostics()
	if id=="cafe_candidate":
		info.kind="quality_candidate_not_accepted"
		prefix=PREFIX.new();game.add_child(prefix)
		var s:Dictionary=prefix.prepare(game)
		if not s.ready or not prefix.activate():info.reason=s.get("reason","unsafe camera");info.candidate=s;prefix.restore();prefix.free();prefix=null;return diagnostics()
		info.affected=s.batches;info.ready=true;return diagnostics()
	if targets[id].is_empty():info.reason="no eligible active targets at this cutaway/time (N/A, not zero cost)";return diagnostics()
	for row in targets[id]:
		var n=row[0];var prop:String=row[1]
		if not is_instance_valid(n) or not n.is_visible_in_tree() or n.get(prop)==row[2]:continue
		mutations.append([n,prop,n.get(prop),row[2]]);n.set(prop,row[2])
	info.affected=mutations.size();info.ready=info.affected>0
	if not info.ready:info.reason="targets changed since inventory"
	return diagnostics()

func check_active()->bool:
	if not info.get("ready",false) or not is_instance_valid(cafe) or game.me.get("place","")!="cafe":return false
	if prefix:return prefix.armed and not prefix.invalidated
	for row in mutations:
		if not is_instance_valid(row[0]) or row[0].get(row[1])!=row[3]:return false
	return true

func diagnostics()->Dictionary:
	var o:=info.duplicate(true)
	if prefix:o.candidate=prefix.stats.duplicate(true)
	return o

func restore()->bool:
	var ok:=true
	for i in range(mutations.size()-1,-1,-1):
		var row:Array=mutations[i]
		if not is_instance_valid(row[0]):ok=false;continue
		row[0].set(row[1],row[2]);ok=ok and row[0].get(row[1])==row[2]
	mutations.clear()
	if prefix:prefix.restore();prefix.free();prefix=null
	info.clear();return ok

static func counters(v:Viewport)->Dictionary:
	var o={"visible_draws":null,"visible_primitives":null,"shadow_draws":null,"shadow_primitives":null,"gpu_ms":null}
	if not is_instance_valid(v) or DisplayServer.get_name()=="headless":return o
	o.visible_draws=v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	o.visible_primitives=v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	if RenderingServer.get_current_rendering_method()=="mobile":
		o.shadow_draws=v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		o.shadow_primitives=v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var gpu:=RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
	if gpu>0 and is_finite(gpu):o.gpu_ms=gpu
	return o
