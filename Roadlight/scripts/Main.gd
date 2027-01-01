extends Node3D
const Player = preload("res://scripts/PlayerController.gd")
const Gun = preload("res://scripts/GravityGun.gd")
const Cargo = preload("res://scripts/CargoSystem.gd")
const G = preload("res://scripts/Geo.gd")
const Hud = preload("res://scripts/Hud.gd")
const FirstPersonView = preload("res://scripts/FirstPersonView.gd")
const CombatSystem = preload("res://scripts/CombatSystem.gd")
const SLEEP_WAKE_HOUR = 6.5
var car
var rig
var utility
var kit
var editor
var welder
var grid
var cargo
var desert
var camera
const DODGE_TAP_WINDOW:=0.28
const DODGE_TAP_MIN:=0.055
var dodge_clock:=0.0
var dodge_local_cd:=0.0
var dodge_prev={}
var dodge_last={}
var ui
var gun
var flux=preload("res://scripts/Flux.gd").new()
var players={}
var frame=PackedByteArray()
var last_build=PackedByteArray()
var ground_stock=[]
var stock_revision=-1
var autosave=0.
var horn_seen=-1
var last_station=0
var active=false
var pending=false
var paused=false
var look=Vector2.ZERO
const MOTION_BLOCK=1024
var inflight={}
# Commands are reliable. Only the host publishes the 20 Hz simulation snapshot.
var order=0
var snapshot_id=-1
var notice_timer=0.0
var send_timer=0.0
var transition=false
var queued=[]
var auto_test=false
var audio
var props=preload("res://scripts/FieldProps.gd").new()
var supplies=preload("res://scripts/Supplies.gd").new()
var tablet
var hammer
var world_map
var fps_view=FirstPersonView.new()
var combat
var expedition
var expedition_requested=false
var expedition_session=false
var bench_id=-1
var sleep_skip_active=false
var sleep_skip_t=0.0
var sleep_skip_duration=1.8
var sleep_skip_start_hour=0.0
var sleep_skip_delta=0.0
var sleep_skip_prev_cycle=true
var sleep_skip_player=null
var sleep_skip_target_hour=6.5
var sleep_picker_open=false
var sleep_pick_player=null
var sleep_choice_hour=6.5
var sleep_pick_delta=0.0

func _ready():
	desert=preload("res://scripts/MapNZ.gd").new()
	add_child(desert)
	add_child(props)
	add_child(supplies)
	car=preload("res://scripts/VehicleController.gd").new()
	add_child(car)
	rig=car.rig
	grid=preload("res://scripts/VehicleGrid.gd").new()
	car.add_child(grid)
	cargo=Cargo.new()
	add_child(cargo)
	camera=Camera3D.new()
	camera.near=.035
	add_child(camera)
	gun=Gun.view_model(camera)
	add_child(flux)
	hammer=preload("res://scripts/Fixtures.gd").hammer(camera)
	welder=_make_welder(camera)
	fps_view.setup(camera,gun,hammer,welder)
	audio=preload("res://scripts/Sound.gd").new()
	add_child(audio)
	car.honked.connect(audio.horn)
	car.impact.connect(func(strength):
		rig.impact(strength)
		grid.shock(strength)
		if expedition!=null and expedition.active_run():expedition.on_car_impact(strength)
		if !grid.loads.is_empty():toast("车身受到冲击 · 检查货物耐久"))
	cargo.destroyed.connect(func(id,k,where):
		for p in players.values():
			if p.held==id:Gun.release(p,cargo.goods,false)
		break_load(k,where))
	grid.broken.connect(break_load)
	ui=Hud.new()
	add_child(ui)
	ui.set_layer(2)   # keep HUD above the FilmGrain autoload layer (1)
	_sync_view_ui()
	combat=CombatSystem.new()
	add_child(combat)
	combat.setup(self)
	expedition=preload("res://scripts/ExpeditionRun.gd").new()
	expedition.setup(combat)
	editor=preload("res://scripts/BuildEditor.gd").new()
	editor.world=self
	add_child(editor)
	tablet=preload("res://scripts/Tablet.gd").new()
	ui.game.add_child(tablet)
	tablet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tablet.command.connect(issue)
	utility=preload("res://scripts/Utility.gd").new(self)
	kit=preload("res://scripts/Kit.gd").new()
	kit.w=self
	ui.game.add_child(kit)
	kit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_map=preload("res://scripts/WorldMap.gd").new()
	world_map.world=self
	ui.add_child(world_map)
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.chosen.connect(menu)
	cargo.damaged.connect(report_damage)
	grid.damaged.connect(report_damage)
	EventBus.notice.connect(toast)
	NetworkManager.lost.connect(finish)
	NetworkManager.joined.connect(func(): client_ready.rpc_id(1))
	multiplayer.peer_disconnected.connect(peer_left)
	if grid and rig:rig.reweigh()
	show_title()

func _make_welder(cam):
	var n=preload("res://scripts/Geo.gd").group(cam,Vector3(.283,-.252,-.531))
	n.rotation.y=.21
	n.rotation.x=.13
	var g=preload("res://scripts/Geo.gd")
	g.part(n,Vector3(0,-.074,.05),Vector3(.092,.222,.129),"213443","rubber")
	g.part(n,Vector3.ZERO,Vector3(.165,.152,.324),"b44e32","enamel",.028)
	g.part(n,Vector3(0,.072,.064),Vector3(.133,.043,.15),"263540")
	for i in 4:g.part(n,Vector3((i-1.5)*.023,.096,.084),Vector3(.014,.006,.047),"7ff4ce")
	for j in 4:g.cyl(n,Vector3(0,0,-.182-j*.027),.077-j*.007,.02,"bb8540").rotation.x=PI*.5
	g.cyl(n,Vector3(0,0,-.345),.029,.22,"475765").rotation.x=PI*.5
	g.oval(n,Vector3(0,0,-.452),Vector3.ONE*.062,"b9fffd")
	n.visible=false
	return n

