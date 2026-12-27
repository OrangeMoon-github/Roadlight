extends Node
var w
var p
var car
var failed=false

func check(ok,label):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",label)

func tick(count):
	for i in count:await get_tree().physics_frame

func point(at):
	var dir=(at-p.eye()).normalized()
	p.yaw=atan2(-dir.x,-dir.z)
	p.pitch=asin(dir.y)
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)

func act(action):
	w.act(p,action,0)

func _ready():
	SaveSystem.path="user://workshop_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	car=w.car
	p.inside=false
	var rig=w.rig
	var skin=rig.skin
	var room=car.cabin
	var u=w.utility
	p.inside=true
	p.offset=Vector3(0,.72,.28)
	p.update_pose()
	await tick(4)
	for k in [5,6,7,8]:check(p.life.has_kind(k),"tool in bag "+str(k))
	w.act(p,"favorite",6*4+2)
	w.act(p,"slot",2)
	check(p.hammer and p.life.has_kind(6) and p.life.favorites==[5,7,6,8],"favorites swap without freeing slots")
	act("hammer")
	act("wire")
	check(p.wire_tool,"connector equipped")
	u.wire(p,0)
	u.wire(p,2)
	u.tick(.05)
	check(!u.powered(2) and !room.pieces[2].on,"unplug shuts lamp off")
	u.wire(p,2)
	u.wire(p,0)
	act("rotate")
	u.wire(p,103)
	u.wire(p,3)
	u.button("interior")
	check(room.pieces[2].on and room.pieces[3].on and u.bindings[4].has(3),"many-to-many control wiring")
	act("wire")
	var before=GameState.fuel
	u.alternator=2
	u.tick(1.)
	check(u.production>500 and GameState.fuel<before,"generator trades fuel for charge")
	u.alternator=0
	u.cables.erase(12)
	var energy=u.charge
	u.tick(.5)
	check(u.charge<energy,"electric appliances draw battery")
	GameState.credits=60
	act("console")
	check(u.console and GameState.credits==0 and u.aux.visible,"replace dashboard")
	p.offset=Vector3(.14,.72,1.45)
	p.update_pose()
	point(car.to_global(room.pieces[10].pos))
	check(room.hit(p)==10,"embedded hob is separately targetable")
	act("use")
	check(!p.cook.is_empty(),"open cooking interface")
	if p.cook:
		act("use")
		act("use")
		for i in 3:
			p.cook[3]=.5
			act("use")
		check(!p.life.known and p.life.has_kind(10),"cooking does not teach recipe")
		var idx=p.life.items.find_custom(func(row):return row[0]==10)
		if idx>=0:
			check(p.life.stats(p.life.items[idx])[0]==2,"timing controls quality")
			p.life.food=40
			check(p.life.consume(idx) and p.life.buff>0,"meal buff")
	p.life.add(9)
	check(p.life.consume(p.life.items.size()-1) and p.life.known,"reading an acquired recipe unlocks it")
	var food=room.lockers[11]
	food.add(2,3,50.)
	food.perish(100.,true)
	check(food.stats(food.items[0])[1]>49.,"powered cold storage slows spoilage")
	food.perish(5000.)
	check(!p.life.consume(0,food),"spoiled meals rejected")
	for k in [2,3,0]:
		var cargo=k+3
		var size=w.cargo.dimensions(cargo)
		check(w.cargo.TYPES[cargo].footprint==[Vector2i(4,3),Vector2i.ZERO,Vector2i(2,1),Vector2i(3,2)][k],"package size "+str(k))
		check(size.z<1.006 and size.y<2.106,"fits through door "+str(k))
		check(w.grid.put(0,cargo,1,87),"mount package "+str(k))
		var packed=w.grid.pack()
		w.grid.clear_all()
		w.grid.sync(packed)
		check(w.grid.loads[0].kind==cargo and w.grid.loads[0].turn==1 and w.grid.loads[0].hp==87,"package rotation and damage round trip")
		w.grid.sell()
		check(w.grid.loads.has(0),"sale preserves packed furniture")
		w.grid.clear_all()
	await tick(2)
	act("hammer")
	point(car.to_global(room.pieces[9].pos))
	check(room.hit(p)==9,"independent inset cabinet")
	room.lockers[9].add(1)
	act("grab")
	room.work.step(p,5.)
	await tick(20)
	var crate=null
	for b in w.cargo.goods.values():
		if b.get_meta("kind")==12:crate=b
	check(crate!=null and !room.pieces[9].placed and room.pieces[0].placed,"hammer produces a rigid box")
	if crate:
		point(crate.position)
		print("Packed at ",crate.position," hit ",u.cargo_target(p))
		act("use")
		check(p.plan==9 and room.lockers[9].items.size()==1 and !room.Packing.boxed(room,9),"recover packed full cabinet")
		point(car.to_global(Vector3(.79,1.17,1.51)))
		act("use")
		room.work.step(p,5.)
		check(room.pieces[9].placed and room.pieces[9].pos.z>1.45,"reinstall off center")
	p.inside=false
	p.position=Vector3(-4.41,0,2.22)
	p.hammer=false
	p.gear=5
	point(car.to_global(Vector3(-1.5,1.63,2.22)))
	print("Door plan ",rig.plan(p,rig.target(p)))
	act("grab")
	await tick(3)
	check(skin.extra_live(0) and rig.doors[0]==7,"second side door without removing first")
	if skin.extra_live(0):
		act("drop")
		act("use")
		await tick(48)
		check(skin.passage(Vector3(-1.8,.72,2.22))==-1,"extra doorway opens and passes")
		skin.toggle_extra(0)
		await tick(48)
		check(!skin.passage(Vector3(-1.8,.72,2.22)),"extra doorway closes")
	SaveSystem.save_station(w.grid,w.cargo)
	var save=SaveSystem.read_station()
	check(save.has("utility"),"workshop save validation")
	if save.has("utility"):
		u.reset()
		rig.reset()
		SaveSystem.restore(save,w.grid,w.cargo)
		p.life.sync(save.survivor)
		check(p.life.known and u.console and u.bindings[3].has(3) and skin.extra_live(0),"restore layout, controls and recipes")
	p.gear=-1
	p.hammer=false
	p.inside=false
	p.position=car.to_global(Vector3(3.5,0,-.51))
	var packed_bed=w.cargo.create(76,4,car.to_global(Vector3(2.68,1.40,-.51)))
	packed_bed.gravity_scale=0.
	await tick(2)
	point(packed_bed.position)
	act("grab")
	check(p.held==76,"lift the 4 by 3 parcel")
	await tick(75)
	print("Entry ",car.to_local(packed_bed.position)," player ",p.position," held ",p.held," hp ",packed_bed.hp," heading ",p.aim())
	check(car.to_local(packed_bed.position).x<1.1 and packed_bed.hp>0,"tow large parcel across open sill")
	act("drop")
	w.cargo.remove(76)
	p.position=car.to_global(Vector3(0,0,-5.78))
	point(car.to_global(u.MOTOR))
	act("use")
	check(u.opened,"open maintenance cover")
	if w.cargo.goods.has(48):
		var motor=w.cargo.goods[48]
		motor.position=car.to_global(Vector3(0,1.1,-4.41))
		motor.gravity_scale=0.
		await tick(2)
		point(motor.position)
		act("grab")
		point(car.to_global(u.MOTOR))
		act("use")
		check(p.held==-1 and u.engine_type==2 and w.cargo.goods.values().any(func(b):return b.get_meta("kind")==19),"physical swap returns old motor")
	GameState.fuel=60.
	u.wear[1]=0.
	check(u.factor()==0.,"failed motor prevents acceleration")
	await tick(3)
	get_tree().quit(1 if failed else 0)
