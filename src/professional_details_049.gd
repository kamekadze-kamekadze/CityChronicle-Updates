extends RefCounted
const RigTrace=preload("res://npc_rig_trace.gd")
## Saved headwear/face options for the original 48-bone character.
## Real bevelled rim/lens geometry and shaped cloth panels, head-rigid,
## cached per anatomical base, not primitive stand-ins.
const Pose=preload("res://character_pose.gd")
const TINT_LIMIT=64
static var mesh_cache:Dictionary={}
static var material_cache:Dictionary={}
static var frame_material:StandardMaterial3D
static var lens_material:StandardMaterial3D

static func point(st:SurfaceTool,v:Vector3,uv:Vector2):
	st.set_uv(uv)
	st.add_vertex(v)
static func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3):
	point(st,a,Vector2(a.x,a.y)*12.)
	point(st,b,Vector2(b.x,b.y)*12.)
	point(st,c,Vector2(c.x,c.y)*12.)
static func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3):
	tri(st,a,b,c);tri(st,a,c,d)
static func finish(st:SurfaceTool)->ArrayMesh:
	st.generate_normals()
	st.generate_tangents()
	return st.commit()
static func rim(st:SurfaceTool,center:Vector3,rx:float,ry:float,thick:float):
	# Closed oval tube in the actual eye's front plane.
	for i in 32:
		var a:=TAU*float(i)/32.
		var b:=TAU*float(i+1)/32.
		for j in 6:
			var c:=TAU*float(j)/6.
			var d:=TAU*float(j+1)/6.
			quad(st,rim_v(center,rx,ry,thick,a,c),rim_v(center,rx,ry,thick,b,c),rim_v(center,rx,ry,thick,b,d),rim_v(center,rx,ry,thick,a,d))
static func rim_v(center:Vector3,rx:float,ry:float,t:float,a:float,b:float)->Vector3:
	return center+Vector3((rx+t*cos(b))*cos(a),(ry+t*cos(b))*sin(a),t*sin(b))
static func tube(st:SurfaceTool,path:Array,r:float):
	for i in range(path.size()-1):
		var p:Vector3=path[i]
		var q:Vector3=path[i+1]
		var tangent:Vector3=(q-p).normalized()
		var u:=tangent.cross(Vector3.UP).normalized()
		if u.length_squared()<.01:u=tangent.cross(Vector3.RIGHT).normalized()
		var v:=tangent.cross(u).normalized()
		for j in 8:
			var a:=TAU*float(j)/8.;var b:=TAU*float(j+1)/8.
			var da:Vector3=r*(u*cos(a)+v*sin(a))
			var db:Vector3=r*(u*cos(b)+v*sin(b))
			quad(st,p+da,q+da,q+db,p+db)
static func glasses(rig:Skeleton3D)->Array:
	var frames:=SurfaceTool.new();frames.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lenses:=SurfaceTool.new();lenses.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eyes:Array[Vector3]=[]
	for name in ["Eye_L","Eye_R"]:
		var idx:=rig.find_bone(name)
		if idx<0:return []
		eyes.append(rig.get_bone_global_rest(idx).origin)
	var separation:float=absf(eyes[0].x-eyes[1].x)
	var rx:=separation*.40
	var ry:=rx*.68
	var centers:Array[Vector3]=[]
	for eye in eyes:
		var c:=eye+Vector3(0,.002,.036)
		centers.append(c);rim(frames,c,rx,ry,.0018)
		for i in 32:
			var a:=TAU*float(i)/32.;var b:=TAU*float(i+1)/32.
			tri(lenses,c+Vector3(0,0,.001),c+Vector3(rx*cos(a),ry*sin(a),.0),c+Vector3(rx*cos(b),ry*sin(b),.0))
		var side:=signf(c.x)
		tube(frames,[c+Vector3(side*rx,ry*.35,0),c+Vector3(side*(rx+.007),ry*.35,-.021),Vector3(side*(rx+absf(c.x)+.004),c.y+.001,c.z-.060),Vector3(side*(rx+absf(c.x)),c.y-.008,c.z-.105)],.0019)
	tube(frames,[centers[0]+Vector3(-rx,0,0),Vector3(0,(centers[0].y+centers[1].y)*.5+.004,centers[0].z+.004),centers[1]+Vector3(rx,0,0)],.0017)
	return [finish(frames),finish(lenses)]

