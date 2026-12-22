extends SceneTree
const Shadow=preload("res://original_shadow_pack_049.gd")
var errors:=0
func _initialize():run.call_deferred()
func less(a:Vector3,b:Vector3)->bool:
	if a.x!=b.x:return a.x<b.x
	if a.y!=b.y:return a.y<b.y
	return a.z<b.z
func triangle(v:PackedVector3Array,i:PackedInt32Array,k:int)->Array:
	var a:=v[i[k]];var b:=v[i[k+1]];var c:=v[i[k+2]]
	# Canonical cyclic rotation only, preserving triangle winding.
	if less(b,a) and less(b,c):return [b,c,a]
	if less(c,a) and less(c,b):return [c,a,b]
	return [a,b,c]
func exact_mesh(a:Mesh,b:Mesh)->bool:
	if a==b:return true
	var aa:=a.surface_get_arrays(0);var bb:=b.surface_get_arrays(0)
	var av:PackedVector3Array=aa[Mesh.ARRAY_VERTEX];var ai:PackedInt32Array=aa[Mesh.ARRAY_INDEX]
	var bv:PackedVector3Array=bb[Mesh.ARRAY_VERTEX];var bi:PackedInt32Array=bb[Mesh.ARRAY_INDEX]
	if ai.size()!=bi.size():return false
	var direct:=true
	for k in ai.size():
		if av[ai[k]]!=bv[bi[k]]:direct=false;break
	if direct:return true
	var counts:Dictionary={}
	for k in range(0,ai.size(),3):
		var t:=triangle(av,ai,k)
		counts[t]=int(counts.get(t,0))+1
	for k in range(0,bi.size(),3):
		var t:=triangle(bv,bi,k)
		if not counts.has(t):return false
		counts[t]-=1
		if counts[t]==0:counts.erase(t)
	return counts.is_empty()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var pack=game.original_street_049.shadow_pack
	var checked:Dictionary={}
	var verified:Dictionary={}
	var triangles:=0
	var pairs:=0
	for g in pack.groups:
		var proxy:GeometryInstance3D=g.proxy
		var merged:Mesh=proxy.mesh if proxy is MeshInstance3D else proxy.multimesh.mesh
		if verified.has(merged.get_instance_id()):continue
		var target:=merged.surface_get_arrays(0)
		var v:PackedVector3Array=target[Mesh.ARRAY_VERTEX]
		var i:PackedInt32Array=target[Mesh.ARRAY_INDEX]
		var offset_v:=0;var offset_i:=0
		var valid:=true
		for source in g.members:
			var base:Mesh=source.mesh if source is MeshInstance3D else source.multimesh.mesh
			var raw:=Shadow.mesh_source(base)
			if not checked.has(base.get_instance_id()):
				var same:=exact_mesh(base,raw)
				checked[base.get_instance_id()]=same
				if not same:printerr("NONEXACT_SHADOW_SOURCE ",source.name);errors+=1
			var a:=raw.surface_get_arrays(0)
			var pv:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var pi:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var tr:Transform3D=source.transform if source is MeshInstance3D else Transform3D.IDENTITY
			for j in pv.size():
				if not v[offset_v+j].is_equal_approx(tr*pv[j]):valid=false;break
			for j in pi.size():
				if i[offset_i+j]!=pi[j]+offset_v:valid=false;break
			offset_v+=pv.size();offset_i+=pi.size()
		if not valid or offset_v!=v.size() or offset_i!=i.size():
			printerr("NONEXACT_PROXY ",proxy.name);errors+=1
		else:
			verified[merged.get_instance_id()]=true
			triangles+=i.size()/3;pairs+=1
	print("SHADOW_TRIANGLE_AUDIT unique_sources=",checked.size()," exact_merged=",pairs," tri=",triangles," errors=",errors)
	quit(4 if errors else 0)
