extends RefCounted
const RigTrace=preload("res://npc_rig_trace.gd")
## Original workwear trim geometry in the citizen's neutral Godot coordinates.
## Existing shirt/leg/shoe surfaces supply the fabric underneath the overlay.
const OUTFITS := {
	"barista": ["work.barista.v1", "Фартук «Липа»", "ebe4d7", "273842", "313236"],
	"courier": ["work.courier.v1", "Куртка и рюкзак", "dc8635", "33444b", "efe8dc"],
	"clerk": ["work.clerk.v1", "Поло с бейджем", "278579", "4a4140", "362c29"],
	"office": ["work.office.v1", "Деловой костюм", "314967", "263344", "352b24"],
	"cleaner": ["work.cleaner.v1", "Комбинезон и перчатки", "426888", "304862", "2d3839"],
}
static var cache: Dictionary = {}
static var skins: Dictionary = {}
static var cloth_material: StandardMaterial3D
static var lab_cloth_material:StandardMaterial3D
const PoseAliases=preload("res://character_pose.gd")

static func piece(bone: String, at: Vector3, size: Vector3, color: String, twist := 0.0) -> Array:
	return [bone,at,size,Color(color),twist]

static func pieces(role: String, lod: int) -> Array:
	var p: Array = []
	match role:
		"barista":
			p = [
				piece("chest",Vector3(0,1.239,.112),Vector3(.218,.244,.029),"304952"),
				piece("spine",Vector3(0,1.083,.109),Vector3(.269,.165,.031),"304952"),
				piece("pelvis",Vector3(0,.975,.121),Vector3(.277,.141,.041),"304952"),
				piece("spine",Vector3(0,1.09,.129),Vector3(.165,.073,.019),"46646b"),
				piece("chest",Vector3(.064,1.322,.133),Vector3(.059,.025,.011),"e8d6a0"),
			]
			for side in [-1.,1.]:
				p.append(piece("chest",Vector3(side*.071,1.379,.064),Vector3(.022,.101,.044),"304952",side*.34))
		"courier":
			p = [
				piece("chest",Vector3(0,1.244,-.147),Vector3(.269,.309,.127),"263646"),
				piece("chest",Vector3(0,1.205,-.219),Vector3(.18,.133,.041),"b96a2f"),
				piece("chest",Vector3(0,1.174,-.242),Vector3(.177,.028,.008),"f1e0aa"),
			]
			for side in [-1.,1.]:
				p.append(piece("chest",Vector3(side*.10,1.285,.089),Vector3(.035,.229,.048),"263646",side*-.22))
		"clerk":
			p = [
				piece("chest",Vector3(0,1.294,.114),Vector3(.043,.126,.024),"c5e6d9"),
				piece("chest",Vector3(.083,1.293,.123),Vector3(.069,.046,.019),"fbf3dc"),
				piece("chest",Vector3(.083,1.290,.136),Vector3(.042,.009,.006),"3b8072"),
			]
			for side in [-1.,1.]:
				p.append(piece("chest",Vector3(side*.045,1.395,.058),Vector3(.068,.065,.036),"c5e6d9",side*.48))
		"office":
			p = [
				piece("chest",Vector3(0,1.282,.114),Vector3(.082,.16,.023),"dbcdbb"),
				piece("chest",Vector3(0,1.271,.134),Vector3(.030,.166,.013),"ae5b51"),
				piece("spine",Vector3(0,1.152,.109),Vector3(.026,.135,.021),"ae5b51"),
			]
			for side in [-1.,1.]:
				p.append(piece("chest",Vector3(side*.056,1.343,.089),Vector3(.047,.147,.034),"26374e",side*-.40))
		"cleaner":
			p = [
				piece("chest",Vector3(0,1.231,.113),Vector3(.218,.218,.033),"253e57"),
				piece("spine",Vector3(0,1.091,.102),Vector3(.218,.151,.039),"253e57"),
				piece("spine",Vector3(0,1.071,.128),Vector3(.248,.033,.017),"dfcc71"),
			]
			for side in [-1.,1.]:
				var suffix := "L" if side > 0 else "R"
				p.append(piece("hand."+suffix,Vector3(side*.252,.871,.033),Vector3(.069,.112,.084),"b49a56"))
				p.append(piece("shin."+suffix,Vector3(side*.103,.165,-.015),Vector3(.118,.095,.126),"293842"))
	if lod < 2:
		for side in [-1.,1.]:
			var suffix := "L" if side > 0 else "R"
			if role == "courier":
				p.append(piece("thigh."+suffix,Vector3(side*.167,.72,.01),Vector3(.059,.122,.088),"293f4c"))
			if role in ["office","clerk"]:
				p.append(piece("foot."+suffix,Vector3(side*.102,.076,.113),Vector3(.11,.036,.088),"443831"))
	return p

