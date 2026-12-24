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
	var colors:={"lawn":"78945a","asphalt":"74777a","paver":"b1aa98","curb":"cecabd","paint":"e7e1ca","amber":"caa24d","soil":"71664e","stone":"aaac9d","gravel":"bcb096","timber":"a28a6e","silt":"72836b"}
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
	_mesh_batches(root,b)
	for record in [[P.CAFE,FAR+"cafe_far.glb"],[P.APARTMENT,FAR+"apartment_far.glb"]]:
		var shell:=_landmark(record[1],record[0],1);shell.set_meta("far_cell_050",P.cell_id(record[0]));root.add_child(shell)
	for i in P.COTTAGES.size():
		var shell:=_house(i);shell.set_meta("far_cell_050",P.cell_id(P.COTTAGES[i]));root.add_child(shell)
	return root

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
	var pack:=load(path) as PackedScene
	if not pack:
		push_error("District landmark unavailable: "+path);return Node3D.new()
	var result:=pack.instantiate() as Node3D;result.position=at
	for child:Node in result.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		if detail>0 and str(mi.name).begins_with("Detail"):
			mi.get_parent().remove_child(mi);mi.free();continue
		for i in mi.mesh.get_surface_count():
			var src:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src!=null and Arch.TEXTURED.has(src.resource_name):
				mi.set_surface_override_material(i,_shared_finish(src))
	return result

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
	var pack:=load(ASSET+key+".glb") as PackedScene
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

func _scatter(root:Node3D,key:String,items:Array[Transform3D],detail:int)->void:
	if items.is_empty():return
	for part in _flora_parts(key):
		if detail>0 and part.fine:continue
		var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=part.mesh;batch.instance_count=items.size()
		for i in items.size():batch.set_instance_transform(i,items[i]*part.local)
		var n:=MultiMeshInstance3D.new();n.name=key;n.multimesh=batch;root.add_child(n,true)

func build_cell(id:String,detail:int)->Node3D:
	var root:=Node3D.new();root.name="Cell_"+id.replace(":","_")
	if P.rect(id).size==Vector2.ZERO or detail>1:return root
	if P.cell_id(P.CAFE)==id:
		var cafe:=_landmark(CAFE,P.CAFE,detail);root.add_child(cafe)
		_label(cafe,"Л И П А   ·   К О Ф Е",Vector3(0,3.24,4.40),.0046)
		cafe.set_meta("district_050_cafe_shell",true);cafe.add_to_group("district_050_cafe_shell")
	if P.cell_id(P.APARTMENT)==id:
		var apt:=_landmark(APT,P.APARTMENT,detail);root.add_child(apt);_label(apt,"17",Vector3(-1.77,2.622,3.526),.0048)
	for i in P.COTTAGES.size():
		if P.cell_id(P.COTTAGES[i])==id:root.add_child(_house(i))
	if P.cell_id(Vector3(-15,0,6.65))==id:
		var stop:=_prop(root,"street_shelter",Vector3(-15,-.13,6.65),PI)
		_label(stop,"РЕЧНОЙ  ·  07",Vector3(0,2.45,.66),.0031)
		_prop(root,"street_sign",Vector3(-12.5,-.12,5.55),PI)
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
	root.set_meta("district_050_tree_count",trees.size());return root