static func head_bounds(model:Node3D,rig:Skeleton3D)->AABB:
	for n in model.find_children("*","MeshInstance3D",true,false):
		if "Arianna_Head" in str(n.name) and n.mesh!=null:
			var t:=Transform3D.IDENTITY
			var node:=n as Node3D
			while node!=model and node!=null:
				t=node.transform*t
				node=node.get_parent() as Node3D
			var rig_t:=Transform3D.IDENTITY
			node=rig
			while node!=model and node!=null:
				rig_t=node.transform*rig_t
				node=node.get_parent() as Node3D
			return (rig_t.affine_inverse()*t)*n.mesh.get_aabb()
	return AABB(Vector3(-.09,1.39,-.11),Vector3(.18,.33,.20))
static func ring_v(center:Vector3,row:Vector3,a:float,ribs:float)->Vector3:
	var wave:=1.+ribs*cos(a*36.)
	return center+Vector3(row.y*cos(a)*wave,row.x,row.z*sin(a)*wave)
static func crown(st:SurfaceTool,center:Vector3,rows:Array,ribs:=0.0):
	for j in range(rows.size()-1):
		for i in 56:
			var a:=TAU*float(i)/56.;var b:=TAU*float(i+1)/56.
			quad(st,ring_v(center,rows[j],a,ribs),ring_v(center,rows[j+1],a,ribs),ring_v(center,rows[j+1],b,ribs),ring_v(center,rows[j],b,ribs))
static func brim(st:SurfaceTool,c:Vector3,rx:float,rz:float,style:int):
	var count:=40
	# Cap shares the same crown base and only has an anterior bill;
	# Panama is a full stitched, double-sided brim.
	var start:float=.18 if style==1 else 0.
	var span:float=PI-.36 if style==1 else TAU
	for j in count:
		var a:=start+span*float(j)/count
		var b:=start+span*float(j+1)/count
		var inner_a:=c+Vector3(rx*cos(a),0,rz*sin(a))
		var inner_b:=c+Vector3(rx*cos(b),0,rz*sin(b))
		var extra:=.059 if style==1 else .044
		var outer_a:=c+Vector3((rx+extra*.55)*cos(a),-.012*sin(a) if style==1 else -.008, (rz+extra)*sin(a))
		var outer_b:=c+Vector3((rx+extra*.55)*cos(b),-.012*sin(b) if style==1 else -.008, (rz+extra)*sin(b))
		quad(st,inner_a,outer_a,outer_b,inner_b)
		quad(st,inner_b-Vector3.UP*.003,outer_b-Vector3.UP*.003,outer_a-Vector3.UP*.003,inner_a-Vector3.UP*.003)
		quad(st,outer_a,outer_a-Vector3.UP*.003,outer_b-Vector3.UP*.003,outer_b)
static func hat_mesh(model:Node3D,rig:Skeleton3D,style:int)->ArrayMesh:
	var bounds:=head_bounds(model,rig)
	var mid:=bounds.get_center()
	var eye:=rig.get_bone_global_rest(rig.find_bone("Eye_L")).origin
	var y:=eye.y+.061
	var c:=Vector3(mid.x,y,mid.z)
	var rx:=bounds.size.x*.54+.007
	var rz:=bounds.size.z*.52+.006
	var h:=maxf(.066,bounds.end.y-y+.024)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if style==2:
		# The turned-up rib-knit band and soft gathered closed crown.
		crown(st,c,[Vector3(-.022,rx*.99,rz*.99),Vector3(-.018,rx*1.06,rz*1.06),Vector3(.006,rx*1.07,rz*1.07),Vector3(.011,rx,rz)],.012)
		crown(st,c,[Vector3(.008,rx,rz),Vector3(h*.40,rx*.95,rz*.92),Vector3(h*.74,rx*.72,rz*.68),Vector3(h*.98,rx*.34,rz*.32),Vector3(h*1.13,.001,.001)],.010)
	elif style==1:
		crown(st,c,[Vector3(0,rx,rz),Vector3(h*.22,rx*1.01,rz*1.01),Vector3(h*.58,rx*.89,rz*.88),Vector3(h*.88,rx*.56,rz*.54),Vector3(h,.001,.001)])
		brim(st,c,rx,rz,style)
	else:
		crown(st,c,[Vector3(0,rx,rz),Vector3(h*.25,rx*.98,rz*.98),Vector3(h*.78,rx*.85,rz*.79),Vector3(h*.93,rx*.67,rz*.64),Vector3(h*.96,.001,.001)])
		brim(st,c,rx,rz,style)
	return finish(st)

