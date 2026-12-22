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
var frame=PackedByteArray()
var autosave=0.
var horn_seen=-1
var last_station=0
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
	car.honked.connect(audio.horn)
	car.impact.connect(func(strength):
		grid.shock(strength)
		if !grid.loads.is_empty():toast("车身受到冲击 · 检查货物耐久"))
	cargo.destroyed.connect(func(id,k,where):
		for p in players.values():
			if p.held==id:p.held=-1
		break_load(k,where))
	grid.broken.connect(break_load)
	ui=Hud.new()
	add_child(ui)
	ui.chosen.connect(menu)
	cargo.damaged.connect(report_damage)
	grid.damaged.connect(report_damage)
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
			if active:SaveSystem.save_station(grid,cargo)
			get_tree().quit()
			return
		"host","load_host":
			if NetworkManager.host()!=OK:
				ui.status.text="UDP 24680 已被占用"
				return
	start(mode.begins_with("load"))

func start(load_save=false):
	GameState.reset()
	car.reset_car()
	var data=SaveSystem.read_station() if load_save else {}
	if data:
		SaveSystem.restore(data,grid,cargo)
	else:
		cargo.populate(0)
	create_player(1)
	play()
	toast("对准橙色主驾座椅按 E 入座 · 站起来可直接走过打开的车门")

func play():
	transition=true
	pending=false
	active=true
	paused=false
	camera.fov=76
	ui.in_game()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	look=Vector2(.48,-.53)
	slot=0
	autosave=0.
	last_station=0
	horn_seen=-1

func pause_game(value):
	paused=value
	ui.pause_layer.visible=value
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED

func finish(reason):
	if active:SaveSystem.save_station(grid,cargo)
	active=false
	paused=false
	pending=false
	NetworkManager.close()
	for p in players.values():
		p.queue_free()
	players.clear()
	cargo.clear_all()
	grid.clear_all()
	car.reset_car()
	frame=PackedByteArray()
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
func welcome(data:PackedByteArray):
	if pending:
		play()
		apply_frame(data)
		toast("已连接房主  ·  可在车内走动")

func make_frame():
	order+=1
	var rows=[]
	for p in players.values():
		rows.append(p.pack())
	var packet=[order,GameState.pack(),car.transform,car.speed,car.in_sand,car.steer.rotation.z,
		car.driver,rows,cargo.pack(),grid.pack(),grid.temperature,car.opened,car.opening,
		car.headlights,car.horn_serial,car.wheel_travel]
	frame=var_to_bytes(packet).compress(FileAccess.COMPRESSION_DEFLATE)

func received():
	if active and !multiplayer.is_server() and !frame.is_empty():apply_frame(frame)

func apply_frame(bytes):
	var data=bytes_to_var(bytes.decompress_dynamic(16384,FileAccess.COMPRESSION_DEFLATE))
	if data[0]<=snapshot_id:return
	snapshot_id=data[0]
	GameState.unpack(data[1])
	car.transform=data[2]
	car.speed=data[3]
	car.in_sand=data[4]
	car.steer.rotation.z=data[5]
	car.driver=data[6]
	cargo.sync(data[8])
	grid.sync(data[9])
	grid.temperature=data[10]
	car.opened=data[11]
	car.opening=data[12]
	car.headlights=data[13]
	if horn_seen>=0 and horn_seen!=data[14]:car.sound_horn()
	horn_seen=data[14]
	car.wheel_travel=data[15]
	car.refresh_controls()
	var live=[]
	for row in data[7]:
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

# Negative IDs represent rack anchors. Notify even when the lethal impact
# destroys a load between two snapshots. Restoring a save never emits this.
func report_damage(id,k,at,previous,current):
	damage_popup(id,k,at,previous,current)
	if NetworkManager.hosting and players.size()>1:
		damage_popup.rpc(id,k,at,previous,current)

@rpc("authority","call_remote","reliable")
func damage_popup(id:int,k:int,at:Vector3,previous:int,current:int):
	if active:ui.inspector.damage(id,k,at,previous,current)

func break_load(k,where):
	toast(Cargo.TYPES[k].title+" 已损坏")
	EventBus.cargo_destroyed.emit(k,where)
	for i in 6:
		var chip=G.box(self,where,Vector3(.09,.08,.12),Cargo.TYPES[k].color.to_html(false))
		var tween=chip.create_tween()
		tween.tween_property(chip,"position",where+Vector3(sin(i*2.4)*.46,.27,cos(i*2.4)*.46),.15)
		tween.tween_property(chip,"scale",Vector3.ZERO,.36)
		tween.tween_callback(chip.queue_free)

func check_station():
	var index=GameState.nearest(car.position.z)
	var dist=GameState.yard_distance(car.position.z)
	if dist<40. and !(cargo.stations & (1<<index)):
		cargo.populate(index)
		GameState.leg=maxi(index,GameState.leg)
		EventBus.world_changed.emit(index)
	if dist>14.:last_station=0
	if dist<13. and GameState.parked and last_station!=index:
		last_station=index
		SaveSystem.save_station(grid,cargo)
		toast("回收站 %02d · 可下车装货或继续行驶"%index)

func adjust_view(p):
	var angle=Vector2(p.yaw,p.pitch)
	if p.peer==1:face(angle)
	else:face.rpc_id(p.peer,angle)

