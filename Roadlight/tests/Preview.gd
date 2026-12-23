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
	if OS.get_cmdline_user_args().is_empty() or "cabin" in OS.get_cmdline_user_args() or "showroom" in OS.get_cmdline_user_args() or "axles" in OS.get_cmdline_user_args():await snap("Title")
	if "cover" in OS.get_cmdline_user_args():
		await snap("Title")
		get_tree().quit()
		return
	w.menu("solo")
	w.auto_test=true
	w.notice_timer=0
	var p=w.players[1]
	if "freebuild" in OS.get_cmdline_user_args():
		await freebuild(p)
		get_tree().quit()
		return
	if "workshop" in OS.get_cmdline_user_args():
		await workshop(p)
		get_tree().quit()
		return
	if "modules" in OS.get_cmdline_user_args():
		await modules(p)
		get_tree().quit()
		return
	if "field" in OS.get_cmdline_user_args():
		await field(p)
		get_tree().quit()
		return
	if "axles" in OS.get_cmdline_user_args():
		await axles(p)
		get_tree().quit()
		return
	if "showroom" in OS.get_cmdline_user_args():
		await showroom(p)
		get_tree().quit()
		return
	if "inventory" in OS.get_cmdline_user_args():
		await inventory(p)
		get_tree().quit()
		return
	if "cockpit" in OS.get_cmdline_user_args():
		await cockpit(p)
		get_tree().quit()
		return
	if "motor" in OS.get_cmdline_user_args():
		await motor(p)
		get_tree().quit()
		return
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
	w.module_view.clear()
	w.flux.hide()
	w.act(p,"throw",0)
	p.life.food=55.
	p.life.hp=49.
	w.tablet.toggle(true)
	w.tablet.picked=p.life.items[2].duplicate()
	w.tablet.dragging=true
	w.tablet.turn=1
	w.tablet.pointer=Vector2(580,354)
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

func motor(p):
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	p.seat()
	w.look=Vector2(-.44,-.51)
	await snap("Dash")
	w.look=Vector2(.985,-.03)
	await snap("Mirror")
	w.look=Vector2(-.38,.168)
	await snap("Rear")
	p.seat()
	w.car.position=Vector3(0,0,-180)
	w.car.rotation=Vector3.ZERO
	p.inside=false
	p.position=Vector3(8.65,.04,-188.)
	w.camera.fov=42
	aim_at(p,Vector3(0,1.55,-179.7))
	await snap("Coach")

func showroom(p):
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	w.set_process(false)
	w.set_physics_process(false)
	w.gun.hide()
	w.ui.game.hide()
	w.camera.position=Vector3(9.56,2.64,-9.8)
	w.camera.fov=31
	w.camera.look_at(Vector3(0,1.43,.11))
	await snap("Tour")
	w.camera.position=Vector3(2.78,1.52,-5.71)
	w.camera.fov=46
	w.camera.look_at(Vector3(.73,1.25,-3.46))
	w.car.operate("lamp")
	await snap("Beam")
	w.car.operate("lamp")
	w.camera.position=Vector3(.16,2.14,-1.117)
	w.camera.fov=77
	w.camera.look_at(Vector3(0,1.87,1.19))
	await snap("Salon")
	w.set_process(true)
	w.set_physics_process(true)
	w.ui.game.show()
	w.camera.fov=70.
	p.offset=Vector3(-.1,.72,.63)
	p.update_pose()
	aim_at(p,w.car.cabin.pieces[6].pos)
	await snap("Locker")
	w.act(p,"use",0)
	w.car.cabin.lockers[6].items=[[2,0,0],[3,20,0],[4,7,0],[1,25,0]]
	await snap("Storage")
	w.tablet.toggle(false)
	p.inside=false
	p.position=Vector3(3.46,0,1.28)
	aim_at(p,w.car.refinery.global_position)
	await snap("Cap")
	w.act(p,"use",0)
	await snap("Fuel")

func cockpit(p):
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	w.ui.game.hide()
	w.set_process(false)
	w.camera.position=Vector3(.72,1.957,-.132)
	w.camera.fov=57.
	w.camera.look_at(Vector3(.005,1.709,-2.347))
	w.car.mirrors.update_feeds(1.,w.camera,true)
	await snap("Lounge")
	w.set_process(true)
	w.camera.fov=74
	p.seat()
	w.look=Vector2(-.411,-.499)
	await snap("Wheel")
	w.ui.game.show()
	aim_at(p,w.car.to_global(w.car.controls[2].p))
	await snap("Buttons")
	w.look=Vector2(0.,-.06)
	await snap("Sight")

