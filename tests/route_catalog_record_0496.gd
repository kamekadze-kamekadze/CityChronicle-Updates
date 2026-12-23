extends SceneTree
const Routes=preload("res://npc_routes_047.gd")
const Catalog=preload("res://npc_static_route_catalog_0494.gd")
func _initialize():
	var baseline:Array=[]
	var candidate:Array=[]
	var count:=0
	for repeat in 3:
		var a_total:=0;var b_total:=0
		for key in Catalog.PATHS:
			var data=Catalog.PATHS[key]
			var reference:Dictionary
			var got:Dictionary
			for side in ([0,1] if count%2==0 else [1,0]):
				var t:=Time.get_ticks_usec()
				if side==0:
					reference=Routes.route_record(Routes.decode_catalog(key,data))
					a_total+=Time.get_ticks_usec()-t
				else:
					got=Routes.catalog_record(key,data)
					b_total+=Time.get_ticks_usec()-t
			if not got.get("valid",false) or got.get("record",{})!=reference:
				printerr("FAIL exact catalog record ",key);quit(2);return
			count+=1
		baseline.append(a_total);candidate.append(b_total)
	var key:=Vector4i(0,0,3,0)
	for malformed in [[1,0,0],[1,0,2],[2,0,3],[1,0],[1,0,250000],"invalid"]:
		if Routes.catalog_record(key,malformed).get("valid",false):printerr("FAIL malformed ",malformed);quit(3);return
	for data in [[1,0,1,1,0,2],[1,0,3]]:
		var reference:=Routes.route_record(Routes.decode_catalog(key,data))
		if Routes.catalog_record(key,data).get("record",{})!=reference:quit(4);return
	print("CATALOG_RECORD_0496 ",JSON.stringify({"count":count,"reference_us":baseline,"candidate_us":candidate,"exact":true}))
	quit()
