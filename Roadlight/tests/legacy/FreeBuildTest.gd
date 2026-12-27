extends Node
var w
var p
var r
var failed=false

func check(condition,label):
	print("PASS " if condition else "FAIL ",label)
	if !condition:failed=true

func place(kind,side,at,parent=0,spin=false):
	p.gear=kind
	p.spin=spin
	var plan=r.plan(p,{"id":parent,"side":side,"leaf":-1,"at":at})
	if plan.why:
		print("Blocked ",kind," ",at," ",plan.why)
		return -1
	r.commit(plan,kind)
	return plan.id

func _ready():
	SaveSystem.path="user://free_build_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	r=w.rig
	p=w.players[1]
	p.inside=false
	p.position=w.car.to_global(Vector3(5.,0.,0.))
	for i in 5:await get_tree().physics_frame
	check(r.remove({"leaf":0})=="已收入车辆组件库","clear the right wall")
	r.store_furniture([13,12])
	var left=place(1,-1,Vector3(-1.5,1.7,2.12))
	var right=place(1,1,Vector3(1.5,1.7,-.08))
	check(left==1 and right>=18,"two distinct slide-outs")
	if left<0 or right<0:
		get_tree().quit(1)
		return
	for i in 3:await get_tree().physics_frame
	var car=w.car
	var room=car.cabin
	var hit=r.target(p)
	check(r.flare(r.parts[left],1,true)>.55 and r.flare(r.parts[left],1)<.2 and r.art.find_children("SweptEnd*","MeshInstance3D",true,false).size()>0,"streamlined empty end")
	var base=r.art.sweep_point(0.,0.,1,0.,Vector2(.67,.67))
	var tip=r.art.sweep_point(1.,0.,1,0.,Vector2(.67,.67))
	var roof=r.art.sweep_point(1.,1.,1,0.,Vector2(.67,.67))
	check(base.z-tip.z>.7 and roof.x-tip.x>.13,"tapered body and rounded shoulder")
	var q=Vector3(0,.72,-.08)
	for i in 45:q=r.cabin_step(q+Vector3(.05,0,0),q,false)
	check(q.x>2. and r.pod_at(q).id==right,"walk into right bay")
	var query=PhysicsRayQueryParameters3D.create(car.to_global(Vector3(0,1.35,-.08)),car.to_global(Vector3(3,1.35,-.08)),2)
	var ray=car.get_world_3d().direct_space_state.intersect_ray(query)
	check(ray and car.to_local(ray.position).x>2.60,"real opening in right wall")
	check(room.valid(room.bounds(5,Vector3(2.30,.94,.49),0),5),"right bay furniture")
	check(r.grids[right].put(0,1,0,67),"cargo in second bay")
	check(!r.locked(right).is_empty(),"loaded bay stays mounted")
	r.parts[right].zone.degrees=11.
	r.parts[left].zone.degrees=26.
	check(r.temperature(q)==11. and r.temperature(Vector3(-2.,1.,2.12))==26.,"independent temperature")
	check(place(1,1,Vector3(1.5,1.7,-.08))<0,"overlap rejected")
	var panels=[]
	for id in [right,left]:
		var at=r.parts[id].pos
		at.y=2.99
		panels.append(place(7,0,at,id))
	check(panels[0]==17 and panels[1]>=18,"two solar arrays on bay roofs")
	if panels.min()<0:
		get_tree().quit(1)
		return
	var u=w.utility
	p.signal_mode=false
	for id in panels:
		u.wire(p,0)
		u.wire(p,r.port(id))
		check(u.installed(r.port(id)) and u.cables.has(r.port(id)),"independent power port")
	for i in 3:await get_tree().physics_frame
	check(u.production>=690.,"combined production")
	r.damage(panels[1],20)
	check(r.hp[panels[1]]==80 and r.hp[17]==100,"distinct condition")
	check(r.remove({"leaf":1})=="已收入车辆组件库","clear rear")
	var rear=place(5,2,Vector3(.245,1.7,5.75))
	check(rear==8 and absf(car.doors[1].position.x+.565)<.001 and absf(r.skin.rear-.245)<.001,"offset rear hinge")
	r.remove({"leaf":1})
	var window=place(6,2,Vector3(-.18,2.23,5.7))
	check(window==13 and r.skin.extra[0][1]==2,"rear glazing cuts the shell")
	r.remove({"extra":0})
	var roll=place(5,2,Vector3(.91,1.7,5.7))
	check(roll==7,"compact rear door")
	if roll==7:
		r.skin.toggle_extra(1)
		for i in 45:await get_tree().physics_frame
		check(r.skin.rear_pass(.59) and !r.skin.rear_pass(-.59),"rear access follows roll-up")
		r.remove({"extra":1})
	var back=place(2,2,Vector3(.1,1.2,5.75))
	var upper=place(2,0,Vector3(.166,1.27,6.403),back,true)
	check(upper==3 and absf(r.parts[upper].pos.x-.1)<.001,"align near flush deck")
	var third=place(2,0,Vector3(.1,1.43,6.375),upper,true)
	check(back==2 and upper==3 and third>=18,"three nested decks including rear")
	check(r.locked(back)!="","retain parent supporting modules")
	check(place(2,0,Vector3(.4,1.43,6.375),third,true)<0,"reject overhang")
	var front=place(3,-2,Vector3(2.15,1.6,-1.08),right)
	var aft=place(3,2,Vector3(-2.15,1.6,3.12),left)
	var spare=place(3,-2,Vector3(-2.15,1.6,1.12),left)
	check(front==4 and aft==5 and spare>=18,"three coolers on bay end walls")
	check(r.flare(r.parts[left],1)==0. and r.flare(r.parts[right],1)>.1,"only fitted end becomes flat")
	if spare<0:
		get_tree().quit(1)
		return
	u.wire(p,0)
	u.wire(p,r.port(spare))
	r.interact(spare)
	check(r.parts[spare].on,"third cooler has its own socket")
	var save=JSON.parse_string(JSON.stringify(r.pack()))
	check(r.valid(save),"validate expanded assembly")
	r.reset()
	r.sync(save,true)
	check(r.parts.size()==10 and r.parts[third].parent==upper and r.grids[right].loads[0].hp==67,"roundtrip modules and cargo")
	check(r.hp[panels[1]]==80 and r.parts[right].zone.degrees<15. and is_equal_approx(r.skin.rear,.245),"persist heat, wear and hinge")
	r.remove({"id":front,"leaf":-1})
	r.remove({"id":panels[0],"leaf":-1})
	r.grids[right].clear_all()
	r.interact(right)
	check(r.parts[right].fold and !r.parts[left].fold,"fold only right pod")
	for i in 65:await get_tree().physics_frame
	ray=car.get_world_3d().direct_space_state.intersect_ray(query)
	check(ray and car.to_local(ray.position).x<1.56,"seal opening after fold")
	get_tree().quit(1 if failed else 0)
