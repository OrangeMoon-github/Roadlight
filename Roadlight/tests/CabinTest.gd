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

func key(code):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		Input.parse_input_event(e)
		await ticks(2)

func tile(i):
	return w.tablet.origin()+w.tablet.GRID+Vector2(i%8,i/8)*64+Vector2(20,20)

func pointer(pos,down=null):
	var e=InputEventMouseMotion.new() if down==null else InputEventMouseButton.new()
	if down!=null:
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
	else:e.button_mask=MOUSE_BUTTON_MASK_LEFT if w.tablet.dragging else 0
	e.position=pos
	get_viewport().push_input(e,true)
	await ticks(2)

func click(pos):
	await pointer(pos,true)
	await pointer(pos,false)

func survival():
	var s=preload("res://scripts/Survival.gd").new()
	s.hurt(49.)
	s.tick(4.,22.,false,false)
	check(s.hp==41.,"healing delay")
	for i in 40:s.tick(1.,22.,false,false)
	check(s.hp==60.,"passive healing stays in segment")
	s.tick(4.,22.,false,true)
	check(s.hp==68.,"sleep crosses segment")
	s.food=60.
	s.tick(.1,22.,false,false)
	check(s.hp==60. and s.cap()==60.,"one segment locked")
	s.food=30.
	s.tick(.1,22.,false,false)
	check(s.hp==30. and s.cap()==30.,"two segments locked")
	s.consume(1)
	check(s.cap()==60. and s.hp==30.,"eating unlocks without healing")
	var food=s.food
	s.tick(1.,22.,true,false)
	check(food-s.food>1.,"running drains faster")
	s.tick(1.,-8.,false,false)
	check(s.hp<30. and s.cold_time>0.,"cold exposure")
	food=s.food
	s.tick(1.,40.,false,false)
	check(s.hp<29. and s.cold_time==0 and s.food<food-.2,"heat drains health and food")
	for i in 8:s.tick(1.,56.,false,false)
	check(s.burning>0. and s.consume(3) and s.burning==0.,"extreme heat and water")
	var separate=preload("res://scripts/Thermal.gd").new()
	w.grid.put(0,1)
	w.grid.put(16,1)
	room.tick(30.,w.grid)
	check(room.zone.degrees>36. and separate.degrees==22.,"rear loads heat only their own module")
	w.grid.clear_all()
	room.zone.degrees=22.

func tablet():
	p.life.food=55.
	await key(KEY_TAB)
	await ticks(14)
	check(w.tablet.opened,"tablet opens")
	var tab=w.tablet
	await pointer(tile(2))
	check(tab.hover==[0,[1,2,0]],"hover can shows its card")
	await click(tile(0))
	check(tab.menu and !tab.dragging and tab.picked==[0,0,0],"click opens menu")
	await click(tile(37))
	check(!tab.menu and p.life.items[0]==[0,0,0],"clicking empty space cannot move item")
	await pointer(tile(0),true)
	await pointer(tile(2))
	await key(KEY_R)
	check(tab.dragging and tab.turn==1,"rotate during drag")
	await pointer(tile(2),false)
	check(p.life.items[0]==[0,0,0] and !tab.dragging,"overlap snaps back")
	await pointer(tile(8),true)
	await pointer(tile(33))
	await key(KEY_R)
	await pointer(tile(33),false)
	check(p.life.items[0]==[0,32,1] and !tab.menu,"rotate around grabbed tile")
	await click(tile(2))
	await click(tab.origin()+tab.menu_pos+Vector2(62,62))
	check(p.life.items.size()==9 and p.life.food>78.,"use food from menu")
	await click(tile(32))
	await click(tab.origin()+tab.menu_pos+Vector2(62,102))
	check(p.life.items.size()==8 and w.supplies.loose.size()==1,"menu drops real item")
	await key(KEY_ESCAPE)
	check(!w.tablet.opened and !w.paused,"tablet escape")
	var data=SaveSystem.read_station()
	check(data.has("drops") and data.drops.size()==1,"floor item saved")
	var item=w.supplies.loose[0]
	check(item.get_parent()==w.car,"floor item attached to vehicle")
	aim(item.position+Vector3.UP*.111)
	act()
	check(w.supplies.loose.is_empty() and p.life.items.size()==9,"recover dropped snack with E")
