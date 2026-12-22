extends RefCounted
## Distinct original GLB coachworks. Animated pivots are named in the authored meshes.
const B = preload("res://benchmark/vehicles_481.gd")
const V482 = preload("res://benchmark/vehicles_482.gd")
const TAXI = preload("res://benchmark/vehicle483_assets/taxi_483.glb")
const BUS = preload("res://benchmark/vehicle483_assets/bus_483.glb")

static func _render_layers(root: Node3D, materials: Array) -> void:
	# Duplicate only live optics; the base finish remains shared among instances.
	var cache := {}
	var lenses: Array = root.get_meta("lenses", [])
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var glass_only := true
		for i in range(mesh.mesh.get_surface_count()):
			var m := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED: glass_only = false
			if m == null or not m.resource_name in materials: continue
			if not cache.has(m):
				var optic := m.duplicate() as StandardMaterial3D
				optic.emission_enabled = true
				optic.emission_energy_multiplier = 0.03
				cache[m] = optic
				lenses.append([optic, 1.36 if "headlamp" in m.resource_name.to_lower() else 0.9])
			mesh.set_surface_override_material(i, cache[m])
		if glass_only: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("lenses", lenses)

static func _cabin_panels(hinge: Node3D, rubber: Material, soft: Material, alloy: Material, side: float, length: float) -> void:
	V482._cushion(hinge,soft,Vector3(-side*0.047,0.069,-length*0.51),Vector3(0.050,0.264,length*0.85),"Padded trim")
	V482._cushion(hinge,rubber,Vector3(-side*0.082,0.081,-length*0.53),Vector3(0.076,0.041,length*0.62),"Armrest and pull")
	B._rod(hinge,alloy,Vector3(-side*0.078,0.162,-length*0.57),Vector3(-side*0.078,0.162,-length*0.38),0.016,10)
	B._rod(hinge,rubber,Vector3(-side*0.068,-0.043,-length*0.18),Vector3(-side*0.14,-0.043,-length*0.18),0.111,18)
	B._rounded(hinge,alloy,Vector3(side*0.026,0.209,-length*0.765),Vector3(0.033,0.028,0.139),0.012)
	B._baked_set(hinge)

static func _steering_483(parent: Node3D, tread: Material, alloy: Material) -> void:
	var wheel := B._node(parent,"TaxiSteeringWheel",Vector3(-.374,.955,.705))
	wheel.rotation.x = -0.32
	var rim := TorusMesh.new()
	rim.inner_radius = .148
	rim.outer_radius = .174
	rim.rings = 52
	rim.ring_segments = 12
	B._mesh(wheel,rim,tread).rotation.x = PI*.5
	var ring := TorusMesh.new()
	ring.inner_radius = .147
	ring.outer_radius = .151
	ring.rings = 52
	ring.ring_segments = 8
	B._mesh(wheel,ring,alloy,Vector3(0,0,-.003)).rotation.x = PI*.5
	for a in [0.17,PI-.17,PI*1.5]:
		var b := Vector3(.149*cos(a),.149*sin(a),-.004)
		B._rod(wheel,alloy,b*.30,b,.027,14)
	V482._cushion(wheel,tread,Vector3(0,-.003,-.008),Vector3(.097,.075,.049),"Airbag and horn cover")
	B._rod(wheel,alloy,Vector3(-.015,.003,-.034),Vector3(.015,.003,-.034),.004,8)