func show_title():
	if world_map:world_map.close()
	if expedition!=null:expedition.reset()
	if combat!=null:combat.reset()
	ui.title_mode()
	fps_view.mark_editor()
	camera.fov=41
	camera.position=Vector3(8.74,2.04,-10.14)
	camera.look_at(Vector3(2.26,1.93,2.16))
	gun.hide()
	flux.hide()
	if editor:editor.close(true)
	hammer.hide()
	tablet.toggle(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func menu(mode):
	if !mode.begins_with("expedition_"):expedition_requested=false
	match mode:
		"expedition_solo":
			expedition_requested=true
			start(false)
			return
		"expedition_host":
			if NetworkManager.host()!=OK:
				ui.status.text="UDP 24680 已被占用"
				return
			expedition_requested=true
			start(false)
			return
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
		"sleep_time_dec":_sleep_adjust(-0.25);return
		"sleep_time_inc":_sleep_adjust(0.25);return
		"sleep_hour_dec":_sleep_adjust(-1.0);return
		"sleep_hour_inc":_sleep_adjust(1.0);return
		"sleep_at_630":_sleep_set(6.5);return
		"sleep_at_800":_sleep_set(8.0);return
		"sleep_at_1200":_sleep_set(12.0);return
		"sleep_at_1800":_sleep_set(18.0);return
		"sleep_confirm":_confirm_sleep_choice();return
		"sleep_cancel":_close_sleep_picker(true);return
		"arena":
			if expedition!=null and expedition.active_run():
				pause_game(false)
				return
			pause_game(false)
			if combat!=null:combat.toggle_arena(players.get(multiplayer.get_unique_id()))
			return
		"weapon_open":
			if paused and combat.arena_active:open_bench(combat.local_player(),-1)
			return
		"weapon_close","weapon_apply":
			close_bench(mode=="weapon_apply")
			return
		"view_open":
			ui.show_view_settings(true)
			return
		"view_close":
			ui.show_view_settings(false)
			return
		"view_reset":
			fps_view.base_fov=76.0
			fps_view.sensitivity=0.0023
			fps_view.invert_y=false
			fps_view.bob_scale=1.0
			fps_view.shake_scale=1.0
			fps_view.sway_scale=1.0
			fps_view.grain_scale=0.5
			fps_view.save_settings()
			_sync_view_ui()
			return
		"view_invert":
			fps_view.invert_y=!fps_view.invert_y
			fps_view.save_settings()
			_sync_view_ui()
			return
		_:
			if mode.begins_with("view_"):
				var key=mode.substr(5,mode.length()-9)
				var dir=-1.0 if mode.ends_with("_dec") else 1.0
				match key:
					"fov":
						fps_view.base_fov=clampf(fps_view.base_fov+2.0*dir,62.0,96.0)
					"sens":
						fps_view.sensitivity=clampf(fps_view.sensitivity*(0.88 if dir<0.0 else 1.14),0.0008,0.006)
					"bob":
						fps_view.bob_scale=clampf(fps_view.bob_scale+0.1*dir,0.0,1.5)
					"shake":
						fps_view.shake_scale=clampf(fps_view.shake_scale+0.1*dir,0.0,1.5)
					"sway":
						fps_view.sway_scale=clampf(fps_view.sway_scale+0.1*dir,0.0,1.5)
					"grain":
						fps_view.grain_scale=clampf(roundf((fps_view.grain_scale+0.1*dir)*10.0)/10.0,0.0,1.0)
				fps_view.save_settings()
				_sync_view_ui()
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
	expedition_session=expedition_requested
	kit.service_open=false
	GameState.reset()
	car.reset_car()
	utility.reset()
	props.reset(true)
	var data=SaveSystem.read_station() if load_save else {}
	supplies.sync(int(data.get("taken",0)))
	supplies.sync_drops([])
	if data:
		SaveSystem.restore(data,grid,cargo)
		if !data.has("utility") and data.version>=4:
			utility.engine_type=2 if GameState.motor>=3 else 1
			cargo.create(cargo.free_id(),preload("res://scripts/Packing.gd").ENGINE if utility.engine_type==1 else preload("res://scripts/Packing.gd").ENGINE+1,car.to_global(Vector3(2.3,.31,-4.32)))
			cargo.create(cargo.free_id(),preload("res://scripts/Packing.gd").CELL,car.to_global(Vector3(3.5,.34,3.54)))
	else:
		cargo.populate(0)
		cargo.create(48,preload("res://scripts/Packing.gd").ENGINE,Vector3(2.3,.31,-4.32))
		cargo.create(49,preload("res://scripts/Packing.gd").CELL,Vector3(3.5,.34,3.54))
	var host=create_player(1)
	if data.has("survivor"):host.life.sync(data.survivor)
	play()
	if expedition_requested and multiplayer.is_server() and expedition!=null:
		expedition.begin_run()
	expedition_requested=false
	if !(expedition!=null and expedition.active_run()) and host.life.launcher_pending:
		toast("请腾出 3 × 2 格以补发土豆发射器")

func play():
	_cancel_sleep_skip()
	_close_sleep_picker(false)
	if combat!=null:combat.on_play()
	sleep_choice_hour=6.5
	kit.service_open=false
	transition=true
	pending=false
	active=true
	paused=false
	camera.fov=fps_view.base_fov
	fps_view.reset_state(camera)
	ui.in_game()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	look=Vector2(.48,-.53)
	dodge_clock=0.0
	dodge_local_cd=0.0
	dodge_prev.clear()
	dodge_last.clear()
	autosave=0.
	last_station=0
	horn_seen=-1

func _sync_view_ui()->void:
	if ui!=null and ui.view_panel!=null:
		ui.refresh_view_settings(fps_view.base_fov,fps_view.sensitivity,fps_view.invert_y,fps_view.bob_scale,fps_view.shake_scale,fps_view.sway_scale,fps_view.grain_scale)
	var fg=get_node_or_null("/root/FilmGrain")
	if fg!=null and fg.has_method("set_strength"):fg.set_strength(fps_view.grain_scale)

func bench_access(p,k:int)->bool:
	if !active or p==null or p!=combat.local_player() or p.sleeping or p.driving() or p.held>=0 or p.climb!=0.:return false
	if !p.life.has_kind(p.life.LAUNCHER):return false
	if combat.arena_active:return k==-1
	if k<0 or k>=car.cabin.pieces.size() or car.cabin.def_of(k).id!="launcher_bench":return false
	var item=car.cabin.pieces[k]
	return item.placed and item.hp>0 and car.cabin.hit(p)==k and car.target(p)==""

func open_bench(p,k:int):
	if p and !p.life.has_kind(p.life.LAUNCHER):
		note(p,"请先把土豆发射器放进随身背包")
		return
	if !bench_access(p,k):return
	bench_id=k
	car.cabin.work.cancel(p)
	pause_game(true)
	ui.show_weapon_panel(true)
	ui.weapon_panel.begin(combat.parts,combat.arena_active)

func close_bench(apply:bool):
	if !paused or !ui.weapon_panel.visible:return
	if apply:
		if !bench_access(combat.local_player(),bench_id):
			ui.weapon_panel.status.text="改造台已不可用，请取消并重新靠近"
			return
		if !combat.fit_parts(ui.weapon_panel.draft):
			ui.weapon_panel.status.text="未能保存配置，请检查存档目录"
			return
	bench_id=-1
	pause_game(false)

func pause_game(value):
	if value and combat:combat.cancel_charge()
	if combat and combat.relay.active():combat.relay.view.visible=!value
	if value and world_map:world_map.close()
	if !NetworkManager.online:PhysicsServer3D.set_active(!value)
	paused=value
	ui.show_pause(value)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED

func finish(reason):
	_cancel_sleep_skip()
	_close_sleep_picker(false)
	if expedition!=null:expedition.reset()
	if combat!=null:combat.reset()
	if world_map:world_map.close()
	if paused and !NetworkManager.online:PhysicsServer3D.set_active(true)
	if editor and editor.active:editor.close(true)
	if active:SaveSystem.save_station(grid,cargo)
	active=false
	paused=false
	pending=false
	NetworkManager.close()
	for p in players.values():
		p.queue_free()
	players.clear()
	direct_field=false
	return_weapon=false
	props.reset(false)
	cargo.clear_all()
	grid.clear_all()
	car.reset_car()
	utility.reset()
	supplies.sync_drops([])
	frame=PackedByteArray()
	snapshot_id=-1
	inflight.clear()
	ground_stock=[]
	stock_revision=-1
	queued.clear()
	GameState.reset()
	show_title()
	ui.status.text=reason

func create_player(id):
	var p=Player.new()
	add_child(p)
	p.setup(id,car,id==multiplayer.get_unique_id())
	players[id]=p
	if multiplayer.is_server() and expedition!=null and expedition.active_run():
		expedition.on_player_joined(p)
	return p

func remove_player(id):
	if id in players:
		var p=players[id]
		car.cabin.work.cancel(p)
		utility.cancel_cook(p)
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
	var previous=stock_revision
	make_frame()
	if previous==stock_revision and stock_revision>=0:_send_stock(id)
	welcome.rpc_id(id,frame,last_build)
	toast("搭档已上车")

@rpc("authority","call_remote","reliable")
func welcome(data:PackedByteArray,build:PackedByteArray):
	if pending:
		play()
		apply_frame(data)
		apply_build(build)
		toast("已连接房主  ·  可在车内走动")

# Send structural edits only on change over the reliable channel. Keep the
# continuously changing thermometer in the small, disposable motion packet.
@rpc("authority","call_remote","reliable")
func apply_build(bytes:PackedByteArray):
	if !active:return
	var data=bytes_to_var(bytes.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE))
	rig.sync(data[0])
	car.cabin.sync(data[2])
	car.cabin.restore_contents(data[3])
	utility.restore(data[1])

