extends RefCounted
## Presentation only. Every old indexed AABB is retained. Old visual
## batches are hidden only after both replacement sources passed preflight.
const Arch=preload("res://benchmark/architecture_483.gd")
const CityArt=preload("res://city_art_049.gd")
const ASSETS="res://assets/city_original_049/"
const CELL=18.
var buildings:Array[Node3D]=[]
var fixtures:Array[Node3D]=[]
var garden:Node3D
var forest:Node3D
var trail:Node3D
var named:Node3D
var counts:Dictionary={}
var pine_materials:Dictionary={}
var surface_finishes:Dictionary={}
var planter_roots:Array[Node3D]=[]
var retired_visual_batches:=0
var retired_visual_instances:=0
const GardenArt=preload("res://original_garden_049.gd")
func valid(model:Node3D)->bool:
	var parts:=CityArt.local_meshes(model)
	if parts.is_empty():return false
	var bounds:=CityArt.bounds(parts)
	if minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<.01:return false
	for piece in parts:
		var mesh:Mesh=piece[0]
		if mesh.get_surface_count()!=1 or mesh.surface_get_array_index_len(0)<=0 or not mesh.surface_get_material(0) is StandardMaterial3D:return false
	return true
func module(key:String,parent:Node3D,at:Vector3,size:Vector3,rotation_y:=0.)->Node3D:
	var path:String=ASSETS+String(key)+".glb"
	if not ResourceLoader.exists(path):return null
	var model:=Arch._instantiate(key,path)
	if not valid(model):model.free();return null
	var bounds:=CityArt.bounds(CityArt.local_meshes(model))
	var scale3:=size/bounds.size
	var basis:=Basis(Vector3.UP,rotation_y).scaled_local(scale3)
	model.transform=Transform3D(basis,at-basis*Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z))
	model.set_meta("original_049_landscape_asset",key)
	model.set_meta("original_049_anchor",at)
	parent.add_child(model,true)
	buildings.append(model)
	return model
func group(parent:Node3D,title:String)->Node3D:
	var n:=Node3D.new();n.name=title;parent.add_child(n,true);return n
func _retire_replaced_batches(landscape, table:Dictionary, key:String)->void:
	var kept:Array=[]
	for batch in table.get(key,[]):
		batch.hide()
		landscape.blocks.erase(batch)
		# flush() has already indexed the original collision/inspection
		# bounds. Only dedicated visual batches, after verified replacement,
		# are eligible for release. Keep unexpected nodes for safe fallback.
		if not batch is MultiMeshInstance3D or batch.get_parent()!=landscape.game or batch.get_child_count()!=0 or landscape.houses.has(batch):
			kept.append(batch)
			continue
		retired_visual_batches+=1
		if batch.multimesh!=null:retired_visual_instances+=batch.multimesh.instance_count
		batch.queue_free()
	table[key]=kept
func retire(landscape,keys:Array):
	for key in keys:
		_retire_replaced_batches(landscape,landscape.refinement_legacy,key)
