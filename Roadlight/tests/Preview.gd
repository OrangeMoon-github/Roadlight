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
	if "inspect" not in OS.get_cmdline_user_args():await snap("Title")
	w.menu("solo")
	w.auto_test=true
	w.notice_timer=0
	var p=w.players[1]
	if "inspect" in OS.get_cmdline_user_args():
		await inspect(p)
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
	p.position=Vector3(.08,.02,-175.6)
	w.grid.put(4,2,0,72)
	w.grid.put(19,0,0,89)
	w.grid.put(0,1,0,97)
	w.cargo.create(50,1,Vector3(.3,1.32,-177.68))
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
