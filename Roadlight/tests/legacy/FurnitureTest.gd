extends Node
var w
var p
var room
var failed=false

func check(value,description):
	if !value:failed=true
	print("PASS " if value else "FAIL ",description)

func ticks(n):
	for i in n:await get_tree().physics_frame

func aim(local):
	p.update_pose()
	var dir=(w.car.to_global(local)-p.eye()).normalized()
	p.pitch=asin(dir.y)
	p.yaw=atan2(-dir.x,-dir.z)-w.car.rotation.y
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)

func act(action="use"):
	w.act(p,action,0)

func mouse(down):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	Input.parse_input_event(e)
	await ticks(3)

func _ready():
	SaveSystem.path="user://furniture_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	room=w.car.cabin
	p.offset=Vector3(0,.72,-.2)
	var fan=room.pieces[3]
	var before=fan.hp
	aim(fan.pos)
	await ticks(6)
	var f=room.inspect_piece(3)
	check("需要通电" in "".join(f.rows) and "°C" not in "".join(f.rows),"electric card hides cooling numbers")
	check("通电" not in "".join(room.inspect_piece(0).rows),"passive furniture omits power row")
	check(room.Spec.temperature_label(86)=="温度很高","cargo thermometer redaction")
	var normal=room.Spec.SPECS[3].cool
	fan.grade=2
	fan.on=true
	check(room.effects(0).cool==normal,"rarity independent of runtime parameters")
	room.zone.humidity=.8
	check("湿润" in room.inspect_piece(3).info,"humidity interface")
	room.zone.humidity=0.
	room.damage(3,200)
	check(fan.hp==0 and !fan.on and !w.utility.powered(3),"zero health disconnects operation")
	act("weld")
	act("grab")
	check(p.work.is_empty() and p.life.parts==30,"certificate lock")
	p.life.certificate=2
	p.life.parts=0
	act("grab")
	check(p.work.is_empty(),"insufficient material")
	p.life.parts=30
	await mouse(true)
	await ticks(86)
	await mouse(false)
	check(p.work.is_empty() and fan.hp>0 and fan.hp<before and p.life.parts==27,"release keeps partial repair")
	check(p.life.condition(7)<100 and p.life.condition(7)>88,"continuous welder wear")
	act("grab")
	room.work.step(p,5.)
	check(fan.hp==before and !fan.paid and p.life.parts==27,"resume without double payment")
	act("hammer")
	await mouse(true)
	await ticks(62)
	await mouse(false)
	check(p.work.is_empty() and fan.placed and fan.hp==before and p.life.condition(6)<100,"release cancels hammer without furniture damage")
	var h=p.life.condition(6)
	var kg=w.rig.mass
	var moment=w.rig.moment
	await mouse(true)
	await ticks(304)
	await mouse(false)
	check(!fan.placed and room.Packing.boxed(room,3) and fan.hp==before,"five second removal")
	check(p.life.condition(6)==h-7,"hammer consumed seven")
	check(is_equal_approx(kg-w.rig.mass,6.) and moment!=w.rig.moment,"weight and center updated")
	for body in w.cargo.goods.values():
		if body.get_meta("kind")==6:w.cargo.remove(body.get_meta("cid"))
	check(w.grid.put(0,6,0,10),"secure protected crate")
	w.grid.shock(4.)
	check(fan.hp==before and w.grid.loads[0].hp==3,"shield first")
	w.grid.shock(4.)
	check(w.grid.loads[0].hp==0 and fan.hp==before-4 and room.Packing.boxed(room,3),"overflow damages contents only")
	w.grid.shock(4.)
	check(fan.hp==before-11,"unprotected impacts reach furniture")
	SaveSystem.save_station(w.grid,w.cargo)
	var data=SaveSystem.read_station()
	check(data.has("survivor") and data.cabin[6][8]==before-11,"damage persisted")
	if data:
		var bag=preload("res://scripts/Survival.gd").new()
		bag.sync(data.survivor)
		check(bag.certificate==2 and bag.parts==27 and bag.condition(6)==h-7,"tools and certificate persistence")
		w.grid.clear_all()
		w.grid.sync(data.grid)
		check(w.grid.loads[0].hp==0 and room.Packing.boxed(room,3),"exhausted shield survives reload")
	w.grid.clear_all()
	aim(Vector3(1.445,2.18,1.391))
	p.plan=3
	act("use")
	room.work.step(p,5.)
	check(fan.placed and fan.hp==before-11,"install retains existing damage")
	var old=room.pack()
	for j in range(3,old.size()):old[j].resize(8)
	room.sync(old)
	check(fan.hp==before,"legacy assembly imports with full condition")
	p.life.spend_tool(6,99)
	check(!p.life.has_kind(6),"spent tool leaves pack")
	GameState.parked=true
	room.service(p,64)
	check(p.life.has_kind(6),"test depot supplies replacement")
	var money=GameState.credits
	room.service(p,5)
	check(room.pieces[5].sold and GameState.credits==money+20,"sell stored item")
	GameState.credits=30
	room.service(p,5)
	check(!room.pieces[5].sold and GameState.credits==0,"buy back unique serial")
	var ext=room.bounds(15,Vector3(-1.62,1.94,2.53),0)
	check(w.rig.free_surface(ext,15,0,-1),"wall hanging fits exterior")
	room.damage(3,30)
	GameState.credits=15
	room.service(p,19)
	check(fan.hp<before and GameState.credits==15,"remote service unavailable")
	w.car.position.z=-GameState.LAST
	p.update_pose()
	room.service(p,19)
	check(fan.hp==before and GameState.credits==0,"city repair bypasses certificate")
	get_tree().quit(1 if failed else 0)