func pine(root:Node3D,anchors:Array,always_near:bool)->bool:
	var models:Array[Node3D]=[]
	var source_parts:Array=[]
	var source_bounds:Array[AABB]=[]
	for key in ["pine_near_049","pine_far_049"]:
		var path:String=ASSETS+String(key)+".glb"
		if not ResourceLoader.exists(path):
			for old in models:old.free()
			return false
		var model:=Arch._instantiate(key,path)
		if not valid(model):
			model.free()
			for old in models:old.free()
			return false
		models.append(model)
		var parts:=CityArt.local_meshes(model)
		source_parts.append(parts)
		source_bounds.append(CityArt.bounds(parts))
	var tiles:Dictionary={}
	for row in anchors:
		var pos:Vector3=row.position
		var tile:=Vector2i(floori(pos.x/CELL),floori(pos.z/CELL))
		if not tiles.has(tile):tiles[tile]=[]
		tiles[tile].append(row)
	for tile in tiles:
		var rows:Array=tiles[tile]
		var center:=Vector3((tile.x+.5)*CELL,0,(tile.y+.5)*CELL)
		for row in rows:center.y+=float(row.position.y)/rows.size()
		var cell:=group(root,"PineCell")
		cell.position=center
		var union:=AABB()
		var first:=true
		for row in rows:
			var p:Vector3=row.position-center
			var w:float=float(row.width)*.5
			var box:=AABB(p-Vector3(w,0,w),Vector3(w*2,float(row.height),w*2))
			union=box if first else union.merge(box);first=false
		# Equal custom AABB for both LOD levels ensures identical distance
		# reference and avoids a visibility gap at the hysteresis threshold.
		union=union.grow(.12)
		for level in (1 if always_near else 2):
			var parts:Array=source_parts[level]
			var src:AABB=source_bounds[level]
			var radius_x:=maxf(absf(src.position.x),absf(src.end.x))
			var radius_z:=maxf(absf(src.position.z),absf(src.end.z))
			var placements:Array[Transform3D]=[]
			var tints:Array[Color]=[]
			for row in rows:
				# Reuse the exact same authored envelope and rotation for every
				# material surface instead of recomputing the basis four times.
				var pos:Vector3=row.position-center
				var fit:Vector3=Vector3(row.width/(2.*radius_x),row.height/src.size.y,row.width/(2.*radius_z))
				var angle:=posmod(roundi(row.position.x*11+row.position.z*13),360)*PI/180.
				angle=roundf(angle/(PI*.5))*PI*.5
				var basis:=Basis(Vector3.UP,angle).scaled_local(fit)
				placements.append(Transform3D(basis,pos-basis*Vector3(0,src.position.y,0)))
				tints.append(Color(row.tint).lerp(Color.WHITE,.78))
			for piece in parts:
				var mesh:Mesh=piece[0]
				var mat:StandardMaterial3D=mesh.surface_get_material(0)
				var foliage:=mat.resource_name.begins_with("foliage_")
				# Clone once per authored named material, shared between cells.
				var material:StandardMaterial3D=pine_materials.get(mat.resource_name)
				if material==null:
					material=mat.duplicate() as StandardMaterial3D
					if foliage:material.vertex_color_use_as_albedo=true
					# An optional render experiment only: both authored bark LODs
					# are closed outward-wound meshes. Foliage is OPEN and must
					# remain two-sided (no alpha-scissor gain hides the issue).
					if mat.resource_name=="bark" and "--pine-bark-cull-0491" in OS.get_cmdline_user_args():
						material.cull_mode=BaseMaterial3D.CULL_BACK
					pine_materials[mat.resource_name]=material
				var multi:=MultiMesh.new()
				multi.transform_format=MultiMesh.TRANSFORM_3D
				multi.use_colors=foliage
				multi.mesh=mesh
				multi.instance_count=rows.size()
				var transforms:Array[Transform3D]=[]
				for i in rows.size():
					var final:Transform3D=placements[i]*piece[1]
					multi.set_instance_transform(i,final)
					transforms.append(final)
					if foliage:multi.set_instance_color(i,tints[i])
				multi.custom_aabb=union
				var node:=MultiMeshInstance3D.new()
				node.name="Pine_%s_%s"%["near" if level==0 else "far",mat.resource_name]
				node.multimesh=multi
				node.material_override=material
				# Close source trees cast real shadows; distant trees retain
				# the old landscape shadow policy (no remote shadow pass).
				node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level==0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.set_meta("original_049_pine_lod",level)
				node.set_meta("original_049_pine_count",rows.size())
				node.set_meta("original_049_pine_transforms",transforms)
				# Always-near garden uses exact full module. Trail/forest
				# retain actual distant branch geometry with paired bounds.
				if not always_near:
					if level==0:node.visibility_range_end=24.;node.visibility_range_end_margin=3.
					else:node.visibility_range_begin=24.;node.visibility_range_begin_margin=3.
				cell.add_child(node,true)
	for model in models:model.free()
	root.set_meta("original_049_pine_instances",anchors.size())
	return true
func _fixture(key:String,parent:Node3D,at:Vector3,size:Vector3)->Node3D:
	var path:=ASSETS+key+".glb"
	if not ResourceLoader.exists(path):return null
	var model:=Arch._instantiate(key,path)
	if not valid(model):model.free();return null
	var bounds:=CityArt.bounds(CityArt.local_meshes(model))
	model.scale=size/bounds.size
	model.position=at-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*model.scale
	parent.add_child(model,true)
	return model