static func _cockpit_483(parent: Node3D, rubber: Material, vinyl: Material, alloy: Material, cloth: Material) -> void:
	var dash := B._node(parent,"SculptedDashboard")
	var display := B._material("483 neutral dark displays",Color("21323d"),.38,.02,.095)
	var gray := B._material("483 HVAC contrast faces",Color("555d61"),.50,.10)
	V482._cushion(dash,vinyl,Vector3(0,.862,1.004),Vector3(1.56,.175,.46),"Dash top upholstery")
	V482._cushion(dash,rubber,Vector3(-.367,.944,.938),Vector3(.424,.132,.185),"Instrument binnacle")
	B._rounded(dash,display,Vector3(-.371,.955,.835),Vector3(.307,.091,.030),.009)
	B._label(dash,"0   км/ч",Vector3(-.374,.962,.816),.00077,Color("a3dabf"),PI)
	B._rounded(dash,rubber,Vector3(.159,1.013,.884),Vector3(.300,.149,.038),.014)
	B._rounded(dash,display,Vector3(.159,1.013,.86),Vector3(.278,.127,.014),.009)
	B._label(dash,"ЛИПА   07",Vector3(.159,1.025,.848),.00082,Color("afe3de"),PI)
	B._label(dash,"ГОРОДСКОЕ ТАКСИ",Vector3(.159,.991,.847),.00040,Color("8fb9b7"),PI)
	for x in [-.654,-.038,.298,.646]:
		B._rounded(dash,rubber,Vector3(x,.879,.770),Vector3(.112,.055,.058),.017)
		for l in range(4):
			B._rod(dash,gray,Vector3(x-.041,.86+.010*l,.739),Vector3(x+.041,.86+.010*l,.739),.0045,7)
	B._rod(dash,alloy,Vector3(-.694,.824,.786),Vector3(.689,.824,.787),.010,12)
	for x in [0.019,.129,.239]:
		B._rod(dash,gray,Vector3(x,.784,.77),Vector3(x,.784,.741),.031,20)
	B._label(dash,"AUTO   21°",Vector3(.131,.787,.733),.00049,Color("d3e1dd"),PI)
	V482._cushion(dash,vinyl,Vector3(.002,.652,.382),Vector3(.231,.195,.664),"Shaped centre tunnel")
	B._rounded(dash,rubber,Vector3(.00,.731,.511),Vector3(.094,.014,.142),.016)
	B._rod(dash,alloy,Vector3(0,.735,.537),Vector3(0,.804,.494),.028,12)
	B._rounded(dash,cloth,Vector3(0,.804,.492),Vector3(.043,.040,.053),.017)
	for x in [-.462,-.356]:
		B._rounded(dash,rubber,Vector3(x,.578,1.064),Vector3(.068,.062,.042),.010).rotation.x = -.38
	B._rod(dash,alloy,Vector3(0,1.368,.438),Vector3(0,1.288,.451),.014,8)
	B._rounded(dash,alloy,Vector3(0,1.281,.451),Vector3(.211,.047,.024),.015)
	B._rounded(dash,display,Vector3(0,1.281,.437),Vector3(.194,.035,.009),.011)
	_steering_483(dash,rubber,alloy)

