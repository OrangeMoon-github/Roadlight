extends Node
var w
var p
var failed=false
func check(ok,msg):
	if ok:print("PASS ",msg)
	else:
		failed=true
		print("FAIL ",msg," pos ",p.position," rv ",w.car.position," angle ",p.yaw," ",w.look," target ",w.car.target(p))

func wait_ticks(ticks):
	for i in ticks:await get_tree().physics_frame

func key(code,down):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	await wait_ticks(3)

func tap(code):
	await key(code,true)
	await key(code,false)

func aim_at(pt):
	var dir=(pt-p.eye()).normalized()
	w.look=Vector2(atan2(-dir.x,-dir.z)-(w.car.rotation.y if p.inside else 0.),asin(dir.y))
	await wait_ticks(3)

func _ready():
	SaveSystem.path="user://key_m2_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	await get_tree().process_frame
	w.ui.options[0].pressed.emit()
	p=w.players[1]
	await wait_ticks(8)
	check(w.car.contacts==4 and absf(w.car.position.y)<.03,"four springs settled")
	check(!p.driving() and w.car.target(p)=="seat","start facing seat")
	check(!w.ui.inspector.control_tip.is_empty(),"floating seat label")
	await key(KEY_TAB,true)
	await wait_ticks(18)
	check(w.kit.radial,"long press brings up favorites")
	var motion=InputEventMouseMotion.new()
	motion.relative=Vector2(120,0)
	Input.parse_input_event(motion)
	await wait_ticks(2)
	await key(KEY_TAB,false)
	check(!w.kit.radial and p.hammer,"release equips item under cursor")
	await tap(KEY_4)
	check(p.wire_tool and !p.hammer,"number shortcut equips connector")
	await tap(KEY_R)
	check(p.signal_mode,"connector switches to control wiring")
	await tap(KEY_G)
	check(p.gear==1,"G equips assembly gun")
	await tap(KEY_RIGHT)
	check(p.gear==2,"next module via right arrow")
	await tap(KEY_LEFT)
	check(p.gear==1,"previous module via left arrow")
	await tap(KEY_H)
	await tap(KEY_RIGHT)
	check(p.hammer and p.plan==5,"next furniture via right arrow")
	await tap(KEY_LEFT)
	check(p.plan==-1,"previous furniture via left arrow")
	await tap(KEY_V)
	check(p.gear==w.rig.WELD,"V selects welding torch")
	await tap(KEY_V)
	check(p.gear==-1,"put away welding torch")
	await tap(KEY_E)
	check(p.driving(),"seat")
	for c in w.car.controls:
		if c.key in ["aux1","aux2"] or c.p.z> -2. or c.key=="leave":continue
		await aim_at(w.car.to_global(c.p))
		check(w.car.target(p)==c.key,c.key)
		await tap(KEY_E)
		if c.key=="lamp":check(w.ui.inspector.control_tip.get("lit",false),"switch badge updates")
	await wait_ticks(28)
	check(!w.car.opened[0] and !w.car.opened[1] and w.car.headlights and w.car.horn_serial==1,"dash states")
	w.grid.put(0,2)
	w.look=Vector2.ZERO
	await key(KEY_W,true)
	var max_y=0.
	var pitch=0.
	for i in 360:
		await wait_ticks(1)
		max_y=maxf(max_y,w.car.position.y)
		pitch=maxf(pitch,absf(w.car.rotation.x))
	print("hill ",max_y," ",pitch," car ",w.car.position)
	check(max_y>4. and pitch>.13 and w.car.position.z< -54.,"hill")
	for i in 800:
		if w.car.position.z< -188:break
		await wait_ticks(1)
	check(w.car.position.z< -186 and w.car.speed>0 and w.cargo.goods.has(10),"passed depot without stopping")
	check(w.grid.loads.has(0) and w.grid.loads[0].hp==100,"normal hill driving protects loads")
	for wheel in w.car.wheels.values():check(wheel.tire.hp==100,"normal hill driving protects "+wheel.slot)
	await key(KEY_W,false)
	await tap(KEY_E)
	check(!p.driving() and w.car.speed>0,"leave driver while moving")
	await wait_ticks(65)
	check(absf(w.car.speed)<.1,"unoccupied braking")
	w.look=Vector2.ZERO
	await key(KEY_S,true)
	await wait_ticks(9)
	await key(KEY_S,false)
	await key(KEY_D,true)
	await wait_ticks(23)
	await key(KEY_D,false)
	check(p.inside,"closed side blocks")
	await aim_at(w.car.to_global(Vector3(1.33,1.64,-1.155)))
	await tap(KEY_E)
	await wait_ticks(28)
	check(w.car.opening[0]>.95,"lever opened")
	w.look=Vector2.ZERO
	await key(KEY_D,true)
	await wait_ticks(27)
	await key(KEY_D,false)
	await wait_ticks(23)
	check(!p.inside,"walk through side")
	var floor_h=p.position.y
	await tap(KEY_SPACE)
	await wait_ticks(12)
	check(p.position.y>floor_h+.72,"outside jump")
	await wait_ticks(42)
	await key(KEY_A,true)
	await wait_ticks(34)
	await key(KEY_A,false)
	check(p.inside,"reboard")
	get_tree().quit(1 if failed else 0)