func install_refinements(game:Node3D):
	var l=game.landscape
	if not l.refinement_requested():return
	# Original terrain, nav and transform are unchanged. Only dedicated
	# visual batches get the existing CityChronicle authored material maps.
	for tag in l.refined_surfaces:
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("e0e1e3") if tag=="north_road" else Color.WHITE
		mat.roughness=.93 if tag=="north_road" else .86
		mat.uv1_triplanar=true
		mat.uv1_world_triplanar=true
		mat.uv1_scale=Vector3.ONE*.28 if tag=="north_road" else Vector3.ONE/3.0
		mat.normal_scale=.37 if tag=="north_road" else .75
		var count:=0
		for batch in l.refined_surfaces[tag]:
			batch.material_override=mat
			count+=batch.multimesh.instance_count
		surface_finishes[tag]=mat
		counts[tag]=count
	var lilac:=group(game,"Original483_LilacFixtures")
	var benches:Array[Node3D]=[]
	for at in l.lilac_bench_anchors:
		var bench:=_fixture("street_bench",lilac,at,Vector3(2.10,1.06,.70))
		if bench:benches.append(bench)
	if benches.size()==l.lilac_bench_anchors.size():
		_retire_replaced_batches(l,l.refined_legacy,"lilac_bench")
		fixtures.append_array(benches)
		counts.lilac_benches=benches.size()
	else:
		for bench in benches:bench.free()
	var lamps:Array[Node3D]=[]
	for at in l.lilac_lamp_anchors:
		var lamp:=_fixture("street_lamp",lilac,at,Vector3(1.12,3.35,.72))
		if not lamp:continue
		# Place the real light at the authored lantern, not in the paving.
		Arch._omni(lamp,"LilacLantern",Vector3(.55,3.20,0),7.25,1.05)
		lamp.get_child(-1).set_meta("original_049_lilac_light",true)
		lamps.append(lamp)
	if lamps.size()==l.lilac_lamp_anchors.size():
		_retire_replaced_batches(l,l.refined_legacy,"lilac_lamp")
		for bulb in l.lilac_lamp_bulbs:bulb.hide()
		fixtures.append_array(lamps)
		counts.lilac_lamps=lamps.size()
	else:
		for lamp in lamps:lamp.free()

func install_planters(game:Node3D):
	var l=game.landscape
	if not l.refinement_requested():return
	var quality:Dictionary=game.original_street_049.main_quality(game.graphics_settings.values)
	var ids:=["garden_planter_rect_049","garden_planter_round_049","garden_shrub","garden_flower"]
	var colors:=[Color("e49c52"),Color("d87792"),Color("f6ddae")]
	for area in ["north","south"]:
		var art:=GardenArt.new()
		if not art.prepare(ids,quality):continue
		var count:=0
		if area=="north":
			for at in l.north_planter_anchors:
				art.add("garden_planter_rect_049",at,Vector3(.925,.98,.327))
				var top:Vector3=at+Vector3(0,.42,0)
				for i in range(5):
					var x:float=(i-2)*.29
					art.add("garden_flower",top+Vector3(x,0,.15),Vector3.ONE*.76,float(i)*1.1,colors[i%3])
				for i in range(3):
					art.add("garden_shrub",top+Vector3((i-1)*.51,0,-.08),Vector3.ONE*.49,float(i)*1.7)
				count+=1
		else:
			for row in l.south_planter_anchors:
				var at:Vector3=row.position
				if row.kind=="rect":
					art.add("garden_planter_rect_049",at,Vector3.ONE)
					var top:=at+Vector3(0,.42,0)
					for index in range(3):
						art.add("garden_shrub",top+Vector3((index-1)*.55,0,-.25),Vector3.ONE*.88,float(index)*1.7)
					for index in range(7):
						art.add("garden_flower",top+Vector3((index-3)*.24,0,.4),Vector3.ONE*1.15,float(index)*1.1,colors[index%3])
				else:
					art.add("garden_planter_round_049",at,Vector3.ONE)
					var top:=at+Vector3(0,.53,0)
					art.add("garden_shrub",top,Vector3.ONE*1.3)
					for index in range(7):
						var angle:=float(index)*TAU/7.
						art.add("garden_flower",top+Vector3(cos(angle)*.38,0,sin(angle)*.38),Vector3.ONE*1.2,angle,colors[index%3])
				count+=1
		var parent:Node3D=game # original planter batches are never part of the house cutaway
		var root:=art.finish(parent)
		root.name="Original049_%sPlanters"%area
		root.set_meta("original_049_planter_count",count)
		planter_roots.append(root)
		_retire_replaced_batches(l,l.refined_legacy,area+"_planter")
		counts[area+"_planters"]=count

