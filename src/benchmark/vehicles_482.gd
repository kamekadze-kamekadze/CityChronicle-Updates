extends RefCounted
## Original smooth-surface taxi and improved 481 coach. No gameplay state.
const B = preload("res://benchmark/vehicles_481.gd")

static func _curve(a: float, b: float, c: float, d: float, t: float) -> float:
	return 0.5 * ((2*b) + (-a+c)*t + (2*a-5*b+4*c-d)*t*t + (-a+3*b-3*c+d)*t*t*t)

static func _section(rows: Array, u: float) -> Vector4:
	var i := clampi(floori(u),0,rows.size()-2)
	var t := clampf(u-i,0.0,1.0)
	var a: Vector4 = rows[maxi(i-1,0)]
	var b: Vector4 = rows[i]
	var c: Vector4 = rows[i+1]
	var d: Vector4 = rows[mini(i+2,rows.size()-1)]
	return Vector4(_curve(a.x,b.x,c.x,d.x,t),_curve(a.y,b.y,c.y,d.y,t),_curve(a.z,b.z,c.z,d.z,t),_curve(a.w,b.w,c.w,d.w,t))

static func _shape(r: Vector4, angle: float, softness: float) -> Vector3:
	var x := cos(angle)
	var z := sin(angle)
	return Vector3(signf(x)*pow(absf(x),softness)*r.y, r.x, (r.w+r.z)*0.5+signf(z)*pow(absf(z),softness)*(r.w-r.z)*0.5)

static func _patch(rows: Array, u_sub: int, v_sub: int, softness: float) -> ArrayMesh:
	# Parameterized surface, indexed, smooth analytic normals across bands.
	# First/last rings are capped with horizontal hard normals.
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var faces := PackedInt32Array()
	var end := float(rows.size()-1)
	for u_i in range(u_sub+1):
		var u := end*float(u_i)/u_sub
		var r := _section(rows,u)
		var rb := _section(rows,maxf(0.0,u-0.003))
		var ra := _section(rows,minf(end,u+0.003))
		for v_i in range(v_sub+1):
			var t := TAU*float(v_i)/v_sub
			var p := _shape(r,t,softness)
			var du := _shape(ra,t,softness)-_shape(rb,t,softness)
			var dt := _shape(r,t+0.003,softness)-_shape(r,t-0.003,softness)
			var n := du.cross(dt).normalized()
			if n.dot(Vector3(p.x, 0.0, p.z-(r.z+r.w)*0.5)) < 0.0: n = -n
			verts.append(p)
			normals.append(n)
			uv.append(Vector2(float(v_i)/v_sub,float(u_i)/u_sub))
	for i in range(u_sub):
		for j in range(v_sub):
			var a := i*(v_sub+1)+j
			var b := a+1
			var c := b+v_sub+1
			var d := c-1
			# Godot uses clockwise front-face order.
			if (verts[b]-verts[a]).cross(verts[c]-verts[a]).dot(normals[a]) > 0.0:
				faces.append_array(PackedInt32Array([a,c,b,a,d,c]))
			else:
				faces.append_array(PackedInt32Array([a,b,c,a,c,d]))
	for k in [0,1]:
		var r: Vector4 = rows[0 if k == 0 else rows.size()-1]
		var center := verts.size()
		verts.append(Vector3(0,r.x,(r.w+r.z)*0.5))
		normals.append(Vector3.DOWN if k == 0 else Vector3.UP)
		uv.append(Vector2(0.5,0.5))
		for j in range(v_sub+1):
			verts.append(_shape(r,TAU*float(j)/v_sub,softness))
			normals.append(Vector3.DOWN if k == 0 else Vector3.UP)
			uv.append(Vector2(0.5+cos(TAU*float(j)/v_sub)*0.5,0.5+sin(TAU*float(j)/v_sub)*0.5))
		for j in range(v_sub):
			var t0 := center+1+j
			var t1 := t0+1
			faces.append_array(PackedInt32Array([center,t1,t0] if k == 0 else [center,t0,t1]))
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = verts
	buffers[Mesh.ARRAY_NORMAL] = normals
	buffers[Mesh.ARRAY_TEX_UV] = uv
	buffers[Mesh.ARRAY_INDEX] = faces
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	return result