static func hat_material(style:int,tint:Color)->StandardMaterial3D:
	var key:=str(style)+":"+tint.to_html()
	if not material_cache.has(key):
		if material_cache.size()>=TINT_LIMIT:material_cache.erase(material_cache.keys().front())
		var m:=StandardMaterial3D.new()
		m.albedo_color=tint;m.roughness=.85
		m.normal_enabled=true;m.normal_texture=RigTrace.load_exact("res://benchmark/character482_assets/normal_weave.png");m.normal_scale=.21
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		material_cache[key]=m
	return material_cache[key]
static func attach_mesh(parent:BoneAttachment3D,rig:Skeleton3D,mesh:Mesh,material:Material,name:String)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.name=name;n.mesh=mesh;n.material_override=material
	n.transform=rig.get_bone_global_rest(parent.bone_idx).affine_inverse()
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n);return n
const PREPARED_HEADWEAR_0496:="res://assets/city_original_049/characters/prepared_headwear_0496_"
static var prepared_headwear:Dictionary={}
static func _valid_prepared_mesh(value)->bool:
	return value is Mesh and value.get_surface_count()>0
static func _headwear(key:String,fallback:Callable):
	var kind:="glasses" if key.ends_with(":glasses") else "hat_"+key.get_slice(":",3)
	if not prepared_headwear.has(kind):
		var path:=PREPARED_HEADWEAR_0496+kind+".res"
		if ResourceLoader.exists(path):prepared_headwear[kind]=RigTrace.load_exact(path)
	var resource=prepared_headwear.get(kind)
	if resource!=null and resource.get("template") is Dictionary:
		var result=resource.get("template").get(key)
		if kind=="glasses":
			if result is Array and result.size()==2 and _valid_prepared_mesh(result[0]) and _valid_prepared_mesh(result[1]):return result
		elif _valid_prepared_mesh(result):return result
	return fallback.call()

static func attach(model:Node3D,rig:Skeleton3D,look:Dictionary,lod:int):
	var style:=int(look.get("hat",0))
	var face:=int(look.get("face",0))
	if style==0 and face!=1:return
	var variant:String=str(model.get_meta("professional_049_variant","female_young"))
	var head:=Pose.bone_index(rig,"head")
	if head<0:return
	var attachment:=BoneAttachment3D.new();attachment.name="ProfessionalHeadwear049";attachment.bone_idx=head
	rig.add_child(attachment)
	if style!=0:
		var key:=variant+":hat:"+str(style)
		if not mesh_cache.has(key):
			mesh_cache[key]=_headwear(variant+":"+str(0 if lod==0 else 1)+":hat:"+str(style),func():return hat_mesh(model,rig,style))
		var n:=attach_mesh(attachment,rig,mesh_cache[key],hat_material(style,look.hat_color),"ProfessionalHat")
		n.set_meta("saved_hat_style",style)
	if face==1:
		var key:=variant+":glasses"
		if not mesh_cache.has(key):
			mesh_cache[key]=_headwear(variant+":"+str(0 if lod==0 else 1)+":glasses",func():return glasses(rig))
		var parts:Array=mesh_cache[key]
		if parts.size()!=2:return
		if frame_material==null:
			frame_material=StandardMaterial3D.new();frame_material.albedo_color=Color("344a53");frame_material.roughness=.34;frame_material.metallic=.22
			lens_material=StandardMaterial3D.new();lens_material.albedo_color=Color("a2ccd117");lens_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;lens_material.roughness=.11;lens_material.cull_mode=BaseMaterial3D.CULL_DISABLED
		attach_mesh(attachment,rig,parts[0],frame_material,"ProfessionalGlassesFrames")
		attach_mesh(attachment,rig,parts[1],lens_material,"ProfessionalGlassesLenses")

