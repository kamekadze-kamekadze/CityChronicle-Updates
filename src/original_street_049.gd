extends RefCounted
## First real-world street integration of the approved generation 483 assets.
## Original meshes/materials, no decimation. Only presentation changes after
## the existing navigation indexing. Candidate activated only by a dev launch flag.
const Arch := preload("res://benchmark/architecture_483.gd")
const Cars := preload("res://benchmark/vehicles_483.gd")
const Lighting := preload("res://benchmark/lighting_482.gd")
const Profiles := preload("res://benchmark/render_profiles_481.gd")
const CityArt := preload("res://city_art_049.gd")
var house: Node3D
var cafe: Node3D
var setting: Node3D
var legacy_shells: Array[Node3D] = []
var legacy_roads: Array[Node3D] = []
var lamps: Array[Light3D] = []
var residential: Array[Node3D] = []
var street_trees: Array[Node3D] = []
var commercial_shops:Dictionary={}
var skyline_templates:Array[Node3D]=[]
var skyline_batches:Array[MultiMeshInstance3D]=[]
var skyline_count:=0
var optimizer_quality_batch_stats:Dictionary={}
var optimizer_material_share=preload("res://optimizer_static_material_share_049.gd").new()
var closed_cull=preload("res://original_closed_cull_049.gd").new()
var shadow_pack=preload("res://original_shadow_pack_049.gd").new()
var skyline_lod=preload("res://original_skyline_lod_049.gd").new()
var landscape_art=preload("res://original_landscape_049.gd").new()
var garden_refinements:Node3D
var street_modules:Array[Node3D]=[]
var extended_street_ready:=false
var previous_profile := -1
var previous_settings := Vector3i(-1,-1,-1)
var previous_geometry_quality := Vector2i(-1,-1)
var quality_refreshes_0494:=0
var active := false
var previous_place := "\n"
var previous_minute := -1
var last_lighting_focus:=Vector3(INF,INF,INF)
var lighting_dirty:=true
var window_materials:Array[StandardMaterial3D]=[]
var cached_window_night:=INF
static func enabled() -> bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-street-049")

## Existing main-world envelope and old entrance are kept; scale is uniform.
static func place_building(model: Node3D, parent: Node3D, target: Vector3, entrance: Vector3, scale3: float):
	parent.add_child(model)
	model.scale=Vector3(scale3,1.0,scale3)
	model.position=target-entrance*Vector3(scale3,1.0,scale3)

## A loaded scene with only a label/light is not a valid asset. Validate
## the complete expected source geometry before hiding any of the old world.
static func valid_geometry(model:Node3D,expected_triangles:=-1,single_surface:=false)->bool:
	if not is_instance_valid(model):return false
	var pieces:=CityArt.local_meshes(model)
	if pieces.is_empty():return false
	var tris:=0
	for piece in pieces:
		var mesh:Mesh=piece[0]
		if mesh.get_surface_count()==0 or (single_surface and mesh.get_surface_count()!=1):return false
		for i in mesh.get_surface_count():
			if mesh.surface_get_array_index_len(i)<=0 or mesh.surface_get_array_index_len(i)%3!=0:return false
			if mesh.surface_get_material(i)==null:return false
			tris+=mesh.surface_get_array_index_len(i)/3
	var bounds:=CityArt.bounds(pieces)
	return tris>0 and (expected_triangles<0 or tris==expected_triangles) and minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))>.001

func install(game: Node3D) -> bool:
	if not _install_base(game):return false
	_install_residential(game)
	landscape_art.install(game)
	garden_refinements=landscape_art.garden
	_install_commercial(game)
	_install_skyline(game)
	_install_street_extensions(game)
	_install_finish(game)
	return true

# Same ordered steps as the synchronous path. The main boot overlay and
# boot_ready guard remain active throughout; no gameplay enters a partial city.
func install_staged(game: Node3D) -> bool:
	var started := Time.get_ticks_usec()
	if not _install_base(game):return false
	game._boot_stage_done("professional_base", started)
	await game._boot_frame()
	started = Time.get_ticks_usec()
	_install_residential(game)
	game._boot_stage_done("professional_residential", started)
	await game._boot_frame()
	started = Time.get_ticks_usec()
	landscape_art.install(game)
	garden_refinements=landscape_art.garden
	game._boot_stage_done("professional_landscape", started)
	await game._boot_frame()
	started = Time.get_ticks_usec()
	_install_commercial(game)
	game._boot_stage_done("professional_commercial", started)
	await game._boot_frame()
	started = Time.get_ticks_usec()
	_install_skyline(game)
	game._boot_stage_done("professional_skyline", started)
	await game._boot_frame()
	started = Time.get_ticks_usec()
	_install_street_extensions(game)
	game._boot_stage_done("professional_streets", started)
	await game._boot_frame()
	started = Time.get_ticks_usec()
	_install_finish(game)
	game._boot_stage_done("professional_finish", started)
	return true

func _install_base(game: Node3D) -> bool:
	house=Arch.build_house()
	cafe=Arch.build_cafe()
	setting=Arch.build_street()
	if not valid_geometry(house,72588) or not valid_geometry(cafe,47282) or not valid_geometry(setting,90240):
		for model in [house,cafe,setting]:
			if is_instance_valid(model):model.free()
		push_warning("Approved architecture resources failed validation; retaining legacy main world")
		return false
	setting.name="Original483_CentralStreet"
	for child in setting.get_children():
		if child is MeshInstance3D:
			if not _remap_street_mesh(child):
				push_error("Original street mesh partition failed: "+String(child.name))
				house.free();cafe.free();setting.free()
				return false
		elif child is Label3D: child.position += Vector3(2.76,0,2.0)
		elif child.name=="LocalLamps":
			for lamp in child.get_children():
				var x: float = lamp.position.x
				var z: float = lamp.position.z
				lamp.position += _prop_shift(Vector3(x-.52,0,z))
	# Only replace old geometry after every original module is verified.
	for node in game.district.roofs.home.get_children(): node.hide()
	for node in game.district.roofs.cafe.get_children(): node.hide()
	place_building(house,game.district.roofs.home,Vector3(6,0,1.0),Vector3(-0.615,0,3.49),0.68)
	place_building(cafe,game.district.roofs.cafe,Vector3(-6,0,1.0),Vector3(0,0,4.18),0.73)
	house.name="Original483_House7"
	cafe.name="Original483_CafeLipa"
	for node in house.find_children("*","Label3D",true,false):
		if node.text=="17":node.text="7"
	for n in game.get_children():
		if n.has_meta("original_street_shell"):
			legacy_shells.append(n)
			n.hide()
		if n.has_meta("original_street_marking"):
			legacy_roads.append(n)
			n.hide()
	game.add_child(setting)
	active=true
	_register_nav_obstacles(game)
	return true