func inventory(p):
	var tab=w.tablet
	p.life.food=65.
	p.life.hp=71.
	tab.toggle(true)
	tab.age=1.
	tab.pointer=tab.origin()+tab.GRID+Vector2(5.65,1.5)*tab.TILE
	await snap("Hover")
	for state in [true,false]:
		var button=InputEventMouseButton.new()
		button.position=tab.pointer
		button.button_index=MOUSE_BUTTON_LEFT
		button.pressed=state
		tab.handle(button)
	tab.pointer=tab.origin()+tab.menu_pos+Vector2(50,62)
	await snap("Actions")
	tab.toggle(false)
	p.offset=Vector3(0,.72,.1)
	p.update_pose()
	aim_at(p,w.car.cabin.pieces[6].pos)
	p.yaw=w.look.x
	p.pitch=w.look.y
	p.update_pose()
	w.act(p,"use",0)
	tab.age=1.
	for i in 3:await get_tree().process_frame
	w.car.cabin.lockers[6].items=[[2,0,0],[3,20,0],[1,25,0]]
	var press=InputEventMouseButton.new()
	press.position=tab.origin()+tab.BINS[0]+Vector2(4.5,2.5)*tab.CELL
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	tab.handle(press)
	var motion=InputEventMouseMotion.new()
	motion.position=tab.origin()+tab.BINS[1]+Vector2(6.5,1.5)*tab.CELL
	get_viewport().warp_mouse(motion.position)
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	tab.handle(motion)
	await snap("Drag")

func axles(p):
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	w.set_physics_process(false)
	w.set_process(false)
	w.gun.hide()
	w.ui.game.hide()
	w.camera.position=Vector3(8.33,2.28,-8.51)
	w.camera.fov=31.
	w.camera.look_at(Vector3(0,1.41,.51))
	await snap("Short")
	w.camera.position=Vector3(5.98,1.19,-3.71)
	w.camera.fov=37.
	w.camera.look_at(Vector3(1.35,.934,-2.224))
	await snap("Strut")
	w.camera.position=Vector3(-11.75,1.56,.90)
	w.camera.fov=31.
	w.camera.look_at(Vector3(0,1.51,.97))
	await snap("Profile")
	w.camera.position=Vector3(2.78,1.52,-5.18)
	w.camera.fov=46
	w.camera.look_at(Vector3(.73,1.23,-3.33))
	w.car.operate("lamp")
	await snap("Beam")
	w.car.operate("lamp")
	p.inside=false
	p.position=Vector3(3.89,0,-2.53)
	aim_at(p,w.car.wheels.RF.hub.global_position)
	w.camera.fov=62.
	w.set_process(true)
	w.set_physics_process(true)
	w.ui.game.show()
	await snap("Tire")

func field(p):
	w.set_physics_process(false)
	w.set_process(false)
	w.gun.hide()
	w.ui.game.hide()
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	w.camera.position=Vector3(8.33,2.28,-8.51)
	w.camera.fov=31.
	w.camera.look_at(Vector3(0,1.41,.51))
	await snap("Tour")
	w.camera.position=Vector3(5.01,1.66,-2.22)
	w.camera.fov=42.
	w.camera.look_at(Vector3(1.54,1.53,-.45))
	await snap("Jamb")
	w.camera.position=Vector3(2.11,1.71,10.02)
	w.camera.fov=39.
	w.camera.look_at(Vector3(0,1.53,5.71))
	await snap("RearJamb")
	w.camera.position=Vector3(-.49,1.84,-.15)
	w.camera.fov=62.
	w.camera.look_at(Vector3(1.61,1.67,-.55))
	await snap("Seal")
	w.camera.position=Vector3(.17,1.83,3.15)
	w.camera.look_at(Vector3(0,1.69,5.7))
	await snap("RearSeal")
	p.inside=false
	p.position=Vector3(4.96,.018,-1.71)
	w.camera.fov=64.
	w.ui.game.show()
	w.set_process(true)
	w.notice_timer=0
	point_field(p,w.car.leaf_hits[0].to_global(Vector3(.32,0,0)))
	w.act(p,"grab",0)
	for j in 3:w.act(p,"closer",0)
	for i in 45:w.car.controls_tick(1./60.)
	print("Door angle ", w.car.opening[0]*180," held ",p.held)
	await snap("Tether")
	w.act(p,"drop",0)
	p.position=Vector3(4.41,.02,-1.79)
	var barrel=w.props.bodies[260]
	point_field(p,barrel.position+Vector3(.0,.26,.11))
	w.act(p,"grab",0)
	point_field(p,Vector3(6.9,1.62,-2.99))
	for i in 8:
		w.Gun.pull(p,w.cargo.goods,1./60.)
		await get_tree().physics_frame
	print("Barrel ",barrel.position," held ",p.held)
	await snap("Lift")

func point_field(p,point):
	aim_at(p,point)
	p.yaw=w.look.x
	p.pitch=w.look.y
	p.update_pose()

