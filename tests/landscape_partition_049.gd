extends SceneTree
const Landscape=preload("res://landscape.gd")
class Roads:
	extends RefCounted
	var bounds:Array=[]
	func block_bounds(box): bounds.append(str(box))
class StubGame:
	extends Node3D
	var roads=Roads.new()
var checked:Array=[]
func _initialize(): run.call_deferred()
func run():
	var game:=StubGame.new()
	root.add_child(game)
	var landscape=Landscape.new()
	landscape.game=game
	if "visual_chunk_size" in landscape: landscape.visual_chunk_size=48.0
	landscape.inspect_box=func(b): checked.append(str(b))
	for i in range(300):
		var v:=Vector3(float(i%20)*4.0-40,1,float(i/20)*5.0-35)
		landscape.add_piece("stone",v,Vector3(2,1,3),"78654a",float(i%3)*0.2)
		landscape.add_piece("wood",v+Vector3(0,.5,0),Vector3(.2,4,.2),"25492e",float(i%4)*.1)
	for i in range(12):
		landscape.add_piece("house_1",Vector3(i,0,0),Vector3.ONE,"8c9ca9")
		landscape.add_piece("garden_stone",Vector3(i,0,10),Vector3.ONE,"87745d")
	landscape.flush()
	var entries:Array[String]=[]
	for node in game.get_children():
		if not node is MultiMeshInstance3D: continue
		var multi:MultiMesh=node.multimesh
		for i in range(multi.instance_count):
			entries.append(str(multi.mesh.get_class())+"|"+str(multi.get_instance_transform(i))+"|"+multi.get_instance_color(i).to_html())
	entries.sort()
	var output={"instances":entries.size(),"visual_nodes":game.get_child_count(),"entries_hash":JSON.stringify(entries).sha256_text(),"navigation_hash":JSON.stringify(game.roads.bounds).sha256_text(),"inspect_hash":JSON.stringify(checked).sha256_text(),"nav_count":game.roads.bounds.size(),"garden_batches":landscape.blocks.size(),"house_batches":landscape.houses.size()}
	print("LANDSCAPE_PARTITION ",JSON.stringify(output))
	quit(0 if entries.size()==624 and game.roads.bounds==checked and landscape.houses.size()==1 and landscape.blocks.size()==1 else 1)