@rpc("any_peer","call_remote","reliable")
func exp_hit_request(id:int,point:Vector3,dir:Vector3,impulse:Vector3,speed:float,damage:float,mass:float,headshot:bool,head_id:String,platform:String,payload_id:String,drive_id:String):
	if !multiplayer.is_server() or expedition==null:return
	var peer=multiplayer.get_remote_sender_id()
	expedition.host_client_hit(peer,id,point,dir,impulse,speed,damage,mass,headshot,head_id,platform,payload_id,drive_id)

@rpc("authority","call_remote","reliable")
func exp_refund_ammo():
	if combat!=null:
		combat.ammo_in_mag=mini(combat.ammo_in_mag+1,int(combat.stats().capacity))
		combat.reloading=false
		combat.reload_t=0.0

@rpc("authority","call_remote","reliable")
func exp_set_time_rpc(hour:float):
	if desert!=null:
		desert.set_day_cycle_enabled(false)
		desert.set_time_of_day(hour)

@rpc("authority","call_remote","reliable")
func exp_equip_rpc():
	if combat!=null:
		combat.ink.reset()
		combat.start_loadout()

@rpc("authority","call_remote","reliable")
func wreck_confirm(damage:float,killed:bool,point:Vector3):
	if combat==null or !active:return
	combat.impact_fx(point,18.,false,Vector3.UP,Color("ffc572"))
	ui.combat_hit(killed,false,damage,"body")
	audio.cannon_hit(killed)

@rpc("authority","call_remote","reliable")
func bash_confirm(damage:float,killed:bool,point:Vector3):
	if combat==null or !active:return
	combat.impact_fx(point,14.,false,Vector3.UP,Color("ffc572"))
	if combat.cannon_active:
		combat.bash_feedback()
		ui.combat_hit(killed,false,damage,"body")

@rpc("authority","call_remote","reliable")
func exp_kill_confirm(headshot:bool,damage:float,zone:String="body"):
	if combat!=null and combat.cannon_active:
		if ui!=null and ui.has_method("combat_hit"):ui.combat_hit(true,headshot,damage,zone)
		if fps_view!=null:fps_view.kick(.007*fps_view.shake_scale,0.)
		if audio!=null and audio.has_method("cannon_hit"):audio.cannon_hit(true)

# Ground supplies stay still for minutes. Send them reliably on change,
# independently of the 20 Hz stream of moving cargo, players and enemies.
func _send_stock(peer=0):
	var bytes=var_to_bytes(ground_stock).compress(FileAccess.COMPRESSION_DEFLATE)
	if peer==0:receive_stock.rpc(stock_revision,bytes)
	else:receive_stock.rpc_id(peer,stock_revision,bytes)

@rpc("authority","call_remote","reliable")
func receive_stock(revision:int,bytes:PackedByteArray):
	if revision<=stock_revision:return
	ground_stock=bytes_to_var(bytes.decompress_dynamic(131072,FileAccess.COMPRESSION_DEFLATE))
	stock_revision=revision

func _motion_state():
	if expedition==null:return {}
	var state=expedition.pack_state()
	if !state.has("loot"):return state
	var fixed=[]
	var moving=[]
	for row in state.loot:
		if row[2]=="world":fixed.append(row)
		else:moving.append(row)
	if fixed!=ground_stock or stock_revision<0:
		ground_stock=fixed
		stock_revision=order
		if players.size()>1:_send_stock()
	state.stock_revision=stock_revision
	state.loot=moving
	return state

func make_frame():
	order+=1
	var rows=[]
	for p in players.values():
		rows.append(p.pack())
	var packet=[order,GameState.pack(),car.transform,car.speed,car.in_sand,car.steer.rotation.z,
		car.driver,rows,cargo.pack(),grid.pack(),rig.thermal.degrees,car.opened,car.opening,
		car.headlights,car.horn_serial,car.wheel_snapshot(),supplies.taken,0.,
		car.refinery.opened,utility.production-utility.demand,supplies.dropped,props.pack(),
		[false,false],rig.thermal.degrees,_motion_state(),Gun.Wreck.pack_rows(combat)]
	var assembly=rig.pack()
	var build_state=utility.state()
	for i in [2,4]:build_state[i]=roundf(build_state[i])
	for food in build_state[9].values():food[1]=ceili(food[1])
	build_state[5]=[roundf(build_state[5][0]),roundf(build_state[5][1])]
	var furniture=car.cabin.pack()
	var build=var_to_bytes([assembly,build_state,furniture,car.cabin.contents()]).compress(FileAccess.COMPRESSION_DEFLATE)
	if build!=last_build:
		last_build=build
		if players.size()>1:apply_build.rpc(build)
	frame=var_to_bytes(packet).compress(FileAccess.COMPRESSION_DEFLATE)
	if players.size()>1:
		var count=ceili(frame.size()/float(MOTION_BLOCK))
		for i in count:
			receive_motion.rpc(order,i,count,frame.slice(i*MOTION_BLOCK,(i+1)*MOTION_BLOCK))

# Unreliable, unordered fragments. Only complete snapshots advance the clock.
# Keep two older ticks in case their last fragment is still in flight.
func _join_motion(seq:int,index:int,count:int,part:PackedByteArray)->PackedByteArray:
	if seq<=snapshot_id or count<1 or count>128 or index<0 or index>=count:return PackedByteArray()
	if part.is_empty() or part.size()>MOTION_BLOCK or (index<count-1 and part.size()!=MOTION_BLOCK):return PackedByteArray()
	if !inflight.has(seq):
		for old in inflight.keys():
			if old>seq+2:return PackedByteArray()
			if old<seq-2:inflight.erase(old)
		inflight[seq]={"count":count,"blocks":{}}
	var row=inflight[seq]
	if row.count!=count or row.blocks.has(index):return PackedByteArray()
	row.blocks[index]=part
	var bytes=PackedByteArray()
	if row.blocks.size()==count:
		for i in count:bytes.append_array(row.blocks[i])
		for old in inflight.keys():
			if old<=seq:inflight.erase(old)
	return bytes

@rpc("authority","call_remote","unreliable")
func receive_motion(seq:int,index:int,count:int,part:PackedByteArray):
	if !active or multiplayer.is_server():return
	var bytes=_join_motion(seq,index,count,part)
	if !bytes.is_empty():apply_frame(bytes)

func apply_frame(bytes):
	var data=bytes_to_var(bytes.decompress_dynamic(131072,FileAccess.COMPRESSION_DEFLATE))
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
	if rig:rig.thermal.degrees=data[10]
	car.opened=data[11]
	car.opening=data[12]
	car.headlights=data[13]
	if horn_seen>=0 and horn_seen!=data[14]:car.sound_horn()
	horn_seen=data[14]
	car.sync_wheels(data[15])
	supplies.sync(data[16])
	car.refinery.opened=data[18]
	utility.production=maxf(0.,data[19])
	utility.demand=maxf(0.,-data[19])
	utility.capacity()
	supplies.sync_drops(data[20])
	props.sync(data[21])
	if rig:rig.thermal.degrees=data[23]
	for body in props.bodies.values():body.set_meta("holder",0)
	car.refresh_controls()
	var live=[]
	for row in data[7]:
		var id=row[0]
		live.append(id)
		if id not in players:
			create_player(id)
		players[id].sync(row,multiplayer.get_unique_id()==id)
		var held=players[id].held
		if held in props.bodies:props.bodies[held].set_meta("holder",id)
	for id in players.keys():
		if id not in live:
			remove_player(id)
	if data.size()>24 and expedition!=null:
		var state=data[24]
		if state.has("stock_revision"):
			if state.stock_revision==stock_revision:state.loot.append_array(ground_stock)
			else:
				# Cross-channel reordering must never erase stock or duplicate a pickup.
				# Keep the previous items until a matching motion frame arrives.
				state.erase("loot")
		expedition.apply_state(state)
	if data.size()>25:Gun.Wreck.sync_rows(combat,data[25])