static func _panel(p: Node3D, m: Material, rings: Array, v: int, name: String, softness:=0.64, at:=Vector3.ZERO) -> MeshInstance3D:
	return B._mesh(p,_patch(rings,16,v,softness),m,at,name)

static func _spoke(p: Node3D,m: Material,x:float, angle:float, side:float):
	var tangent := Vector3(0,cos(angle),-sin(angle))
	var radial := Vector3(0,sin(angle),cos(angle))
	var a := Vector3(x,0,0)+radial*0.072
	var b := Vector3(x+side*0.012,0,0)+radial*0.201+tangent*0.029
	B._rod(p,m,a,b,0.035,8)
	B._rod(p,m,a+tangent*0.019,b+tangent*0.028,0.018,8)

static func _tire_mesh(radius:float, thickness:float) -> ArrayMesh:
	var cuts: Array[Vector2] = [Vector2(-0.5,0.70),Vector2(-0.57,0.79),Vector2(-0.54,0.88),
		Vector2(-0.43,0.965),Vector2(-0.29,1.0),Vector2(-0.19,0.98),Vector2(-0.16,1.0),Vector2(-0.04,1.0),
		Vector2(0.0,0.979),Vector2(0.04,1.0),Vector2(0.16,1.0),Vector2(0.19,0.98),Vector2(0.29,1.0),
		Vector2(0.43,0.965),Vector2(0.54,0.88),Vector2(0.57,0.79),Vector2(0.5,0.70),Vector2(-0.5,0.70)]
	const SEG := 56
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in range(cuts.size()-1):
		var a := cuts[n]
		var b := cuts[n+1]
		for j in range(SEG):
			var p0 := _tire_vertex(a,radius,thickness,j,SEG)
			var p1 := _tire_vertex(b,radius,thickness,j,SEG)
			var p2 := _tire_vertex(b,radius,thickness,j+1,SEG)
			var p3 := _tire_vertex(a,radius,thickness,j+1,SEG)
			# Tangent to the meridian crossed with circumference, outward.
			var normal := (p1-p0).cross(p3-p0).normalized()
			B._four(st,p0,p1,p2,p3,normal)
	st.index()
	return st.commit()

static func _tire_vertex(profile:Vector2,radius:float,thickness:float,j:int,segments:int)->Vector3:
	var a := TAU*float(j)/segments
	var grip := 0.0035 if profile.y>0.99 and j%2==0 else 0.0
	return Vector3(profile.x*thickness,sin(a)*(profile.y*radius-grip),cos(a)*(profile.y*radius-grip))

static func _wheel(root:Node3D,s:float,z:float,front:bool):
	var steer:=B._node(root,"SteerAxle",Vector3(s*0.84,0.345,z))
	var spin:=B._node(steer,"Wheel")
	spin.set_meta("radius",0.345)
	var tyre := B._material("482 directional rubber", Color("252728"), 0.93)
	var silver := B._material("482 diamond cut alloy",Color("bfc9ca"),0.27,0.77)
	var hub := B._material("482 brake graphite",Color("4d565b"),0.47,0.67)
	var brake := B._material("482 glazed caliper",Color("a33b25"),0.52,0.14)
	B._mesh(spin,_tire_mesh(0.345,0.211),tyre)
	var ox:=s*0.119
	B._rod(spin,hub,Vector3(ox-0.025*s,0,0),Vector3(ox,0,0),0.392,36)
	B._rod(spin,silver,Vector3(ox-0.015*s,0,0),Vector3(ox+0.013*s,0,0),0.157,22)
	for j in range(5): _spoke(spin,silver,ox,TAU*j/5.0,s)
	var ring:=TorusMesh.new()
	ring.inner_radius=0.213; ring.outer_radius=0.234; ring.rings=40;ring.ring_segments=8
	B._mesh(spin,ring,silver,Vector3(ox+s*0.014,0,0)).rotation_degrees.z=90
	B._rounded(steer,brake, Vector3(s*0.097,0.107,-0.113),Vector3(0.048,0.115,0.074),0.024)
	B._baked_set(spin)
	var wheels: Array=root.get_meta("wheels",[]); wheels.append(spin); root.set_meta("wheels",wheels)
	if front:
		var axles: Array=root.get_meta("front_axles",[]); axles.append(steer);root.set_meta("front_axles",axles)

