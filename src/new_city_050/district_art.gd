extends RefCounted
## All presentation in this class belongs exclusively to the opt-in district.
const P=preload("res://new_city_050/district_plan.gd")
const Arch=preload("res://benchmark/architecture_483.gd")
const Cottage=preload("res://cottage_shell_046.gd")
const Lots=preload("res://lots.gd")
const Water=preload("res://new_city_050/shore_water.gdshader")
const ASSET="res://assets/city_original_049/"
const CAFE="res://benchmark/architecture483_assets/cafe.glb"
const APT=ASSET+"residential_4.glb"
const FAR="res://new_city_050/assets/"
var _night:=false
var _lamps:Array[WeakRef]=[]
var _finish:Dictionary={}
var _grounds:Dictionary={}
var _cottages:Dictionary={}
var _flora:Dictionary={}
var _water:ShaderMaterial
# Exact grouping experiment: preserve all original meshes, imported LODs,
# material/instance transforms and full opaque shadow casting.
var _park_optimization:=false
var _group_count:=0
var _group_instances:=0
var _retier_count:=0
# Cold-path experiment: exact original immutable finishes for the two
# landmark source resources only. No scene, mesh or Node references here.
const LANDMARK_FINISH_CAP:=32
var _landmark_finish_enabled:=false
var _landmark_finishes:Dictionary={}
var _landmark_finish_hits:=0
func set_landmark_finish_reuse(enabled:bool)->void:
	_landmark_finish_enabled=enabled
	if not enabled:_landmark_finishes.clear()
func _landmark_finish(base:StandardMaterial3D)->Material:
	if not _landmark_finish_enabled:return _shared_finish(base)
	var key:=base.get_instance_id()
	if _landmark_finishes.has(key):
		_landmark_finish_hits+=1
		return _landmark_finishes[key].finish
	var finish:=_shared_finish(base)
	# Retain the base identity with the exact finish to avoid stale instance
	# IDs or guessing equivalence between distinct imported materials.
	if _landmark_finishes.size()<LANDMARK_FINISH_CAP:
		_landmark_finishes[key]={"base":base,"finish":finish}
	return finish
func set_park_optimization(enabled:bool)->void:
	_park_optimization=enabled
func park_stats()->Dictionary:
	return {"spatial_8m":_park_optimization,"lifetime_batches":_group_count,"lifetime_visual_instances":_group_instances,"retiered":_retier_count}
func retier_cell(node:Node3D,id:String,detail:int)->bool:
	# Do not eagerly build Full geometry for all Medium cells. First promotion
	# may still require the original load/build; subsequent tier swaps reuse it.
	if node==null or detail not in [0,1] or not node.has_meta("built_detail_050"):return false
	if int(node.get_meta("built_detail_050"))>detail:return false
	for child in node.get_meta("fine_nodes_050",[]):
		if is_instance_valid(child):child.visible=detail==0
	_retier_count+=1
	node.set_meta("active_detail_050",detail)
	return true

# Two identified cold paths only. These are resource handles, never live Nodes.
const LANDMARK_CELLS:={"1:1":APT,"2:1":CAFE}
var _requests:Dictionary={}
var _packs:Dictionary={}
var _errors:Dictionary={}
var _abandoned:Dictionary={}
var _request_starts:Dictionary={}
var _async_max_us:=0
var _request_count:=0

func sync_residency(desired:Dictionary)->void:
	for id:String in LANDMARK_CELLS:
		var path:String=LANDMARK_CELLS[id]
		if desired.has(id):
			_abandoned.erase(path)
			continue
		_packs.erase(path)
		if _requests.has(path):_abandoned[path]=true
	_poll_abandoned()

func _poll_abandoned()->void:
	for path:String in _abandoned.keys():
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if status==ResourceLoader.THREAD_LOAD_LOADED:ResourceLoader.load_threaded_get(path)
		_abandoned.erase(path);_requests.erase(path);_request_starts.erase(path)