func _install_finish(game: Node3D) -> void:
	if install_trees(game,game.landscape.north_tree_anchors):
		for old in game.landscape.north_tree_legacy:old.hide()
	# Same approved asphalt shader setup, including world-space UV.
	var road:=StandardMaterial3D.new()
	road.resource_name="Матовый асфальт"
	road.albedo_color=Color("e0e1e3")
	road.roughness=.93
	road.uv1_triplanar=true
	road.uv1_world_triplanar=true
	road.uv1_scale=Vector3(.28,.28,.28)
	for root in [setting]+street_modules:
		for n in root.find_children("*asphalt*","MeshInstance3D",true,false):
			# One surface override only; a simultaneous mesh override and
			# private surface material generated a renderer dependency error
			# when the first arterial segment was freed.
			n.material_override=null
			n.set_surface_override_material(0,road.duplicate())
	for root in [house,cafe,setting]+residential+landscape_art.buildings+landscape_art.fixtures+commercial_shops.values()+street_modules:
		for l in root.find_children("*","Light3D",true,false): lamps.append(l)
	# Existing lamp nodes remain for unchanged legacy behavior outside
	# candidate; inside the selected central street original fixtures used.
	for light in game.district.lamps: light.hide()
	optimizer_material_share.install(residential+landscape_art.buildings+landscape_art.fixtures+commercial_shops.values()+street_modules+skyline_templates)
	rebuild_window_cache([house,cafe]+residential+landscape_art.buildings+skyline_templates)
	update(game,480,"",0.0)
	game.landscape.retire_verified_hidden_batches()


# Explicit ownership cleanup after all authoritative navigation indexing and
# visual baking. Retire only leaf visuals of already validated replacements;
# preserve the facade/roof controller nodes, old interactive home shell, and
# failed replacement paths. No current visible geometry is touched.
var retired_permanent_visuals_0494:=0
var retired_glow_materials_0494:=0

func _collect_retired_visuals(root:Node3D, doomed:Dictionary)->void:
	if not is_instance_valid(root) or root.is_visible_in_tree():return
	if root is MeshInstance3D and root.get_child_count()==0:
		doomed[root]=true
		return
	for child in root.get_children():
		if child is Node3D:_collect_retired_visuals(child,doomed)

func retire_permanent_legacy_visuals(game:Node3D)->Dictionary:
	if not active:return {"visuals":0,"glow_materials":0}
	var doomed:Dictionary={}
	# Home/cafe roof control roots are used by camera cutaway; do not remove
	# these parents or their installed professional descendants.
	for pair in [[game.district.roofs.home,house],[game.district.roofs.cafe,cafe]]:
		if not is_instance_valid(pair[1]):continue
		for child in pair[0].get_children():
			if child!=pair[1] and child is Node3D and not child.visible:
				_collect_retired_visuals(child,doomed)
	for node in legacy_roads:
		if is_instance_valid(node):_collect_retired_visuals(node,doomed)
	for node in legacy_shells:
		if not is_instance_valid(node):continue
		if node.get_meta("original_street_shell","")=="cafe":_collect_retired_visuals(node,doomed)
	for row in game.boulevard.residential_blocks:
		for node in row.legacy:
			if is_instance_valid(node) and not node.visible:_collect_retired_visuals(node,doomed)
	for id in commercial_shops:
		if is_instance_valid(commercial_shops[id]):
			var old:Node3D=game.boulevard.fronts[id].get_parent()
			if is_instance_valid(old) and not old.visible:_collect_retired_visuals(old,doomed)
	for node in game.get_children():
		if not node is Node3D or node.visible:continue
		if (node.has_meta("city_tree_legacy") or node.has_meta("city_bench_legacy") or
				(extended_street_ready and (node.has_meta("original_049_road_base") or node.has_meta("original_049_old_lamp") or node.has_meta("original_049_old_stop")))):
			_collect_retired_visuals(node,doomed)
	# Glow holds strong references; only remove a material if no surviving
	# geometry references it. No change to live emission or shared materials.
	var glow_ids:Dictionary={}
	for mat in game.district.glow:
		glow_ids[mat]=true
	var candidates:Dictionary={}
	for node in doomed:
		if glow_ids.has(node.material_override):candidates[node.material_override]=true
	# All glow materials are assigned as overrides, or as surface overrides
	# on the professional facade. Check both on every surviving mesh.
	if not candidates.is_empty():
		for node in game.find_children("*","GeometryInstance3D",true,false):
			if doomed.has(node):continue
			candidates.erase(node.material_override)
			if node is MeshInstance3D and node.mesh!=null:
				for i in node.mesh.get_surface_count():candidates.erase(node.get_active_material(i))
			elif node is MultiMeshInstance3D and node.multimesh!=null and node.multimesh.mesh!=null:
				for i in node.multimesh.mesh.get_surface_count():candidates.erase(node.multimesh.mesh.surface_get_material(i))
		for mat in candidates:
			while game.district.glow.has(mat):
				game.district.glow.erase(mat)
				retired_glow_materials_0494+=1
	# Remove all known references before freeing, including optional callers
	# invoking the cleanup after boot for a live A/B census.
	for node in doomed:
		legacy_roads.erase(node)
		legacy_shells.erase(node)
		game.distant_decor.erase(node)
		for row in game.boulevard.residential_blocks:row.legacy.erase(node)
		node.free()
		retired_permanent_visuals_0494+=1
	return {"visuals":retired_permanent_visuals_0494,"glow_materials":retired_glow_materials_0494}


