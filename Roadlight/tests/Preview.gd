extends Node
var w
func snap(title):
	if w.active:
		var p=w.players[1]
		p.pitch=w.look.y
		p.yaw=w.look.x
		p.update_pose()
	for i in 3:await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://"+title+".png")
	print("Captured ",title)

func _ready():
	SaveSystem.path="user://preview_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	if OS.get_cmdline_user_args().is_empty() or "cabin" in OS.get_cmdline_user_args():await snap("Title")
	w.menu("solo")
	w.auto_test=true
	w.notice_timer=0
	var p=w.players[1]
	if "details" in OS.get_cmdline_user_args():
		await details(p)
		get_tree().quit()
		return
	if "inspect" in OS.get_cmdline_user_args():
		await inspect(p)
		get_tree().quit()
		return
	if "layout" in OS.get_cmdline_user_args() or "guide" in OS.get_cmdline_user_args():
		await layout(p)
		get_tree().quit()
		return
	if "cabin" in OS.get_cmdline_user_args():
		await cabin(p)
		get_tree().quit()
		return
	await snap("Seat")
	p.seat()
	w.look=Vector2(-.422,-.662)
	w.car.operate("lamp")
	await snap("Panel")
	w.car.position=Vector3(0,GameState.elevation(-33.),-33.)
	w.car.rotation.x=.18
	w.look=Vector2(0,.12)
	await snap("Hill")
	w.car.position=Vector3(0,0,-510)
	w.car.rotation=Vector3.ZERO
	w.look=Vector2(0,-.06)
	await snap("Night")
	p.seat()
	w.car.position=Vector3(0,0,-180)
	w.car.rotation=Vector3.ZERO
	p.inside=false
	p.position=Vector3(.08,.02,-173.1)
	w.grid.put(5,2,0,72)
	w.grid.put(25,0,0,89)
	w.grid.put(0,1,0,97)
	w.cargo.create(50,1,Vector3(.3,1.32,-175.18))
	p.held=50
	p.turn=1
	var b=w.cargo.goods[50]
	b.gravity_scale=0
	b.set_meta("holder",1)
	w.last_station=1
	w.look=Vector2(-.24,-.345)
	p.pitch=w.look.y
	p.yaw=w.look.x
	w.notice_timer=0
	await snap("Load")
	w.cargo.remove(50)
	p.held=-1
	p.position=Vector3(6.4,0,-185.2)
	w.look=Vector2(2.205,-.06)
	await snap("Rig")
	get_tree().quit()

func aim_at(p,where):
	var dir=(where-p.eye()).normalized()
	w.look=Vector2(atan2(-dir.x,-dir.z),asin(dir.y))

func inspect(p):
	p.inside=false
	p.position=Vector3(-3.02,0,1.4)
	for i in 3:
		var b=w.cargo.goods[i]
		b.position=Vector3(-4.52,.01+w.cargo.TYPES[i].height*.5,1.4+(i-1)*.86)
		b.rotation.y=.21-i*.3
	for i in 8:await get_tree().physics_frame
	aim_at(p,w.cargo.goods[1].position)
	await snap("Inspect")
	assert(w.ui.inspector.focus==1)
	var motor=w.cargo.goods[2]
	# Release a falling load next to the one the camera is looking at.
	motor.position.y=1.27
	motor.rotation=Vector3.ZERO
	motor.sleeping=false
	motor.linear_velocity=Vector3(0,-8,0)
	for i in 40:
		await get_tree().physics_frame
		if motor.hp<100:break
	print("Impact hp ",motor.hp)
	await snap("Impact")
	print("Impact bars ",w.ui.inspector.bars.size())
	aim_at(p,motor.position)
	await snap("Motor")

func cabin(p):
	p.offset=Vector3(.05,.72,-.95)
	p.update_pose()
	aim_at(p,Vector3(0,1.62,1.68))
	await snap("Cabin")
	w.act(p,"hammer",0)
	aim_at(p,Vector3(1.,1.43,1.18))
	await snap("Hammer")
	w.act(p,"next",0)
	aim_at(p,w.car.to_global(Vector3(-.47,.72,2.17)))
	await snap("Install")
	w.act(p,"throw",0)
	p.life.food=55.
	p.life.hp=49.
	w.tablet.toggle(true)
	w.tablet.selected=2
	w.tablet.turn=1
	get_viewport().warp_mouse(Vector2(580,354))
	await snap("Tablet")
	w.tablet.toggle(false)
	w.act(p,"hammer",0)
	w.car.cabin.open=true
	p.offset=Vector3(0,.72,.25)
	p.update_pose()
	aim_at(p,Vector3(0,2.38,1.6))
	await snap("Ladder")
	p.roof=true
	p.offset=Vector3(.27,3.04,-.58)
	p.update_pose()
	aim_at(p,Vector3(-.45,3.05,1.36))
	await snap("Roof")
	p.roof=false
	p.inside=false
	p.position=Vector3(7.64,1.02,-6.23)
	aim_at(p,Vector3(0,1.42,1.13))
	await snap("Camper")
	p.position=Vector3(5.19,0.,2.22)
	aim_at(p,w.supplies.goods[1].global_position+Vector3.UP*.18)
	await snap("Supplies")

func layout(p):
	p.offset=Vector3(.05,.72,-.95)
	p.update_pose()
	aim_at(p,Vector3(0,1.62,1.68))
	if "guide" not in OS.get_cmdline_user_args():await snap("Cabin")
	p.offset=Vector3(0,.72,1.89)
	p.update_pose()
	aim_at(p,Vector3(0,.711,3.72))
	if "guide" not in OS.get_cmdline_user_args():await snap("EmptyDeck")
	p.pitch=w.look.y
	p.yaw=w.look.x
	p.update_pose()
	var b=w.cargo.create(50,1,p.eye()+Vector3(0,-.77,.82))
	b.gravity_scale=0
	b.set_meta("holder",1)
	p.held=50
	p.turn=1
	for i in 32:await get_tree().physics_frame
	await snap("CargoGuide")
	if "guide" in OS.get_cmdline_user_args():return
	w.act(p,"use",0)
	await snap("LoadedDeck")
	w.notice_timer=0
	p.offset=Vector3(0,.72,2.49)
	p.update_pose()
	aim_at(p,Vector3(-.92,1.35,.74))
	await snap("Bed")
	aim_at(p,Vector3(1.03,1.646,1.))
	await snap("Kitchen")

func details(p):
	var room=w.car.cabin
	await snap("Seat")
	p.seat()
	w.look=Vector2(1.12,-.69)
	await snap("DriverSide")
	p.seat()
	p.offset=Vector3(-.18,.72,.12)
	p.update_pose()
	aim_at(p,room.models[3].global_position)
	await snap("Fan")
	w.act(p,"hammer",0)
	await snap("FanHammer")
	w.act(p,"hammer",0)
	p.offset=Vector3(0,.72,2.49)
	p.update_pose()
	aim_at(p,Vector3(-.92,1.35,.74))
	await snap("Bed")
	aim_at(p,Vector3(1.03,1.646,1.))
	await snap("Kitchen")
	p.offset=Vector3(.05,.72,-.95)
	p.update_pose()
	w.act(p,"hammer",0)
	aim_at(p,Vector3(1.,1.43,1.18))
	await snap("Hammer")
	w.act(p,"hammer",0)
	room.open=true
	p.offset=Vector3(0,.72,.25)
	p.update_pose()
	aim_at(p,Vector3(0,2.38,1.6))
	while room.extension<1.:await get_tree().physics_frame
	await snap("Ladder")