static func _curved_glass(p:Node3D, material:Material, y0:float,y1:float,w0:float,w1:float,z0:float,z1:float, bow:float,facing:float):
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(8):
		var t0:=float(i)/8
		var t1:=float(i+1)/8
		for u in range(16):
			var a:=-1.+2.0*float(u)/16
			var b:=-1.+2.0*float(u+1)/16
			B._four(st,_glass_point(a,t0,y0,y1,w0,w1,z0,z1,bow),_glass_point(b,t0,y0,y1,w0,w1,z0,z1,bow),
				_glass_point(b,t1,y0,y1,w0,w1,z0,z1,bow),_glass_point(a,t1,y0,y1,w0,w1,z0,z1,bow),Vector3(0,0.73,0.68*facing))
	B._mesh(p,st.commit(),material)
	var seal:=B._material("482 gasket", Color("252829"),0.81)
	for x in [-1.0,1.0]:
		B._rod(p,seal,_glass_point(x,0.0,y0,y1,w0,w1,z0,z1,bow),_glass_point(x,1.0,y0,y1,w0,w1,z0,z1,bow),0.022,10)
	for t in [0.0,1.0]:
		for j in range(8):
			B._rod(p,seal,_glass_point(-1.+0.25*j,t,y0,y1,w0,w1,z0,z1,bow),_glass_point(-1.+0.25*(j+1),t,y0,y1,w0,w1,z0,z1,bow),0.018,8)

static func _glass_point(x:float,t:float,y0:float,y1:float,w0:float,w1:float,z0:float,z1:float,bow:float)->Vector3:
	return Vector3(x*lerpf(w0,w1,t),lerpf(y0,y1,t)+0.024*(1-x*x),lerpf(z0,z1,t)+bow*(1-x*x))

static func _lamp(root:Node3D, lens:Material, chrome:Material, black:Material, side:float, front:bool):
	var signz:=1.0 if front else -1.0
	var z:=2.258 if front else -2.263
	var base:=Vector3(0.67*side,0.696,z)
	var cover:=lens.duplicate() as StandardMaterial3D
	# Opaque LED optics behind one transparent outer cover, batched by lamp.
	cover.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
	cover.cull_mode=BaseMaterial3D.CULL_BACK
	cover.albedo_color=Color("c5d3da") if front else Color("6c1b20")
	cover.emission_enabled=false
	cover.emission=Color("d6e8ff") if front else Color("d12c2e")
	cover.emission_energy_multiplier=0.085
	B._rounded(root,black,base,Vector3(0.425,0.143,0.133),0.052)
	B._rounded(root,chrome,base+Vector3(0,0,0.039*signz),Vector3(0.374,0.088,0.083),0.032)
	var leds:=B._node(root,"LampOptics")
	for j in range(3):
		var el:=Vector3(-0.091+0.092*j,0.0,0.094*signz)
		B._rod(leds,cover,base+el-Vector3(0,0,0.019*signz),base+el,0.054,14)
	for j in range(5):
		B._rod(leds,cover,base+Vector3(-0.14+j*0.063,-0.043,0.087*signz),base+Vector3(-0.087+j*0.063,-0.036,0.082*signz),0.012,7)
	B._baked_set(leds)
	cover.emission_enabled=true
	var optics: Array=root.get_meta("lenses",[])
	optics.append([cover,1.62 if front else 1.08]); root.set_meta("lenses",optics)
	# Transparent protection is one compact layer; no shadows or separate light per diode.
	var crystal:=B._material("482 optical polycarbonate", Color(0.56,0.69,0.78,0.14),0.125,0.0)
	B._rounded(root,crystal,base+Vector3(0,0,0.086*signz),Vector3(0.403,0.113,0.057),0.022)
	var blinker := B._material("482 amber indicator",Color("dd9349"),0.32,0.0,0.18).duplicate() as StandardMaterial3D
	var endcap := base + Vector3(side*0.201,0.004,signz*0.092)
	B._rounded(root,blinker,endcap,Vector3(0.029,0.052,0.039),0.011)
	var signals: Array = root.get_meta("indicators",[])
	signals.append([blinker,side])
	root.set_meta("indicators",signals)
	if not front:
		var brake := B._material("482 red rear light bar",Color("bb3940"),0.35,0.0,0.21).duplicate() as StandardMaterial3D
		B._rounded(root,brake,base+Vector3(0,0.042,-0.113),Vector3(0.301,0.015,0.022),0.006)
		var brakes: Array = root.get_meta("brakes",[])
		brakes.append(brake)
		root.set_meta("brakes",brakes)