## Fit authored storey modules to the real 8 address envelopes and 6
## neighbouring decorative shells. Preserve all nav AABBs and existing
## Housing.X / porch coordinates. North entry elevation is mirrored in
## the source; no gameplay layout or property records are recreated.
func _install_residential(game: Node3D):
	var housing = preload("res://housing.gd")
	for old in game.landscape.houses:
		var pos: Vector3 = game.landscape.houses[old]
		var address: int = housing.X.find(int(pos.x))+1
		if address < 1: continue
		var at := Vector3(pos.x,0,pos.z)
		var model := _residential_model(game,3,at,Vector3(5.10,7.80,5.10),address)
		if model == null: continue
		old.hide()
		game.landscape.original_north_houses[old]=model
	for row in game.boulevard.residential_blocks:
		var at: Vector3 = row.position
		var h: float = row.height
		var model := _residential_model(game,3 if h>6 else 2,at,Vector3(5.90,h+.35,5.15),0)
		if model==null:continue
		for child in row.legacy: child.hide()
	# Keep profile updates in the original shared material/lighting path.

func _residential_model(game:Node3D,floors:int,at:Vector3,dims:Vector3,address:int) -> Node3D:
	var model := Arch.build_residential(floors)
	if model==null:return null
	var source := CityArt.bounds(CityArt.local_meshes(model))
	if source.size.x<.01 or source.size.y<.01 or source.size.z<.01:
		model.free()
		return null
	var fit := dims/source.size
	model.name="Original483_Residential_%d_%d"%[floors,int(at.x)]
	model.scale=fit
	model.position=at-Vector3(source.get_center().x,source.position.y,source.get_center().z)*fit
	model.set_meta("original_049_residential",true)
	model.set_meta("original_049_address",address)
	model.set_meta("original_049_storeys",floors)
	var world_bounds:=AABB(at-Vector3(dims.x*.5,0,dims.z*.5),dims)
	model.set_meta("original_049_bounds",world_bounds)
	# Change only the paint on the original cream facade, preserving its
	# original albedo/normal/roughness textures and all mesh/UV data.
	var finishes: Array[Color]=[Color("c9b7a8"),Color("a9b9af"),Color("d5b8a0"),Color("b6c5c9"),Color("c0a69b"),Color("cdbdae"),Color("b3c4b0"),Color("c7b4a4")]
	var tone: Color=finishes[(address-1 if address>0 else absi(int(at.x)))%finishes.size()]
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var material:=mesh.get_surface_override_material(i) as StandardMaterial3D
			if material!=null and material.resource_name=="cream":material.albedo_color=tone
	game.add_child(model)
	if address>0:
		for side in [-1,1]:
			var sign := Label3D.new()
			sign.name="Address_%d"%address
			sign.text=str(address)
			sign.position=Vector3(-2.42,2.622,side*3.55)
			sign.rotation.y=PI if side<0 else 0.
			sign.font_size=34
			sign.pixel_size=.006
			sign.outline_size=0
			sign.double_sided=false
			sign.shaded=true
			sign.modulate=Color("1f3535")
			# Existing labels were billboard; attached signs now follow the
			# authored plaque on both entry elevations.
			sign.visibility_range_end=44.
			model.add_child(sign)
	residential.append(model)
	return model

## Commercial models use existing shop roots/door routes, not new real estate.
## The old navigation collision remains authoritative; all furniture solid
## footprints are constrained to its old counter/shelving bounds.
func _install_commercial(game:Node3D):
	var City=preload("res://city.gd")
	for id in City.SHOPS:
		var path: String="res://assets/city_original_049/commercial_%s.glb"%id
		if not ResourceLoader.exists(path):continue
		var model:=Arch._instantiate("commercial_"+id,path)
		if not valid_geometry(model,-1,true):model.free();continue
		var old:Node3D=game.boulevard.fronts[id].get_parent()
		model.name="Original483_Commercial_"+id
		model.position=old.position
		model.rotation.y=PI
		model.set_meta("original_049_commercial",id)
		Arch._label(model,City.PLACES[id][0].to_upper(),Vector3(0,3.105,3.182),55,.005,Color("243a3d"))
		var label:=model.get_child(-1)
		label.name="FrontGlazing_StoreSign"
		var group:=Arch._group(model,"LocalLamps")
		for x in [-2.7,0,2.7]:Arch._omni(group,"CommercialPendant",Vector3(x,2.405,.55),4.1,.82)
		for x in [-3.64,3.64]:Arch._omni(group,"CommercialEntry",Vector3(x,2.60,3.26),3.2,.76)
		game.add_child(model)
		old.hide()
		commercial_shops[id]=model

## Distant skyline retains every legacy tower site, height, tint and collision.
## Identical complete authored mesh modules are spatially instanced without
## decimation; no global MultiMesh AABB spanning the entire map.
func _install_skyline(game:Node3D):
	var templates:Dictionary={}
	for h in range(3,9):
		var path:="res://assets/city_original_049/skyline_%d.glb"%h
		if not ResourceLoader.exists(path):
			for t in templates.values():t.free()
			return
		var n:=Arch._instantiate("skyline_%d"%h,path)
		if not valid_geometry(n,-1,true):
			n.free()
			for t in templates.values():t.free()
			return
		templates[h]=n
	var rows:Dictionary={}
	for row in game.landscape.tower_anchors:
		var p:Vector3=row.position
		var tile:=Vector2i(floori(p.x/32.),floori(p.z/32.))
		var key:Array=[row.floors,tile]
		if not rows.has(key):rows[key]=[]
		rows[key].append(row)
	var parent:=Node3D.new()
	parent.name="Original483_Skyline"
	game.add_child(parent)
	for h in templates:
		var n:Node3D=templates[h]
		n.name="SkylineMaterialSource_%d"%h
		parent.add_child(n)
		n.hide()
		skyline_templates.append(n)
	for key in rows:
		var n:Node3D=templates[key[0]]
		var entries:Array=rows[key]
		for source in n.find_children("*","MeshInstance3D",true,false):
			if source.mesh==null or source.mesh.get_surface_count()!=1:continue
			var mat:StandardMaterial3D=source.get_surface_override_material(0) as StandardMaterial3D
			if mat==null:mat=source.mesh.surface_get_material(0) as StandardMaterial3D
			if mat==null:continue
			var tinted:=mat.resource_name=="cream"
			if tinted:mat.vertex_color_use_as_albedo=true
			var multi:=MultiMesh.new()
			multi.transform_format=MultiMesh.TRANSFORM_3D
			multi.use_colors=tinted
			multi.mesh=source.mesh
			multi.instance_count=entries.size()
			for i in entries.size():
				var row:Dictionary=entries[i]
				var t:Transform3D=Transform3D(Basis.IDENTITY,row.position)*source.transform
				multi.set_instance_transform(i,t)
				if tinted:multi.set_instance_color(i,Color.WHITE.lerp(row.tint,.48))
			var node:=MultiMeshInstance3D.new()
			node.name="Skyline_%d_%s"%[key[0],source.name]
			node.multimesh=multi
			node.material_override=mat
			# The source procedural distant skyline never cast world shadows.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("original_049_skyline",true)
			node.set_meta("original_049_tower_count",entries.size())
			node.set_meta("original_049_tower_anchors",PackedVector3Array(entries.map(func(row):return row.position)))
			node.set_meta("original_049_mesh_transform",source.transform)
			if source.has_meta("lod_detail"):node.set_meta("lod_detail",source.get_meta("lod_detail"))
			parent.add_child(node,true)
			skyline_batches.append(node)
	skyline_count=game.landscape.tower_anchors.size()
	if skyline_lod.requested():
		if skyline_lod.build(parent,game.landscape.tower_anchors,skyline_batches):
			skyline_templates.append_array(skyline_lod.templates)
			skyline_lod.update(game.camera.global_position)
			print("SKYLINE_OPT far_cells=",skyline_lod.cells.size()," far_batches=",skyline_lod.far_batches.size()," far_triangles=",skyline_lod.far_triangles)
		else:push_warning("Skyline LOD preflight rejected, retaining complete near geometry")
	for old in game.landscape.tower_legacy:old.hide()

