extends Node
## Verifies that the Lakeside shops, motor hall, inn and tavern
## can be entered on foot and their external stairs climbed.
var w
class Probe extends CharacterBody3D:
	var path=[];var idx=0;var t=0;var done=false;var log=[]
	func _ready():
		collision_layer=0;collision_mask=39
		var cap=CapsuleShape3D.new();cap.height=1.73;cap.radius=.29
		var cs=CollisionShape3D.new();cs.shape=cap;cs.position.y=.88;add_child(cs)
	func setup(start,waypts):
		position=start;path=waypts;idx=0;done=false;t=0;log=[]
	func _physics_process(dt):
		if done:return
		t+=1
		if idx>=path.size():done=true;return
		var target=path[idx];var d=target-position;d.y=0
		if d.length()<0.30:
			idx+=1
			if idx>=path.size():done=true;return
			target=path[idx];d=target-position;d.y=0
		if t>950:done=true;return
		var dir=d.normalized() if d.length()>0.01 else Vector3.ZERO
		velocity.x=dir.x*4.75;velocity.z=dir.z*4.75;velocity.y-=16.0*dt
		move_and_slide()
var checks=[]
func add_probe(name,start,waypts,pass_fn):
	var p=Probe.new();add_child(p);p.setup(start,waypts);checks.append({"n":name,"p":p,"ok":pass_fn})