static func build_taxi(is_taxi:bool=true,paint_color:Color=Color.TRANSPARENT) -> Node3D:
	var root := TAXI.instantiate() as Node3D
	root.name = "BenchmarkTaxi483"
	root.set_meta("vehicle_type","taxi" if is_taxi else "sedan")
	root.set_meta("speed",7.5)
	# Optional ordinary sedan in the main city: exact original GLB and
	# cabin/wheels, shared finish design; only the taxi sign is omitted.
	if not is_taxi and paint_color.a>0:
		var paint_variants:Dictionary={}
		for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var material:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
				if material==null or not material.resource_name.begins_with("Taxi yellow"):continue
				if not paint_variants.has(material):
					var own:=material.duplicate() as StandardMaterial3D
					own.albedo_color=paint_color
					paint_variants[material]=own
				mesh.set_surface_override_material(i,paint_variants[material])
	var rubber := B._material("483 taxi soft charcoal",Color("303637"),0.8)
	var dash := B._material("483 dark heather dashboard",Color("45494a"),0.76)
	var alloy := B._material("483 taxi satin nickel",Color("9baab0"),0.38,0.64)
	var seat := B._material("483 woven blue-grey cabin",Color("55636b"),0.83)
	var trim := B._material("483 textile edge and headrests",Color("343d45"),0.78)
	var thread := B._material("483 muted upholstery seam",Color("a8aeac"),0.92)
	var liner := B._material("483 light fabric headliner",Color("8d8d82"),0.91)
	var amber := B._material("483 taxi roof marker",Color("ffdd78"),0.55,0.0,0.28)
	B._upholster(seat,false)
	B._upholster(trim,false)
	_render_layers(root,["Headlamp optics","Tail optics red"])
	var hinge_names := ["DoorL0","DoorL1","DoorR0","DoorR1"]
	var doors: Array = []
	for i in hinge_names.size():
		var hinge := root.find_child(hinge_names[i],true,false) as Node3D
		assert(hinge != null, "Vehicle asset is missing a named door")
		var s := -1.0 if i < 2 else 1.0
		var front := i % 2 != 0
		_cabin_panels(hinge,rubber,dash,alloy,s,1.10 if front else 0.94)
		doors.append([hinge,-s*(0.92 if front else 0.78)])
	root.set_meta("doors",doors)
	var fixed := B._node(root,"TaxiCockpit")
	V482._wheel(root,-1.0,1.455,true)
	V482._wheel(root,1.0,1.455,true)
	V482._wheel(root,-1.0,-1.49,false)
	V482._wheel(root,1.0,-1.49,false)
	for s in [-1.0,1.0]:
		V482._seat(fixed,seat,trim,thread,s,0.16,true)
		V482._seat(fixed,seat,trim,thread,s,-0.864,false)
		B._rod(fixed,rubber,Vector3(s*0.916,1.002,0.652),Vector3(s*1.008,1.022,0.665),0.046,12)
		V482._cushion(fixed,rubber,Vector3(s*1.057,1.021,0.652),Vector3(0.18,0.11,0.146),"Aerodynamic side mirror")
		B._rounded(fixed,alloy,Vector3(s*1.054,1.02,0.58),Vector3(0.134,0.071,0.016),0.015)
		B._rod(fixed,rubber,Vector3(s*0.076,0.976,1.091),Vector3(s*0.56,0.981,1.063),0.018,10)
		B._rod(fixed,alloy,Vector3(s*0.113,0.970,1.102),Vector3(s*0.409,0.979,1.072),0.010,8)
		B._rounded(fixed,rubber,Vector3(s*0.364,0.551,0.744),Vector3(0.54,0.020,0.416),0.014)
	V482._cushion(fixed,dash,Vector3(0,0.525,-0.059),Vector3(1.646,0.077,2.321),"Carpet tub")
	_cockpit_483(fixed,rubber,dash,alloy,liner)
	if is_taxi:
		V482._cushion(fixed,amber,Vector3(0,1.483,-0.143),Vector3(0.459,0.138,0.248),"Taxi route marker")
		B._label(fixed,"ТАКСИ",Vector3(0,1.499,-0.011),0.00128,Color("272c2a"))
	B._label(fixed,"214 · ЛИПА" if is_taxi else "214",Vector3(0,0.599,-2.403),0.00142,Color("e1e8e5"),PI)
	B._baked_set(fixed)
	B._headlamp(root,2.36,0.69,false)
	var beam := root.get_node("HeadlampBeam") as SpotLight3D
	beam.spot_range=9.2
	beam.spot_angle=24.0
	beam.light_energy=1.48
	beam.rotation_degrees.x=-7
	return root