## Garment variants retain the approved original jacket/trouser topology
## beneath separately authored folded collars, hood and stitched cargo pockets.
static func garment_material(base:Color,key:String)->StandardMaterial3D:
	return hat_material(10+key.hash()%9,base)
static func fabric_panel(st:SurfaceTool,p:Array,thickness:float):
	if p.size()!=4:return
	var normal:Vector3=(p[1]-p[0]).cross(p[3]-p[0]).normalized()*thickness
	quad(st,p[0],p[1],p[2],p[3])
	quad(st,p[3]+normal,p[2]+normal,p[1]+normal,p[0]+normal)
	for i in 4:
		var j:=(i+1)%4
		quad(st,p[i],p[j],p[j]+normal,p[i]+normal)
static func torso_overlay(shape:int,variant:String)->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wider:=1.12 if variant.begins_with("male") else 1.
	if shape==1:
		# Polo collar: separately folded leaves and a fabric button placket.
		for s in [-1.,1.]:
			fabric_panel(st,[Vector3(s*.022,1.445,.044),Vector3(s*.082*wider,1.422,.060),Vector3(s*.077*wider,1.345,.098),Vector3(s*.018,1.397,.091)],.004)
		fabric_panel(st,[Vector3(-.015,1.397,.094),Vector3(.015,1.397,.094),Vector3(.018,1.235,.102),Vector3(-.018,1.235,.102)],.004)
		for y in [1.365,1.315,1.266]:
			tube(st,[Vector3(-.006,y,.105),Vector3(.006,y,.105)],.0045)
	else:
		# Folded down hood with a real open cavity, lining and directional
		# folds. It follows the approved Spine rather than a floating sphere.
		var center:=Vector3(0,1.385,-.081)
		for j in range(13):
			var t:=float(j)/13.
			var u:=float(j+1)/13.
			for i in range(44):
				var a:=TAU*float(i)/44.
				var b:=TAU*float(i+1)/44.
				quad(st,hood_v(center,wider,t,a),hood_v(center,wider,u,a),hood_v(center,wider,u,b),hood_v(center,wider,t,b))
		for s in [-1.,1.]:
			tube(st,[Vector3(s*.024,1.426,.08),Vector3(s*.043,1.34,.109),Vector3(s*.034,1.249,.115),Vector3(s*.042,1.212,.113)],.0018)
		# Rounded kangaroo pocket sewn to the front from the same fabric.
		fabric_panel(st,[Vector3(-.10*wider,1.108,.101),Vector3(.10*wider,1.108,.101),Vector3(.073*wider,1.000,.108),Vector3(-.073*wider,1.000,.108)],.007)
	return finish(st)
static func hood_v(c:Vector3,w:float,t:float,a:float)->Vector3:
	var r:=1.-.78*t
	var wave:=1.+.045*sin(a*9+t*6)
	return c+Vector3(.111*w*r*cos(a)*wave,-.13*t,.060*r*sin(a)-.065*t)
