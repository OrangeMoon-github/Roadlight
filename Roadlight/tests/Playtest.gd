extends Node
var world
var timer=0.0
var flags=[]
var phase=0
var client=false
var solo=false

func _ready():
	SaveSystem.path="user://test_%s.json"%OS.get_process_id()
	world=preload("res://scenes/Main.tscn").instantiate()
	add_child(world)
	world.auto_test=true
	client="client" in OS.get_cmdline_user_args()
	solo="solo" in OS.get_cmdline_user_args()
	if solo:
		world.menu("solo")
	elif client:
		world.menu("join")
	else:
		world.menu("host")
	print("READY ",OS.get_cmdline_user_args())

func done(msg):
	print("PASS ",msg)
	phase+=1
	timer=0

func do_action(p,cmd,cell=0):
	if client:
		world.request.rpc_id(1,cmd,cell,Vector2(p.yaw,p.pitch))
	else:
		world.act(p,cmd,cell)

func _physics_process(delta):
	timer+=delta
	if timer>23:
		print("FAIL timeout at ",phase,"   ",world.players.keys()," grid ",world.grid.cells)
		get_tree().quit(1)
		return
	if !world.active:
		return
	var id=multiplayer.get_unique_id()
	if id not in world.players:
		return
	var p=world.players[id]
	if !solo and !client:
		match phase:
			0:
				if world.players.size()==2:
					done("two players")
					world.act(p,"route",0)
					p.axes=Vector2.UP
			1:
				if GameState.parked:
					p.axes=Vector2.ZERO
					done("drove to station")
			2:
				if world.grid.cells[5]==0:
					done("remote cargo placed")
					world.act(p,"go",0)
					assert(GameState.parked)
			3:
				if GameState.credits==25:
					done("remote sale")
					world.act(p,"go",0)
			4:
				if world.players.size()==1:
					done("guest disconnected")
					get_tree().quit()
		return
	match phase:
		0:
			if solo or world.players.size()==2:
				if solo:
					p.axes=Vector2.UP
					world.act(p,"route",0)
				else:
					world.send_input.rpc_id(1,Vector2.DOWN,Vector2.ZERO,false)
				done("session")
		1:
			if GameState.parked:
				assert(world.cargo.goods.size()==10)
				assert(absf(GameState.fuel-44)<.05)
				p.axes=Vector2.ZERO
				if solo:
					do_action(p,"use")
				do_action(p,"door")
				done("arrived")
		2:
			if !p.inside and timer>.32:
				var target=world.cargo.goods[0]
				var dir=(target.position-p.eye()).normalized()
				p.yaw=atan2(-dir.x,-dir.z)
				p.pitch=asin(dir.y)
				p.update_pose()
				do_action(p,"grab")
				done("requested grab")
		3:
			if p.held==0 and timer>.7:
				done("held alloy")
				do_action(p,"use",5)
		4:
			if world.grid.cells[5]==0:
				assert(!world.cargo.goods.has(0))
				assert(!world.grid.put(5,2))
				done("installed in B2")
			elif timer>1.5:
				do_action(p,"use",5)
		5:
			if timer>.35:
				do_action(p,"door")
				done("return")
		6:
			if p.inside:
				if solo:
					world.grid.put(2,1)
					world.grid.put(0,2)
					world.grid.tick(1)
					assert(world.grid.temperature[0]>22 and world.grid.temperature[1]==22)
					do_action(p,"fuel",0)
					assert(absf(GameState.fuel-51)<.1)
				do_action(p,"sell")
				done("sell")
		7:
			if solo:
				do_action(p,"upgrade")
				assert(GameState.motor==2 and GameState.credits==30)
				do_action(p,"use")
				do_action(p,"go")
				assert(!GameState.parked and world.car.driver==1 and world.cargo.goods.is_empty())
				world.finish("")
				world.menu("load")
				assert(GameState.parked and GameState.credits==30 and GameState.motor==2)
				assert(!world.cargo.goods.has(0))
				done("upgrade, next leg and restore")
				get_tree().quit()
			elif GameState.credits==25 and !GameState.parked:
				done("sale, departure synchronized")
				world.finish("")
				get_tree().quit()
