extends SceneTree
const Pop=preload("res://new_city_050/population.gd")
const Plan=preload("res://new_city_050/district_plan.gd")
const Bus=preload("res://new_city_050/transport.gd")
var failed:Array=[]
func check(ok:bool,label:String)->void:
	if not ok:failed.append(label)
func _initialize()->void:
	var p:=Pop.new();var q:=Pop.new()
	p.setup(Plan,480);q.setup(Plan,480)
	var original=p.digest()
	var homes:Dictionary={}
	var names:Dictionary={}
	var styles:Dictionary={}
	for id in Pop.COUNT:
		var a:Dictionary=p.profiles[str(id)]
		var addr:=p.paths.address(id)
		homes[addr]=int(homes.get(addr,0))+1
		names[str(a.name)+" "+str(a.surname)]=true
		styles[JSON.stringify([a.look,a.style])]=true
		check(a.id==id and id<Pop.Residents.COUNT and a.name==Pop.Residents.citizen(id)[0].get_slice(" ",0),"source identity %s"%id)
	check(names.size()==100 and styles.size()==100,"named/unique appearance")
	check(homes.apartment_a==30 and homes.apartment_b==30 and homes.size()==12,"home census")
	check(p.profiles.size()==100 and Pop.Residents.COUNT==176,"isolated subset")
	var proper_route=true
	for i in range(0,100,5):
		var a:Dictionary=p.profiles[str(i)]
		var r=p.paths.path(p.paths.anchor_for(a,a.home,0),p.paths.anchor_for(a,"park",i%12))
		for j in range(1,r.size()):
			var start:Vector3=r[j-1];var end:Vector3=r[j]
			for k in 21:
				var v=start.lerp(end,k/20.)
				for wall in Plan.obstacles():
					if wall.has_point(Vector2(v.x,v.z)):proper_route=false
				if absf(v.z)<Plan.ROAD_HALF and not (is_equal_approx(v.x,-32) or is_equal_approx(v.x,8)):proper_route=false
	check(proper_route,"traversal respects footprints and crossings")
	var clocks:Array=[]
	var unique_out_day:Dictionary={}
	var unique_out_night:Dictionary={}
	var verified_window:=false
	var observed_cafe:=false
	for m in range(485,1921,5):
		p.tick(.1,float(m));q.tick(.1,float(m));clocks.append(p.sim_usec)
		if m%30==0:
			p.set_interior("cafe")
			p._select(Plan.CAFE)
			for id in p.target_ids:
				var resident:Dictionary=p.profiles[str(id)]
				var here:=p._position(resident)
				if here.z>=5 and here.z<=34 and absf(here.x+18)<15:verified_window=true
				if here.y>.2 and resident.place=="cafe":observed_cafe=true
			p.set_interior("")
			for id in Pop.COUNT:
				var a:Dictionary=p.profiles[str(id)]
				var point:=p._position(a)
				if not point.is_finite() or absf(point.x)>=72:continue
				if m<1200:unique_out_day[id]=true
				if m>=1440 and m<=1650:unique_out_night[id]=true
		check(p.stats().logical==100,"roster unchanged")
	check(original!=p.digest() and p.digest()==q.digest(),"all-day replay digest")
	check(Pop.Life.valid(p.world.npc_047),"released domain validator")
	for id in Pop.COUNT:
		var a:Dictionary=p.profiles[str(id)]
		var before:Dictionary=Pop.Life.profile(id,{},480,true)
		check(a.needs!=before.needs,"off-camera progress %s"%id)
		check(a.cash==before.cash+p.ledger[id].earned-p.ledger[id].spent,"no duplicated/lost cash %s"%id)
	check(p.purchase_count>0 and p.wage_count>0 and p.cafe_sales>0,"actual sales and payroll")
	check(verified_window and observed_cafe,"window region and actual café seating/duty")
	check(not unique_out_day.is_empty() and not unique_out_night.is_empty(),"genuine day and night residents")
	var bus:=Bus.new();bus.setup(false);q.set_transport(bus)
	# Advance 3 normal game hours with vehicles (NO presentation_update calls).
	for t in 1800:
		bus.tick(1.0);q.tick(1.0,1920.+t*.1)
	check(q.completed_trips>0,"real vehicle trip completes off-camera")
	check(q.stats().logical==100,"still 100 after transit")
	check(q.fare_events>=q.completed_trips and q.fares_paid>0,"actual fare ownership")
	for id in Pop.COUNT:
		var origin_cash:int=Pop.Life.profile(id,{},480,true).cash
		check(q.profiles[str(id)].cash==origin_cash+q.ledger[id].earned-q.ledger[id].spent-q.ledger[id].fare_spent,"cash after transit %s"%id)
	clocks.sort()
	print(JSON.stringify({"fail":failed,"engine":Engine.get_version_info().string,"population":100,"steps":clocks.size(),"day_ids":unique_out_day.size(),"night_ids":unique_out_night.size(),"hash24h":p.digest(),"purchases":p.purchase_count,"wages":p.wage_count,"cafe_sales":p.cafe_sales,"transit_arrivals":q.completed_trips,"fares_paid":q.fares_paid,"unrendered_step_cpu_us":{"p50":clocks[clocks.size()/2],"p95":clocks[ceili(clocks.size()*.95)-1],"max":clocks[-1]},"physically_rendered":false}))
	p.free();q.free();bus.free()
	quit(1 if not failed.is_empty() else 0)
