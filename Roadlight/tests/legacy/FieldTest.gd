extends Node
var w
var p
var car
var failed=false

func check(ok,label):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",label)

func tick(count):
	for i in count:await get_tree().physics_frame

func point(at):
	var dir=(at-p.eye()).normalized()
	p.yaw=atan2(-dir.x,-dir.z)
	p.pitch=asin(dir.y)
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)

func act(action):
	w.act(p,action,0)

func _ready():
	SaveSystem.path="user://field_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	car=w.car
	p.inside=false
	p.position=Vector3(4.7,0,-1.72)
	car.operate("side")
	car.operate("rear")
	await tick(45)
	for i in 2:
		var hit=car.leaf_hits[i]
		var loc=hit.position
		print("Leaf ",loc," ",car.opening[i])
		check(car.opening[i]==0. and loc.distance_to(Vector3(-.0,1.73,5.70) if i else Vector3(1.5,1.73,-.51))<.001,"closed panel centered in jamb "+str(i))
		p.position=Vector3(.43,0,9.32) if i else Vector3(4.7,0,-1.72)
		point(hit.to_global(Vector3(hit.shape.size.x*.34,0,0)))
		act("grab")
		check(p.held==256+i and car.hinges[i].holder==1,"grab leaf "+str(i))
		var buddy=w.create_player(2)
		buddy.inside=false
		buddy.position=p.position
		buddy.yaw=p.yaw
		buddy.pitch=p.pitch
		buddy.update_pose()
		check(!w.Gun.grab(buddy),"exclusive handle "+str(i))
		w.remove_player(2)
		var start=p.reach
		act("closer")
		act("closer")
		check(p.reach<start-.7,"wheel decreases tether length")
		await tick(36)
		print("Reached ",car.opening[i]," ang speed ",car.hinges[i].speed)
		check(car.opening[i]>.10 and car.opening[i]<.92,"pull leaves door part open")
		check(hit.position.distance_to(car.hinges[i].pose(car.opening[i]).origin)<.001,"leaf collider follows grab")
		act("drop")
		await tick(42)
		check(p.held==-1 and car.hinges[i].holder==0 and absf(car.hinges[i].speed)<.03,"release damps hinge "+str(i))
		SaveSystem.save_station(w.grid,w.cargo)
		var save=SaveSystem.read_station()
		check(save.has("leaves") and is_equal_approx(save.leaves[i],car.opening[i]),"preserve intermediate angle")
		if car.opened[i]:car.operate(["side","rear"][i])
		else:
			car.operate(["side","rear"][i])
			car.operate(["side","rear"][i])
		await tick(40)
		check(car.opening[i]==0.,"powered close after manual release")
	var drum=w.props.bodies[260]
	var old=drum.position
	p.position=Vector3(4.2,0,-2.98)
	point(drum.global_position+Vector3(.0,.31,.13))
	act("grab")
	check(p.held==260 and drum.mass==10.,"barrel target")
	point(p.eye()+Vector3(3,.2,-.45))
	await tick(35)
	check(w.flux.visible and w.flux.mesh.get_surface_count()>=4,"visible beam ends on barrel")
	check(drum.position.y>1. and absf(drum.quaternion.w)<.995,"off-center pull lifts and rotates")
	act("rotate")
	await tick(50)
	check(p.lock_rotation and p.turn==1,"rotation assist")
	act("throw")
	await tick(8)
	check(p.held<0 and drum.gravity_scale==1. and drum.position.x>old.x+.35 and drum.linear_velocity.x>2.,"throw retains momentum")
	await tick(85)
	check(drum.position.y<1.,"barrel falls to ground")
	var packet=w.props.pack()
	var at=drum.position
	w.props.rest(260)
	w.props.sync(packet)
	check(drum.position.distance_to(at)<.012,"sparse prop transform round trip")
	p.position=Vector3(5.21,0,2.55)
	var bottle=w.supplies.goods[1]
	point(bottle.position)
	act("grab")
	check(p.held==bottle.get_meta("pid"),"water bottle is physical")
	point(p.eye()+Vector3(1.45,.38,0))
	await tick(22)
	check(bottle.position.y>1.35,"lift bottle from table")
	act("drop")
	await tick(65)
	point(bottle.position)
	act("use")
	check(!bottle.visible and bottle.collision_layer==0 and w.supplies.taken==2,"pickup removes moving collider")
	var crate=w.props.bodies[268]
	crate.position=Vector3(2.23,.544,-.70)
	await tick(3)
	car.operate("side")
	await tick(14)
	check(car.hinges[0].blocked and car.opening[0]<.41,"door stops against large crate")
	w.props.rest(268)
	await tick(50)
	check(car.opening[0]==1.,"clearing obstruction allows powered open")
	p.position=Vector3(4.5,0,-3.15)
	point(w.props.bodies[261].position)
	act("grab")
	await tick(3)
	check(p.held==261,"traffic cone target")
	p.position=Vector3(18.,0,-3.)
	await tick(4)
	check(p.held<0 and w.props.bodies[261].get_meta("holder")==0,"long tether releases")
	p.position=Vector3(4.,0.,-1.)
	p.yaw=0.
	check(w.supplies.drop(p,3) and w.supplies.drop(p,0),"two independent inventory drops")
	var kit=w.supplies.loose[0]
	var snack=w.supplies.loose[1]
	var id=snack.get_meta("pid")
	await tick(4)
	point(snack.global_position)
	act("grab")
	check(p.held==id and !snack.freeze,"loot removed from backpack has mass")
	w.supplies.recover(p,0)
	check(w.props.bodies[id]==snack and w.supplies.loose[0]==snack,"collecting one object keeps other grab intact")
	act("drop")
	w.supplies.sync_drops([])
	p.inside=true
	p.offset=Vector3(0,.72,3.15)
	p.update_pose()
	check(w.supplies.drop(p,3),"drop aboard")
	kit=w.supplies.loose[0]
	await tick(2)
	point(kit.global_position)
	act("grab")
	check(p.held==kit.get_meta("pid") and !kit.freeze and kit.get_parent()==w.props,"lifting detaches item from moving deck")
	act("drop")
	await tick(10)
	SaveSystem.save_station(w.grid,w.cargo)
	var data=SaveSystem.read_station()
	check(data.has("props") and data.drops.size()==1 and data.drops[0][1]==0,"released drop saved as dynamic body")
	w.supplies.sync_drops([])
	p.inside=false
	p.position=Vector3(5.,0.,-1.)
	var block=w.props.bodies[262]
	block.position=Vector3(.53,.343,-5.2)
	block.sleeping=false
	car.speed=9.
	car.driver=1
	p.axes=Vector2(0,-.54)
	await tick(28)
	print("Struck cone ",block.position," v ",block.linear_velocity)
	check(block.position.distance_to(Vector3(.53,.343,-5.2))>.25,"vehicle can topple or push a cone")
	w.pause_game(true)
	await tick(2)
	var stationary=block.position
	await tick(10)
	check(block.position.distance_to(stationary)<.001,"single player pause suspends rigid bodies")
	w.pause_game(false)
	get_tree().quit(1 if failed else 0)
