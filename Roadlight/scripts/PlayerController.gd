extends CharacterBody3D
const G=preload("res://scripts/Geo.gd")
const SEAT=Vector3(-.42,.72,-1.66)
var peer:int
var inside=true
var offset=Vector3(.35,.72,-.56)
var yaw=0.0
var pitch=0.0
var axes=Vector2.ZERO
var held=-1
var avatar
var car
var last_input=0
var running=false
var head

func setup(id,rv,local):
	peer=id
	car=rv
	collision_layer=0
	collision_mask=3
	var capsule=CapsuleShape3D.new()
	capsule.height=1.73
	capsule.radius=.29
	var hit=CollisionShape3D.new()
	hit.shape=capsule
	add_child(hit)
	hit.position.y=.88
	avatar=G.group(self)
	avatar.visible=!local
	var suit="eaa048" if id==1 else "24aaa8"
	for s in [-1,1]:
		G.cyl(avatar,Vector3(.127*s,.34,0),.115,.62,"243a50")
		G.box(avatar,Vector3(.127*s,.094,-.052),Vector3(.22,.18,.33),"302d35")
		G.cyl(avatar,Vector3(.29*s,.97,-.063),.104,.56,suit).rotation.x=.35
		G.oval(avatar,Vector3(.29*s,.72,-.17),Vector3.ONE*.211,"304355")
	G.cyl(avatar,Vector3(0,.927,0),.224,.697,suit,1.26)
	G.cyl(avatar,Vector3(0,1.103,0),.274,.067,"fcf3bc")
	head=G.group(avatar,Vector3(0,1.5,0))
	G.oval(head,Vector3.ZERO,Vector3(.53,.528,.52),"fff3cd")
	G.oval(head,Vector3(0,-.003,-.091),Vector3(.502,.352,.409),"234258")
	G.oval(head,Vector3(.077,.043,-.268),Vector3(.133,.045,.052),"6ecece")
	update_pose()

func driving():
	return car.driver==peer

func update_pose():
	if inside:
		if driving():
			offset=SEAT
		position=car.to_global(offset)
	rotation.y=yaw+(car.rotation.y if inside else 0)
	head.rotation.x=pitch

func eye():
	return position+Vector3.UP*(1.31 if driving() else 1.59)

func aim():
	return -Basis.from_euler(Vector3(pitch,rotation.y,0)).z

func step(dt):
	if driving():
		update_pose()
		return
	var direction=Vector3(axes.x,0,axes.y).rotated(Vector3.UP,yaw)
	if inside:
		offset+=direction*dt*2.13
		offset.z=clampf(offset.z,-2.16,2.89)
		var space = .26 if offset.z>.04 or offset.z< -1.73 else .76
		offset.x=clampf(offset.x,-.28 if offset.z<-.55 else -space,space)
		if car.driver and offset.z< -1.26:
			offset.x=maxf(.17,offset.x)
	else:
		velocity=direction*(7.25 if running and held<0 else 4.8)
		velocity.y=-2
		move_and_slide()
		position.x=clampf(position.x,-6.72,19.52)
		position.z=clampf(position.z,-GameState.DISTANCE-10.35,-GameState.DISTANCE+10.35)
	update_pose()

func near_door():
	var p=car.to_local(position)
	if Vector2(p.x-1.2,p.z+.51).length()<2.8 and p.x>0:
		return 1
	if Vector2(p.x,p.z-3.3).length()<2.85 and p.z>2:
		return 2
	return 0

func door():
	if !GameState.parked or driving() or held>=0:
		return false
	if inside:
		if offset.z>1.15:
			position=car.to_global(Vector3(0,.03,4.21))
			yaw=PI
		else:
			position=car.to_global(Vector3(2.08,.03,-.51))
			yaw=-PI/2
		inside=false
	else:
		var side=near_door()
		if !side:
			return false
		offset=Vector3(.36,.72,-.51) if side==1 else Vector3(0,.72,2.72)
		yaw=0.0
		inside=true
	pitch=-.14
	update_pose()
	return true

func seat():
	if !inside or held>=0 or !GameState.parked:
		return false
	if driving():
		car.driver=0
		offset=Vector3(.08,.72,-1.13)
		yaw=-PI/2
	elif car.driver==0 and offset.z<.2:
		car.driver=peer
		yaw=0
	else:
		return false
	pitch=0
	update_pose()
	return true

func pack():
	return [peer,inside,position,offset,yaw,pitch,held]

func sync(row,local):
	inside=row[1]
	position=row[2]
	offset=row[3]
	if !local:
		yaw=row[4]
		pitch=row[5]
	held=row[6]
	update_pose()