static func build_bus() -> Node3D:
	var root := BUS.instantiate() as Node3D
	root.name = "BenchmarkBus483"
	root.set_meta("vehicle_type","bus")
	root.set_meta("speed",6.0)
	var r := B._material("483 transit vinyl",Color("39484a"),0.83)
	var seat := B._material("483 woven petrol seat",Color("326274"),0.88)
	B._upholster(seat,false)
	var nickel := B._material("483 transit satin rail",Color("b8c3c1"),0.43,0.55)
	var bar := B._material("483 transit grab rail",Color("e7ae42"),0.45,0.03)
	var screen := B._material("483 dot matrix glass",Color("232e2e"),0.46)
	var ceiling := B._material("483 transit warm rail light",Color("fff1ce"),0.48,0.0,0.35)
	_render_layers(root,["Integrated bus headlamp","Integrated bus brake optic"])
	var fixed := B._node(root,"BusInterior")
	for s in [-1.0,1.0]:
		for z in [-3.56,3.50]:
			B._wheel(root,Vector3(s*1.046,0.49,z),0.49,0.27,s,true)
		B._rod(fixed,nickel,Vector3(s*1.09,2.59,-4.95),Vector3(s*1.09,2.59,4.9),0.032,10)
		B._rounded(fixed,ceiling,Vector3(s*0.49,2.855,-0.30),Vector3(0.063,0.037,9.14),0.014)
		for z in [-4.8,-2.18,0.50,2.66,4.81]:
			B._rod(fixed,bar,Vector3(s*0.491,0.705,z),Vector3(s*0.491,2.58,z),0.039,12)
		B._rod(fixed,r,Vector3(s*1.137,2.571,5.54),Vector3(s*1.37,2.501,5.69),0.060,12)
		V482._cushion(fixed,r,Vector3(s*1.39,2.379,5.673),Vector3(0.13,0.29,0.161),"Coach side mirror")
		B._rounded(fixed,nickel,Vector3(s*1.39,2.370,5.59),Vector3(0.094,0.239,0.029),0.023)
	for z in [-4.66,-3.56,-2.43,0.56,1.61,2.65]:
		for x in [-0.962,-0.521,0.87]:
			B._seat(fixed,seat,r,Vector3(x,1.08,z),0.402,0.58)
	B._seat(fixed,seat,r,Vector3(-0.62,1.19,4.73),0.51,0.67,true)
	B._steering(fixed,r,Vector3(-0.62,1.63,5.34),0.215)
	V482._cushion(fixed,r,Vector3(-0.62,1.24,5.46),Vector3(0.89,0.22,0.42),"Driver console")
	B._rounded(fixed,screen,Vector3(0,2.68,5.996),Vector3(1.64,0.197,0.028),0.018)
	B._label(fixed,"07 · САДОВАЯ",Vector3(0,2.679,6.017),0.0031,Color("ffdb8e"))
	B._label(fixed,"СИТИЛАЙН · 07",Vector3(-1.274,1.197,0.97),0.0033,Color("e8f4e8"),-PI*0.5)
	B._rounded(fixed,r,Vector3(0,0.662,0),Vector3(2.40,0.092,11.61),0.024)
	var doors: Array = []
	for i in range(2):
		for j in range(2):
			var door := root.find_child("CoachDoor%d%d" % [i,j],true,false) as Node3D
			assert(door != null, "Vehicle asset is missing a named sliding leaf")
			doors.append([door,door.position,(-1.0 if j == 0 else 1.0)*(0.56 if i == 0 else 0.47)])
	root.set_meta("doors",doors)
	B._baked_set(fixed)
	B._headlamp(root,6.07,0.96,true)
	var beam := root.get_node("HeadlampBeam") as SpotLight3D
	beam.spot_range=11.0
	beam.spot_angle=25.0
	beam.light_energy=1.38
	var saloon := OmniLight3D.new()
	saloon.name = "SaloonWash"
	saloon.position = Vector3(0,2.7,-0.17)
	saloon.light_color = Color("ecd4a6")
	saloon.light_energy = 0.47
	saloon.omni_range = 4.25
	saloon.shadow_enabled = false
	saloon.visible = false
	root.add_child(saloon)
	root.set_meta("night_lights",root.get_meta("night_lights", []) + [saloon])
	return root

static func pose(vehicle:Node3D,seconds:float,moving:bool,doors:bool,night:bool) -> void:
	V482.pose(vehicle,seconds,moving,doors,night)