func input_state(p,axes:Vector2,angles:Vector2,sprint:bool):
	if !axes.is_finite() or !angles.is_finite():
		return
	p.axes=axes.limit_length(1)
	p.running=sprint and !p.crouched
	p.yaw=wrapf(angles.x,-PI,PI)
	p.pitch=clampf(angles.y,-1.45,1.45)
	p.last_input=Time.get_ticks_msec()
	p.update_pose()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func send_input(axes:Vector2,angles:Vector2,sprint:bool,pose:int=0):
	var id=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and id in players:
		players[id].visual_pose=pose&1048575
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
	if tablet and tablet.opened:tablet.feedback(message)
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
	var index=GameState.nearest_station(car.position)
	var dist=GameState.station_distance(car.position)
	if dist<GameState.STATION_RADIUS and !(cargo.stations & (1<<index)):
		cargo.populate(index)
		GameState.leg=maxi(index+1,GameState.leg)
		EventBus.world_changed.emit(index)
	if dist>GameState.SERVICE_RADIUS+25.:last_station=0
	if dist<GameState.SERVICE_RADIUS and GameState.parked and last_station!=index+1:
		last_station=index+1
		SaveSystem.save_station(grid,cargo)

func adjust_view(p):
	var angle=Vector2(p.yaw,p.pitch)
	if p.peer==1:face(angle)
	else:face.rpc_id(p.peer,angle)

func open_storage(p,k):
	if p.peer==1:show_storage(k)
	else:show_storage.rpc_id(p.peer,k)

@rpc("authority","call_remote","reliable")
func show_storage(k:int):
	if active and !paused and k in car.cabin.lockers:
		tablet.toggle(true)
		tablet.locker=k

# Use the item's original footprint as its identity, including for context menus.
func item_command(p,action,code):
	if code<0 or p.driving():return
	var room=car.cabin
	var k=(code>>19)&31
	var source=(code>>17)&1
	var other=(code>>18)&1
	var locker=null
	if source or other or action=="store":
		if !p.inside or p.roof or p.hammer or p.held>=0:return
		if !room.drawer(p,k) or room.hit(p)!=k:return
		locker=room.lockers[k]
	var inv=locker if source else p.life
	var index=inv.items.find(room.Inventory.original(code))
	if index<0:
		note(p,"物品已移动，请重新选择")
		return
	match action:
		"store","repack":
			if !room.Inventory.transfer(p.life,locker,code):
				note(p,"位置已被占用")
				return
		"consume":
			var use_kind=int(inv.items[index][0])
			if expedition!=null and expedition.active_run() and inv==p.life and use_kind in range(31,37):
				expedition.use_small_item(p,index,inv)
				return
			if !p.life.consume(index,inv):
				note(p,"当前无需使用")
				return
		"discard":
			var kind=inv.items[index][0]
			if expedition!=null and expedition.active_run() and inv==p.life and int(kind) in range(31,37):
				expedition.drop_backpack_item(p,index,inv)
				return
			if !supplies.drop(p,kind):
				note(p,"附近没有空位，物品已保留")
				return
			utility.drop_meta[str(supplies.dropped.back()[5])]=inv.stats(inv.items[index])
			inv.erase_item(index)
			note(p,room.Inventory.NAMES[kind]+" 已放在附近 · 对准按 E 捡回")
	p.life.deliver_launcher()
	if p==combat.local_player() and combat.cannon_active and !p.life.launcher_ready(combat.weapon_id):combat.set_cannon(false)
	if !p.life.has_kind(6):
		p.hammer=false
		p.plan=-1
	if !p.life.has_kind(8):
		p.wire_tool=false
		p.pin_a=-1
	if p.gear==rig.WELD and !p.life.has_kind(7):p.gear=-1
	SaveSystem.save_station(grid,cargo)

func _unrack(p,rack,a):
	var d=rack.loads[a]
	var id=cargo.free_id()
	var pos=rack.installed[a].global_position
	rack.erase(a)
	rig.reweigh()
	var b=cargo.create(id,d.kind,pos)
	b.hp=d.hp
	b.gravity_scale=0
	b.set_meta("holder",p.peer)
	p.add_collision_exception_with(b)
	p.held=id
	p.turn=d.turn
	p.reach=1.04 if p.inside else 2.16
	p.pin=Vector3.ZERO
	p.manual_reach=false
	p.lock_rotation=true
	p.occluded=0.
	b.global_basis=car.global_basis*Basis(Vector3.UP,p.turn*PI*.5)