func prepare_cell(id:String,detail:int)->bool:
	_poll_abandoned()
	if detail>1 or not LANDMARK_CELLS.has(id):return true
	var path:String=LANDMARK_CELLS[id]
	if _packs.has(path) or _errors.has(path):return true
	if not _requests.has(path):
		var err:=ResourceLoader.load_threaded_request(path,"PackedScene",false)
		if err!=OK:
			_errors[path]=error_string(err);push_error("District async asset error: "+path+" / "+error_string(err));return true
		_requests[path]=true;_request_count+=1;_request_starts[path]=Time.get_ticks_usec()
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_LOADED:
			_packs[path]=ResourceLoader.load_threaded_get(path)
			_async_max_us=maxi(_async_max_us,Time.get_ticks_usec()-int(_request_starts[path]))
			_requests.erase(path);_request_starts.erase(path)
			return true
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		_:
			_errors[path]="failed";_requests.erase(path);_request_starts.erase(path);push_error("District asynchronous load failed: "+path);return true

func resource_stats()->Dictionary:
	return {"async_landmark_requests":_request_count,"resident_landmark_packs":_packs.size(),"in_flight":_requests.size(),"async_max_wall_us":_async_max_us,
		"landmark_finishes":_landmark_finishes.size(),"landmark_finish_hits":_landmark_finish_hits,
		"landmark_finish_cap":LANDMARK_FINISH_CAP,"park":park_stats(),"errors":_errors.duplicate()}


func set_night(value:bool)->void:
	_night=value
	for i in range(_lamps.size()-1,-1,-1):
		var lamp=_lamps[i].get_ref()
		if is_instance_valid(lamp):lamp.visible=value
		else:_lamps.remove_at(i)

func _material(key:String)->Material:
	if _grounds.has(key):return _grounds[key]
	if key=="water":
		if not _water:
			_water=ShaderMaterial.new();_water.shader=Water
		return _water
	var colors:={"lawn":"78945a","asphalt":"74777a","paver":"b1aa98","curb":"cecabd","paint":"e7e1ca","amber":"caa24d","soil":"71664e","stone":"aaac9d","gravel":"bcb096","timber":"a28a6e","silt":"72836b","home_roof":"984e40"}
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(colors[key]);m.roughness=.93
	if key in ["asphalt","paver","stone","timber"]:
		m.resource_name={"asphalt":"asphalt","paver":"stone","stone":"stone","timber":"oak"}[key]
		Arch.configure_material_quality(m,4,2048)
		m.uv1_scale=Vector3.ONE*(.42 if key=="asphalt" else .65)
	_grounds[key]=m
	return m

func _face(bins:Dictionary,mat:String,p0:Vector3,p1:Vector3,p2:Vector3,p3:Vector3)->void:
	if not bins.has(mat):
		var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(_material(mat));bins[mat]=s
	var st:SurfaceTool=bins[mat]
	var n:Vector3=(p2-p0).cross(p1-p0).normalized()
	for v:Vector3 in [p0,p1,p2,p0,p2,p3]:
		st.set_normal(n);st.set_uv(Vector2(v.x,v.z) if absf(n.y)>.4 else Vector2(v.x+v.z,v.y));st.add_vertex(v)

func _tile(b:Dictionary,m:String,x0:float,z0:float,x1:float,z1:float,y:float)->void:
	if x1<=x0 or z1<=z0:return
	_face(b,m,Vector3(x0,y,z0),Vector3(x1,y,z0),Vector3(x1,y,z1),Vector3(x0,y,z1))

func _mesh_batches(root:Node3D,bins:Dictionary)->void:
	for key in bins:
		var m:=MeshInstance3D.new();m.name="Surface_"+String(key)
		var st:SurfaceTool=bins[key];st.index();m.mesh=st.commit()
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(m)