static func add_piece(st: SurfaceTool, row: Array, skeleton: Skeleton3D, xform: Transform3D, professional:=false):
	var index := PoseAliases.bone_index(skeleton,row[0]) if professional else skeleton.find_bone(row[0])
	if index < 0: return
	var h: Vector3 = row[2] * .5
	# Rounded corners in each horizontal ring. The beveled front/back reduce clipping and hard box silhouettes.
	var uv := [Vector2(-.76,-1),Vector2(.76,-1),Vector2(1,-.67),Vector2(1,.67),Vector2(.76,1),Vector2(-.76,1),Vector2(-1,.67),Vector2(-1,-.67)]
	var rotation := Basis(Vector3.BACK, row[4])
	var corners: Array[Vector3] = []
	for layer in [-1.,1.]:
		for e in uv:
			corners.append(xform * (row[1] + rotation * Vector3(e.x*h.x,layer*h.y,e.y*h.z)))
	var indices: Array[int] = []
	for i in range(8):
		var j := (i+1)%8
		indices.append_array([i,j,i+8,j,j+8,i+8])
	for i in range(1,7):
		indices.append_array([0,i+1,i,8,8+i,9+i])
	for i in indices:
		st.set_color(row[3])
		if professional:st.set_uv(Vector2(corners[i].x*3.8,corners[i].y*3.8+corners[i].z*.4))
		st.set_bones(PackedInt32Array([index,0,0,0]))
		st.set_weights(PackedFloat32Array([1,0,0,0]))
		st.add_vertex(corners[i])

static func fit_lab_piece(row:Array,variant:String)->Array:
	var result:=row.duplicate()
	var at:Vector3=row[1]
	var dims:Vector3=row[2]
	var factor:=1.0
	if variant.begins_with("male"):
		factor=1.+.19*exp(-pow((at.y-1.356)/.16,2))+.075*exp(-pow((at.y-1.05)/.15,2))-.045*exp(-pow((at.y-.88)/.12,2))
	if variant.ends_with("child"):factor*=.89+.09*clampf((at.y-1.35)/.09,0.,1.)
	at.x*=factor
	dims.x*=factor
	if str(row[0]).begins_with("hand."):
		at.x=signf(at.x)*.286*factor
		at.y=.892
		at.z=.038
		dims=Vector3(.083,.128,.082)*Vector3(factor,1,1)
	elif str(row[0]) in ["chest","spine","pelvis"]:
		# Place the new apron/lapel/backpack outside the approved jacket
		# surface rather than the old skin's smaller primitive envelope.
		at.z+=.026*signf(at.z)
	result[1]=at
	result[2]=dims
	return result

static func attach(model: Node3D, skeleton: Skeleton3D, role: String, lod: int):
	if not OUTFITS.has(role): return
	var professional:bool=model.has_meta("professional_049_variant")
	var variant:String=str(model.get_meta("professional_049_variant","legacy"))
	var key := "%s:%d:%s" % [role,lod,variant]
	if not cache.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var to_skel := skeleton.global_transform.affine_inverse() * model.global_transform
		for row in pieces(role,lod):add_piece(tool,fit_lab_piece(row,variant) if professional else row,skeleton,to_skel,professional)
		tool.generate_normals()
		if professional:tool.generate_tangents()
		cache[key] = tool.commit()
	if not cloth_material:
		cloth_material = StandardMaterial3D.new()
		cloth_material.vertex_color_use_as_albedo = true
		cloth_material.roughness = .91
		cloth_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	mesh.name = "ProfessionalUniform"
	mesh.mesh = cache[key]
	var skin_key:String="%d:%s"%[lod,variant]
	if not skins.has(skin_key):skins[skin_key]=skeleton.create_skin_from_rest_transforms()
	mesh.skin=skins[skin_key]
	if professional:
		if lab_cloth_material==null:
			lab_cloth_material=cloth_material.duplicate() as StandardMaterial3D
			lab_cloth_material.normal_enabled=true
			lab_cloth_material.normal_texture=RigTrace.load_exact("res://benchmark/character482_assets/normal_weave.png")
			lab_cloth_material.normal_scale=.24
		mesh.material_override=lab_cloth_material
	else:mesh.material_override=cloth_material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mesh)
	mesh.global_transform = skeleton.global_transform
	mesh.skeleton = mesh.get_path_to(skeleton)
	mesh.set_meta("outfit_id", OUTFITS[role][0])