## Exact generation-483 street fixtures and adapted road strips. The
## four existing transit stop anchors and routes remain authoritative.
func _street_module(game:Node3D,id:String,at:Vector3,angle:=0.0)->Node3D:
	var path:="res://assets/city_original_049/street_%s.glb"%id
	if not ResourceLoader.exists(path):return null
	var n:=Arch._instantiate("street_"+id,path)
	if not valid_geometry(n,-1,true):n.free();return null
	n.name="Original483_Street_"+id
	n.position=at
	n.rotation.y=angle
	n.set_meta("original_049_street_module",id)
	game.add_child(n,true)
	street_modules.append(n)
	return n

func _discard_street_modules():
	for n in street_modules:
		if is_instance_valid(n):n.free()
	street_modules.clear()

func _install_street_extensions(game:Node3D):
	for id in ["lamp","shelter","sign","bench","outerroad","outerpaving"]:
		if not ResourceLoader.exists("res://assets/city_original_049/street_%s.glb"%id):return
	for side in [-1,1]:
		if _street_module(game,"outerroad",Vector3(side*75.25,0,0))==null:_discard_street_modules();return
		if _street_module(game,"outerpaving",Vector3(side*25.25,0,0))==null:_discard_street_modules();return
		# Existing distant pole anchors, exact original lamp shape.
		for z in [5.9,11.45]:
			var light:=_street_module(game,"lamp",Vector3(side*28,-.15,z),0. if side<0 else PI)
			if light==null:_discard_street_modules();return
			var group:=Arch._group(light,"LocalLamps")
			Arch._omni(group,"StreetLantern",Vector3(.55,3.2,0),7.25,1.05)
	for x in [-5.,5.]:
		var light:=_street_module(game,"lamp",Vector3(x,-.15,5.75),0. if x<0 else PI)
		if light==null:_discard_street_modules();return
		var group:=Arch._group(light,"LocalLamps")
		Arch._omni(group,"StreetLantern",Vector3(.55,3.2,0),7.25,1.05)
	# South-side shelter mirrors the existing original east_exit geometry.
	var shelter:=_street_module(game,"shelter",Vector3(-10.0,0,13.20))
	if shelter==null:_discard_street_modules();return
	Arch._label(shelter,"ОСТАНОВКА  ·  07",Vector3(0,2.57,.48),35,.0037,Color("eef1dc"))
	# Keep both north-side alighting paths unobstructed: the source sign is
	# used there; full shelters use the larger south sidewalk.
	for at in [Vector3(-10,0,11.70),Vector3(-10,0,5.8),Vector3(10,0,5.8)]:
		var sign:=_street_module(game,"sign",at)
		if sign==null:_discard_street_modules();return
		Arch._label(sign,"07",Vector3(0,2.32,.07),36,.0045,Color("eef1dc"))
	# Full original park bench fitted to the old seat dimensions/rotation.
	for row in game.city_benches:
		var b:=_street_module(game,"bench",row[0],row[1])
		if b==null:_discard_street_modules();return
		var bounds:=CityArt.bounds(CityArt.local_meshes(b))
		if minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<=.001:_discard_street_modules();return
		var fit:=Vector3(2.25,1.15,.78)/bounds.size
		b.scale=fit
		b.position.y-=bounds.position.y*fit.y
	# New solid surfaces only; the old stop anchor itself remains open.
	for x in [-11.67,-8.32]:
		for z in [12.86,13.75]:
			game.roads.block_bounds(AABB(Vector3(x-.06,.20,z-.06),Vector3(.12,2.49,.12)))
	game.roads.block_bounds(AABB(Vector3(-11.66,.34,13.72),Vector3(3.35,2.25,.06)))
	game.roads.block_bounds(AABB(Vector3(-10.61,.20,13.16),Vector3(1.22,.98,.46)))
	for n in game.get_children():
		if n.has_meta("original_049_road_base") or n.has_meta("original_049_old_lamp") or n.has_meta("original_049_old_stop"):
			n.hide()
	for old in game.landscape.outer_road_legacy:old.hide()
	extended_street_ready=true