func _ready():
	SaveSystem.path="user://townphys_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate();add_child(w);w.auto_test=true;w.menu("solo")
	for i in 30:await get_tree().process_frame
	w.set_process(false);w.set_physics_process(false);w.car.set_physics_process(false)
	# 1. Tavern: sidewalk -> front deck step ramp -> deck -> open glass door -> interior
	add_probe("tavern interior enterable",Vector3(7.5,0.2,-2.36),[Vector3(9.8,0.3,-2.36),Vector3(11.0,0.3,-2.36),Vector3(11.0,0.3,3.0),Vector3(13.8,0.3,6.4),Vector3(17.2,0.3,6.4)],
		func(p): return p.x>16.0 and p.z>5.5 and p.y>0.15 and p.y<0.6)
	# 2. Tavern: external stairs -> roof terrace
	add_probe("tavern external stairs -> roof terrace",Vector3(13.4,0.15,10.535),[Vector3(16.5,1.6,10.535),Vector3(20.45,3.9,10.55),Vector3(20.45,3.9,7.0)],
		func(p): return p.y>3.6 and p.z<8.0)
	var district=w.desert.get_node("SouthernQuay")
	var inn=district.get_node("LakesideInnModel")
	var foyer=inn.to_global(Vector3(1.7,.07,-2.2))
	add_probe("inn ground floor enterable",inn.to_global(Vector3(0,.2,3.5)),
		[inn.to_global(Vector3(0,.07,-1.8)),foyer],func(p):return p.distance_to(foyer)<.45)
	var suite=inn.to_global(Vector3(2.2,3.36,-1.8))
	add_probe("inn external stairs -> 2F lounge",inn.to_global(Vector3(10.5,.2,1.78)),
		[inn.to_global(Vector3(9.7,.1,1.78)),inn.to_global(Vector3(2.8,3.36,1.78)),
		 inn.to_global(Vector3(0,3.36,1.78)),inn.to_global(Vector3(0,3.36,-1.8)),suite],
		func(p):return p.distance_to(suite)<.45)
	for key in ["coffee","clinic","cinema","record","market","book","post","boat","supply","motor"]:
		var shop=district.get_node(key)
		var x=4.5 if key=="motor" else 0.
		var start=shop.to_global(Vector3(x,.14,2.5))
		var goal=shop.to_global(Vector3(x,0,-5.0))
		add_probe(key+" street -> interior",start,[goal],
			func(p):return p.distance_to(goal)<.4 and p.y>goal.y-.038)
		if key in ["cinema","motor"]:continue
		var back=shop.to_global(Vector3(0,0,-15.))
		add_probe(key+" street -> back alley",start,[back],
			func(p):return p.distance_to(back)<.4)
		var stair_x={"coffee":6.32,"clinic":5.82,"record":5.82,"market":6.82,"book":6.12,"post":6.82,"boat":6.82,"supply":6.57}[key]
		var route=[]
		for local in [Vector3(0,0,-1.36),Vector3(stair_x,0,-1.36),Vector3(stair_x,4.15,-9.62),Vector3(stair_x-1.55,4.15,-9.62)]:
			route.append(shop.to_global(local))
		add_probe(key+" street -> upstairs",start,route,
			func(p):return p.distance_to(route.back())<.4 and p.y>route.back().y-.165)
	var garage=district.get_node("motor")
	# Sweep the exact same clearance box and mask as VehicleController.
	await get_tree().physics_frame
	var q=PhysicsShapeQueryParameters3D.new()
	q.collision_mask=32
	q.shape=w.car.obstacle_box
	var space=w.car.get_world_3d().direct_space_state
	var blocked_lanes=0
	for lane in [-4.5,4.5]:
		for step in range(-44,12):
			q.transform=garage.global_transform*Transform3D(Basis.IDENTITY,Vector3(lane,1.5,step*.5))
			if !space.intersect_shape(q,1).is_empty():
				print("FAIL RV clearance ",lane," at ",q.transform.origin)
				blocked_lanes+=1
				break
	if blocked_lanes==0:print("PASS RV clearance in both motor hall lanes")

	for lane in [-4.5,4.5]:
		var exit_pos=garage.to_global(Vector3(lane,0,-21))
		add_probe("garage through lane "+str(lane),garage.to_global(Vector3(lane,.14,3)),[exit_pos],
			func(p):return p.distance_to(exit_pos)<.4)
	var pier=w.desert.get_node("WakaJetty")
	var landing=pier.to_global(Vector3(0,.7,39.))
	add_probe("Waka shore -> pier tip",pier.to_global(Vector3(0,1.6,-23)),[landing],
		func(p):return p.distance_to(landing)<.38)
	var promenade=Vector3(-400,-6.33,-87.88)
	add_probe("Waka pier -> gangway -> ferry shelter",pier.to_global(Vector3(0,1.35,-16.)),
		[Vector3(-404.52,-6.59,-87.88),promenade],
		func(p):return p.distance_to(promenade)<.39)
	var end=Vector3(-436.68,-6.79,-24.9)
	var turn=Vector3(-400,-6.34,-36)
	var float_ramp=Vector3(-436.68,-6.34,-36)
	var south=Vector3(-400,-6.34,-64)
	add_probe("Ferry shelter -> southern pier -> lower pontoon",south+Vector3.UP*.29,[turn,float_ramp,end],
		func(p):return p.distance_to(end)<.4)
	add_probe("Pontoon -> land via hinged ramp",end+Vector3.UP*.31,[float_ramp,turn,south],
		func(p):return p.distance_to(south)<.4)
	for sign_ in [-1,1]:
		var stair_begin=Vector3(-249.,0.,-70.)
		var stair_end=Vector3(-267.,0.,-70.)
		if sign_>0:
			var tmp=stair_begin
			stair_begin=stair_end
			stair_end=tmp
		stair_begin.y=w.desert.height_at(stair_begin.x,stair_begin.z)+.51
		stair_end.y=w.desert.height_at(stair_end.x,stair_end.z)+.235
		add_probe("garden stairs "+str(sign_),stair_begin,[stair_end],func(p):return p.distance_to(stair_end)<.4)
	add_probe("boatyard square to pier",Vector3(-389.,-6.07,-36.),[Vector3(-400.,-6.34,-36.)],
		func(p):return p.distance_to(Vector3(-400.,-6.34,-36.))<.41)
	# Enter through all four park openings with the normal player capsule.
	var gates=[
		["meridian",Vector2(-155.23,-66.3),Vector2(-153.92,-68.81),Vector2(-152,-72),Vector2(-149,-77),Vector2(-144,-81)],
		["south",Vector2(-123,-59),Vector2(-123,-66),Vector2(-125,-72),Vector2(-130,-77)],
		["north",Vector2(-124,-112),Vector2(-124,-101),Vector2(-129,-95),Vector2(-134,-90)],
		["west",Vector2(-180,-90.4),Vector2(-174,-90),Vector2(-169,-91),Vector2(-166,-92)],
		["dial",Vector2(-162.13,-76),Vector2(-162.13,-79.6),Vector2(-165.44,-81),Vector2(-165.44,-86),Vector2(-162.13,-87.5),Vector2(-162.13,-89.64)]]
	for route in gates:
		var points=[]
		for j in range(1,route.size()):
			var pt=route[j]
			points.append(Vector3(pt.x,w.desert.height_at(pt.x,pt.y)+.235,pt.y))
		var destination=points.back()
		var start_pos=points.pop_front()+Vector3.UP*.3
		add_probe("Solaria "+route[0],start_pos,points,func(p):return p.distance_to(destination)<.48)
	for i in 1250:
		await get_tree().physics_frame
		var all_done=true
		for r in checks:
			if not r.p.done:all_done=false
		if all_done:break
	var fails=blocked_lanes
	for r in checks:
		var p=r.p
		var ok=bool(r.ok.call(p.position))
		if not ok:fails+=1
		print(("PASS " if ok else "FAIL ")+r["n"]+"  final="+str(p.position.snapped(Vector3(.01,.01,.01))))
	print("SUMMARY pass=%d fail=%d" % [checks.size()+2-fails,fails])
	get_tree().quit(1 if fails>0 else 0)