# Permanent base has only one mesh per finish, no per-tile Nodes. It remains
# under the furthest houses so a streamed-out district never becomes a void.
func build_horizon()->Node3D:
	var root:=Node3D.new();root.name="DistrictBackdrop"
	var b:Dictionary={}
	_tile(b,"lawn",-72,-48,72,36.8,-.09)
	_tile(b,"asphalt",-72,-P.ROAD_HALF,72,P.ROAD_HALF,.007)
	_tile(b,"asphalt",-34.9,-48,-29.1,-P.ROAD_HALF,.007)
	for zsign in [-1,1]:
		var z0:float=-6.8 if zsign<0 else P.ROAD_HALF
		var z1:float=-P.ROAD_HALF if zsign<0 else 6.8
		for xr in [[-72,-35],[ -29,72]] if zsign<0 else [[-72,72]]:
			_tile(b,"paver",xr[0],z0,xr[1],z1,.065)
			var curbz:float=-P.ROAD_HALF-.17 if zsign<0 else P.ROAD_HALF
			_tile(b,"curb",xr[0],curbz,xr[1],curbz+.17,.075)
	for x in range(-70,72,6):
		if abs(x+32)>4 and abs(x-8)>4:_tile(b,"paint",x,-.065,x+2,.065,.022)
	for crossing in [-32,8]:
		for zi in 9:
			var cz:float=-3.28+zi*.78
			_tile(b,"paint",crossing-1.65,cz,crossing+1.65,cz+.35,.025)
	_tile(b,"paver",-36.8,-48,-34.9,-6.8,.062)
	_tile(b,"paver",-29.1,-48,-27.25,-6.8,.062)
	for x in range(-68,72,6):
		for z in [-3.42,3.38]:
			if abs(x+32)>4 and abs(x-8)>4:_tile(b,"paint",x,z,mini(x+5,72),z+.055,.017)
	# Civic forecourts and garden drives link actual entries to both crossings.
	_tile(b,"paver",-25,-17.0,-11,-6.8,.035)
	_tile(b,"paver",-53,-15.1,-44,-6.8,.035)
	for c:Vector3 in P.COTTAGES:
		_tile(b,"gravel",c.x-1.25,c.z+3.1,c.x+1.25,-6.8,.022)
	_tile(b,"asphalt",-67,-18,-57,-6.8,.012)
	for px in range(-66,-56,3):_tile(b,"paint",px,-17.65,px+.085,-11.8,.027)
	_tile(b,"paint",-66,-17.65,-57,-17.56,.027)
	_tile(b,"paver",6.6,6.8,9.4,32.1,.045)
	_tile(b,"paver",-33.3,6.8,-30.7,32.1,.045)
	_tile(b,"gravel",9.4,18.65,56.,21.35,.033)
	_tile(b,"gravel",53.6,8.8,56,33,.033)
	_tile(b,"gravel",-30.7,18.9,6.6,21.1,.033)
	_tile(b,"paver",-72,32,72,36.45,.052)
	_tile(b,"timber",-5.6,32.2,3.5,36.4,.06)
	# Natural bank cross-section + water sampled on ONE mesh, no viewports/SSR.
	for xi in range(-72,72,2):
		var x0:=float(xi);var x1:=x0+2.
		var n0:=P.near_bank(x0);var n1:=P.near_bank(x1)
		var f0:=P.far_bank(x0);var f1:=P.far_bank(x1)
		_face(b,"lawn",Vector3(x0,-.09,36.45),Vector3(x1,-.09,36.45),Vector3(x1,-.15,n1-.8),Vector3(x0,-.15,n0-.8))
		_face(b,"silt",Vector3(x0,-.15,n0-.8),Vector3(x1,-.15,n1-.8),Vector3(x1,-.85,n1+.3),Vector3(x0,-.85,n0+.3))
		_face(b,"water",Vector3(x0,-.63,n0-.3),Vector3(x1,-.63,n1-.3),Vector3(x1,-.63,f1+.4),Vector3(x0,-.63,f0+.4))
		_face(b,"silt",Vector3(x0,-.85,f0-.35),Vector3(x1,-.85,f1-.35),Vector3(x1,-.06,f1+.8),Vector3(x0,-.06,f0+.8))
		_face(b,"lawn",Vector3(x0,-.06,f0+.8),Vector3(x1,-.06,f1+.8),Vector3(x1,.2,58),Vector3(x0,.2,58))
	# Outside the playable boundary the original river valley continues into low
	# pasture and ridges. No second renderer, transparent wall, or giant sky billboard.
	for xi in range(-240,240,12):
		var x0:=float(xi);var x1:=x0+12.
		for direction in [-1,1]:
			var edge:float=58. if direction>0 else 48.
			for band in 4:
				var za:float=direction*(edge+band*22.);var zb:float=za+direction*22.
				var ya0:=_ridge(x0,band,direction);var ya1:=_ridge(x1,band,direction)
				var yb0:=_ridge(x0,band+1,direction);var yb1:=_ridge(x1,band+1,direction)
				var p0:=Vector3(x0,ya0,za);var p1:=Vector3(x1,ya1,za)
				var p2:=Vector3(x1,yb1,zb);var p3:=Vector3(x0,yb0,zb)
				if direction>0:_face(b,"lawn",p0,p1,p2,p3)
				else:_face(b,"lawn",p3,p2,p1,p0)
	# Grass shoulders frame street end views; keep river open on both sides.
	for edge in [-1,1]:
		var left:float=-240. if edge<0 else 72.
		var right:float=-72. if edge<0 else 240.
		_tile(b,"lawn",left,-48,right,36.45,-.10)
		_tile(b,"lawn",left,53.0,right,58,-.10)
		_tile(b,"water",left,36.45,right,53.0,-.64)
	_mesh_batches(root,b)
	_scenic_groves(root)
	for record in [[P.CAFE,FAR+"cafe_far.glb"],[P.APARTMENT,FAR+"apartment_far.glb"]]:
		var shell:=_landmark(record[1],record[0],1);shell.set_meta("far_cell_050",P.cell_id(record[0]));root.add_child(shell)
	for i in P.COTTAGES.size():
		var shell:=_far_house(i);shell.set_meta("far_cell_050",P.cell_id(P.COTTAGES[i]));root.add_child(shell)
	return root