func refresh_refined_materials(quality:Dictionary):
	for root in planter_roots:GardenArt.apply_quality(root,quality)
	for tag in surface_finishes:
		var mat:StandardMaterial3D=surface_finishes[tag]
		var dir:String="res://benchmark/ground/" if tag=="north_road" else ASSETS+"paving/"
		var size:int=int(quality.textures) if tag=="north_road" else mini(int(quality.textures),2048)
		# Identical authored asphalt to the main street; genuine modular
		# paving color/normal maps use physical 3 m repeat, not checker tint.
		var color_path:=dir+"color_%d.jpg"%size
		var normal_path:=dir+"normal_%d.jpg"%mini(size,2048)
		mat.albedo_texture=load(color_path) if ResourceLoader.exists(color_path) else null
		mat.normal_enabled=int(quality.detail)>0 and ResourceLoader.exists(normal_path)
		mat.normal_texture=load(normal_path) if mat.normal_enabled else null
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if int(quality.detail)>0 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func install(game:Node3D):
	var l=game.landscape
	var lamps_root:=group(game,"Original483_NorthLamps")
	var lamp_path:=ASSETS+"street_lamp.glb"
	if ResourceLoader.exists(lamp_path):
		for at in l.north_lamp_anchors:
			var lamp:=Arch._instantiate("north_lamp",lamp_path)
			if not valid(lamp):lamp.free();break
			lamp.position=at-Vector3(0,CityArt.bounds(CityArt.local_meshes(lamp)).position.y,0)
			lamp.rotation.y=PI*.5
			Arch._omni(lamp,"StreetLantern",Vector3(.55,3.2,0),7.25,1.05)
			lamps_root.add_child(lamp,true);fixtures.append(lamp)
	if fixtures.size()==l.north_lamp_anchors.size():
		counts.north_lamps=fixtures.size();retire(l,["north_lamp_old"])
	else:
		lamps_root.free();fixtures.clear()
	named=group(game,"Original483_NamedNorth")
	var yard:=module("residential_4",named,Vector3(-23,0,-31.66),Vector3(9.6,10.15,5.50))
	var atelier:=module("atelier_049",named,Vector3(23,0,-31.66),Vector3(9.6,5.15,5.50))
	if yard and atelier:
		yard.name="Original483_Yard";atelier.name="Original483_Atelier"
		Arch._label(atelier,"НИТЬ",Vector3(0,2.79,2.28),38,.009,Color("f4e8d5"))
		for side in [-1,1]:
			Arch._omni(yard,"Entry",Vector3(side*1.8,1.99,3.77),3.65,.96)
			Arch._omni(atelier,"Entrance",Vector3(side*3.1,2.50,2.40),3.1,.9)
		retire(l,["named_building_old"])
		counts.named=2
	else:
		for n in [yard,atelier]:
			if n:buildings.erase(n)
		named.free();named=null
	garden=group(game,"Original483_SouthGarden")
	var homes:Array[Node3D]=[]
	for x in [-6.,6.]:
		var building:=module("residential_2",garden,Vector3(x,.75,69.95),Vector3(9.6,7.77,9.10),PI)
		if building:homes.append(building)
	if homes.size()==2:
		retire(l,["garden_house_stone"]);counts.garden_houses=2
	else:
		for n in homes:buildings.erase(n);n.free()
	if pine(garden,l.garden_pine_anchors,true):
		retire(l,["garden_pine_stone","garden_pine_wood"]);counts.garden_pines=l.garden_pine_anchors.size()
	trail=group(game,"Original483_TrailPines")
	if pine(trail,l.trail_pine_anchors,false):
		retire(l,["trail_pine_stone","trail_pine_wood"]);counts.trail_pines=l.trail_pine_anchors.size()
	else:trail.free();trail=null
	forest=group(game,"Original483_Forest")
	if pine(forest,l.forest_pine_anchors,false):
		retire(l,["forest_pine_stone","forest_pine_wood"]);counts.forest_pines=l.forest_pine_anchors.size()
	else:forest.free();forest=null
	install_refinements(game)
	install_planters(game)
	print("ORIGINAL_LANDSCAPE ",counts)
