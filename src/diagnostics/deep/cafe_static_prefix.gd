extends Node
## Lab only. Keep the original MultiMesh, color/transform buffer, instance IDs
## and full bounds. Omit only a suffix outside the padded single-camera frustum.
const BLOCK:=8
var game
var camera:Camera3D
var rows:Array=[]
var stats:Dictionary={}
var armed:=false
var invalidated:=false
var cached:=false
var old_tx:=Transform3D()
var old_proj:=Projection()
var old_rect:=Rect2()

static func outside(b:AABB,planes:Array[Plane])->bool:
	var c:=b.get_center();var h:=b.size*.5
	for p in planes:
		if p.distance_to(c)>p.normal.abs().dot(h)+0.3:return true
	return false

func _safe_view()->bool:
	if not is_instance_valid(camera) or camera.get_viewport().get_camera_3d()!=camera or camera.get_world_3d()!=game.get_world_3d():return false
	var world:=camera.get_world_3d()
	for env in [camera.environment,world.environment,world.fallback_environment]:
		if env and (env.sdfgi_enabled or env.ssr_enabled):return false
	return true

func prepare(g)->Dictionary:
	game=g;camera=g.camera;process_priority=100000;set_process(false)
	stats={"ready":false,"batches":0,"slots":0,"peak_skipped":0,"skipped":0,"max_update_us":0,"reason":"no verified source batch"}
	if not _safe_view():stats.reason="unsupported view or indirect lighting";return stats
	for v in g.get_tree().root.find_children("*","Viewport",true,false):
		if v!=camera.get_viewport() and v.find_world_3d()==camera.get_world_3d() and v.get_camera_3d()!=null:stats.reason="secondary city viewport";return stats
	for kind in ["ReflectionProbe","VoxelGI","LightmapGI"]:
		for node in g.find_children("*",kind,true,false):
			if node.get_world_3d()==camera.get_world_3d():stats.reason="secondary lighting capture";return stats
	var owners:Dictionary={}
	for a in g.find_children("*","MultiMeshInstance3D",true,false):
		if a.multimesh:owners[a.multimesh]=1+int(owners.get(a.multimesh,0))
	var dummy:=DisplayServer.get_name()=="headless"
	for child in g.get_children():
		var n:=child as MultiMeshInstance3D
		if not n or not n.has_meta("cafe_lab_static_rows") or not n.is_visible_in_tree() or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or n.global_transform!=Transform3D.IDENTITY or n.custom_aabb!=AABB():continue
		var m:=n.multimesh;var mat:=n.material_override as StandardMaterial3D
		if not m or n.get_meta("cafe_lab_static_rid",-1)!=m.get_instance_id() or owners[m]!=1 or m.instance_count<32 or m.visible_instance_count!=-1 or not m.use_colors or m.use_custom_data or m.custom_aabb!=AABB():continue
		if mat==null or mat.grow or mat.fixed_size or mat.next_pass or n.material_overlay or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED or mat.heightmap_enabled or mat.use_particle_trails:continue
		if not (m.mesh is BoxMesh or m.mesh is CylinderMesh):continue
		var authored:Array=n.get_meta("cafe_lab_static_rows")
		if authored.size()!=m.instance_count:continue
		var native:=m.get_aabb();var meshbox:=m.mesh.get_aabb()
		var boxes:Array[AABB]=[];var blocks:Array[AABB]=[];var full:=AABB();var group:=AABB()
		for i in authored.size():
			var b:AABB=authored[i][0]*meshbox
			if not b.has_volume() or not b.is_finite() or (not dummy and not native.grow(.05).encloses(b)):break
			full=b if i==0 else full.merge(b);boxes.append(b)
			group=b if i%BLOCK==0 else group.merge(b)
			if (i+1)%BLOCK==0 or i+1==authored.size():blocks.append(group)
		if boxes.size()!=authored.size():continue
		rows.append({"node":n,"m":m,"mesh":m.mesh,"mat":mat,"native":full if dummy else native,"boxes":boxes,"blocks":blocks,"count":authored.size(),"written":-1})
		stats.slots+=m.instance_count
	stats.batches=rows.size();stats.ready=not rows.is_empty();stats.buffer_source="original fixed landscape.flush stone/wood transforms; headless AABB reconstructed only for geometric checks" 
	if stats.ready:stats.reason=""
	return stats

func added(n:Node):
	if n is Camera3D or n is ReflectionProbe or n is VoxelGI or n is LightmapGI:invalidated=true

func activate()->bool:
	if not stats.get("ready",false) or not _safe_view():return false
	for row in rows:row.node.custom_aabb=row.native
	game.get_tree().node_added.connect(added)
	armed=true;invalidated=false;cached=false;set_process(true);refresh()
	return armed

func _process(_dt:float):refresh()
func refresh():
	if not armed:return
	var t:=Time.get_ticks_usec()
	if invalidated or not _safe_view() or game.me.get("place","")!="cafe":invalidated=true;restore();return
	for r in rows:
		if not is_instance_valid(r.node) or r.node.multimesh!=r.m or r.node.material_override!=r.mat or r.node.material_overlay or r.m.mesh!=r.mesh or r.node.global_transform!=Transform3D.IDENTITY or r.node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or r.m.instance_count!=r.count or r.m.visible_instance_count!=r.written or r.node.custom_aabb!=r.native:
			invalidated=true;restore();return
	var tx:=camera.get_camera_transform();var pj:=camera.get_camera_projection();var rect:=camera.get_viewport().get_visible_rect()
	if cached and old_tx==tx and old_proj==pj and old_rect==rect:return
	cached=true;old_tx=tx;old_proj=pj;old_rect=rect
	var planes:=camera.get_frustum();var total:=0
	for r in rows:
		var keep:int=r.count
		if not outside(r.native,planes):
			for j in range(r.blocks.size()-1,-1,-1):
				if outside(r.blocks[j],planes):keep=j*BLOCK;continue
				for i in range(keep-1,j*BLOCK-1,-1):
					if not outside(r.boxes[i],planes):break
					keep=i
				break
		total+=int(r.count)-keep
		var write:int=-1 if keep==r.count else keep
		if write!=r.written:r.m.visible_instance_count=write;r.written=write
	stats.skipped=total;stats.peak_skipped=maxi(stats.peak_skipped,total);stats.max_update_us=maxi(stats.max_update_us,Time.get_ticks_usec()-t)

func restore():
	if armed:
		if game.get_tree().node_added.is_connected(added):game.get_tree().node_added.disconnect(added)
		for r in rows:
			if is_instance_valid(r.m):r.m.visible_instance_count=-1;r.written=-1
			if is_instance_valid(r.node):r.node.custom_aabb=AABB()
	armed=false;set_process(false)