func act(p,action,cell):
	if action=="fit_gravity":
		combat.ink.equip_tool(combat,p)
		return
	if action=="fit_paint":
		combat.ink.fit(combat,p,cell)
		return
	if action=="field_end":
		if p.hauling:expedition._drop_carry(p)
		elif p.held>=0:Gun.release(p,cargo.goods,false)
		return
	if action=="field_rack":
		if p.held<0 and !p.hauling and !p.downed and !p.cook and p.gear<0 and p.life.has_kind(5) and !p.driving() and !p.sleeping and !p.hammer and !p.wire_tool:
			var rack=rig.active_grid(p)
			if cell>=0 and rack.pointed_load(p)==cell:_unrack(p,rack,cell)
		return
	if action=="field_prop":
		if p.held<0 and !p.hauling and !p.downed and !p.cook and p.gear<0:
			var target=Gun.pick(p)
			if target and target.id==cell:Gun.grab(p)
		return
	if action=="field_lift" or action=="exp_toss" or (p.hauling and action in ["rotate","closer","farther","drop","throw"]):
		expedition.field_action(p,action,cell)
		return
	if p.hauling and action in ["grab","slot","use","discard","store"]:return
	if action=="exp_pick":
		if expedition==null or !expedition.active_run() or expedition.phase!=expedition.COMBAT:return
		if expedition.nearest_pickup(p.peer,true).get("id",-1)!=cell:return
		expedition.player_action(p,"use")
		return
	if action=="exp_gun":
		if expedition!=null and !p.downed and !p.sleeping:
			expedition.on_noise(p.global_position+Vector3.UP,46.,"gun")
		return
	if action=="exp_vote":
		if expedition!=null:expedition.vote(p,cell)
		return
	if action=="exp_service":
		if expedition!=null:expedition.service(p,cell)
		return
	if action=="exp_choice":
		if expedition!=null:expedition.player_choice(p,cell)
		return
	if action=="exp_restart":
		if p.peer==1 and expedition!=null and expedition.phase in [expedition.DEFEAT,expedition.VICTORY]:expedition.restart()
		return
	if action=="exp_leave":
		if p.peer==1 and expedition!=null:expedition.stop_run()
		return
	if action=="exp_continue":
		if expedition!=null:expedition.player_continue(p)
		return
	if action=="exp_reroll":
		if expedition!=null:expedition.player_reroll(p)
		return
	if expedition!=null and expedition.active_run() and expedition.phase!=expedition.COMBAT:return
	if p.held>=Gun.Wreck.FIRST_ID and action=="use":return
	if action=="scan":
		if expedition!=null and expedition.active_run():expedition.player_action(p,"scan",cell)
		return
	if p.held<0 and expedition!=null and expedition.active_run() and expedition.phase==expedition.COMBAT and action in ["use","drop"]:
		if expedition.player_action(p,action,cell):return
	if action=="bash":
		combat.begin_strike(p)
		return
	if action=="crouch":
		p.toggle_crouch()
		return
	if action=="dodge":
		if cell==4:
			# double-tap Shift: dash along the currently held WASD direction, or forward when idle
			var mv:=Vector3(p.axes.x,0.0,p.axes.y)
			if mv.length()<0.15:mv=Vector3(0.0,0.0,-1.0)
			p.start_dodge_local(mv)
		else:
			p.start_dodge(cell)
		return
	var work=car.cabin.work
	if action in ["end_grab","end_use","stop_work"]:
		if work.jobs.has(p.peer) and (action=="stop_work" or action=="end_"+work.jobs[p.peer].key):work.cancel(p)
		return
	if work.jobs.has(p.peer):
		if action in ["grab","use"]:return
		work.cancel(p)
	if action=="service":
		note(p,car.cabin.service(p,cell))
		return
	if action=="grab" and p.gear==rig.WELD and !p.sleeping and !p.driving() and p.held<0:
		var piece=car.cabin.hit(p)
		if piece>=0 and piece<preload("res://scripts/Installables.gd").furniture_count():
			work.begin(p,work.REPAIR,piece,action)
			return
	if p.climb!=0.:return
	if p.sleeping:
		if sleep_skip_active:return
		if action=="use":
			if sleep_picker_open:_confirm_sleep_choice()
			else:_open_sleep_picker(p)
		elif action in ["drop","jump"]:
			if sleep_picker_open:_close_sleep_picker(true)
			else:
				p.sleeping=false
				p.offset=p.bed_return
				p.update_pose()
		return
	if utility.action(p,action,cell):return
	if action in ["use","grab"] and !p.hammer and p.held<0 and !p.driving():
		var ext_uid=rig.aimed_extension(p)
		if ext_uid!="":
			var ext_msg=rig.toggle_extension(ext_uid,p)
			if ext_msg!="":
				note(p,ext_msg)
				SaveSystem.save_station(grid,cargo)
				return
	if Gun.controls(p,action):return
	var rack=rig.active_grid(p)
	if p.held>=0 and action in ["drop","throw","grab"]:
		Gun.release(p,cargo.goods,action=="throw")
		return
	if p.held>=Gun.DOOR and action!="jump":return
	if action=="use" and car.refinery.aimed(p):
		car.refinery.interact(p)
		return
	if action in ["store","repack","consume","discard"]:
		item_command(p,action,cell)
		return
	if action=="use":
		var ground=supplies.ground_target(p)
		if ground>=0:
			note(p,supplies.recover(p,ground))
			SaveSystem.save_station(grid,cargo)
			return
	if action=="use" and !p.driving():
		var supply=supplies.target(p)
		if supply>=0:
			note(p,supplies.pickup(p,supply))
			return
	if action=="use" and supplies.drink_target(p):
		note(p,supplies.drink_pickup(p))
		return
	if action=="hammer":
		if p.held<0 and !p.driving():
			p.hammer=!p.hammer
			p.plan=-1
		return
	if action=="grab" and !p.hammer and p.held<0 and car.target(p)=="" and rack.pointed_load(p)<0:
		if Gun.grab(p):return
	if !p.driving() and p.held<0:
		if p.hammer and action in ["use","grab","throw","next","prev","rotate"]:
			car.cabin.action(p,action)
			return
		if action in ["use","grab"] and car.target(p)=="" and car.cabin.hit(p)>=0:
			car.cabin.action(p,action)
			if action=="use" and p.sleeping and !sleep_skip_active and !sleep_picker_open:_open_sleep_picker(p)
			return
	if p.hammer and action!="jump":return
	if p.roof and action not in ["jump","use","grab"]:return
	if cell<0 or cell>=grid.COUNT:return
	if action=="jump":
		p.jump()
		return
	if action=="route" and p.driving() and absf(car.speed)<.2:
		GameState.scenic=!GameState.scenic
		note(p,"富矿线 · 未探索站点 10 件物资" if GameState.scenic else "常规线 · 未探索站点 7 件物资")
		return
	if action=="use" or action=="grab":
		if p.held in cargo.goods:
			if action=="grab":return
			var b=cargo.goods[p.held]
			if b.get_meta("holder")!=p.peer or b.position.distance_to(p.eye())>3.5:return
			var k=b.get_meta("kind")
			var i=rack.aim(p,k,p.turn)
			if i<0:
				note(p,"靠近打开的车门，对准货舱点阵")
			elif rack.put(i,k,p.turn,b.hp):
				rig.reweigh()
				cargo.remove(p.held)
				p.held=-1
				note(p,"已固定到 "+rack.code(i))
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
		if action=="grab" and !p.driving() and p.field_active and p.life.has_kind(5):
			var a=rack.pointed_load(p)
			if a>=0:
				_unrack(p,rack,a)
			else:note(p,"对准 8.5 米内的货物、门板或可移动物件")
		return
	if !p.inside or !GameState.parked:return
	if !GameState.in_service_zone(car.position):return
	match action:
		"sell":note(p,"出售货舱物资  + $%d"%rig.sell())
		"upgrade":note(p,"使用牵引手套把引擎送到打开的车头检修口")
		_:return
	SaveSystem.save_station(grid,cargo)

func issue(action,cell):
	if direct_field and action in ["throw","exp_toss"]:
		release_delay=.365
	if gun.visible:
		var owner_player=players.get(multiplayer.get_unique_id())
		if owner_player:gun.intent("throw" if action=="exp_toss" else action,owner_player.held>=0 or owner_player.hauling)
	# Preserve the intended E action across network delay. A second pickup sent
	# before the first acknowledgement must not turn into a throw on arrival.
	if action=="use" and !direct_field and expedition!=null and expedition.active_run() and expedition.phase==expedition.COMBAT:
		var local_peer=multiplayer.get_unique_id()
		var carried=expedition.carried_id(local_peer)
		if carried>=0:
			action="exp_toss"
			cell=carried
		else:
			var near_item=expedition.nearest_pickup(local_peer,true)
			if !near_item.is_empty():
				action="exp_pick"
				cell=near_item.id
	if expedition and expedition.active_run():
		var pilot=players.get(multiplayer.get_unique_id())
		if pilot and pilot.hauling and action in ["drop","throw","rotate","closer","farther"]:
			cell=expedition.carried_id(pilot.peer)
		elif pilot and action=="grab" and pilot.field_active and pilot.held<0:
			var target=expedition.field_target(pilot)
			if target>=0:
				action="field_lift"
				cell=target
	if !multiplayer.is_server() and action=="slot" and cell in range(4):
		var me=combat.local_player()
		if me and !me.cook:utility.equip(me,me.life.favorites[cell])
	if multiplayer.is_server():queued.append([1,action,cell,look])
	else:request.rpc_id(1,action,cell,look)

# A contextual hold is independent of the favourite wheel. Start and end
# are reliable intents, even when E goes up before a grab is acknowledged.
var direct_field=false
var return_weapon=false
var release_delay=0.
var grip_timeout=0.
var grip_confirmed=false

func _reach(p):
	if direct_field:return true
	if p.hauling or p.held>=0 or p.hammer or p.wire_tool or p.gear>=0 or p.cook or p.driving() or p.sleeping or p.climb or p.downed or p.knockdown_t>0.:return false
	if !p.life.has_kind(5) or kit.radial or kit.service_open or combat.ink.opened():return false
	if car.target(p)!="" or car.refinery.aimed(p) or supplies.target(p)>=0 or supplies.ground_target(p)>=0:return false
	var large=expedition.field_target(p)
	var secured=rig.active_grid(p).pointed_load(p) if large<0 else -1
	var hit=Gun.pick(p) if large<0 and secured<0 else {}
	if large<0 and secured<0 and (!hit or hit.body.has_meta("supply")):return false
	direct_field=true
	return_weapon=combat.cannon_active
	grip_confirmed=false
	grip_timeout=1.25
	release_delay=0.
	if return_weapon:
		combat.set_cannon(false)
		combat.handling.lower(combat.cannon)
	gun.enter_field(return_weapon)
	gun.intent("grab",false)
	if large>=0:issue("field_lift",large)
	elif secured>=0:issue("field_rack",secured)
	else:issue("field_prop",hit.id)
	return true

