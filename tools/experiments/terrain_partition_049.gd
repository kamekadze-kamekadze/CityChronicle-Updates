extends SceneTree
const Landscape=preload("res://landscape.gd")
var failed:=0
func _initialize(): run.call_deferred()
func check(ok:bool,label:String):
	if not ok: failed+=1;printerr("FAIL ",label)
func records(mesh: ArrayMesh, out:Dictionary):
	var a:=mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var keys:Array[String]=[]
		var record:Array=[]
		for j in range(3):
			var id:int=indices[i+j]
			keys.append(str(vertices[id])+"|"+colors[id].to_html())
			record.append([normals[id],Vector4(tangents[id*4],tangents[id*4+1],tangents[id*4+2],tangents[id*4+3])])
		out[";".join(keys)]=record
func run():
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells:=20
	for z in cells:
		for x in cells:
			var p:=Vector3((x-10)*6.0,sin(x*.4)+cos(z*.5),(z-10)*6.0)
			s.set_color(Color.from_hsv(float(x)/cells,.7,.65))
			s.add_vertex(p)
	for z in cells-1:
		for x in cells-1:
			var i:=z*cells+x
			for id in [i,i+1,i+cells,i+cells,i+1,i+cells+1]: s.add_index(id)
	s.generate_normals()
	var mesh:=s.commit()
	var chunks:Array[ArrayMesh]=Landscape._terrain_chunks(mesh,32.0)
	check(chunks.size()>1,"multiple terrain culling chunks")
	var original:Dictionary={};var after:Dictionary={}
	records(mesh,original)
	var bounds:=AABB()
	var count:=0
	for item in chunks:
		records(item,after)
		count+=item.surface_get_array_index_len(0)
		bounds=item.get_aabb() if bounds==AABB() else bounds.merge(item.get_aabb())
	check(count==mesh.surface_get_array_index_len(0),"all triangle indices preserved")
	check(original.size()==after.size(),"all oriented triangles preserved")
	check(bounds.is_equal_approx(mesh.get_aabb()),"terrain bounds unchanged")
	var max_delta:=0.0
	var max_tangent_delta:=0.0
	for key in original:
		if not after.has(key):
			check(false,"triangle position/color/winding changed");continue
		for j in range(3):
			max_delta=maxf(max_delta,original[key][j][0].distance_to(after[key][j][0]))
			max_tangent_delta=maxf(max_tangent_delta,original[key][j][1].distance_to(after[key][j][1]))
	check(max_delta<0.0003,"globally generated normals retained within GPU encoding precision")
	check(max_tangent_delta<0.0003,"tangent basis retained within GPU encoding precision")
	print("TERRAIN_PARTITION triangles=",int(count/3)," chunks=",chunks.size()," max_normal_delta=",max_delta," max_tangent_delta=",max_tangent_delta," failures=",failed)
	quit(failed)
