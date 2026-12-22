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
	var args:=OS.get_cmdline_user_args()
	var mobile:=args.has("mobile") or args.has("mobile_reference")
	if "visual_chunk_size" in landscape:
		landscape.visual_chunk_size=0.0 if (args.has("mobile_reference") or args.has("compat_reference")) else (96.0 if mobile else 48.0)
	if "visual_chunk_offset" in landscape:
		landscape.visual_chunk_offset=48.0 if args.has("mobile") else 0.0
	landscape.inspect_box=func(b): checked.append(str(b))
	for i in range(300):
		var spread:=3.0 if mobile else 1.0
		var v:=Vector3((float(i%20)*4.0-40)*spread,1,(float(i/20)*5.0-35)*spread)
		landscape.add_piece("stone",v,Vector3(2,1,3),"78654a",float(i%3)*0.2)
		landscape.add_piece("wood",v+Vector3(0,.5,0),Vector3(.2,4,.2),"25492e",float(i%4)*.1)
	for i in range(12):
		landscape.add_piece("house_1",Vector3(i,0,0),Vector3.ONE,"8c9ca9")
		landscape.add_piece("garden_stone",Vector3(i,0,10),Vector3.ONE,"87745d")
	landscape.flush()
	var entries:Array[String]=[]
	var render_verified:=DisplayServer.get_name()!="headless"
	var nonzero:=0
	for node in game.get_children():
		if not node is MultiMeshInstance3D: continue
		var multi:MultiMesh=node.multimesh
		for i in range(multi.instance_count):
			var transform:=multi.get_instance_transform(i)
			if not transform.origin.is_zero_approx(): nonzero+=1
			entries.append(str(multi.mesh.get_class())+"|"+str(transform)+"|"+multi.get_instance_color(i).to_html())
	entries.sort()
	var output={"instances":entries.size(),"visual_nodes":game.get_child_count(),"entries_hash":JSON.stringify(entries).sha256_text() if render_verified else null,"render_verified":render_verified,"nonzero_transforms":nonzero if render_verified else null,"navigation_hash":JSON.stringify(game.roads.bounds).sha256_text(),"inspect_hash":JSON.stringify(checked).sha256_text(),"nav_count":game.roads.bounds.size(),"garden_batches":landscape.blocks.size(),"house_batches":landscape.houses.size()}
	print("LANDSCAPE_PARTITION ",JSON.stringify(output))
	quit(0 if entries.size()==624 and game.roads.bounds==checked and landscape.houses.size()==1 and landscape.blocks.size()==1 and (not render_verified or nonzero>0) else 1)