func _let_go():
	if !direct_field:return
	issue("field_end",0)
	grip_confirmed=true
	release_delay=maxf(release_delay,.146)

func _follow_hand(p,dt):
	if !direct_field:return
	grip_timeout-=dt
	if p.hauling or p.held>=0:
		grip_confirmed=true
		return
	if !grip_confirmed and grip_timeout>0.:return
	if !grip_confirmed:
		_let_go()
		return
	if release_delay<=0.:release_delay=.146
	release_delay-=dt
	gun.withdraw=1.-smoothstep(0.,.146,release_delay)
	if release_delay>0.:return
	gun.withdraw=0.
	direct_field=false
	if return_weapon and !p.downed and !p.hammer and !p.wire_tool and p.gear<0 and !p.sleeping:
		combat.set_cannon(true)
	return_weapon=false

func _unhandled_input(e):
	if direct_field and e is InputEventKey and e.keycode==KEY_E and !e.pressed:
		_let_go()
		return
	if paused and ui.weapon_panel.visible:
		if e is InputEventKey and e.pressed and !e.echo:
			if e.keycode==KEY_ESCAPE:close_bench(false)
			elif e.keycode==KEY_ENTER:close_bench(true)
		return
	if world_map and world_map.opened:
		return
	if editor and editor.active:
		editor.handle_input(e)
		return
	if active and !paused and expedition!=null and expedition.active_run() and expedition.phase!=expedition.COMBAT:
		if e is InputEventMouseMotion or e is InputEventMouseButton:
			return
	if active and sleep_picker_open:
		if e is InputEventKey and e.pressed and !e.echo:
			match e.keycode:
				KEY_A,KEY_LEFT:_sleep_adjust(-0.25)
				KEY_D,KEY_RIGHT:_sleep_adjust(0.25)
				KEY_W,KEY_UP:_sleep_adjust(1.0)
				KEY_S,KEY_DOWN:_sleep_adjust(-1.0)
				KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_confirm_sleep_choice()
				KEY_Q,KEY_ESCAPE:_close_sleep_picker(true)
		return
	if active and !e.is_pressed():
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			issue("end_grab",0)
			if combat.charging:combat.release_trigger(combat.local_player())
		if e is InputEventKey and e.keycode==KEY_E:issue("end_use",0)
	if active and !paused and e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F and !tablet.opened and expedition!=null and expedition.active_run() and expedition.phase==expedition.COMBAT:
		issue("scan",0)
		return
	if active and e is InputEventKey and e.pressed and !e.echo and e.keycode in [KEY_TAB,KEY_B,KEY_ESCAPE,KEY_F]:issue("stop_work",0)
	if direct_field and e is InputEventKey and e.pressed and e.keycode not in [KEY_E,KEY_R,KEY_Q,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_Z]:
		if e.keycode in [KEY_TAB,KEY_ESCAPE,KEY_B]:_let_go()
		return
	if active and !paused and !tablet.opened:
		var pilot=combat.local_player()
		if pilot and combat.ink.input(combat,pilot,e):return
		if expedition!=null and expedition.active_run():
			if e is InputEventKey and e.pressed and !e.echo and expedition.handle_key(e.keycode):return
		if pilot and e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_Z and !kit.radial and !kit.service_open and !pilot.cook:
			issue("crouch",0)
			return
		if pilot and combat.cannon_active and !kit.radial and !kit.service_open:
			if (e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_V) or (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_MIDDLE):
				combat.bash(pilot)
				return
		if pilot and combat.relay.active():
			if combat.relay.input(e,pilot):return
		elif pilot and e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_K and !kit.held and !kit.radial and !kit.service_open and !(expedition!=null and expedition.active_run()):
			combat.relay.start(pilot)
			return
		elif kit.input_event(e):return
	if active and tablet.opened:
		tablet.handle(e)
		return
	if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_ESCAPE:
		if active:
			pause_game(!paused)
		elif pending:
			finish("已取消连接")
		return
	if !active or paused:
		return
	if e is InputEventMouseMotion:
		if sleep_skip_active:return
		look=fps_view.look_input(look,e.relative)
		return
	var action=""
	var me=players.get(multiplayer.get_unique_id())
	if !me:return
	if e is InputEventKey and e.pressed and !e.echo:
		if e.keycode==KEY_E and !me.hammer and !me.wire_tool and !me.cook and !combat.arena_active:
			var k=car.cabin.hit(me)
			if bench_access(me,k):
				open_bench(me,k)
				return
		if e.keycode==KEY_Y and combat.arena_active and !tablet.opened and !kit.radial:
			combat.cycle_drill(me)
			return
		if e.keycode==KEY_P:
			if me!=null and !me.sleeping and !me.driving() and me.climb==0. and !tablet.opened and combat!=null:
				combat.toggle_arena(me)
			return
		if e.keycode==KEY_E and _reach(me):return
		if (me.hauling or (direct_field and me.held>=0)) and e.keycode in [KEY_R,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_Q]:
			issue({KEY_R:"rotate",KEY_BRACKETLEFT:"closer",KEY_BRACKETRIGHT:"farther",KEY_Q:"drop"}[e.keycode],0)
			return
		if e.keycode==KEY_X:
			if combat.cannon_active:
				combat.set_cannon(false)
				combat.exp_manual_stow=true
			else:toast("Tab 背包 · 点击土豆发射器分配收藏键，再按 1–4 取出")
			return
		if e.keycode==KEY_R and combat!=null and combat.cannon_active:
			combat.start_reload()
			return
		if combat!=null and combat.cannon_active and e.keycode in [KEY_TAB,KEY_B,KEY_G,KEY_H,KEY_V,KEY_C]:
			combat.set_cannon(false)
		if e.keycode in [KEY_TAB,KEY_B]:
			if !me.sleeping and !me.driving() and me.climb==0.:
				if me.hauling or me.held>=0 or me.gear>=0 or me.wire_tool:issue("drop",0)
				tablet.toggle(true)
			return
		if e.keycode==KEY_G:
			try_open_editor()
			return
		action={KEY_C:"wire",KEY_U:"console",KEY_V:"weld",KEY_H:"hammer",KEY_SPACE:"jump",KEY_E:"use",KEY_Q:"drop",KEY_T:"sell",KEY_R:"rotate" if me.held>=0 or me.hammer or me.gear>=0 or me.cook or me.wire_tool else "upgrade",KEY_N:"route"}.get(e.keycode,"")
		if (me.cook or me.hammer or me.gear==rig.WELD) and e.keycode in [KEY_LEFT,KEY_RIGHT]:
			action="prev" if e.keycode==KEY_LEFT else "next"
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if direct_field and me.held>=0:
					issue("use" if me.held<Gun.DOOR else "drop",0)
					return
				if expedition and expedition.active_run() and expedition.carried_id(me.peer)>=0:
					issue("exp_toss" if expedition._near_rv(me) else "drop",expedition.carried_id(me.peer))
					return
				if combat!=null and combat.cannon_active:
					combat.trigger(me)
					return
				action="grab"
			MOUSE_BUTTON_RIGHT:
				if combat!=null and combat.cannon_active:return
				action="throw"
			MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP:
				if me.hammer or me.gear>=0:action="next" if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else "prev"
				elif me.hauling or direct_field or me.held>=Gun.DOOR or (me.held>=0 and e.shift_pressed):
					action="closer" if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else "farther"
				elif me.held>=0:action="rotate"
	if action!="":issue(action,0)