static func _cushion(p:Node3D,m: Material,at:Vector3,size:Vector3,name:String) -> MeshInstance3D:
	var w:=size.x*0.5
	var z:=size.z*0.5
	var y:=size.y*0.5
	return _panel(p,m,[Vector4(-y,w*0.79,-z*0.79,z*0.83),
		Vector4(-0.48*y,w*0.97,-z*0.94,z),Vector4(y*0.22,w,-z,z),
		Vector4(0.8*y,w*0.87,-z*0.89,z*0.91),Vector4(y,w*0.65,-z*0.68,z*0.72)],20,name,0.55,at)

static func _seat(root:Node3D,m:Material,trim:Material, stitch:Material,s:float,z:float,front:bool):
	var seat:=B._node(root,"Upholstery",Vector3(s*0.373,0.63,z))
	_cushion(seat,trim,Vector3(0,-0.017,0),Vector3(0.555,0.173,0.474),"Seam base")
	_cushion(seat,m,Vector3(0,0.028,0.012),Vector3(0.467,0.12,0.401),"Seat pad")
	_cushion(seat,m,Vector3(0,0.27,-0.197),Vector3(0.49,0.512,0.137),"Lumbar bolster").rotation.x=-0.14
	for side in [-1.0,1.0]:
		_cushion(seat,trim,Vector3(0.191*side,0.28,-0.161),Vector3(0.124,0.496,0.106),"Side bolster").rotation.x=-0.14
		for j in range(5):
			var y:=0.127+0.067*j
			B._rod(seat,stitch,Vector3(0.143*side,y,-0.125-y*0.14),Vector3(0.143*side,y+0.033,-0.125-(y+0.033)*0.14),0.0042,5)
		B._rod(seat,stitch,Vector3(side*0.105,0.475,-0.211),Vector3(side*0.105,0.58,-0.228),0.012,8)
	_cushion(seat,trim,Vector3(0,0.565,-0.226),Vector3(0.287,0.165,0.122),"Head restraint")
	var outer:=0.706*s
	var belt:=B._material("482 seat belt weave",Color("313437"),0.96)
	B._rod(root,belt,Vector3(outer,1.22,z-0.26),Vector3(s*0.193,0.645,z-0.052),0.029,8)
	var red:=B._material("482 latch safety-red",Color("ab2725"),0.63)
	B._rounded(root,red,Vector3(s*0.167,0.658,z-0.046),Vector3(0.034,0.036,0.027),0.006)
	if front:
		B._rounded(seat,trim,Vector3(0,-0.091,0),Vector3(0.46,0.04,0.39),0.01)

