extends RefCounted
## Conservative one-variable experiment: only documented, source-audited,
## opaque double-sided, closed outward-oriented surfaces. No geometry or
## shadow silhouette is removed; double-sided shadow casting retained.
const Table=preload("res://original_closed_surface_table_049.gd")
var shared:Dictionary={}
var count:=0
var triangles:=0
var changed:Array[MeshInstance3D]=[]
static func requested()->bool:
	return "--original-closed-cull-049" in OS.get_cmdline_user_args()
func install(root:Node3D):
	# Only real scene nodes; skip the hidden skyline source templates and
	# currently merged skyline baked materials. NPCs etc. are not in table.
	for n in root.find_children("*","MeshInstance3D",true,false):
		if n.mesh==null or n.mesh.get_surface_count()!=1 or n.skin!=null or n.material_override!=null or n.material_overlay!=null or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:continue
		var path:String=n.mesh.resource_path.get_slice("::",0)
		if not Table.CLOSED.has(path):continue
		var table:Dictionary=Table.CLOSED[path]
		var key:String=n.mesh.resource_name
		if not table.has(key):continue
		var expected:Array=table[key]
		var base:=n.get_active_material(0) as StandardMaterial3D
		if base==null or base.resource_name!=expected[0] or n.mesh.surface_get_array_index_len(0)/3!=expected[1]:continue
		if base.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or base.cull_mode!=BaseMaterial3D.CULL_DISABLED or base.grow or base.heightmap_enabled or base.refraction_enabled or base.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED or base.proximity_fade_enabled or base.distance_fade_mode!=BaseMaterial3D.DISTANCE_FADE_DISABLED or base.use_point_size or base.use_particle_trails:continue
		# Negative determinant reverses front-face convention; omit.
		if n.global_transform.basis.determinant()<=0.:continue
		var id:=base.get_instance_id()
		var material:StandardMaterial3D=shared.get(id)
		if material==null:
			material=base.duplicate() as StandardMaterial3D
			material.cull_mode=BaseMaterial3D.CULL_BACK
			shared[id]=material
		n.set_surface_override_material(0,material)
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		n.set_meta("original_closed_cull_049",true)
		changed.append(n);count+=1;triangles+=int(expected[1])
	print("CLOSED_CULL surfaces=",count," source_triangles=",triangles," materials=",shared.size())