func try_open_editor():
	if !active or paused or !GameState.parked:return
	if world_map and world_map.opened:return
	var me=players.get(multiplayer.get_unique_id())
	if !me or me.driving() or me.sleeping or me.climb!=0.:return
	if combat!=null and combat.arena_active:
		note(me,"战斗测试场中无法改装 · 按 P 返回房车")
		return
	if combat!=null and combat.cannon_active:combat.set_cannon(false)
	if editor:
		if me.held>=0:Gun.release(me,cargo.goods,false)
		me.hammer=false;me.plan=-1;me.wire_tool=false;me.gear=-1
		fps_view.mark_editor()
		var start_mode="furniture" if (me.inside or me.roof) else "vehicle"
		editor.open(start_mode)
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _physics_process(dt):
	if !active:
		return
	var id=multiplayer.get_unique_id()
	if id not in players:
		return
	var me=players[id]
	if !auto_test:
		me.visual_pose=combat.presentation(me)
		me.jump_held=Input.is_key_pressed(KEY_SPACE)
	dodge_clock+=dt
	dodge_local_cd=maxf(0.0,dodge_local_cd-dt)
	var navigating=(combat.relay.active() and combat.relay.phase!=combat.relay.FIGHT) or (expedition.active_run() and expedition.phase!=expedition.COMBAT)
	if navigating:me.jump_held=false
	var move_input_ok=!combat.ink.opened() and !navigating and !paused and !tablet.opened and !kit.service_open and !kit.radial and !me.cook and !(editor and editor.active) and !(world_map and world_map.opened)
	var axes=Vector2.ZERO
	if move_input_ok:
		axes=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var sprint=Input.is_key_pressed(KEY_SHIFT)
	if !auto_test:
		input_state(me,axes,look,sprint)
		# WASD double-tap dodge (on foot). Second press within 0.28s queues a short dash.
		if move_input_ok and dodge_local_cd<=0.0 and !me.inside and !me.sleeping and me.climb==0.0 and !me.driving():
			for key in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_SHIFT]:
				var down=Input.is_key_pressed(key)
				var was=bool(dodge_prev.get(key,false))
				if down and !was:
					var last=float(dodge_last.get(key,-99.0))
					var gap=dodge_clock-last
					if gap>=DODGE_TAP_MIN and gap<=DODGE_TAP_WINDOW:
						if me.can_dodge():
							var code={KEY_A:0,KEY_D:1,KEY_W:2,KEY_S:3,KEY_SHIFT:4}[key]
							issue("dodge",code)
							dodge_local_cd=0.34
						dodge_last[key]=-99.0
					else:
						dodge_last[key]=dodge_clock
				dodge_prev[key]=down
		else:
			for key in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_SHIFT]:
				dodge_prev[key]=Input.is_key_pressed(key)
	if !multiplayer.is_server():
		if !auto_test:
			send_input.rpc_id(1,axes,look,sprint,me.visual_pose)
		return
	if paused and !NetworkManager.online:
		return
	for q in queued:
		if q[0] in players:
			var p=players[q[0]]
			input_state(p,p.axes,q[3],p.running)
			act(p,q[1],q[2])
	queued.clear()
	combat.tick_strikes(dt)
	if expedition.active_run() and expedition.phase!=expedition.COMBAT:
		expedition.tick(dt)
		send_timer+=dt
		if NetworkManager.online and send_timer>=.05:
			send_timer=0.
			make_frame()
		return
	for p in players.values():
		if p.peer!=1 and Time.get_ticks_msec()-p.last_input>360:
			p.axes=Vector2.ZERO
	var axes_driver=players[car.driver].axes if car.driver in players else Vector2.ZERO
	utility.tick(dt)
	car.drive(dt,axes_driver)
	car.cabin.advance_ladder(dt)
	if !expedition.active_run() and !(editor and editor.active):check_station()
	car.refinery.tick()
	cargo.tick()
	props.tick()
	for p in players.values():
		var was_inside=p.inside
		p.step(dt)
		car.cabin.work.step(p,dt)
		if was_inside!=p.inside:adjust_view(p)
		if p.held>=0:Gun.pull(p,cargo.goods,dt)
	car.cabin.tick(dt,grid)
	rig.tick(dt)
	for p in players.values():
		if expedition!=null and expedition.active_run() and p.downed:continue
		if combat.relay.active() and combat.relay.phase!=combat.relay.FIGHT:continue
		var temp=22. if combat.relay.active() else rig.degrees(p)
		p.life.tick(dt,temp,!p.inside and p.running and p.axes.length()>.1 and p.held<0,p.sleeping)
		if p.life.hp<=0:
			if combat.relay.active():
				combat.relay.end(combat.relay.LOST)
				continue
			if expedition!=null and expedition.active_run():
				expedition.down_player(p)
				continue
			utility.cancel_cook(p)
			p.wire_tool=false
			Gun.release(p,cargo.goods,false)
			if p.driving():car.driver=0
			p.sleeping=false
			p.gear=-1
			p.roof=false
			p.climb=0.
			p.inside=true
			p.offset=Vector3(.22,.72,-.18)
			p.life.hp=30.
			p.life.heat_time=0.
			p.life.burning=0.
			p.life.food=maxf(30.,p.life.food)
			p.update_pose()
			note(p,"生命耗尽 · 已回到驾驶舱")
	if expedition!=null and expedition.active_run() and multiplayer.is_server():
		expedition.tick(dt)
	if !(editor and editor.active):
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
	if sleep_skip_active:_tick_sleep_skip(dt)
	elif p.sleeping and !sleep_picker_open and !paused and !(editor and editor.active):_open_sleep_picker(p)
	_follow_hand(p,dt)
	if combat!=null:combat.update(dt)
	if editor and editor.active:
		editor.update_camera(dt)
		fps_view.mark_editor()
		gun.visible=false
		hammer.visible=false
		welder.visible=false
		ui.update_game(p,car,rig.active_grid(p),players.size(),cargo,camera,dt)
		car.cabin.describe(p,ui)
		tablet.update(p,dt)
		utility.animate(dt)
		kit.update(p,dt)
		editor.update_editor(dt)
		return
	if expedition!=null:expedition.frame(dt)
	if transition:
		fps_view.snap_next()
		transition=false
	gun.visible=(direct_field or p.field_active or p.hauling or p.held>=0) and p.life.has_kind(5) and !p.wire_tool and !tablet.opened and !p.hammer and !p.driving() and !combat.cannon_active and !combat.ink.opened() and p.gear!=rig.WELD and !p.sleeping and !p.downed and p.climb==0. and !kit.radial and !kit.service_open and !p.cook
	hammer.visible=p.hammer and !tablet.opened and !combat.cannon_active
	welder.visible=p.gear==rig.WELD and !tablet.opened and !combat.cannon_active
	var rack=rig.active_grid(p)
	var stow=Vector3(-.062,-.054,0.) if rack.area.visible else Vector3.ZERO
	fps_view.update(dt,self,p,stow)
	if combat.jets:combat.jets.step(camera,dt)
	car.mirrors.update_feeds(dt,camera,p.inside and !p.roof)
	grid.preview(p,cargo.goods)
	for extra in rig.grids.values():extra.preview(p,cargo.goods)
	notice_timer-=dt
	ui.message.visible=notice_timer>0
	ui.update_game(p,car,rack,players.size(),cargo,camera,dt)
	car.cabin.describe(p,ui)
	var ground=supplies.ground_target(p)
	var supply=supplies.target(p)
	if ground>=0:
		ui.inspector.clear()
		ui.detail.text=supplies.S.NAMES[int(supplies.dropped[ground][0])]+"    /    E 捡起"
		ui.bottom.text="Tab 查看背包"
	elif supply>=0:
		ui.detail.text=supplies.S.NAMES[supplies.KINDS[supply%3]]+"    /    E 放入背包"
		ui.bottom.text="Tab 查看背包"
	elif supplies.drink_target(p):
		ui.inspector.clear()
		ui.detail.text="酒馆品鉴托盘    /    E 取酒    下一款: "+supplies.S.NAMES[supplies.next_drink()]
		ui.bottom.text="Tab 查看背包"
	elif !p.inside and p.hammer and p.plan<0:
		ui.bottom.text="H 收锤   ·   ← → 选择家具   ·   E 拆包   长按左键安装"
	car.refinery.describe(p,ui,cargo.goods)
	if p.gear<0:flux.update(self,p,dt)
	else:
		flux.hide()
		if gun.visible:gun.pose(dt,true,true,.6)
	tablet.update(p,dt)
	utility.animate(dt)
	kit.update(p,dt)
	if combat!=null and combat.arena_active:
		if combat.relay.active():
			ui.detail.text=combat.hud_status() if combat.cannon_active else ""
			ui.bottom.text=combat.hud_controls(true)+"  双击方向闪避" if combat.cannon_active else ""
		elif combat.cannon_active:
			ui.detail.text=combat.drill_title()+"    /    "+combat.hud_status()
			ui.bottom.text=combat.hud_controls(true)+"  Y 模式  K 中继试炼"
		else:
			ui.detail.text=combat.drill_title()+"    Y 模式  K 中继试炼"
			ui.bottom.text="按收藏键或长按 Tab 取出发射器    P 返回房车" if p.life.launcher_ready() else "Tab 背包 · 点击发射器分配收藏键    P 返回房车"
	elif combat!=null and combat.cannon_active and !p.hammer:
		ui.detail.text=combat.hud_status()
		ui.bottom.text=combat.hud_controls(false)
	if expedition!=null and expedition.active_run():
		ui.detail.text=""
		ui.bottom.text=""
	if (sleep_skip_active or sleep_picker_open) and ui!=null:ui.hide_sleep_hud()
	if ui!=null and ui.has_method("sync_minimal_hud"):
		ui.sync_minimal_hud(expedition!=null and expedition.active_run())

