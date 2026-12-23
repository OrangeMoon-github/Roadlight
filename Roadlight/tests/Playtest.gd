extends Node
var w
var p
var failed=false

func check(ok,msg):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",msg)

func ticks(n):
	for i in n:await get_tree().physics_frame

func point(target):
	var dir=(target-p.eye()).normalized()
	p.yaw=atan2(-dir.x,-dir.z)-(w.car.rotation.y if p.inside else 0.)
	p.pitch=asin(dir.y)
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)
	return w.look

func _ready():
	SaveSystem.path="user://play_m2_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	var args=OS.get_cmdline_user_args()
	if "host" in args or "client" in args:await pair("host" in args)
	else:await solo()
	get_tree().quit(1 if failed else 0)

func solo():
	w.menu("solo")
	await ticks(32)
	p=w.players[1]
	var grid=w.grid
	var car=w.car
	var cargo=w.cargo
	w.act(p,"jump",0)
	await ticks(9)
	check(p.lift>.15,"interior jump")
	await ticks(18)
	p.offset=Vector3(.35,.72,-1.2)
	p.update_pose()
	for c in car.controls:
		if c.key in ["aux1","aux2"] or c.p.z> -2. or c.key=="leave":continue
		point(car.to_global(c.p))
		check(car.target(p)==c.key,"standing "+c.key)
		w.act(p,"grab",0)
	check(car.headlights and !car.opened[0] and !car.opened[1] and car.horn_serial==1,"standing switches")
	check(!car.cabin.pieces[2].on and car.cabin.pieces[3].on,"console toggles existing light and fan")
	for key in ["side","rear","lamp","fan","interior"]:car.operate(key)
	p.offset=Vector3(0,.72,5.38)
	p.yaw=0
	p.axes=Vector2.DOWN
	await ticks(15)
	check(!p.inside,"exit via rear")
	p.axes=Vector2.ZERO
	await ticks(25)
	p.axes=Vector2.UP
	await ticks(28)
	check(p.inside,"reboard rear")
	p.axes=Vector2.ZERO
	p.inside=false
	var hud=w.ui.inspector
	p.position=Vector3(-4.5,0,1.4)
	var hidden=cargo.create(72,1,Vector3(-6.12,.2,1.4))
	point(hidden.position)
	await ticks(4)
	check(hud.focus==null and !w.Gun.target(p),"guardrail occludes interaction")
	cargo.remove(72)
	p.position=Vector3(2.,0,-.51)
	point(cargo.goods[1].position)
	await ticks(4)
	check(hud.focus==1 and hud.card.get("hp")==100 and hud.card.extra.size()==1,"hover shows coil and item temperature")
	var coil=cargo.TYPES[1]
	coil.traits.append("测试属性")
	await ticks(3)
	check(hud.card.extra.has("测试属性"),"trait slot from resource")
	coil.traits.clear()
	var sample=cargo.goods[0].get_child(1).mesh
	check(sample.get_surface_count()>=4 and sample.surface_get_material(0) is ShaderMaterial,"merged cargo finishes")
	var bounds=hud.card.rect
	var neighbor=hud.bar_rect(Vector2(bounds.position.x-55,bounds.end.y),[bounds])
	check(neighbor!=null and !neighbor.intersects(bounds),"impact readout avoids card")
	point(p.eye()+Vector3.UP*2.+Vector3.RIGHT)
	await ticks(3)
	check(hud.focus==null and hud.card.is_empty(),"looking away dismisses label")
	point(cargo.goods[1].position)
	w.act(p,"grab",0)
	await ticks(22)
	check(p.held==1,"gravity grab")
	check(hud.focus==1 and !hud.card.is_empty(),"carried info follows the load")
	w.act(p,"rotate",0)
	await ticks(4)
	check(hud.card.get("footprint")==Vector2i(2,1),"rotated dimensions on hover card")
	var pt=grid.center(0,1,1)
	pt.y=grid.FLOOR
	point(car.to_global(pt))
	await ticks(28)
	check(grid.preview(p,cargo.goods)==0 and grid.selection.visible and grid.area.visible,"placement preview")
	var hp=cargo.goods[1].hp
	w.act(p,"use",0)
	check(p.held==-1 and grid.cells[1]==0 and !cargo.goods.has(1),"secure rotated coil")
	if !grid.loads.has(0):return
	check(grid.loads[0].hp==hp and hp==100,"gentle lift preserves health %d"%hp)
	check(!grid.put(1,0) and !grid.put(15,2) and grid.put(16,2),"overlap, boundary, 2x2")
	grid.shock(5.)
	check(hud.hits.size()==2 and hud.hits[-1].loss==11,"damage once per load anchor")
	var hit=hud.hits[-1]
	hit.age=.41
	check(hud.trail(hit)>89 and hud.trail(hit)<100,"animated delayed wear segment")
	check(grid.loads[0].hp==hp-11 and grid.loads[16].hp==89,"one wear per anchor")
	car.operate("lamp")
	car.operate("rear")
	cargo.goods[2].hp=79
	w.finish("")
	await ticks(3)
	w.menu("load")
	await ticks(12)
	p=w.players[1]
	check(hud.hits.is_empty(),"restore does not animate old damage")
	check(car.headlights and !car.opened[1] and cargo.goods[2].hp==79,"save switches and loose hp")
	check(grid.cells[1]==0 and grid.loads[0].turn==1 and grid.loads[0].hp==hp-11,"save load orientation and hp")
	p.inside=false
	p.inside=true
	p.offset=Vector3(0,.72,3.15)
	p.update_pose()
	point(grid.installed[0].global_position)
	await ticks(4)
	check(hud.focus==-1 and hud.card.get("hp")==89,"inspect mounted load after restore")
	w.act(p,"grab",0)
	check(p.held>=0 and p.turn==1 and grid.cells[1]==-1,"take by lid and release both cells")
	point(car.to_global(pt))
	w.act(p,"use",0)
	check(grid.cells[0]==0 and grid.loads[0].hp==hp-11,"refasten without repair")
	grid.erase(grid.cells[1])
	check(grid.cells[0]==-1,"release multi-tile load from secondary tile")
	if !grid.loads.has(16):return
	p.inside=false
	p.position=Vector3(5.4,0,-1.4)
	point(Vector3(7,.16,-.8))
	var b=cargo.create(70,0,Vector3(7,4,0))
	await ticks(84)
	hp=b.hp
	check(hp>0 and hp<100,"fall wear %d"%hp)
	check(hud.hits.has(70) and hud.bars.size()==1,"impact bar even without aiming")
	await ticks(105)
	check(hud.hits.is_empty() and hud.bars.is_empty(),"impact bars expire")
	check(hp==b.hp,"resting contact stable")
	p.inside=false
	p.position=Vector3(2.4,0,-2.28)
	b=cargo.create(71,0,Vector3(4.4,1.44,-2.28))
	await ticks(2)
	point(b.position)
	w.act(p,"grab",0)
	await ticks(15)
	point(Vector3(0,1.6,-2.28))
	await ticks(35)
	check(hud.hits.has(71) and hud.focus==71 and hud.card.get("hp")==b.hp,"held durability updates live")
	check(p.held==71 and b.hp<100,"held impact %d"%b.hp)
	b.hp=1
	point(Vector3(4,1.6,-2.28))
	await ticks(24)
	point(Vector3(0,1.6,-2.28))
	await ticks(32)
	check(hud.hits.has(71) and hud.hits[71].hp==0,"lethal hit retains zero bar")
	check(p.held==-1 and !cargo.goods.has(71),"held break clears gun")
	car.position.y=3.
	await ticks(100)
	check(grid.loads[16].hp<89 and absf(car.position.y)<.05,"hard landing")
	hp=grid.loads[16].hp
	car.position.x=4.4
	car.speed=14.
	p.inside=true
	p.seat()
	p.axes=Vector2(1,-1)
	await ticks(7)
	check(grid.loads[16].hp<hp,"guardrail impact")
	p.axes=Vector2.ZERO
	p.seat()
	await ticks(64)
	grid.loads[16].hp=1
	car.position.z=GameState.END_Z+.12
	car.speed=14.
	await ticks(4)
	check(grid.cells[25]==-1 and grid.loads.is_empty(),"end collision destroys installed load")
	grid.put(4,1)
	grid.put(16,2)
	check(grid.sell()==80 and grid.total()==0,"sell unique loads")

	w.finish("")
	await ticks(2)
	var legacy={"version":2,"state":[1,515,90,70,2,false,true],"grid":[2,2,2,2,2,2,2,2],
		"temp":[23,25],"remaining":[0,4]}
	var file=FileAccess.open(SaveSystem.path,FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	w.menu("load")
	check(grid.loads.size()==8 and grid.cells[63]==54 and cargo.goods.size()==2 and cargo.goods.has(14),"M1 migration")

func pair(host):
	w.menu("host" if host else "join")
	if host:
		GameState.scenic=true
		for i in range(1,4):w.cargo.populate(i)
		w.grid.put(16,1,1,68)
		w.car.operate("lamp")
		w.players[1].seat()
		w.car.cabin.pieces[3].on=true
		w.car.cabin.shades=4
		w.car.cabin.open=true
		w.car.cabin.set_extension(1.)
		w.car.cabin.pieces[3].grade=1
		w.supplies.sync(2)
		w.car.cabin.lockers[6].items=[[2,1,1]]
		w.utility.bindings[3].append(11)
		w.utility.charge=637.
		w.rig.hp[8]=74
		w.rig.skin.lights[2][0]=0
		w.rig.rebuild({})
		w.car.wheels.LB.tire.hp=68
		w.props.bodies[260].position.x=9.8
		w.car.refinery.opened=true
	for i in 720:
		if w.players.size()==2:break
		await ticks(1)
	check(w.players.size()==2,"pair joined")
	if failed:return
	p=w.players[multiplayer.get_unique_id()]
	if host:
		w.make_frame()
		check(w.frame.size()<1250,"snapshot %d bytes"%w.frame.size())
		for i in 400:
			if !w.car.opened[0]:break
			await ticks(1)
		check(!w.car.opened[0],"passenger operated door")
		check(w.car.cabin.lockers[6].items.has([4,5,1]),"host received passenger deposit")
		check(w.supplies.dropped.size()==1 and w.supplies.dropped[0][0]==3,"passenger discarded first aid kit")
		w.rig.damage(8,11)
		w.grid.shock(5.)
		p.axes=Vector2.UP
		# The two processes can advance at different rates on a busy renderer.
		var deadline=Time.get_ticks_msec()+20000
		while Time.get_ticks_msec()<deadline:
			if w.players.size()<2 or !w.players.values()[1].inside:break
			await ticks(1)
		if w.players.size()==2:print("exit host ",w.players.values()[1].offset," ",w.car.opening," ",w.car.speed)
		check(w.players.size()==2 and !w.players.values()[1].inside and w.car.speed>3.,"passenger walked out in motion")
		await ticks(35)
	else:
		check(w.car.cabin.shades==4 and w.car.cabin.pieces[3].on and w.supplies.taken==2,"cabin and pickups replicated")
		check(w.car.cabin.extension==1. and !w.car.cabin.ladder_hit.disabled and w.car.cabin.pieces[3].grade==1,"ladder collider and fan quality replicated")
		check(w.car.refinery.opened and w.car.cabin.lockers[6].items==[[2,1,1]],"remote cap and locker")
		check(w.car.wheels.LB.tire.hp==68 and w.car.contacts==4,"tire and contact replication")
		check(w.utility.bindings[3].has(11) and absf(w.utility.charge-637.)<1.,"guest receives bindings and battery state")
		check(w.rig.hp[8]==74 and !w.rig.skin.lights[2][0] and !w.car.cabin.curtains[2].get_parent().visible,"window removal and module health replicated")
		check(absf(w.props.bodies[260].position.x-9.8)<.04,"relocated barrel replicated")
		var aim=point(w.car.to_global(w.car.cabin.pieces[6].pos))
		w.request.rpc_id(1,"use",0,aim)
		for i in 70:
			if w.tablet.locker==6:break
			await ticks(1)
		check(w.tablet.locker==6,"open shared cabinet")
		w.request.rpc_id(1,"store",w.car.cabin.Inventory.command(6,0,1,[4,20,0],5,1),aim)
		w.tablet.toggle(false)
		w.request.rpc_id(1,"repack",w.car.cabin.Inventory.command(0,0,0,[0,0,0],32,1),Vector2.ZERO)
		w.request.rpc_id(1,"discard",w.car.cabin.Inventory.command(0,0,0,[3,25,0],0,0),Vector2.ZERO)
		check(w.cargo.goods.size()==35 and w.car.headlights and w.car.driver==1,"full route and driver")
		check(w.grid.cells[17]==16 and w.grid.loads[16].hp==68,"received rotated load")
		var angles=point(w.car.to_global(Vector3(1.328,1.64,-1.155)))
		w.request.rpc_id(1,"use",0,angles)
		for i in 330:
			if w.car.opening[0]<.05:break
			await ticks(1)
		check(p.life.items[0]==[0,32,1],"remote inventory move")
		check(w.supplies.dropped.size()==1 and w.supplies.loose[0].get_parent()==w.car,"dropped kit replicated aboard")
		check(w.car.opening[0]<.05,"door replicated")
		check(w.ui.inspector.hits.has(-17) and w.grid.loads[16].hp==57,"passenger receives damage feedback")
		check(w.rig.hp[8]==63,"live module changes replicated")
		# Pull the moving leaf from inside. The host computes its angle.
		angles=point(w.car.leaf_hits[0].to_global(Vector3(.13,-.09,0)))
		w.request.rpc_id(1,"grab",0,angles)
		for i in 75:
			if p.held==256:break
			await ticks(1)
		check(p.held==256 and w.car.hinges[0].holder==p.peer,"passenger takes door handle")
		for i in 2:w.request.rpc_id(1,"farther",0,angles)
		for i in 75:
			if w.car.opening[0]>.11:break
			await ticks(1)
		check(w.car.opening[0]>.11 and p.held==256,"moving door responds to passenger tether")
		w.request.rpc_id(1,"drop",0,angles)
		for i in 55:
			if p.held<0:break
			await ticks(1)
		check(p.held<0 and !w.car.hinges[0].holder,"passenger releases moving door")
		# Walk into the extended ladder, then stow it from the passenger client.
		for i in 58:
			if i%5==0:w.send_input.rpc_id(1,Vector2.DOWN,Vector2.ZERO,false)
			await ticks(1)
		check(p.inside and p.offset.z>1.32 and p.offset.z<1.47,"host blocks passenger at ladder")
		angles=point(w.car.to_global(w.car.cabin.HATCH))
		w.send_input.rpc_id(1,Vector2.ZERO,angles,false)
		w.request.rpc_id(1,"use",0,angles)
		for i in 88:
			if w.car.cabin.ladder_hit.disabled:break
			await ticks(1)
		check(w.car.cabin.ladder_hit.disabled,"passenger retracts ladder")
		var deadline=Time.get_ticks_msec()+13000
		var last_send=0
		while Time.get_ticks_msec()<deadline:
			if !is_instance_valid(p) or !p.inside:break
			if Time.get_ticks_msec()-last_send>=48:
				w.send_input.rpc_id(1,Vector2.DOWN,Vector2.ZERO,false)
				last_send=Time.get_ticks_msec()
			await ticks(1)
		if is_instance_valid(p):print("exit client ",p.offset," ",w.car.opening," ",w.car.speed)
		check(is_instance_valid(p) and !p.inside and w.car.speed>3.,"moving exit replicated")