func _ridge(x:float,band:int,side:int)->float:
	if band==0:return -.12
	return band*(1.7+.9*sin(x*.027+side)+.65*cos(x*.042+band)) + .2*band*band

func _scenic_groves(root:Node3D)->void:
	# Far context uses shipped pine LOD, partitioned in modest spatial batches.
	# Actual landmarks use original facade meshes, not billboard substitutes.
	for side in [-1,1]:
		for sector in 6:
			var items:Array[Transform3D]=[]
			for i in 8:
				var x:float=-103.+sector*36.+i*4.+sin(i*.82+sector)*1.7
				var offset:float=16.+sin(x*.19)*4.
				var z:float=side*((58. if side>0 else 48.)+offset)
				var y:float=lerpf(-.12,_ridge(x,1,side),offset/22.)
				var scale_factor:=.65+.23*(.5+.5*cos(x*.23))
				items.append(Transform3D(Basis(Vector3.UP,sin(x*.37)*PI).scaled(Vector3.ONE*scale_factor),Vector3(x,y,z)))
			_scatter(root,"valley_pine",items,1)

func _shared_finish(base:StandardMaterial3D)->Material:
	if not Arch.TEXTURED.has(base.resource_name):return base
	var key:=str(base.get_instance_id())
	var existing:WeakRef=_finish.get(key) as WeakRef
	if existing!=null and existing.get_ref()!=null:return existing.get_ref()
	var m:=base.duplicate() as StandardMaterial3D
	Arch.configure_material_quality(m,4,2048)
	# Actual nodes own the finish; prune abandoned identities on recreation.
	if _finish.size()>128:
		for k in _finish.keys():
			if _finish[k].get_ref()==null:_finish.erase(k)
	_finish[key]=weakref(m)
	return m

func _landmark(path:String,at:Vector3,detail:int)->Node3D:
	var pack:=_packs.get(path) as PackedScene
	if pack==null and not _errors.has(path):pack=load(path) as PackedScene
	if not pack:
		push_error("District landmark unavailable: "+path);return Node3D.new()
	var result:=pack.instantiate() as Node3D;result.position=at
	for child:Node in result.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		if str(mi.name).begins_with("Detail"):
			if detail>0:
				mi.get_parent().remove_child(mi);mi.free();continue
			if path in [APT,CAFE]:mi.set_meta("detail_only_050",true)
		for i in mi.mesh.get_surface_count():
			var src:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src!=null and Arch.TEXTURED.has(src.resource_name):
				mi.set_surface_override_material(i,_landmark_finish(src) if path in [APT,CAFE] else _shared_finish(src))
	return result