static func _dash(p:Node3D, rubber:Material, dark:Material, metal:Material, ivory:Material):
	var dash:=B._node(p,"Dashboard")
	var instrument:=B._material("482 muted LCD",Color("263d4a"),0.38,0.0,0.13)
	var lit:=B._material("482 instrument white",Color("d2ede5"),0.43,0.0,0.42)
	_cushion(dash,dark,Vector3(0.0,0.87,0.999),Vector3(1.55,0.146,0.48),"Dashboard shell")
	_cushion(dash,rubber,Vector3(-0.37,0.949,0.897),Vector3(0.48,0.142,0.211),"Instrument hood")
	B._rounded(dash,instrument,Vector3(-0.371,0.976,0.819),Vector3(0.353,0.066,0.04),0.012)
	B._label(dash,"0  km/h",Vector3(-0.382,0.98,0.793),0.00092,Color("b9e2e8"),PI)
	B._rounded(dash,instrument,Vector3(0.144,0.986,0.857),Vector3(0.263,0.155,0.044),0.013).rotation.x=-0.22
	B._label(dash,"ЛИПА   07",Vector3(0.14,1.017,0.828),0.00076,Color("a8eae7"),PI)
	for x in [-0.647,-0.071,0.272,0.632]:
		B._rounded(dash,rubber,Vector3(x,0.873,0.768),Vector3(0.11,0.066,0.063),0.017)
		for j in range(4):
			B._rod(dash,metal,Vector3(x-0.039,0.854+0.012*j,0.732),Vector3(x+0.039,0.854+0.012*j,0.732),0.0048,5)
	B._rod(dash,metal,Vector3(-0.68,0.823,0.773),Vector3(0.70,0.823,0.773),0.010,8)
	for j in range(7):
		B._rounded(dash,lit,Vector3(-0.089+j*0.045,0.791,0.743),Vector3(0.022,0.016,0.006),0.004)
	_cushion(dash,dark,Vector3(0,0.655,0.392),Vector3(0.233,0.169,0.725),"Console")
	for j in range(2):
		B._rod(dash,rubber,Vector3(0.09*j-0.038,0.736,0.379),Vector3(0.09*j-0.038,0.746,0.379),0.071,18)
	B._rod(dash,metal,Vector3(0,0.736,0.54),Vector3(0,0.826,0.524),0.031)
	B._rounded(dash,ivory,Vector3(0,0.833,0.526),Vector3(0.052,0.051,0.056),0.021)
	for j in range(2):
		B._rounded(dash,rubber,Vector3(-0.46+0.091*j,0.563,1.067),Vector3(0.054,0.046,0.071),0.012)
	B._steering(dash,rubber,Vector3(-0.381,0.989,0.75),0.177)
	B._rod(dash,metal,Vector3(0.0,1.336,0.394),Vector3(0,1.278,0.43),0.019,8)
	B._rounded(dash,metal,Vector3(0,1.268,0.45),Vector3(0.222,0.049,0.026),0.021)
	B._baked_set(dash)

