extends CharacterBody3D
const G=preload("res://scripts/Geo.gd")
const SEAT=Vector3(-.42,.72,-1.66)
var peer:int
var inside=true
var offset=Vector3(.22,.72,-.18)
var yaw=.48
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

var lift=0.
var jump_speed=0.
var grounded=true
var turn=0
var door_grace=0.

func aim():
	return -Basis.from_euler(Vector3(pitch,rotation.y,0)).z

func jump():
	if driving() or !grounded:return
	grounded=false
	if inside:jump_speed=2.94
	else:velocity.y=5.95

func seat():
	if held>=0 or !inside:return false
	if driving():
		car.driver=0
		offset=Vector3(.24,.72,-1.16)
		yaw=0
		pitch=-.25
	elif !car.driver:
		car.driver=peer
		yaw=0.
		pitch=-.045
	else:return false
	lift=0.
	jump_speed=0.
	grounded=true
	update_pose()
	return true

func exit_walk(q):
	inside=false
	door_grace=.25
	grounded=false
	position=car.to_global(q)
	velocity=Vector3.FORWARD.rotated(Vector3.UP,car.rotation.y)*car.speed
	yaw+=car.rotation.y
	update_pose()

func step(dt):
	if driving():
		update_pose()
		return
	door_grace-=dt
	var direction=Vector3(axes.x,0,axes.y).rotated(Vector3.UP,yaw)
	if inside:
		jump_speed-=18.*dt
		lift=clampf(lift+jump_speed*dt,0.,.32)
		grounded=lift<=0.
		if grounded:jump_speed=0.
		var q=offset+direction*dt*2.85
		q.y=.72+lift
		var side=car.opening[0]>.85 and absf(q.z+.51)<.365
		var rear=car.opening[1]>.8 and absf(q.x)<.48
		if side and q.x>1.21:
			q.x=1.59
			exit_walk(q)
			return
		if rear and q.z>3.23:
			q.z=3.77
			exit_walk(q)
			return
		q.z=clampf(q.z,-2.26,3.3 if rear else 2.91)
		q.x=clampf(q.x,-.78,1.3 if side else .78)
		if q.z>.04 and q.z<2.81:q.x=clampf(q.x,-.279,.279)
		if q.z< -1.08:q.x=maxf(q.x,.09)
		elif q.z<-.77:q.x=maxf(q.x,-.28)
		offset=q
	else:
		var local=car.to_local(position)
		var move=car.global_basis.inverse()*direction
		var side=car.opening[0]>.85 and absf(local.z+.51)<.365 and local.x>1.05 and local.x<1.72 and move.x<-.2
		var rear=car.opening[1]>.8 and absf(local.x)<.48 and local.z>3.1 and local.z<3.88 and move.z<-.2
		if door_grace<=0 and local.y<1.02 and local.y>-.45 and (side or rear):
			inside=true
			offset=Vector3(.88,.72,local.z) if side else Vector3(clampf(local.x,-.26,.26),.72,2.98)
			yaw-=car.rotation.y
			velocity=Vector3.ZERO
			lift=0.
			jump_speed=0.
			grounded=true
		else:
			var goal=direction*(7.5 if running and held<0 else 4.75)
			var rate=dt*(38. if grounded else 14.)
			velocity.x=move_toward(velocity.x,goal.x,rate)
			velocity.z=move_toward(velocity.z,goal.z,rate)
			velocity.y-=16.*dt
			move_and_slide()
			grounded=is_on_floor()
			position.x=clampf(position.x,-8.65,25.)
			position.z=clampf(position.z,GameState.END_Z-4,GameState.START_Z+5)
			if position.y< -2.:position.y=GameState.elevation(position.z)+1.
	update_pose()

func pack():
	return [peer,inside,position,offset,yaw,pitch,held,turn]

func sync(row,local):
	inside=row[1]
	position=row[2]
	offset=row[3]
	if !local:
		yaw=row[4]
		pitch=row[5]
	held=row[6]
	turn=row[7]
	update_pose()