static func cargo_mesh(side:float,variant:String)->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f:=1.06 if variant.begins_with("male") else (0.92 if variant.ends_with("child") else 1.)
	var x:=side*.153*f
	# Chamfered rectangular gusset / flap: actual thickness and seams on the
	# outer trouser leg, rather than a second ellipsoid hiding the clothing.
	var c:=Vector3(x,.705,.010)
	var contour=[Vector2(-.058,-.042),Vector2(-.065,-.032),Vector2(-.065,.033),Vector2(-.054,.046),Vector2(.054,.046),Vector2(.065,.033),Vector2(.065,-.032),Vector2(.058,-.042)]
	for i in contour.size():
		var a:Vector2=contour[i];var b:Vector2=contour[(i+1)%contour.size()]
		var p:=c+Vector3(0,a.x,a.y)
		var q:=c+Vector3(0,b.x,b.y)
		var u:=c+Vector3(side*.019,a.x*.91,a.y*.94)
		var v:=c+Vector3(side*.019,b.x*.91,b.y*.94)
		quad(st,p,q,v,u)
		tri(st,c+Vector3(side*.019,0,0),u,v)
	fabric_panel(st,[c+Vector3(side*.022,.051,-.043),c+Vector3(side*.022,.051,.047),c+Vector3(side*.025,.018,.045),c+Vector3(side*.025,.018,-.042)],.004)
	return finish(st)
static func anchor(rig:Skeleton3D,semantic:String,name:String)->BoneAttachment3D:
	var index:=Pose.bone_index(rig,semantic)
	if index<0:return null
	var bone:=BoneAttachment3D.new();bone.name=name;bone.bone_idx=index;rig.add_child(bone);return bone
# Original procedural generators are used at asset preparation time; only
# immutable geometry is shared. Materials, poses and bone attachment ownership
# remain per the existing renderer. Fail back to original construction.
const PREPARED_GARMENTS_0496:="res://assets/city_original_049/characters/prepared_garments_0496.res"
static var prepared_garments:Resource
static func _garment_mesh(key:String,fallback:Callable)->Mesh:
	if prepared_garments==null and ResourceLoader.exists(PREPARED_GARMENTS_0496):
		prepared_garments=RigTrace.load_exact(PREPARED_GARMENTS_0496)
	if prepared_garments!=null and prepared_garments.get("template") is Dictionary:
		var result=prepared_garments.get("template").get(key)
		if _valid_prepared_mesh(result):return result
	return fallback.call()

static func attach_clothing(model:Node3D,rig:Skeleton3D,look:Dictionary):
	if not str(look.get("uniform","")).is_empty():return
	var variant:String=str(model.get_meta("professional_049_variant","female_young"))
	var top:=int(look.get("top_shape",0))
	if top in [1,2]:
		if top==1:
			# The tailored long-sleeve polo uses the approved sewn base,
			# not the jacket's exposed inset and metal closures.
			for n in model.find_children("*","MeshInstance3D",true,false):
				if n.mesh==null:continue
				var m:Material=n.mesh.surface_get_material(0)
				if m!=null and m.resource_name in ["Coat • seams","Knit top • flax","Brass • small details"]:n.hide()
		var bone:=anchor(rig,"chest","ProfessionalCasualTop049")
		if bone!=null:
			var key:=variant+":top:"+str(top)
			if not mesh_cache.has(key):mesh_cache[key]=_garment_mesh(("male" if variant.begins_with("male") else "female")+":top:"+str(top),func():return torso_overlay(top,variant))
			var n:=attach_mesh(bone,rig,mesh_cache[key],garment_material(look.top.darkened(.09),"shirt"),"ProfessionalCasualTop")
			n.set_meta("saved_top_style",top)
	if int(look.get("pants_shape",0))==2:
		for s in [-1,1]:
			var bone:=anchor(rig,"thigh.L" if s==1 else "thigh.R","ProfessionalCargo049")
			if bone==null:continue
			var key:=variant+":cargo:"+str(s)
			if not mesh_cache.has(key):
				var category:="male" if variant.begins_with("male") else ("female_child" if variant.ends_with("child") else "female_adult")
				mesh_cache[key]=_garment_mesh(category+":cargo:"+str(s),func():return cargo_mesh(float(s),variant))
			var n:=attach_mesh(bone,rig,mesh_cache[key],garment_material(look.pants.darkened(.12),"cargo"),"ProfessionalCargoPocket")
			n.set_meta("saved_pants_style",2)