static func build_taxi()->Node3D:
	var root:=Node3D.new()
	root.name="BenchmarkTaxi482"
	root.set_meta("vehicle_type","taxi")
	root.set_meta("speed",7.5)
	var paint:=B._material("482 saffron mica clearcoat",Color("bb8125"),0.27,0.46)
	paint.clearcoat_enabled=true;paint.clearcoat=0.89;paint.clearcoat_roughness=0.18
	paint.metallic_specular=0.62
	var dark:=B._material("482 graphite soft ABS",Color("222a30"),0.64)
	var rubber:=B._material("482 weatherseal",Color("242528"),0.84)
	var metal:=B._material("482 brushed nickel",Color("bdc9cc"),0.26,0.74)
	var glass:=B._material("482 neutral automotive laminate",Color(0.24,0.38,0.45,0.22),0.115,0.035)
	var leather:=B._material("482 saddle grain",Color("8b5937"),0.66)
	B._upholster(leather,true)
	var trim:=B._material("482 graphite hide",Color("35302c"),0.73)
	B._upholster(trim,true)
	var stitch:=B._material("482 light upholstery stitches",Color("ae8466"),0.89)
	var ivory:=B._material("482 light pillar cloth",Color("b4a69a"),0.89)
	var sign:=B._material("482 taxi roof sign",Color("f3bd55"),0.5,0.0,0.6)
	_panel(root,paint,[Vector4(0.244,0.728,-2.059,2.078),Vector4(0.29,0.866,-2.265,2.282),
		Vector4(0.399,0.928,-2.388,2.373),Vector4(0.477,0.937,-2.383,2.372),Vector4(0.536,0.87,-2.277,2.255)],52,"Smooth sill")
	_panel(root,paint,[Vector4(0.505,0.839,0.857,2.339),Vector4(0.579,0.928,0.869,2.356),
		Vector4(0.696,0.956,0.893,2.304),Vector4(0.799,0.902,0.885,2.19),Vector4(0.872,0.815,0.896,2.068),
		Vector4(0.918,0.734,0.899,1.736),Vector4(0.932,0.733,0.881,1.268)],48,"Stamped bonnet",0.60)
	_panel(root,paint,[Vector4(0.504,0.835,-2.294,-1.08),Vector4(0.62,0.943,-2.334,-1.089),
		Vector4(0.735,0.937,-2.304,-1.068),Vector4(0.833,0.863,-2.213,-1.042),Vector4(0.87,0.819,-2.09,-1.039),
		Vector4(0.902,0.767,-1.97,-1.067)],48,"Tailgate")
	var roof:=_panel(root,paint,[Vector4(1.302,0.615,-0.914,0.403),Vector4(1.37,0.652,-0.882,0.379),
		Vector4(1.439,0.619,-0.831,0.329),Vector4(1.484,0.509,-0.724,0.276),Vector4(1.493,0.386,-0.61,0.194)],48,"CrownedRoof")
	_curved_glass(root,glass,0.926,1.346,0.79,0.589,1.06,0.382,0.114,1.0)
	_curved_glass(root,glass,0.87,1.331,0.741,0.574,-1.526,-0.873,-0.091,-1.0)
	var doors:Array=[]
	for s in [-1.0,1.0]:
		_wheel(root,s,1.455,true)
		_wheel(root,s,-1.49,false)
		for z in [1.455,-1.49]: B._wheel_trim(root,rubber,0.935*s,z,0.346,0.349,s)
		B._rod(root,paint,Vector3(s*0.599,1.341,0.391),Vector3(s*0.785,0.926,1.057),0.065,12)
		B._rod(root,ivory,Vector3(s*0.58,1.344,-0.849),Vector3(s*0.728,0.887,-1.48),0.066,12)
		B._rod(root,rubber,Vector3(s*0.65,1.367,-0.15),Vector3(s*0.88,0.889,-0.151),0.051,10)
		B._rod(root,rubber,Vector3(s*0.13,0.937,1.122),Vector3(s*0.65,1.015,0.935),0.016,8)
		B._rod(root,metal,Vector3(s*0.908,0.994,0.65),Vector3(s*1.065,1.029,0.695),0.042,10)
		_cushion(root,paint,Vector3(s*1.076,1.038,0.694),Vector3(0.209,0.115,0.182),"Aero mirrors")
		B._rounded(root,metal,Vector3(s*1.08,1.034,0.622),Vector3(0.155,0.077,0.022),0.017)
		for front in [true,false]:
			var door := B._taxi_door(root,paint,glass,rubber,metal,s,front)
			var hinge: Node3D = door[0]
			_cushion(hinge,dark,Vector3(-s*0.045,0.691,-0.501),Vector3(0.055,0.344,0.849),"Door lining")
			B._rod(hinge,metal,Vector3(-s*0.089,0.772,-0.7),Vector3(-s*0.092,0.799,-0.38),0.017,8)
			B._baked_set(hinge)
			doors.append(door)
		_lamp(root,glass,metal,dark,s,true)
		_lamp(root,glass,metal,dark,s,false)
		_seat(root,leather,trim,stitch,s,0.215,true)
		_seat(root,leather,trim,stitch,s,-0.826,false)
	_cushion(root,dark,Vector3(0,0.543,-0.083),Vector3(1.625,0.071,2.184),"Cabin mat")
	_dash(root,rubber,dark,metal,ivory)
	_panel(root,dark,[Vector4(0.457,0.756,2.118,2.293),Vector4(0.55,0.875,2.16,2.356),Vector4(0.637,0.81,2.159,2.321)],32,"Front air inlet",0.48)
	for i in range(5): B._rod(root,metal,Vector3(-0.6-i*0.014,0.518+i*0.021,2.339),Vector3(0.6+i*0.014,0.518+i*0.021,2.339),0.009,7)
	_cushion(root,sign,Vector3(0,1.505,-0.125),Vector3(0.555,0.174,0.354),"Taxi roof marker")
	B._label(root,"ТАКСИ",Vector3(0,1.529,0.048),0.00166,Color("22262a"))
	B._label(root,"214 • ЛИПА",Vector3(0,0.476,-2.391),0.0019,Color("f1f0dd"),PI)
	root.set_meta("doors",doors)
	root.set_meta("cabin_roof",roof)
	var preserve:Array=root.get_meta("front_axles").duplicate()
	for w in root.get_meta("wheels",[]): preserve.append(w.get_parent())
	for d in doors: preserve.append(d[0])
	for r in [roof, root.get_node_or_null("Dashboard")]:
		if r!=null: preserve.append(r)
	B._baked_set(root,preserve)
	B._headlamp(root,2.385,0.718,false)
	var beam:=root.get_node("HeadlampBeam") as SpotLight3D
	beam.spot_range=9.2; beam.spot_angle=24.0; beam.spot_attenuation=1.3; beam.light_energy=1.48
	beam.rotation_degrees.x=-7.0
	return root