func _far_house(i:int)->Node3D:
	# Derive the distant outline from the same lot bounds, facade material and
	# gable/shed equations as Cottage.storey(). No resident near shell is kept.
	var home:=Node3D.new();home.name="DistantGardenHome";home.position=P.COTTAGES[i];home.scale=Vector3(1.25,1.12,1.25)
	var bounds:Rect2=Lots.bounds(Lots.plan(Lots.rect(12,8)))
	var a:float=bounds.position.x;var c:float=bounds.end.x;var mid:float=bounds.get_center().x
	var front:float=bounds.position.y;var back:float=bounds.end.y
	var facade:String=["facade_brick","facade_wood","facade_plaster"][i];var key:="home_"+str(i)
	_grounds[key]=Cottage.professional_facade(facade,"b1765b",{"texture_tier":4,"textures":2048})
	_grounds["home_glass"]=Cottage.professional_glass()
	var roof_style:="roof_shed" if i==1 else "roof"
	var bins:Dictionary={}
	for segment in [[a,mid],[mid,c]]:
		var l:float=segment[0];var r:float=segment[1]
		var hl:=Cottage.roof_height(l,bounds,roof_style)+.07;var hr:=Cottage.roof_height(r,bounds,roof_style)+.07
		var fl:=Cottage.origin(l,front,hl);var fr:=Cottage.origin(r,front,hr)
		var bl:=Cottage.origin(l,back,hl);var br:=Cottage.origin(r,back,hr)
		_face(bins,key,Cottage.origin(l,front,.1),fl,fr,Cottage.origin(r,front,.1))
		_face(bins,key,Cottage.origin(r,back,.1),br,bl,Cottage.origin(l,back,.1))
		_face(bins,"stone" if i==1 else "home_roof",bl,br,fr,fl)
	for edge in [a,c]:
		var height:=Cottage.roof_height(edge,bounds,roof_style)+.07
		var f:=Cottage.origin(edge,front,.1);var bb:=Cottage.origin(edge,back,.1)
		var ft:=Cottage.origin(edge,front,height);var bt:=Cottage.origin(edge,back,height)
		if edge==a:_face(bins,key,bb,bt,ft,f)
		else:_face(bins,key,f,ft,bt,bb)
	var zf:=Cottage.origin(0,front,0).z+.012
	for col in [5,10,12]:
		var x:=Cottage.origin(col+.5,0,0).x
		_face(bins,"home_glass",Vector3(x-.20,.98,zf),Vector3(x-.20,2.22,zf),Vector3(x+.20,2.22,zf),Vector3(x+.20,.98,zf))
	_mesh_batches(home,bins)
	return home

func _house(index:int)->Node3D:
	# Finite three-item template cache. The original professional property
	# renderer contributes plinth, glazing, jambs/sills, gables and PBR finishes.
	if not _cottages.has(index):
		var node:=Node3D.new()
		var bits:String=Lots.rect(12,8)
		var openings={"h,5,6":"window","h,7,-2":"door","h,5,-2":"window","h,10,-2":"window","h,12,-2":"window","h,12,6":"window","v,15,0":"window","v,3,2":"window"}
		var facade:String=["facade_brick","facade_wood","facade_plaster"][index]
		var extras:Dictionary={"roof_shed" if index==1 else "roof":true};extras[facade]=true
		Cottage.add(node,{"tiles":bits,"facade_openings":openings,"extras":extras},["b1765b","b09572","d0c6aa"][index],null,true,{"texture_tier":4,"textures":2048})
		for child in node.find_children("*","",true,false):child.owner=node
		var pack:=PackedScene.new();var result:=pack.pack(node);assert(result==OK);node.free();_cottages[index]=pack
	var pack:PackedScene=_cottages[index]
	var home:=pack.instantiate() as Node3D
	home.name="GardenHome%d"%(index+1);home.scale=Vector3(1.25,1.12,1.25);home.position=P.COTTAGES[index]
	return home