## The tree files are modular rebuilds of three exact original street
## trees, with the same seeds, geometry and materials. Positions come only
## from the existing world, never from a new landscape.
func install_trees(game:Node3D,anchors:Array) -> bool:
	var scenes:Array[PackedScene]=[]
	for i in 3:
		var path:="res://assets/city_original_049/tree_%d.glb"%i
		if not ResourceLoader.exists(path):return false
		var scene:=load(path) as PackedScene
		if scene==null:return false
		scenes.append(scene)
	var added:Array[Node3D]=[]
	for i in anchors.size():
		var at:Vector3=anchors[i]
		var tree:=scenes[posmod(roundi(at.x*7+at.z*3),3)].instantiate() as Node3D
		if tree==null:
			for n in added:n.free()
			return false
		tree.name="Original483_Tree"
		tree.set_meta("original_049_tree",true)
		tree.set_meta("original_049_tree_anchor",at)
		tree.position=at
		tree.rotation.y=posmod(roundi(at.x*11-at.z*15),360)*PI/180.
		var height_factor:=1.12 if at.z<-8 else 1.0
		tree.scale=Vector3.ONE*height_factor
		for mesh in tree.find_children("*","MeshInstance3D",true,false):
			if str(mesh.name).begins_with("DetailFine"):
				mesh.set_meta("lod_detail",2)
				var detail:int=main_quality(game.graphics_settings.values).detail
				mesh.visible=detail>=2
			# Lilac garden identity is retained with the same leaf mesh,
			# rather than substituting the former cone clusters.
			if is_equal_approx(at.z,-37.8):
				for j in mesh.mesh.get_surface_count():
					var base:=mesh.mesh.surface_get_material(j) as StandardMaterial3D
					if base!=null and base.resource_name.begins_with("foliage_"):
						var tint:=base.duplicate() as StandardMaterial3D
						tint.albedo_color=tint.albedo_color.lerp(Color("a794b9"),.42)
						mesh.set_surface_override_material(j,tint)
		game.add_child(tree,true)
		added.append(tree)
	street_trees.append_array(added)
	return true

# Exact authored source anchors from tools/make_benchmark_architecture_481.py
# (the generation-483 street builder reuses it). Transform all vertices of
# each corresponding prop equally; no shape decimation or texture changes.
const TREE_SOURCE := [Vector2(-13.7,11.86),Vector2(-7.5,11.71),Vector2(7.62,11.63),Vector2(14.53,11.51),Vector2(-16.14,.15),Vector2(16.47,.47)]
const TREE_TARGET := [Vector2(-9,5),Vector2(-3,5),Vector2(3,5),Vector2(9,5),Vector2(-12,5),Vector2(12,5)]
const LAMP_SOURCE := [Vector2(-12.2,1.03),Vector2(9.82,1.03),Vector2(-15.3,10.33),Vector2(14.8,10.48)]
const LAMP_TARGET := [Vector2(-10.8,5.75),Vector2(10.8,5.75),Vector2(-11,11.45),Vector2(11,11.45)]
const BENCH_SOURCE := [Vector2(-11.4,10.48),Vector2(11.8,10.48),Vector2(-15.3,1.03)]
const BENCH_TARGET := [Vector2(-14.0,13.47),Vector2(11.8,13.47),Vector2(0,4.0)]

static func _translation(p:Vector3, source:Vector2,target:Vector2)->Vector3:
	return Vector3(target.x-source.x,0,target.y-source.y)

static func _prop_shift(p: Vector3) -> Vector3:
	# Shelter, signage and the shelter bench belong to one authored module.
	if Vector2(p.x,p.z).distance_to(Vector2(9.78,11.34))<.36:
		return Vector3(.22,0,.36)
	if p.x>5.10 and p.x<10.08 and p.z>10.48 and p.z<12.0:
		return Vector3(2.76,0,2.0)
	var q:=Vector2(p.x,p.z)
	if q.distance_to(Vector2(-10.37,10.71))<.40:return Vector3(-2.88,0,2.99)
	for i in BENCH_SOURCE.size():
		if q.distance_to(BENCH_SOURCE[i])<.85:
			var shift:=_translation(p,BENCH_SOURCE[i],BENCH_TARGET[i])
			if i==2: shift.y=.08
			return shift
	for i in LAMP_SOURCE.size():
		var source:Vector2=LAMP_SOURCE[i]
		if q.distance_to(source)<1.0:
			return _translation(p,source,LAMP_TARGET[i])
	return Vector3(0,0,2.99)

static func _street_vertex(name:String,p:Vector3)->Vector3:
	if name=="Geometry_grass": return p+Vector3(0,-.22,2.99)
	if name=="Geometry_asphalt": return Vector3(p.x,p.y+.012,8.8+(p.z-5.81)*(4.5/7.76))
	if name=="Geometry_roadpaint":
		var x:=p.x+.4 if absf(p.z-5.56)>.14 else p.x
		return Vector3(x,p.y+.012,8.8+(p.z-5.81)*(4.5/7.76))
	if name in ["Geometry_concrete","Geometry_stone","DetailNear_concrete"]:
		# Move the two authored sidewalk/curb strips, retaining tile size.
		return p+Vector3(0,-.075,6.25-1.77 if p.z<5.8 else 11.25-9.46)
	if name.begins_with("Geometry_bark") or name.begins_with("TreeLeaves") or name.begins_with("DetailFine_foliage") or name=="Geometry_soil":
		var best:=0
		var distance:=INF
		var q:=Vector2(p.x,p.z)
		for i in TREE_SOURCE.size():
			var d:=q.distance_squared_to(TREE_SOURCE[i])
			if d<distance:distance=d;best=i
		return p+_translation(p,TREE_SOURCE[best],TREE_TARGET[best])
	if name.begins_with("ShrubLeaves"):
		var source := [-17.68,-15.93,-14.33,14.79,16.43,18.69]
		var target := [Vector2(-8.5,5.65),Vector2(-3.5,5.65),Vector2(-14.33,15.57),Vector2(3.5,5.65),Vector2(8.5,5.65),Vector2(18.69,15.57)]
		var nearest:=0
		for i in range(1,source.size()):
			if absf(p.x-source[i])<absf(p.x-source[nearest]):nearest=i
		return p+_translation(p,Vector2(source[nearest],12.58),target[nearest])
	return p+_prop_shift(p)

# Leaves from adjacent shrubs overlap in XZ; classify entire connected
# components, never individual triangle vertices at a spatial boundary.
static func _component_root(parents:PackedInt32Array,index:int)->int:
	while parents[index]!=index: index=parents[index]
	return index

