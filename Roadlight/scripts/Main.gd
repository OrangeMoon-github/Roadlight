extends Node3D
const Player = preload("res://scripts/PlayerController.gd")
const Gun = preload("res://scripts/GravityGun.gd")
const Cargo = preload("res://scripts/CargoSystem.gd")
const G = preload("res://scripts/Geo.gd")
const Hud = preload("res://scripts/Hud.gd")
var car
var grid
var cargo
var desert
var camera
var ui
var gun
var players={}
var frame:Dictionary={}
var active=false
var pending=false
var paused=false
var look=Vector2.ZERO
var slot=0
var syncer
# Commands are reliable. Only the host publishes the 20 Hz simulation snapshot.
var order=0
var snapshot_id=-1
var notice_timer=0.0
var send_timer=0.0
var transition=false
var queued=[]
var auto_test=false
var audio

func _ready():
	desert=preload("res://scripts/Desert.gd").new()
	add_child(desert)
	car=preload("res://scripts/VehicleController.gd").new()
	add_child(car)
	grid=preload("res://scripts/VehicleGrid.gd").new()
	car.add_child(grid)
	cargo=Cargo.new()
	add_child(cargo)
	camera=Camera3D.new()
	camera.near=.035
	add_child(camera)
	gun=Gun.view_model(camera)
	audio=preload("res://scripts/Sound.gd").new()
	add_child(audio)
	ui=Hud.new()
	add_child(ui)
	ui.chosen.connect(menu)
	EventBus.notice.connect(toast)
	NetworkManager.lost.connect(finish)
	NetworkManager.joined.connect(func(): client_ready.rpc_id(1))
	multiplayer.peer_disconnected.connect(peer_left)
	syncer=MultiplayerSynchronizer.new()
	syncer.name="Snapshots"
	var config=SceneReplicationConfig.new()
	config.add_property(NodePath(".:frame"))
	config.property_set_replication_mode(NodePath(".:frame"),SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	syncer.replication_config=config
	syncer.replication_interval=.05
	syncer.synchronized.connect(received)
	add_child(syncer)
	show_title()

func show_title():
	ui.title_mode()
	camera.fov=41
	camera.position=Vector3(7.3,1.87,-8.64)
	camera.look_at(Vector3(1.76,2.03,1.42))
	gun.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func menu(mode):
	match mode:
		"join":
			var err=NetworkManager.join(ui.address.text.strip_edges())
			if err!=OK:
				ui.status.text="请输入有效的房主 IP 地址"
				return
			pending=true
			ui.waiting()
			return
		"back":
			finish("")
			return
		"resume":
			pause_game(false)
			return
		"quit":
			get_tree().quit()
			return
		"host","load_host":
			if NetworkManager.host()!=OK:
				ui.status.text="UDP 24680 已被占用"
				return
	start(mode.begins_with("load"))

func start(load_save=false):
	GameState.reset()
	car.driver=1
	var data=SaveSystem.read_station() if load_save else {}
	if data:
		GameState.unpack(data.state)
		car.position=Vector3(0,0,-GameState.DISTANCE)
		for i in 8:
			grid.cells[i]=clampi(int(data.grid[i]),-1,2)
		grid.temperature=data.temp
		grid.draw_grid()
		prepare_yard()
		for id in cargo.goods.keys():
			if float(id) not in data.remaining:
				cargo.remove(id)
	create_player(1)
	play()
	if data:
		toast("已恢复站点存档  ·  E 离座  /  空格 前往下一站")

func play():
	transition=true
	pending=false
	active=true
	paused=false
	camera.fov=76
	ui.in_game()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	look=Vector2.ZERO
	slot=0

func pause_game(value):
	paused=value
	ui.pause_layer.visible=value
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED

func finish(reason):
	active=false
	paused=false
	pending=false
	NetworkManager.close()
	for p in players.values():
		p.queue_free()
	players.clear()
	cargo.clear_all()
	grid.timer=0
	grid.cells.fill(-1)
	grid.temperature=[22.0,22.0]
	grid.draw_grid()
	grid.selection.hide()
	car.transform=Transform3D.IDENTITY
	car.speed=0
	car.in_sand=false
	car.driver=1
	car.steer.rotation.z=0
	frame={}
	snapshot_id=-1
	queued.clear()
	GameState.reset()
	show_title()
	ui.status.text=reason

func create_player(id):
	var p=Player.new()
	add_child(p)
	p.setup(id,car,id==multiplayer.get_unique_id())
	players[id]=p
	return p

func remove_player(id):
	if id in players:
		var p=players[id]
		Gun.release(p,cargo.goods,false)
		players.erase(id)
		p.queue_free()

func peer_left(id):
	if !active or !multiplayer.is_server():
		return
	remove_player(id)
	if car.driver==id:
		car.driver=0
		if !GameState.parked:
			car.driver=1
			players[1].inside=true
			look=Vector2.ZERO
			players[1].update_pose()
	toast("搭档离开了车队")

@rpc("any_peer","call_remote","reliable")
func client_ready():
	if !multiplayer.is_server() or !active:
		return
	var id=multiplayer.get_remote_sender_id()
	if id in players or players.size()>=NetworkManager.CAPACITY:
		return
	create_player(id)
	make_frame()
	welcome.rpc_id(id,frame)
	toast("搭档已上车")

@rpc("authority","call_remote","reliable")
func welcome(data:Dictionary):
	if pending:
		play()
		apply_frame(data)
		toast("已连接房主  ·  可在车内走动")

func make_frame():
	order+=1
	var rows=[]
	for p in players.values():
		rows.append(p.pack())
	frame={"n":order,"state":GameState.pack(),"rv":car.transform,"speed":car.speed,"sand":car.in_sand,"steering":car.steer.rotation.z,
		"driver":car.driver,"players":rows,"items":cargo.pack(),
		"slots":grid.cells.duplicate(),"temp":grid.temperature.duplicate()}

func received():
	if active and !multiplayer.is_server() and !frame.is_empty():
		apply_frame(frame)

func apply_frame(data):
	if data.n<=snapshot_id:
		return
	snapshot_id=data.n
	GameState.unpack(data.state)
	car.transform=data.rv
	car.driver=data.driver
	car.speed=data.speed
	car.in_sand=data.sand
	car.steer.rotation.z=data.steering
	grid.cells=data.slots
	grid.temperature=data.temp
	grid.draw_grid()
	cargo.sync(data.items)
	desert.post.text="SCRAP   /   %02d" % (GameState.leg if GameState.parked else GameState.leg+1)
	var live=[]
	for row in data.players:
		var id=row[0]
		live.append(id)
		if id not in players:
			create_player(id)
		players[id].sync(row,multiplayer.get_unique_id()==id)
	for id in players.keys():
		if id not in live:
			remove_player(id)

func input_state(p,axes:Vector2,angles:Vector2,sprint:bool):
	if !axes.is_finite() or !angles.is_finite():
		return
	p.axes=axes.limit_length(1)
	p.running=sprint
	p.yaw=wrapf(angles.x,-PI,PI)
	p.pitch=clampf(angles.y,-1.45,1.45)
	p.last_input=Time.get_ticks_msec()
	p.update_pose()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func send_input(axes:Vector2,angles:Vector2,sprint:bool):
	var id=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and id in players:
		input_state(players[id],axes,angles,sprint)

@rpc("any_peer","call_remote","reliable")
func request(action:String,cell:int,angles:Vector2):
	var id=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and id in players and queued.size()<12 and angles.is_finite():
		queued.append([id,action,cell,angles])

@rpc("authority","call_remote","reliable")
func face(angles:Vector2):
	transition=true
	look=angles

@rpc("authority","call_remote","reliable")
func toast(message:String):
	ui.message.text=message
	notice_timer=2.6
	audio.cue()

func note(p,message):
	if p.peer==1:
		toast(message)
	else:
		toast.rpc_id(p.peer,message)

func prepare_yard():
	desert.post.text="SCRAP   /   %02d" % GameState.leg
	cargo.populate()
	EventBus.world_changed.emit(GameState.leg)

func depart(p):
	for other in players.values():
		if !other.inside:
			note(p,"请等搭档上车")
			return false
	SaveSystem.save_station(grid,cargo)
	cargo.clear_all()
	car.position=Vector3.ZERO
	GameState.parked=false
	desert.post.text="SCRAP   /   %02d" % (GameState.leg+1)
	for other in players.values():
		other.update_pose()
	return true

func act(p,action,cell):
	if cell<0 or cell>=8:
		return
	if action=="route" and p.driving() and car.speed<.1 and (GameState.parked or car.position.z>=-.05):
		GameState.scenic=!GameState.scenic
		note(p, "富矿线  ·  10 件物资，耗油 16 L" if GameState.scenic else "常规线  ·  7 件物资，耗油 10 L")
		return
	if !GameState.parked:
		return
	if action=="go" and p.driving():
		depart(p)
		return
	if action=="door" or (action=="use" and p.inside):
		var ok=p.door() if action=="door" else p.seat()
		if ok:
			var angles=Vector2(p.yaw,p.pitch)
			if p.peer==1:
				face(angles)
			else:
				face.rpc_id(p.peer,angles)
		elif p.held>=0:
			note(p,"先到侧门或后门按 E 装车")
		else:
			note(p,"请靠近空驾驶位" if p.inside else "请靠近侧门或后门")
		return
	if !p.inside:
		match action:
			"grab":
				if Gun.grab(p):
					note(p,"已抓取 "+Cargo.TYPES[cargo.goods[p.held].get_meta("kind")].title)
				else:
					note(p,"对准物资箱体，在 8.5 米内抓取")
			"throw","drop":
				Gun.release(p,cargo.goods,action=="throw")
			"use":
				if p.held<0:
					if p.near_door():
						act(p,"door",cell)
					return
				if !p.near_door():
					note(p,"靠近侧门或后门再装车")
					return
				if p.held not in cargo.goods:
					return
				var b=cargo.goods[p.held]
				if b.get_meta("holder")!=p.peer or b.position.distance_to(p.eye())>3.5:
					note(p,"等货物靠近后再装车")
					return
				if grid.put(cell,b.get_meta("kind")):
					cargo.remove(p.held)
					p.held=-1
					note(p,"已固定到货舱 "+grid.code(cell))
					SaveSystem.save_station(grid,cargo)
				else:
					note(p,"该格已被占用，请用滚轮换格")
		return
	match action:
		"sell":
			note(p,"出售货舱物资  + $%d" % grid.sell())
		"fuel":
			if grid.compress(cell):
				note(p,"已将 "+grid.code(cell)+" 的物资压成燃油")
			else:
				note(p,"请用滚轮选中有货的格位，并预留油箱空间")
		"upgrade":
			if GameState.motor>=4:
				note(p,"引擎已达到最高等级")
			elif GameState.credits>=GameState.upgrade_price():
				GameState.credits-=GameState.upgrade_price()
				GameState.motor+=1
				note(p,"引擎升级成功  ·  Lv. %d" % GameState.motor)
			else:
				note(p,"余额不足  ·  升级需要 $%d" % GameState.upgrade_price())
		_:
			return
	SaveSystem.save_station(grid,cargo)

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_ESCAPE:
		if active:
			pause_game(!paused)
		elif pending:
			finish("已取消连接")
		return
	if !active or paused:
		return
	if e is InputEventMouseMotion:
		look.x=wrapf(look.x-e.relative.x*.0023,-PI,PI)
		look.y=clampf(look.y-e.relative.y*.0023,-1.45,1.45)
		return
	var action=""
	if e is InputEventKey and e.pressed and !e.echo:
		action={KEY_SPACE:"go",KEY_E:"use",KEY_F:"door",KEY_Q:"drop",KEY_T:"sell",KEY_C:"fuel",KEY_R:"upgrade",KEY_M:"route"}.get(e.keycode,"")
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: action="grab"
			MOUSE_BUTTON_RIGHT: action="throw"
			MOUSE_BUTTON_WHEEL_DOWN: slot=(slot+1)%8
			MOUSE_BUTTON_WHEEL_UP: slot=(slot+7)%8
	if action!="":
		if multiplayer.is_server():
			queued.append([1,action,slot,look])
		else:
			request.rpc_id(1,action,slot,look)

func _physics_process(dt):
	if !active:
		return
	var id=multiplayer.get_unique_id()
	if id not in players:
		return
	var me=players[id]
	var axes=Vector2.ZERO
	if !paused:
		axes=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var sprint=Input.is_key_pressed(KEY_SHIFT)
	if !auto_test:
		input_state(me,axes,look,sprint)
	if !multiplayer.is_server():
		if !auto_test:
			send_input.rpc_id(1,axes,look,sprint)
		return
	if paused and !NetworkManager.online:
		return
	for q in queued:
		if q[0] in players:
			var p=players[q[0]]
			input_state(p,p.axes,q[3],p.running)
			act(p,q[1],q[2])
	queued.clear()
	for p in players.values():
		if p.peer!=1 and Time.get_ticks_msec()-p.last_input>360:
			p.axes=Vector2.ZERO
	if car.driver in players:
		var driver=players[car.driver]
		if !GameState.parked:
			car.drive(dt,driver.axes)
			if GameState.parked:
				prepare_yard()
				SaveSystem.save_station(grid,cargo)
				for p in players.values():
					note(p,"到达回收站  ·  货场在房车右侧")
	for p in players.values():
		p.step(dt)
		if p.held>=0:
			Gun.pull(p,cargo.goods)
	cargo.reset_strays()
	grid.tick(dt)
	send_timer+=dt
	if NetworkManager.online and send_timer>=.05:
		send_timer=0
		make_frame()

func _process(dt):
	desert.meadow.journey_active=active
	desert.meadow.vehicle_z=car.position.z
	audio.motor(car.speed if active else 0)
	if !active or multiplayer.get_unique_id() not in players:
		return
	var p=players[multiplayer.get_unique_id()]
	if transition or multiplayer.is_server() or camera.position.distance_to(p.eye())>1.8:
		camera.position=p.eye()
		transition=false
	else:
		camera.position=camera.position.lerp(p.eye(),1.0-exp(-dt*28.0))
	camera.rotation=Vector3(look.y,look.x+(car.rotation.y if p.inside else 0),0)
	gun.visible=!p.inside
	if p.held>=0 and grid.cells[slot]>=0 and grid.free_cell(slot)>=0:
		slot=grid.free_cell(slot)
	grid.selection.visible=GameState.parked and (p.held>=0 or p.inside)
	grid.selection.position=grid.at(slot)
	notice_timer-=dt
	ui.message.visible=notice_timer>0
	ui.update_game(p,car,grid,slot,players.size(),cargo)