static func build_bus()->Node3D:
	var root:=B.build_bus()
	root.name="BenchmarkBus482"
	var steel:=B._material("482 bus brushed trim",Color("949d9e"),0.33,0.58)
	var lower:=B._material("482 bus front satin",Color("536468"),0.46,0.34)
	var cluster:=B._node(root,"482CoachDetails")
	for s in [-1.0,1.0]:
		for j in range(4):
			B._rounded(cluster,steel,Vector3(s*(0.39+j*0.13),0.57,5.968),Vector3(0.089,0.04,0.032),0.01)
		B._rod(cluster,steel,Vector3(s*1.295,1.381,-5.48),Vector3(s*1.305,1.381,-1.58),0.018,10)
		B._rod(cluster,steel,Vector3(s*1.295,1.381,0.31),Vector3(s*1.305,1.381,3.37),0.018,10)
		B._rounded(cluster,lower,Vector3(s*1.14,0.828,5.977),Vector3(0.16,0.153,0.052),0.028)
	var beam:=root.get_node("HeadlampBeam") as SpotLight3D
	beam.spot_range=11.0;beam.spot_angle=25.0;beam.light_energy=1.38
	B._baked_set(cluster)
	return root

static func pose(vehicle:Node3D, seconds:float, moving:bool, doors:bool, night:bool):
	B.pose(vehicle,seconds,moving,doors,night)
	if not is_instance_valid(vehicle): return
	var steer := 0.12*sin(seconds*0.57) if moving else 0.0
	for axle:Node3D in vehicle.get_meta("front_axles",[]):
		axle.rotation.y = steer
	if vehicle.has_meta("indicators"):
		var signal_dir := signf(steer) if absf(steer)>0.08 and fposmod(seconds,0.82)<0.43 else 0.0
		if signal_dir != float(vehicle.get_meta("last_signal",0.0)):
			vehicle.set_meta("last_signal",signal_dir)
			for lamp:Array in vehicle.get_meta("indicators",[]):
				lamp[0].emission_energy_multiplier=1.55 if signal_dir==float(lamp[1]) else 0.18
		var brake_energy := 1.36 if not moving and doors else (0.47 if night else 0.21)
		if not is_equal_approx(brake_energy,float(vehicle.get_meta("brake_energy",0.21))):
			vehicle.set_meta("brake_energy",brake_energy)
			for lamp:StandardMaterial3D in vehicle.get_meta("brakes",[]):
				lamp.emission_energy_multiplier=brake_energy