static func _remap_shrubs(v:PackedVector3Array,idx:PackedInt32Array,name:String)->PackedVector3Array:
	var parents:=PackedInt32Array();parents.resize(v.size())
	for i in parents.size():parents[i]=i
	for j in range(0,idx.size(),3):
		var a:=_component_root(parents,idx[j])
		for k in [idx[j+1],idx[j+2]]:
			var b:=_component_root(parents,k)
			if a!=b:parents[b]=a
	var sums:Dictionary={}
	var counts:Dictionary={}
	for i in v.size():
		var r:=_component_root(parents,i)
		parents[i]=r
		sums[r]=sums.get(r,Vector3.ZERO)+v[i]
		counts[r]=int(counts.get(r,0))+1
	var shifts:Dictionary={}
	for r in sums:
		var center:Vector3=sums[r]/float(counts[r])
		shifts[r]=_street_vertex(name,center)-center
	var result:=v.duplicate()
	for i in result.size():result[i]+=shifts[parents[i]]
	return result

static func _remap_street_mesh(instance:MeshInstance3D)->bool:
	var original:=instance.mesh as ArrayMesh
	if original==null:return false
	var transformed:=ArrayMesh.new()
	var overrides:Array[Material]=[]
	for i in original.get_surface_count():
		var a:=original.surface_get_arrays(i)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var name:=String(instance.name)
		var positions:=v.duplicate()
		# Check all prop triangles receive same translation; no triangle stretches
		# when a source material happens to combine neighbouring objects.
		if name.begins_with("ShrubLeaves"): positions=_remap_shrubs(v,idx,name)
		else:
			for k in v.size():positions[k]=_street_vertex(name,v[k])
		if name not in ["Geometry_asphalt","Geometry_roadpaint"]:
			for j in range(0,idx.size(),3):
				var d0:=positions[idx[j]]-v[idx[j]]
				var d1:=positions[idx[j+1]]-v[idx[j+1]]
				var d2:=positions[idx[j+2]]-v[idx[j+2]]
				if not d0.is_equal_approx(d1) or not d0.is_equal_approx(d2):
					push_warning("Original street partition crosses a triangle: "+name)
					return false
		a[Mesh.ARRAY_VERTEX]=positions
		transformed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		transformed.surface_set_material(i,original.surface_get_material(i))
		overrides.append(instance.get_surface_override_material(i))
	instance.mesh=transformed
	for i in overrides.size():instance.set_surface_override_material(i,overrides[i])
	return true

# Exact physical footprints of the additional original props. Keep old
# game path/cell semantics; add only new solid obstacles where the source
# audit found open cells. Shelter is behind the existing east_exit anchor
# (10,12.5) so its front is still accessible.
func _register_nav_obstacles(game:Node3D):
	var r = game.roads
	# Four slender shelter posts and the rear glass panel.
	for x in [8.31,11.66]:
		for z in [12.86,13.75]:
			r.block_bounds(AABB(Vector3(x-.06,.2,z-.06),Vector3(.12,2.49,.12)))
	r.block_bounds(AABB(Vector3(8.32,.34,13.72),Vector3(3.35,2.25,.06)))
	r.block_bounds(AABB(Vector3(9.37,.20,13.16),Vector3(1.22,.98,.46)))
	# Cafe's two original patio tables and chairs, at their fitted positions.
	for x in [-8.2776,-3.9195]:
		r.block_bounds(AABB(Vector3(x-.39,.01,2.4016-.39),Vector3(.78,.85,.78)))
		for side in [-1,1]:
			var c:float=x+side*.73*.73
			r.block_bounds(AABB(Vector3(c-.18,.01,2.4016-.17),Vector3(.36,.91,.34)))
	# Four exact original interior table positions and their chairs;
	# retain Life.SPOTS and allow the existing nearest() approach resolver.
	for local in [Vector2(3.30,-2.2),Vector2(3.25,.17),Vector2(3.42,2.19),Vector2(-3.15,2.18)]:
		var world:Vector3=cafe.to_global(Vector3(local.x,0,local.y))
		r.block_bounds(AABB(world+Vector3(-.388,.22,-.388),Vector3(.776,.85,.776)))
		for side in [-1,1]:
			var chair:=world+Vector3(side*.73*.73,.22,0)
			r.block_bounds(AABB(chair+Vector3(-.18,0,-.17),Vector3(.36,.91,.34)))
	# Original benches and bins on the south sidewalk.
	for x in [-14.0,11.8]:
		r.block_bounds(AABB(Vector3(x-.61,.2,13.47-.24),Vector3(1.22,.96,.48)))
	for x in [-13.25,10.51]:
		r.block_bounds(AABB(Vector3(x-.19,.2,13.7-.19),Vector3(.38,.54,.38)))

func cafe_cutaway(cut:bool):
	if not is_instance_valid(cafe):return
	if cafe.has_meta("original_049_cutaway") and bool(cafe.get_meta("original_049_cutaway"))==cut:return
	cafe.set_meta("original_049_cutaway",cut)
	Arch.set_cafe_cutaway(cafe,cut)

func commercial_cutaway(id:String,cut:bool):
	var model:Node3D=commercial_shops.get(id,null)
	if not is_instance_valid(model):return
	if model.has_meta("original_049_cutaway") and bool(model.get_meta("original_049_cutaway"))==cut:return
	model.set_meta("original_049_cutaway",cut)
	Arch.set_cafe_cutaway(model,cut)

static func profile_index(mode: String) -> int:
	return maxi(0,["minimum","low","medium","high","ultra","extreme"].find(mode))

static func main_quality(values:Dictionary) -> Dictionary:
	var textures:=clampi(int(values.get("textures",1)),0,3)
	var detail:=2 if int(values.get("decor",43))==0 else (1 if int(values.get("decor",43))==43 else 0)
	return {"textures":[512,1024,2048,4096][textures],"texture_tier":[0,1,3,4][textures],"detail":detail,"lights":[0,4,8][clampi(int(values.get("lighting",1)),0,2)]}

func _asphalt_nodes()->Array:
	var result:Array=[]
	for root in [setting]+street_modules:
		result.append_array(root.find_children("*asphalt*","MeshInstance3D",true,false))
	return result