func _label(parent:Node3D,title:String,at:Vector3,size:float)->void:
	var n:=Label3D.new();n.text=title;n.font_size=48;n.pixel_size=size;n.position=at;n.modulate=Color("eadfbb")
	n.outline_size=4;n.outline_modulate=Color("333c38");n.shaded=true;parent.add_child(n)

func _prop(root:Node3D,key:String,at:Vector3,angle:float=0.,scale_factor:float=1.)->Node3D:
	var prop:=_landmark(ASSET+key+".glb",at,0);prop.rotation.y=angle;prop.scale=Vector3.ONE*scale_factor;root.add_child(prop);return prop

func _practical(root:Node3D,pos:Vector3)->void:
	_prop(root,"street_lamp",pos+Vector3.DOWN*.13)
	var light:=OmniLight3D.new();light.name="Lantern";light.position=pos+Vector3(.65,3.05,0)
	light.light_color=Color("ffd69c");light.light_energy=1.3;light.omni_range=6.8;light.shadow_enabled=false;light.visible=_night
	root.add_child(light);light.add_to_group("district_050_lamps")
	# Tiny fixed population of live lights; dead WeakRefs aren't retained on swaps.
	for i in range(_lamps.size()-1,-1,-1):
		if _lamps[i].get_ref()==null:_lamps.remove_at(i)
	_lamps.append(weakref(light))

func _tree_positions()->Array[Vector3]:
	var pts:Array[Vector3]=[]
	# Designed garden rhythm plus small irregular groves; paths/doors remain clear.
	for ix in 8:
		var x:float=-65.+ix*18.
		pts.append(Vector3(x,0,-38.+sin(ix*1.9)*2.7));pts.append(Vector3(x+3,0,-44.+cos(ix*2)*1.8))
	for x in [-62,-48,-37,-25,-6,16,29,44,61]:
		pts.append(Vector3(x,0,10.1+sin(x*1.13)*1.25))
	for x in [-64,-57,-46,-41,-24,-16,-8,0,16,23,36,44,49,62]:
		pts.append(Vector3(x,0,26.7+cos(x*.3)*2.9))
	for x in [16,23,35,40,47,61]:pts.append(Vector3(x,0,15.0+cos(x)*1.4))
	for x in [-62,-45,-24,-9,8,25,44,62]:pts.append(Vector3(x,0,P.far_bank(x)+3.))
	return pts

func _flora_parts(key:String)->Array:
	if _flora.has(key):return _flora[key]
	var pack:=load((FAR if key=="valley_pine" else ASSET)+key+".glb") as PackedScene
	var parts:Array=[]
	if pack:
		var scene:=pack.instantiate() as Node3D
		for n:Node in scene.find_children("*","MeshInstance3D",true,false):
			var mi:=n as MeshInstance3D
			var tr:=mi.transform
			var up:=mi.get_parent()
			while up!=scene:
				tr=(up as Node3D).transform*tr;up=up.get_parent()
			parts.append({"mesh":mi.mesh,"local":tr,"fine":String(mi.name).begins_with("Detail")})
		scene.free()
	_flora[key]=parts # bounded to two trees, a shrub and a flower; no PackedScene/Node retention
	return parts

func _make_batch(root:Node3D,key:String,part:Dictionary,items:Array[Transform3D],fine:bool)->MultiMeshInstance3D:
	var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=part.mesh;batch.instance_count=items.size()
	var authored:Array[Transform3D]=[]
	for i in items.size():
		var t:Transform3D=items[i]*part.local
		batch.set_instance_transform(i,t);authored.append(t)
	var n:=MultiMeshInstance3D.new();n.name=key;n.multimesh=batch
	n.set_meta("flora_asset_050",key);n.set_meta("flora_transforms_050",authored)
	if fine:n.set_meta("detail_only_050",true)
	if key=="valley_pine":n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n,true);return n