func _format_hour(h:float)->String:
	return "%02d:%02d"%[int(floor(fposmod(h,24.0)))%24,int(floor(fposmod(h,1.0)*60.0))]

func _open_sleep_picker(p):
	if sleep_picker_open or sleep_skip_active or p==null or !p.sleeping or desert==null:return
	sleep_picker_open=true
	sleep_pick_player=p
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	ui.show_sleep_time(true)
	_refresh_sleep_picker()

func _close_sleep_picker(wake_player=false):
	if !sleep_picker_open:return
	sleep_picker_open=false
	if ui!=null and ui.has_method("show_sleep_time"):ui.show_sleep_time(false)
	var p=sleep_pick_player
	sleep_pick_player=null
	if active and !paused:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if wake_player and p!=null and is_instance_valid(p) and p.sleeping and !sleep_skip_active:
		p.sleeping=false
		p.offset=p.bed_return
		p.update_pose()
		fps_view.snap_next()

func _sleep_adjust(hours:float):
	if !sleep_picker_open:return
	sleep_choice_hour=fposmod(roundf((sleep_choice_hour+hours)*4.0)/4.0,24.0)
	_refresh_sleep_picker()

func _sleep_set(hour:float):
	if !sleep_picker_open:return
	sleep_choice_hour=fposmod(roundf(hour*4.0)/4.0,24.0)
	_refresh_sleep_picker()

func _refresh_sleep_picker():
	if desert==null or ui==null:return
	var cur=fposmod(desert.day_hour,24.0)
	var target=fposmod(sleep_choice_hour,24.0)
	var delta=fposmod(target-cur,24.0)
	if delta<0.25:delta+=24.0
	sleep_pick_delta=delta
	ui.refresh_sleep_time(cur,target,delta)

func _confirm_sleep_choice():
	if !sleep_picker_open:return
	var p=sleep_pick_player
	var target=fposmod(sleep_choice_hour,24.0)
	_close_sleep_picker(false)
	if p==null or !is_instance_valid(p) or !p.sleeping:return
	_start_sleep_skip(p,target)

func _start_sleep_skip(p, target_hour:float = SLEEP_WAKE_HOUR):
	if sleep_skip_active or p==null or !p.sleeping or desert==null:return
	var cur=fposmod(desert.day_hour,24.0)
	var target=fposmod(target_hour,24.0)
	var delta=fposmod(target-cur,24.0)
	if delta<0.25:delta+=24.0
	sleep_skip_target_hour=target
	sleep_skip_active=true
	sleep_skip_t=0.0
	sleep_skip_duration=1.8
	sleep_skip_start_hour=cur
	sleep_skip_delta=delta
	sleep_skip_prev_cycle=desert.day_cycle_enabled
	sleep_skip_player=p
	desert.set_day_cycle_enabled(false)

func _cancel_sleep_skip():
	if sleep_skip_active:
		sleep_skip_active=false
		if desert!=null:desert.set_day_cycle_enabled(sleep_skip_prev_cycle)
	sleep_skip_player=null
	sleep_skip_t=0.0
	if ui!=null and ui.has_method("set_sleep_overlay"):ui.set_sleep_overlay(0.0,"")

func _tick_sleep_skip(dt:float):
	if !sleep_skip_active:return
	if paused:return
	sleep_skip_t+=dt
	var u=clampf(sleep_skip_t/sleep_skip_duration,0.0,1.0)
	var sm=u*u*(3.0-2.0*u)
	desert.day_hour=fposmod(sleep_skip_start_hour+sleep_skip_delta*sm,24.0)
	desert._light(desert.day_hour,0.0)
	var a=minf(smoothstep(0.0,0.16,u),1.0-smoothstep(0.80,1.0,u))
	ui.set_sleep_overlay(0.64*a,"睡眠中 · %s"%desert.get_clock_text())
	if u<1.0:return
	sleep_skip_active=false
	var target_hour=fposmod(sleep_skip_target_hour,24.0)
	desert.day_hour=target_hour
	desert.set_day_cycle_enabled(sleep_skip_prev_cycle)
	desert._light(desert.day_hour,0.0)
	ui.set_sleep_overlay(0.0,"")
	var p=sleep_skip_player
	sleep_skip_player=null
	if p==null or !is_instance_valid(p):return
	if p.sleeping:
		# apply equivalent survival tick for the skipped game hours (food drain / health recovery / perishables)
		var real_equiv:float=sleep_skip_delta*(desert.day_length/24.0)
		var chunks=36
		var temp=rig.degrees(p)
		for i in chunks:
			p.life.tick(real_equiv/float(chunks),temp,false,true)
		p.sleeping=false
		p.offset=p.bed_return
		p.update_pose()
		fps_view.snap_next()
		note(p,"一觉睡到 %s · 时间快速跳过"%_format_hour(target_hour))

func _apply_land_shake(p) -> void:
	if p==null:return
	var s:float=p.land_shake
	if s<=0.001:return
	var amp:float=minf(s,1.35)
	var t:float=p.shake_clock
	camera.position.y-=sin(t*56.0)*0.036*amp
	camera.position+=camera.basis.x*(sin(t*43.0)*0.018*amp)
	camera.rotation.z+=sin(t*49.0)*0.010*amp
	camera.rotation.x+=sin(t*63.0)*0.0075*amp

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		_let_go()
		issue("stop_work",0)
		if expedition and expedition.active_run() and expedition.carried_id(multiplayer.get_unique_id())>=0:issue("drop",0)
	if what==NOTIFICATION_WM_CLOSE_REQUEST and active:
		if editor and editor.active:editor.close(true)
		SaveSystem.save_station(grid,cargo)

@rpc("any_peer","call_remote","reliable")
func paint_request(axis:Vector3,id:int,dye:int,ads:bool):
	if !multiplayer.is_server() or !combat:return
	combat.ink.request(combat,players.get(multiplayer.get_remote_sender_id()),axis,id,dye,ads)

@rpc("authority","call_remote","unreliable")
func paint_result(peer:int,id:int,dye:int,axis:Vector3,marks:Array,total:float,crit:bool,kills:int):
	if active and combat:combat.ink.receive(combat,peer,id,dye,axis,marks,total,crit,kills)
