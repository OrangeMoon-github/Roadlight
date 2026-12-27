extends Node
var w
var p
var car
var failed=false

func check(ok,msg):
	if ok:print("PASS ",msg)
	else:
		failed=true
		print("FAIL ",msg," pos ",p.position," rv ",w.car.position," angle ",p.yaw," ",w.look," target ",w.car.target(p))

func wait_ticks(n):
	for i in n:await get_tree().physics_frame

func key(code,down):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	await wait_ticks(3)

func tap(code):
	await key(code,true)
	await key(code,false)

func settle_doors():
	var b=w.car.rig
	if b and b.art and is_instance_valid(b.art):
		for i in 140:b.art.animate(1./60.)

func aim_local(pt):
	var eye_local=w.car.to_local(p.eye())
	var d=(pt-eye_local).normalized()
	w.look=Vector2(atan2(-d.x,-d.z),asin(d.y))
	await wait_ticks(3)

func _ready():
	SaveSystem.path="user://buildplay_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	await get_tree().process_frame
	w.ui.options[0].pressed.emit()
	p=w.players[1]
	car=w.car
	var room=car.cabin
	var build=car.rig
	var u=w.utility
	await wait_ticks(28)
	check(car.contacts==4 and absf(car.position.y)<.006,"four springs settle at new default mass")
	# cab windows visible, plugs and legacy coach decorations hidden
	var plug=car.shell.find_child("CabPlugL",true,false)
	var pane=car.shell.find_child("Pane_001",true,false)
	var pane2=car.shell.find_child("Pane_002",true,false)
	var coach=car.shell.find_child("CoachTour",true,false)
	var rear_belt=car.shell.find_child("BeltSide",true,false)
	var cab_belt=car.shell.find_child("BeltSide_001",true,false)
	check(plug!=null and !plug.visible,"cab window plug hidden")
	check(pane!=null and pane.visible and pane2!=null and pane2.visible,"both cab side windows visible")
	check(coach!=null and !coach.visible and rear_belt!=null and !rear_belt.visible,"legacy coach shell and rear trim hidden")
	check(cab_belt!=null and cab_belt.visible,"cab side belt trim retained")
	# walk from cabin into cab aisle through the open front (no blocking wall)
	w.look=Vector2.ZERO
	await wait_ticks(3)
	await key(KEY_W,true)
	for i in 90:
		await wait_ticks(1)
		if p.offset.z<-1.05:break
	await key(KEY_W,false)
	check(p.inside and p.offset.z<-1.05,"walk from cabin into cab aisle to reach driver seat")
	# drive
	var seat_ctrl={}
	for c in car.controls:
		if c.key=="seat":seat_ctrl=c
	await aim_local(seat_ctrl.p)
	check(car.target(p)=="seat","aim seat control")
	await tap(KEY_E)
	check(p.driving(),"E enters driver seat")
	await key(KEY_W,true)
	await wait_ticks(150)
	await key(KEY_W,false)
	check(car.position.z< -8. and car.speed>1.,"W drives forward along road")
	await key(KEY_S,true)
	var stopped=false
	for i in 180:
		await wait_ticks(1)
		if GameState.parked:
			stopped=true
			break
	await key(KEY_S,false)
	await wait_ticks(20)
	check(stopped and GameState.parked and absf(car.speed)<.15,"S brakes and parks")
	await tap(KEY_E)
	check(!p.driving(),"E leaves driver seat while parked")
	await wait_ticks(5)
	# God view editor replaces first-person assembly
	await tap(KEY_G)
	check(w.editor.active,"G opens god-view build editor while parked")
	await tap(KEY_G)
	check(!w.editor.active,"G closes editor")
	# direct E on installed door
	build.toggle_door_group("side",false)
	settle_doors()
	var door=null
	for e in build.extensions:
		if e.def=="door_side" and e.face=="x+":
			door=e
	check(door!=null and !door.open,"side door closed for direct interaction")
	p.offset=Vector3(-.2,.72,-.06)
	p.update_pose()
	var info=build.face_info(door.host,door.face)
	var center=build.face_point(info,door.u,door.v)
	await aim_local(center)
	check(build.aimed_extension(p)==door.uid,"crosshair sees installed door collider")
	w.act(p,"use",0)
	check(door.open,"E on closed door opens it directly")
	settle_doors()
	await wait_ticks(2)
	# walk out through arbitrary open door and reboard
	p.offset=Vector3(1.0,.72,-.06)
	p.update_pose()
	w.look=Vector2.ZERO
	await wait_ticks(4)
	await key(KEY_D,true)
	for i in 40:
		await wait_ticks(1)
		if !p.inside:break
	await key(KEY_D,false)
	check(!p.inside,"walk out through open side door")
	await wait_ticks(20)
	await key(KEY_A,true)
	for i in 80:
		await wait_ticks(1)
		if p.inside:break
	await key(KEY_A,false)
	check(p.inside,"walk back in through open side door")
	# power, solar, storage, cooking through new furniture system
	await wait_ticks(2)
	check(u.powered(2) and u.powered(10) and u.powered(11) and u.powered(12),"default furniture wired to house battery")
	u.tick(1.)
	check(u.production>=120.,"solar furniture generates power")
	var lamp=room.pieces[2]
	check(lamp.placed and lamp.on,"warm ceiling lamp initially on")
	u.switch_device(2)
	check(!room.pieces[2].on,"dashboard/control wiring toggles furniture by serial")
	u.switch_device(2)
	# cooktop
	p.offset=Vector3(.25,.72,1.65)
	p.update_pose()
	await aim_local(room.pieces[10].pos)
	check(room.hit(p)==10,"aim hits cooktop furniture")
	w.act(p,"use",0)
	check(!p.cook.is_empty(),"E on powered cooktop opens cooking")
	w.act(p,"drop",0)
	check(p.cook.is_empty(),"Q exits cooking")
	# locker via E
	p.offset=Vector3(-.45,.72,1.0)
	p.update_pose()
	await aim_local(room.pieces[11].pos)
	check(room.hit(p)==11,"aim hits fridge")
	w.act(p,"use",0)
	check(w.tablet.opened and w.tablet.locker==11,"E opens fridge storage tablet")
	w.tablet.toggle(false)
	print("BUILD GAMEPLAY TEST DONE failed=",failed)
	get_tree().quit(1 if failed else 0)