func _scatter(root:Node3D,key:String,items:Array[Transform3D],detail:int)->void:
	if items.is_empty():return
	var groups:Dictionary={}
	# Split into disjoint squares, never camera-cull a caster manually.
	# Renderer performs ordinary camera and per-cascade culling on tighter AABBs.
	for t:Transform3D in items:
		var k:=Vector2i(floori(t.origin.x/8.),floori(t.origin.z/8.)) if _park_optimization and key!="valley_pine" else Vector2i.ZERO
		if not groups.has(k):
			var empty:Array[Transform3D]=[]
			groups[k]=empty
		groups[k].append(t)
	for k in groups:
		var group:Array[Transform3D]=groups[k]
		for part in _flora_parts(key):
			if detail>0 and part.fine:continue
			var n:=_make_batch(root,key,part,group,part.fine or key=="garden_flower")
			_group_count+=1;_group_instances+=group.size()

func build_cell(id:String,detail:int)->Node3D:
	var root:=Node3D.new();root.name="Cell_"+id.replace(":","_")
	if P.rect(id).size==Vector2.ZERO or detail>1:return root
	if LANDMARK_CELLS.has(id) and _errors.has(LANDMARK_CELLS[id]):
		root.free();return null
	if P.cell_id(P.CAFE)==id:
		var cafe:=_landmark(CAFE,P.CAFE,detail);root.add_child(cafe)
		_label(cafe,"Л И П А   ·   К О Ф Е",Vector3(0,3.24,4.40),.0046)
		cafe.set_meta("district_050_cafe_shell",true);cafe.add_to_group("district_050_cafe_shell")
	if P.cell_id(P.APARTMENT)==id:
		var apt:=_landmark(APT,P.APARTMENT,detail);root.add_child(apt);_label(apt,"17",Vector3(-1.77,2.622,3.526),.0048)
	for i in P.COTTAGES.size():
		if P.cell_id(P.COTTAGES[i])==id:root.add_child(_house(i))
	for sx in [-15,35]:
		if P.cell_id(Vector3(sx,0,6.65))!=id:continue
		var stop:=_prop(root,"street_shelter",Vector3(sx,-.13,6.65),PI)
		_label(stop,"ЛИПА  ·  07" if sx<0 else "ПАРК  ·  07",Vector3(0,2.45,.66),.0031)
		_prop(root,"street_sign",Vector3(sx+2.5,-.12,5.55),PI)
	for p:Vector3 in P.LAMPS:
		if P.cell_id(p)==id:_practical(root,p)
	for pos:Vector3 in [Vector3(22,0,22.35),Vector3(38,0,22.35),Vector3(-12,0,33),Vector3(16,0,33),Vector3(-43,0,-6.4)]:
		if P.cell_id(pos)==id:_prop(root,"street_bench",pos+Vector3.DOWN*.15,PI if pos.z<25 else 0.)
	var trees:Array[Transform3D]=[];var shrubs:Array[Transform3D]=[];var flowers:Array[Transform3D]=[]
	for p:Vector3 in _tree_positions():
		if P.cell_id(p)!=id:continue
		var angle:=sin(p.x*3.57+p.z*.94)*PI
		var size:=1.12+.32*(.5+.5*cos(p.z*.81+p.x))
		trees.append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*size),p))
		if p.z>11 and p.z<31:
			for sign_x in [-1,1]:
				var pp:=p+Vector3(sign_x*1.5,0,.8);shrubs.append(Transform3D(Basis(Vector3.UP,angle),pp))
				if detail==0:
					for j in 5:
						var off:=Vector3(cos(j*1.26),0,sin(j*1.26))*.57
						flowers.append(Transform3D(Basis(Vector3.UP,angle+j).scaled(Vector3.ONE*1.25),pp+off))
	var bounds:Rect2=P.rect(id)
	var species:="tree_0" if int((bounds.position.x+72)/24)%2==0 else "tree_1"
	_scatter(root,species,trees,detail);_scatter(root,"garden_shrub",shrubs,detail);_scatter(root,"garden_flower",flowers,detail)
	var fine:Array[Node3D]=[]
	for n:Node3D in root.find_children("*","Node3D",true,false):
		if n.has_meta("detail_only_050"):fine.append(n)
	root.set_meta("detail_only_count_050",fine.size());root.set_meta("fine_nodes_050",fine)
	root.set_meta("built_detail_050",detail);root.set_meta("active_detail_050",detail)
	root.set_meta("district_050_tree_count",trees.size());return root