func reinstall(k,target):
	aim(room.pieces[k].pos if k else Vector3(.788,1.15,.62))
	check(room.hit(p)==k,"aim "+room.LABEL[k])
	act("grab")
	room.work.step(p,2.)
	check(room.pieces[k].placed and p.work and p.work[2]>.39,"sustained hammer progress")
	room.work.step(p,3.01)
	await ticks(20)
	check(!room.pieces[k].placed and room.colliders[k].disabled,"removed "+room.LABEL[k])
	var found=false
	for b in w.cargo.goods.values():
		if b.get_meta("kind")!=3+k:continue
		aim(w.car.to_local(b.position))
		w.act(p,"use",0)
		found=p.plan==k
		break
	check(found,"recover furniture from physical box")
	aim(target)
	check(room.candidate(p,k).get("ok",false),"valid "+room.MOUNT[room.MODE[k]])
	act()
	room.work.step(p,5.)
	check(room.pieces[k].placed and p.plan==-1 and !room.colliders[k].disabled,"installed "+room.LABEL[k])
	act("throw")

func _ready():
	SaveSystem.path="user://cabin_test_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	await ticks(16)
	p=w.players[1]
	room=w.car.cabin
	survival()
	await tablet()
	p.offset=Vector3(0,.72,-.2)
	var before=p.life.food
	act("jump")
	await ticks(25)
	check(p.life.food<before-1.49,"jump drains energy")
	aim(room.WINDOWS[2])
	act()
	check(room.shades==4,"independent curtain")
	aim(room.pieces[3].pos)
	var fuel=GameState.fuel
	var battery=w.utility.charge
	act()
	await ticks(15)
	check(room.pieces[3].on and GameState.fuel==fuel and w.utility.charge<battery and room.zone.degrees<22.,"fan consumes electricity and cools")
	act()
	aim(room.pieces[2].pos)
	act()
	check(!room.pieces[2].on,"switch lamp")
	p.life.hp=29.8
	aim(room.pieces[1].pos)
	act()
	await ticks(20)
	check(p.sleeping and p.life.hp>30.,"RV bed heals")
	act()
	check(!p.sleeping and p.offset.z<0.,"return from RV bed")
	aim(room.HATCH)
	act()
	await ticks(55)
	check(room.open and room.extension>.98,"hatch and ladder")
	aim(Vector3(0,1.65,1.72))
	act()
	await ticks(90)
	check(p.roof and p.offset.y>3.,"climb up")
	aim(room.HATCH)
	act()
	await ticks(90)
	check(!p.roof and p.offset.y<1.,"climb down")
	p.offset=Vector3(0,.72,-.2)
	aim(room.HATCH)
	act()
	await ticks(55)
	check(!room.open and !room.ladder.visible,"retract ladder")
	await key(KEY_H)
	check(p.hammer,"equip hammer")
	p.offset=Vector3(0,.72,4.)
	aim(Vector3(0,2.,5.64))
	check(!room.candidate(p,4).get("ok",true),"rear doorway excluded")
	aim(Vector3(-1.1,2.,5.64))
	var rear=room.candidate(p,4)
	check(rear.get("ok",false) and rear.rot==1,"rear wall placement")
	p.offset=Vector3(0,.72,-.2)
	check(!room.valid(room.bounds(5,room.pieces[0].pos,0)),"overlap blocked")
	check(!room.valid(room.bounds(5,Vector3(0,.94,1.3),0)),"ladder access protected")
	check(!room.valid(room.bounds(5,Vector3(1.4,.94,2.3),0)),"through wall blocked")
	await reinstall(3,Vector3(1.445,2.18,1.391))
	await reinstall(2,Vector3(.62,2.86,2.44))
	await reinstall(0,Vector3(.996,.72,1.323))
	check(absf(room.pieces[0].pos.x-.996)<.001,"no grid snap")
	for j in room.pieces.size():
		act("next")
		if p.plan==5:break
	act("rotate")
	aim(Vector3(-.51,.72,2.16))
	act()
	room.work.step(p,5.)
	check(room.pieces[5].placed and room.pieces[5].rot==1,"rotate spare stool")
	act("hammer")
	GameState.credits=10
	aim(room.pieces[0].pos)
	act()
	check(GameState.credits==10 and p.life.items.size()==9,"bare island never sells food")
	p.inside=false
	p.position=Vector3(5.25,0.,2.55)
	aim(w.car.to_local(w.supplies.goods[1].global_position+Vector3.UP*.14))
	act()
	act()
	check(w.supplies.taken==2 and p.life.items.size()==10,"pick up water only once")
	var saved=p.life.items.duplicate(true)
	var hp=p.life.hp
	w.finish("")
	await ticks(3)
	w.menu("load")
	p=w.players[1]
	check(w.supplies.taken==2 and !w.supplies.goods[1].visible,"supplies save")
	check(room.shades==4 and room.pieces[5].placed and !room.pieces[2].on,"cabin save")
	check(p.life.items==saved and absf(p.life.hp-hp)<.01,"survivor save")
	get_tree().quit(1 if failed else 0)