## Stable static references; the installation builds the cache only after
## material sharing and after every original source has been attached.
func rebuild_window_cache(roots:Array) -> void:
	window_materials.clear()
	cached_window_night=INF
	var seen:Dictionary={}
	for stage in roots:
		if not is_instance_valid(stage):continue
		for mi in stage.find_children("*lightglass*","MeshInstance3D",true,false):
			if mi.mesh==null:continue
			var material:=mi.get_surface_override_material(0) as StandardMaterial3D
			if material==null or seen.has(material.get_instance_id()):continue
			seen[material.get_instance_id()]=true
			window_materials.append(material)

func update_window_cache(night:float) -> int:
	if night==cached_window_night:return 0
	cached_window_night=night
	for m in window_materials:
		Arch.tint_window_material(m,night)
	return window_materials.size()

func residential_visibility_changed():
	lighting_dirty=true

func update(game: Node3D,minute: int,place: String,night: float):
	if not active or not is_instance_valid(setting):return
	skyline_lod.update(game.camera.global_position)
	var mode: String=game.graphics_settings.mode
	var tier:=profile_index(mode)
	var values:Dictionary=game.graphics_settings.values
	# Only these three settings affect the original-world presentation.
	# FPS/MSAA/shadow distance and other fields are owned by main.gd or
	# district.gd; refreshing all architecture materials is redundant.
	var signature:=Vector3i(int(values.get("textures",1)),int(values.get("decor",43)),int(values.get("lighting",1)))
	var focus:Vector3=game.camera.global_position
	var changed:=signature!=previous_settings or minute!=previous_minute or place!=previous_place
	var moved:=focus.distance_squared_to(last_lighting_focus)>6.25
	if not changed and ((not moved and not lighting_dirty) or (night<=.06 and place!="cafe" and not commercial_shops.has(place))):return
	var q:=main_quality(values)
	if not changed:
		_select_lights(focus,place,night,int(q.lights),game)
		return
	previous_minute=minute
	previous_settings=signature
	previous_profile=tier
	var geometry_quality:=Vector2i(int(q.textures),int(q.detail))
	if geometry_quality!=previous_geometry_quality:
		previous_geometry_quality=geometry_quality
		quality_refreshes_0494+=1
		var texture_tier:int=q.texture_tier
		Arch.begin_optimizer_quality_batch()
		landscape_art.refresh_refined_materials(q)
		for root in [house,cafe,setting]+residential+landscape_art.buildings+landscape_art.fixtures+commercial_shops.values()+skyline_templates+street_modules:
			Arch.set_material_quality(root,texture_tier,int(q.textures))
			for n in root.find_children("*","GeometryInstance3D",true,false):
				if n.has_meta("lod_detail"): n.visible=int(q.detail)>=int(n.get_meta("lod_detail"))
		skyline_lod.apply_detail(int(q.detail))
		for batch in skyline_batches:
			if batch.has_meta("lod_detail"):batch.visible=int(q.detail)>=int(batch.get_meta("lod_detail"))
		for root in street_trees:
			for n in root.find_children("*","GeometryInstance3D",true,false):
				if n.has_meta("lod_detail"):n.visible=int(q.detail)>=int(n.get_meta("lod_detail"))
		for n in _asphalt_nodes():
			var m:=n.get_surface_override_material(0) as StandardMaterial3D
			if m==null:continue
			var tex:=int(q.textures)
			var color_path:="res://benchmark/ground/color_%d.jpg"%tex
			var norm_path:="res://benchmark/ground/normal_%d.jpg"%mini(tex,2048)
			m.albedo_texture=load(color_path) if ResourceLoader.exists(color_path) else null
			m.normal_enabled=int(q.detail)>0 and ResourceLoader.exists(norm_path)
			m.normal_texture=load(norm_path) if m.normal_enabled else null
			m.normal_scale=.37
			m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		optimizer_quality_batch_stats=Arch.end_optimizer_quality_batch()
	# Preserve interior interactions and old shell visibility until the full
	# original interiors are fitted to their existing anchors.
	if place!=previous_place:
		previous_place=place
		cafe_cutaway(place=="cafe")
		for id in commercial_shops:commercial_cutaway(id,place==id)
		for node in legacy_shells:
			if is_instance_valid(node): node.visible=String(node.get_meta("original_street_shell"))=="home" and place=="home"
	update_window_cache(night)
	_select_lights(focus,place,night,int(q.lights),game)