func act(p,action,cell):
	if cell<0 or cell>=grid.COUNT:return
	if action=="jump":
		p.jump()
		return
	if action=="route" and p.driving() and absf(car.speed)<.2:
		GameState.scenic=!GameState.scenic
		note(p,"富矿线 · 未探索站点 10 件物资" if GameState.scenic else "常规线 · 未探索站点 7 件物资")
		return
	if action=="rotate":
		if p.held>=0:p.turn=(p.turn+1)%4
		return
	if action=="use" or action=="grab":
		if p.held in cargo.goods:
			if action=="grab":return
			var b=cargo.goods[p.held]
			if b.get_meta("holder")!=p.peer or b.position.distance_to(p.eye())>3.5:return
			var k=b.get_meta("kind")
			var i=grid.aim(p,k,p.turn)
			if i<0:
				note(p,"靠近打开的车门，对准货舱点阵")
			elif grid.put(i,k,p.turn,b.hp):
				cargo.remove(p.held)
				p.held=-1
				note(p,"已固定到 "+grid.code(i))
				SaveSystem.save_station(grid,cargo)
			else:note(p,"位置冲突 · 移动准星或旋转货物")
			return
		var key=car.target(p)
		if key in ["seat","leave"]:
			if p.seat():adjust_view(p)
			else:note(p,"驾驶座已有人")
			return
		if key!="":
			car.operate(key)
			return
		if action=="use" and p.driving():
			if p.seat():adjust_view(p)
			return
		if action=="grab" and !p.driving():
			var a=grid.pointed_load(p)
			if a>=0:
				var d=grid.loads[a]
				var id=cargo.free_id()
				var pos=grid.installed[a].global_position
				grid.erase(a)
				var b=cargo.create(id,d.kind,pos)
				b.hp=d.hp
				b.gravity_scale=0
				b.set_meta("holder",p.peer)
				p.held=id
				p.turn=d.turn
			elif Gun.grab(p):
				note(p,"已抓取 "+Cargo.TYPES[cargo.goods[p.held].get_meta("kind")].title)
			else:note(p,"对准物资箱体，在 8.5 米内抓取")
		return
	if action in ["drop","throw"]:
		Gun.release(p,cargo.goods,action=="throw")
		return
	if !p.inside or !GameState.parked:return
	if action!="fuel" and GameState.yard_distance(car.position.z)>14.:return
	match action:
		"sell":note(p,"出售货舱物资  + $%d"%grid.sell())
		"fuel":
			if grid.compress(cell):note(p,"压油完成")
			else:note(p,"请选中有货的格位，并预留油箱空间")
		"upgrade":
			if GameState.motor>=4:note(p,"引擎已满级")
			elif GameState.credits>=GameState.upgrade_price():
				GameState.credits-=GameState.upgrade_price()
				GameState.motor+=1
				note(p,"引擎升级成功 · Lv.%d"%GameState.motor)
			else:note(p,"余额不足 · 需要 $%d"%GameState.upgrade_price())
		_:return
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
		action={KEY_SPACE:"jump",KEY_E:"use",KEY_Q:"drop",KEY_T:"sell",KEY_C:"fuel",KEY_R:"rotate" if players.has(multiplayer.get_unique_id()) and players[multiplayer.get_unique_id()].held>=0 else "upgrade",KEY_M:"route"}.get(e.keycode,"")
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: action="grab"
			MOUSE_BUTTON_RIGHT: action="throw"
			MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP:
				var me=players.get(multiplayer.get_unique_id())
				if me and me.held>=0:action="rotate"
				else:slot=posmod(slot+(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),grid.COUNT)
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
	var axes_driver=players[car.driver].axes if car.driver in players else Vector2.ZERO
	car.drive(dt,axes_driver)
	check_station()
	cargo.tick()
	for p in players.values():
		var was_inside=p.inside
		p.step(dt)
		if was_inside!=p.inside:adjust_view(p)
		if p.held>=0:Gun.pull(p,cargo.goods)
	grid.tick(dt)
	autosave+=dt
	if autosave>8.:
		autosave=0.
		SaveSystem.save_station(grid,cargo)
	send_timer+=dt
	if NetworkManager.online and send_timer>=.05:
		send_timer=0
		make_frame()

func _process(dt):
	desert.meadow.journey_active=active
	desert.meadow.vehicle_z=car.position.z
	audio.motor(absf(car.speed) if active else 0)
	if !active or multiplayer.get_unique_id() not in players:
		return
	var p=players[multiplayer.get_unique_id()]
	if transition or multiplayer.is_server() or camera.position.distance_to(p.eye())>1.8:
		camera.position=p.eye()
		transition=false
	else:
		camera.position=camera.position.lerp(p.eye(),1.0-exp(-dt*28.0))
	camera.rotation=Vector3(look.y,look.x+(car.rotation.y if p.inside else 0),0)
	gun.visible=!p.driving() and (!p.inside or p.held>=0)
	var aiming=grid.preview(p,cargo.goods)
	if aiming>=0:slot=aiming
	notice_timer-=dt
	ui.message.visible=notice_timer>0
	ui.update_game(p,car,grid,slot,players.size(),cargo,camera,dt)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and active:SaveSystem.save_station(grid,cargo)
