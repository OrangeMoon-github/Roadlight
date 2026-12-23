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

func click(side,cell):
	var tab=w.tablet
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=tab.origin()+tab.BINS[side]+Vector2(cell%8,cell/8)*tab.CELL+Vector2(15,18)
		tab.handle(e)
		await ticks(2)

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	w.tablet.handle(e)
	await ticks(2)

func storage():
	for k in [6,7,8,0,1]:
		p.offset=Vector3(.03,.72,.48 if k!=8 else -.13)
		var at=room.pieces[k].pos
		if k==0:at=Vector3(.75,1.,1.21)
		if k==1:at=Vector3(-.57,.91,.68)
		aim(at)
		act()
		check(w.tablet.locker==k and w.tablet.opened,"open storage "+str(k))
		w.tablet.toggle(false)
		p.sleeping=false
	p.offset=Vector3(0,.72,.15)
	aim(room.pieces[6].pos)
	act()
	await ticks(14)
	var inv=room.lockers[6]
	await click(0,20)
	await key(KEY_R)
	await click(1,39)
	check(inv.items.is_empty() and p.life.items.size()==6,"edge rejects rotated bottle")
	await click(1,4)
	check(inv.items==[[4,4,1]] and p.life.items.size()==5,"rotated deposit")
	await click(0,0)
	await click(1,5)
	check(inv.items.size()==1 and p.life.items.size()==5,"overlap rejected")
	await key(KEY_E)
	check(inv.items.has([0,0,0]) and inv.items.size()==2,"quick deposit")
	await click(1,0)
	await key(KEY_E)
	check(inv.items==[[4,4,1]] and p.life.items.size()==5,"quick withdraw")
	await key(KEY_ESCAPE)
	var request=room.Inventory.command(6,1,0,[4,4,1],32,1)
	aim(room.pieces[7].pos)
	w.act(p,"store",request)
	check(inv.items.size()==1 and room.lockers[7].items.is_empty(),"wrong target rejected")
	aim(room.pieces[6].pos)
	act("hammer")
	act("grab")
	check(room.pieces[6].wear==0 and inv.items.size()==1,"cannot dismantle occupied cabinet")
	act("hammer")
	w.car.refinery.opened=true
	SaveSystem.save_station(w.grid,w.cargo)
	var save=SaveSystem.read_station()
	check(save.get("version")==6,"new save valid")
	inv.items.clear()
	w.car.refinery.opened=false
	w.cargo.clear_all()
	SaveSystem.restore(save,w.grid,w.cargo)
	check(inv.items==[[4,4,1]] and w.car.refinery.opened,"cabinet and cap survive disk round trip")
	w.act(p,"store",request)
	w.act(p,"store",request)
	check(inv.items.is_empty() and p.life.items.size()==6,"duplicate request transfers once")
	act("hammer")
	for i in 3:
		act("grab")
		await ticks(21)
	check(!room.pieces[6].placed,"empty cabinet reclaimed")
	act("prev")
	aim(Vector3(1.445,2.676,1.26))
	act()
	check(room.pieces[6].placed,"cabinet mounts on wall")
	act("hammer")
	save.version=5
	save.survivor[3]=Array(save.survivor[3])
	save.cabin.resize(9)
	save.erase("storage")
	save.erase("cap")
	var file=FileAccess.open(SaveSystem.path,FileAccess.WRITE)
	file.store_string(JSON.stringify(save))
	file.close()
	var old=SaveSystem.read_station()
	check(old.get("version")==5,"M3.2 save accepted")
	room.reset()
	w.cargo.clear_all()
	SaveSystem.restore(old,w.grid,w.cargo)
	check(room.pieces.size()==9 and room.pieces[6].placed and room.lockers[6].items.is_empty(),"old save gains empty lockers")

func fill():
	var cap=w.car.refinery
	p.inside=false
	p.position=Vector3(4.33,.02,1.75)
	w.cargo.clear_all()
	cap.opened=false
	aim(cap.position)
	var fuel=GameState.fuel
	var b=w.cargo.create(50,0,cap.staged())
	b.set_meta("released",Engine.get_physics_frames())
	await ticks(3)
	check(w.cargo.goods.has(50) and GameState.fuel==fuel,"closed cap blocks cargo")
	w.cargo.remove(50)
	act()
	await ticks(26)
	check(cap.opened and cap.hinge.rotation.z>1.5,"physical lid opens")
	for i in 3:
		b=w.cargo.create(50,i,cap.staged()+Vector3.RIGHT*.625)
		b.gravity_scale=0
		aim(w.car.to_local(b.position))
		await ticks(3)
		act("grab")
		check(p.held==50,"gravity grab "+str(i))
		aim(cap.position)
		await ticks(26)
		check(w.cargo.goods.has(50) and GameState.fuel==fuel,"held load never auto-consumed")
		act(["use","throw","drop"][i])
		await ticks(5)
		fuel+=w.cargo.TYPES[i].liters
		check(!w.cargo.goods.has(50) and p.held<0 and GameState.fuel==fuel,"fuel via "+["place","throw","drop"][i])
		if w.cargo.goods.has(50):w.cargo.remove(50)
	GameState.fuel=100.
	b=w.cargo.create(51,1,cap.staged())
	b.set_meta("released",Engine.get_physics_frames())
	await ticks(3)
	check(w.cargo.goods.has(51) and GameState.fuel==100.,"full tank preserves item")
	w.cargo.remove(51)
	GameState.fuel=96.
	b=w.cargo.create(52,0,cap.staged()+Vector3.RIGHT*1.2)
	b.gravity_scale=0
	b.linear_velocity=Vector3.LEFT*15.
	b.set_meta("released",Engine.get_physics_frames())
	await ticks(9)
	check(!w.cargo.goods.has(52) and GameState.fuel==100.,"flying item enters port and fuel clamps")
	w.car.speed=4.
	await ticks(2)
	check(!cap.opened,"moving vehicle closes cap")
	check(w.car.cluster.last[0]>0 and w.car.cluster.last[1]==100,"instrument refresh")
	check(w.car.mirrors.feeds.size()==3,"three rear views")
	for data in w.car.mirrors.feeds:
		check((data[1].cull_mask&data[2].layers)==0,"mirror excludes display surfaces")

func _ready():
	SaveSystem.path="user://motor_test_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	await ticks(15)
	p=w.players[1]
	room=w.car.cabin
	await storage()
	await fill()
	get_tree().quit(1 if failed else 0)
