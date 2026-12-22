extends RefCounted
## Opaque overlays may overlap (apartment exit and crowd entry) in one frame.
## One owner must not restore 3D while another still covers it. Metadata is
## owned by the Viewport itself and disappears automatically if it is freed.
const META := &"_citychronicle_disable_3d_leases"

static func acquire(viewport:Viewport, token:int) -> void:
	if not is_instance_valid(viewport):return
	var record:Dictionary=viewport.get_meta(META,{})
	if record.is_empty():record={"previous":viewport.disable_3d,"owners":{}}
	var owners:Dictionary=record.owners
	if owners.has(token):return
	owners[token]=true
	viewport.set_meta(META,record)
	if not viewport.disable_3d:viewport.disable_3d=true

static func release(viewport:Viewport, token:int) -> void:
	if not is_instance_valid(viewport) or not viewport.has_meta(META):return
	var record:Dictionary=viewport.get_meta(META)
	var owners:Dictionary=record.owners
	if not owners.erase(token):return
	if owners.is_empty():
		var previous:bool=record.previous
		viewport.remove_meta(META)
		if viewport.disable_3d!=previous:viewport.disable_3d=previous