func _select_lights(focus:Vector3,place:String,night:float,budget:int,game:Node3D):
	last_lighting_focus=focus
	lighting_dirty=false
	var candidates:Array[Light3D]=[]
	var inside:Node3D=cafe if place=="cafe" else commercial_shops.get(place,null)
	for light in lamps:
		if not is_instance_valid(light):continue
		var parent:=light.get_parent() as Node3D
		if (night>.06 or (inside!=null and inside.is_ancestor_of(light))) and parent!=null and parent.is_visible_in_tree():
			candidates.append(light)
	# For a visible indoor cafe always rank its fixtures first. Otherwise
	# choose the closest original sources to the active camera using the
	# same real preset budget, not all 56 additional residential lamps.
	candidates.sort_custom(func(a,b):
		if inside!=null and inside.is_ancestor_of(a)!=inside.is_ancestor_of(b):return inside.is_ancestor_of(a)
		return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	var selected:Dictionary={}
	# When examining a commercial frontage at night, reserve at most half
	# the unchanged overall budget for the nearest *visible* interior
	# fixtures within the camera's forward view. Otherwise tinted glass
	# revealed an unlit interior while every nearby sconce took a slot.
	if inside==null and night>.06 and budget>=4:
		var subject:Vector3=focus-game.camera.global_transform.basis.z*8.
		var stores:Array=[]
		for model in commercial_shops.values():
			if model.global_position.distance_squared_to(subject)<144. and game.camera.is_position_in_frustum(model.global_position+Vector3(0,1.6,0)):
				stores.append(model)
		stores.sort_custom(func(a,b):return a.global_position.distance_squared_to(subject)<b.global_position.distance_squared_to(subject))
		for model in stores.slice(0,budget/2):
			var best:Light3D=null
			var distance:=INF
			for light in candidates:
				if model.is_ancestor_of(light) and str(light.name).begins_with("CommercialPendant"):
					var d:=light.global_position.distance_squared_to(subject)
					if d<distance:best=light;distance=d
			if best!=null:selected[best]=true
	for light in candidates:
		if selected.size()>=budget:break
		selected[light]=true
	for light in lamps:
		if not is_instance_valid(light):continue
		var visible_now:=selected.has(light)
		if light.visible!=visible_now: light.visible=visible_now
		if light.shadow_enabled: light.shadow_enabled=false
	for light in game.district.lamps:
		if light.visible:light.hide()

static func original_vehicle(parent:Node3D,bus:bool,taxi:bool,color:Color) -> bool:
	var model:=Cars.build_bus() if bus else Cars.build_taxi(taxi,color)
	if model==null:return false
	var pieces:=CityArt.local_meshes(model)
	if pieces.is_empty():model.free();return false
	var bounds:=CityArt.bounds(pieces)
	if minf(bounds.size.x,bounds.size.z)<.01:model.free();return false
	# Keep the professional vehicle proportions. Limit actual exterior
	# width to the existing 2.15m lane separation; let the existing traffic
	# safety-gap multiplier reflect the original coach length (no fake
	# miniature bus stretched to fit the old primitive).
	var width:=2.03 if bus else 1.85
	var uniform:=minf(1.0,width/bounds.size.x)
	var vehicle_length:=bounds.size.z*uniform
	parent.scale.x=vehicle_length/3.2
	var b:=Basis(Vector3.UP,PI*.5).scaled_local(Vector3(uniform,uniform,uniform/parent.scale.x))
	var source_origin:=Vector3(bounds.get_center().x,0,bounds.get_center().z)
	model.name="Original483_"+("Bus" if bus else ("Taxi" if taxi else "Sedan"))
	model.transform=Transform3D(b,-(b*source_origin))
	for child in parent.get_children():
		if child is MeshInstance3D: child.hide()
	parent.add_child(model)
	parent.set_meta("original_483_vehicle",model)
	parent.set_meta("original_483_last_x",0.0)
	parent.set_meta("original_483_scale",uniform)
	parent.set_meta("original_483_length",vehicle_length)
	parent.set_meta("original_483_width",bounds.size.x*uniform)
	parent.set_meta("original_483_travel",0.0)
	return true

static func taxi_stop(parent:Node3D):
	# Visual door dwell begins only at real authoritative taxi pickup/drop.
	# The existing queue, destination, cost and rider state are unchanged.
	if is_instance_valid(parent) and parent.has_meta("original_483_vehicle") and parent.has_meta("taxi"):
		parent.set_meta("original_483_taxi_dwell_until",Time.get_ticks_msec()+1000)

static func taxi_dwell(parent:Node3D)->bool:
	return parent.has_meta("original_483_taxi_dwell_until") and Time.get_ticks_msec()<int(parent.get_meta("original_483_taxi_dwell_until"))

static func tick_vehicle(parent:Node3D,dt:float,minute:int):
	if not parent.has_meta("original_483_vehicle"):return
	var model = parent.get_meta("original_483_vehicle")
	if not is_instance_valid(model): return
	var last:Vector3=parent.get_meta("original_483_last_pos",parent.position)
	var movement:=parent.position.distance_to(last)
	parent.set_meta("original_483_last_pos",parent.position)
	var t:float=parent.get_meta("original_483_animation_time",0.0)
	if movement>.001 and movement<5.0:t+=dt
	parent.set_meta("original_483_animation_time",t)
	# The lab pose resets all doors and steering before the real-world
	# dwell and turning code below overwrites them. Update the identical
	# live optics independently and apply each final transform once.
	_update_vehicle_optics(model,minute>1100 or minute<380)
	var distance:float=parent.get_meta("original_483_travel",0.0)
	if movement>.001 and movement<5.0:distance+=movement
	parent.set_meta("original_483_travel",distance)
	var size:float=parent.get_meta("original_483_scale",1.0)
	for wheel in model.get_meta("wheels",[]):
		wheel.rotation.x=fposmod(distance/maxf(.01,float(wheel.get_meta("radius",.42))*size),TAU)
	var wait:float=parent.get_meta("wait",0.0)
	if model.get_meta("vehicle_type","")=="bus":
		# Existing dwell state governs the doors; no independent transport clock.
		var opening:=smoothstep(0.0,.6,wait)*smoothstep(0.0,.6,maxf(0.0,3.0-wait))
		for door in model.get_meta("doors",[]):
			door[0].position=door[1]+Vector3(.10*opening,0,float(door[2])*opening)
	else:
		var opening:=0.0
		if taxi_dwell(parent):
			var remaining:float=float(int(parent.get_meta("original_483_taxi_dwell_until"))-Time.get_ticks_msec())/1000.0
			opening=smoothstep(0.0,.28,remaining)*smoothstep(0.0,.28,1.0-remaining)
		var doors:Array=model.get_meta("doors",[])
		for i in doors.size():
			var door:Array=doors[i]
			door[0].rotation.y=float(door[1]) * (opening if doors.size()==4 and i==2 else 0.0)
	for axle in model.get_meta("front_axles",[]):
		axle.rotation.y=0.21 if parent.has_meta("turn") else 0.0

# Exactly the optics of Vehicles481/482.pose for moving=false, doors=false.
# Traffic owns movement and doors; the showroom pose remains untouched.
static func _update_vehicle_optics(model:Node3D,night:bool)->void:
	if night!=bool(model.get_meta("night",false)):
		model.set_meta("night",night)
		for item:Array in model.get_meta("lenses",[]):
			item[0].emission_energy_multiplier=float(item[1]) if night else 0.03
		for lamp:Light3D in model.get_meta("night_lights",[]):
			lamp.visible=night
	if model.has_meta("indicators"):
		if float(model.get_meta("last_signal",0.0))!=0.0:
			model.set_meta("last_signal",0.0)
			for lamp:Array in model.get_meta("indicators",[]):
				lamp[0].emission_energy_multiplier=1.55 if float(lamp[1])==0.0 else 0.18
		var brake_energy:=0.47 if night else 0.21
		if not is_equal_approx(brake_energy,float(model.get_meta("brake_energy",0.21))):
			model.set_meta("brake_energy",brake_energy)
			for lamp:StandardMaterial3D in model.get_meta("brakes",[]):
				lamp.emission_energy_multiplier=brake_energy