func modules(p):
	GameState.parked=true
	w.set_physics_process(false)
	w.set_process(false)
	w.gun.hide()
	w.ui.game.hide()
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	w.camera.position=Vector3(8.33,2.28,-8.51)
	w.camera.fov=31.
	w.camera.look_at(Vector3(0,1.41,.51))
	await snap("Standard")
	var rig=w.rig
	rig.remove({"id":7,"leaf":0})
	rig.remove({"id":14,"leaf":-1})
	await snap("Blank")
	p.inside=false
	p.position=Vector3(-4.95,0,2.13)
	p.gear=1
	point_field(p,Vector3(-1.5,1.77,2.13))
	w.set_process(true)
	w.ui.game.show()
	w.camera.fov=64.
	await snap("Assembly")
	w.module_view.clear()
	w.flux.hide()
	w.set_process(false)
	w.ui.game.hide()
	w.gun.hide()
	for a in [[5,1,Vector3(1.5,1.75,-.56)],[6,1,Vector3(1.5,2.22,4.12)],[1,-1,Vector3(-1.5,1.77,2.13)],[4,2,Vector3(1.1,1.7,5.7)],[2,0,Vector3(.86,3.08,-.18)],[3,-1,Vector3(-2.8,1.14,2.13)]]:
		p.gear=a[0]
		p.spin=a[0] in [2,5]
		var spec=rig.plan(p,{"at":a[2],"side":a[1],"leaf":-1,"id":1 if a[0]==3 else 0})
		print(rig.commit(spec,p.gear))
	w.camera.position=Vector3(-8.83,3.54,-8.31)
	w.camera.fov=33.
	w.camera.look_at(Vector3(-.45,1.62,.59))
	await snap("Alpine")
	w.camera.position=Vector3(-6.4,2.52,-1.1)
	w.camera.fov=44.
	w.camera.look_at(Vector3(-1.96,1.65,2.12))
	await snap("Annex")
	w.camera.position=Vector3(.49,1.97,2.21)
	w.camera.fov=67.
	w.camera.look_at(Vector3(-2.53,1.66,2.13))
	await snap("Portal")
	p.gear=rig.WELD
	rig.damage(4,61)
	point_field(p,Vector3(-2.89,1.14,2.13))
	w.set_process(true)
	w.ui.game.show()
	w.camera.fov=64.
	await snap("Weld")

func workshop(p):
	w.set_physics_process(false)
	w.notice_timer=0
	p.offset=Vector3(-.22,.72,.78)
	p.update_pose()
	point_field(p,Vector3(1.,1.49,1.53))
	w.camera.fov=66.
	await snap("Cooktop")
	w.kit.radial=true
	w.kit.chosen=3
	await snap("WheelKit")
	w.kit.radial=false
	w.tablet.toggle(true)
	w.tablet.age=1.
	await snap("ToolBag")
	w.tablet.toggle(false)
	p.cook=[2,1,0,.42,1,1.]
	await snap("Kitchen")
	p.cook=[]
	p.offset=Vector3(-.29,.72,1.43)
	p.update_pose()
	point_field(p,Vector3(1.36,2.,2.34))
	w.utility.equip(p,8)
	await snap("Wiring")
	w.utility.equip(p,5)
	w.set_process(false)
	w.ui.game.hide()
	w.gun.hide()
	w.kit.tracer.hide()
	w.flux.hide()
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	w.camera.position=Vector3(8.33,2.28,-8.51)
	w.camera.fov=31.
	w.camera.look_at(Vector3(0,1.41,.51))
	await snap("CleanBody")
	w.cargo.clear_all()
	for i in 3:w.cargo.create(55+i,[5,6,3][i],Vector3(3.8+[.26,.4,.62][i],w.cargo.dimensions([5,6,3][i]).y*.5,.12+i*1.06))
	w.camera.position=Vector3(6.75,1.59,-.81)
	w.camera.fov=38.
	w.camera.look_at(Vector3(4.28,.28,1.13))
	await snap("Crates")

func freebuild(p):
	w.set_physics_process(false)
	w.set_process(false)
	w.ui.game.hide()
	w.gun.hide()
	w.flux.hide()
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	var r=w.rig
	p.inside=false
	p.position=Vector3(6.,0.,0.)
	r.remove({"leaf":0})
	r.remove({"leaf":1})
	r.store_furniture([12,13])
	for row in [[1,-1,Vector3(-1.5,1.71,2.12),0],[1,1,Vector3(1.5,1.71,-.08),0],[7,0,Vector3(-2.146,2.99,2.12),1],[7,0,Vector3(2.146,2.99,-.08),18],[5,2,Vector3(.27,1.65,5.72),0]]:
		p.gear=row[0]
		var plan=r.plan(p,{"side":row[1],"id":row[3],"at":row[2],"leaf":-1})
		print(r.commit(plan,p.gear))
	r.art.animate(.016,r.parts,22.,r.hp)
	w.camera.position=Vector3(5.95,7.36,13.6)
	w.camera.fov=34.
	w.camera.look_at(Vector3(0,1.68,2.35))
	await snap("TwinBays")
