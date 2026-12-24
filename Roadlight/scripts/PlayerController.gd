extends CharacterBody3D
const G=preload("res://scripts/Geo.gd")
const SEAT=Vector3(-.42,.72,-1.66)
var life=preload("res://scripts/Survival.gd").new()
var roof=false
var climb=0.
var progress=0.
var sleeping=false
var bed_return=Vector3.ZERO
var wire_tool=false
var signal_mode=false
var pin_a=-1
var cook=[]
var gear=-1
var spin=false
var welding=0.
var work=[]
var hammer=false
var strike=0.
var plan=-1
var place_rot=0
var peer:int
var inside=true
var offset=Vector3(.22,.72,-.18)
var yaw=.48
var pitch=0.0
var axes=Vector2.ZERO
var held=-1
var pin=Vector3.ZERO
var reach=2.16
var manual_reach=false
var occluded=0.
var lock_rotation=false
var avatar
var car
var last_input=0
var running=false
var head

func setup(id,rv,local):
	peer=id
	car=rv
	collision_layer=0
	collision_mask=7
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
	if sleeping:
		var bed=car.cabin.pieces[1]
		avatar.global_transform=car.global_transform*Transform3D(Basis(Vector3.UP,bed.rot*PI*.5)*Basis(Vector3.RIGHT,-PI/2),bed.pos+Vector3(0,.50,.84).rotated(Vector3.UP,bed.rot*PI*.5))
	else:avatar.transform=Transform3D.IDENTITY
	head.rotation.x=pitch

func eye():
	var height=.46 if sleeping else 1.31 if driving() else 1.59
	if inside and !roof and climb==0.:height=minf(height,2.67-offset.y)
	return position+Vector3.UP*height

var lift=0.
var jump_speed=0.
var grounded=true
var turn=0
var door_grace=0.

func aim():
	return -Basis.from_euler(Vector3(pitch,rotation.y,0)).z

func jump():
	if driving() or sleeping or climb!=0. or !grounded or life.food<1.5:return
	life.food-=1.5
	grounded=false
	if inside:jump_speed=2.94
	else:velocity.y=5.95

func seat():
	if held>=0 or !inside or sleeping or roof or hammer:return false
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
	welding=maxf(0.,welding-dt)
	strike=maxf(0.,strike-dt)
	if plan>=0 and car.cabin.pieces[plan].placed:plan=-1
	if climb!=0.:
		progress=minf(1.,progress+dt*.77)
		var h=smoothstep(0.,1.,progress) if climb>0 else 1.-smoothstep(0.,1.,progress)
		offset=Vector3(0,lerpf(.72,3.04,h),1.25-.74*smoothstep(.92,1.,h))
		if progress>=1.:
			roof=climb>0
			climb=0.
		update_pose()
		return
	if sleeping or driving():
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
		if roof:
			q.y=3.04+lift
			if absf(q.x)<.68 and (absf(q.z-3.65)<.48 or absf(q.z+1.35)<.48):q.y+=.185
			q=car.rig.roof_step(q,offset,lift)
			if car.cabin.open and absf(q.x)<.62 and q.z>.64 and q.z<2.06:
				q.x=offset.x
				q.z=offset.z
			offset=q
			update_pose()
			return
		q.y=.72+lift
		var entry=car.rig.skin.passage(q)
		var side=entry!=0
		var rear=car.rig.skin.rear_pass(q.x)
		if side and q.x*entry>1.61:
			q.x=1.99*entry
			exit_walk(q)
			return
		if rear and q.z>5.73:
			q.z=6.27
			exit_walk(q)
			return
		q.z=clampf(q.z,-2.26,5.8 if rear else 5.41)
		q=car.rig.cabin_step(q,offset,side)
		if absf(q.z-4.56)<.82:q.x=clampf(q.x,-1.02,1.02) # wheel housings only
		q.z=maxf(q.z,-1.648)
		if q.z< -1.08:q.x=clampf(q.x,.09,.81)
		elif q.z<-.77:q.x=maxf(q.x,-.28)
		if car.cabin.blocked(q):
			if !car.cabin.blocked(Vector3(q.x,q.y,offset.z)):q.z=offset.z
			elif !car.cabin.blocked(Vector3(offset.x,q.y,q.z)):q.x=offset.x
			else:
				q.x=offset.x
				q.z=offset.z
		# Step onto real loads wherever the player packed them. Lower the head
		# slightly for tall cases so walking under the roof remains possible.
		var rise=car.rig.height_at(q)
		q.y=.72+maxf(lift,rise)
		offset=q
	else:
		var local=car.to_local(position)
		var move=car.global_basis.inverse()*direction
		var entry=car.rig.skin.passage(local)
		var side=entry!=0 and local.x*entry>1.45 and absf(local.x)<2.12 and move.x*entry<-.2
		var rear=car.rig.skin.rear_pass(local.x) and local.z>5.6 and local.z<6.38 and move.z<-.2
		if door_grace<=0 and local.y<1.02 and local.y>-.45 and (side or rear):
			inside=true
			offset=Vector3(1.23*entry,.72,local.z) if side else Vector3(local.x,.72,5.48)
			yaw-=car.rotation.y
			velocity=Vector3.ZERO
			lift=0.
			jump_speed=0.
			grounded=true
		else:
			var goal=direction*(7.5 if running and held<0 and life.food>0 else 4.75)
			var rate=dt*(38. if grounded else 14.)
			velocity.x=move_toward(velocity.x,goal.x,rate)
			velocity.z=move_toward(velocity.z,goal.z,rate)
			velocity.y-=16.*dt
			move_and_slide()
			for i in get_slide_collision_count():
				var hit=get_slide_collision(i)
				var other=hit.get_collider()
				if other is RigidBody3D and !other.get_meta("holder",0) and absf(hit.get_normal().y)<.6:
					var push=-hit.get_normal()
					var pressure=clampf(goal.dot(push)-other.linear_velocity.dot(push),0.,5.)
					other.apply_impulse(push*pressure*minf(other.mass*.26,1.4),hit.get_position()-other.global_position)
			grounded=is_on_floor()
			position.x=clampf(position.x,-8.65,25.)
			position.z=clampf(position.z,GameState.END_Z-4,GameState.START_Z+5)
			if position.y< -2.:position.y=GameState.elevation(position.z)+1.
	update_pose()

func pack():
	return [peer,inside,position,offset,yaw,pitch,held,turn,life.pack(),roof,climb,sleeping,hammer,strike,plan,place_rot,pin,reach,manual_reach,lock_rotation,gear,spin,welding,wire_tool,signal_mode,pin_a,cook,work.duplicate()]

func sync(row,local):
	inside=row[1]
	position=row[2]
	offset=row[3]
	if !local:
		yaw=row[4]
		pitch=row[5]
	held=row[6]
	turn=row[7]
	life.sync(row[8])
	roof=row[9]
	climb=row[10]
	sleeping=row[11]
	hammer=row[12]
	strike=row[13]
	plan=row[14]
	place_rot=row[15]
	pin=row[16]
	reach=row[17]
	manual_reach=row[18]
	lock_rotation=row[19]
	gear=row[20]
	spin=row[21]
	welding=row[22]
	wire_tool=row[23]
	signal_mode=row[24]
	pin_a=row[25]
	cook=row[26]
	work=row[27] if row.size()>27 else []
	update_pose()
