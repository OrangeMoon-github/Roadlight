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
var place_rot=0.0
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

# Keep the feet planted when changing shape. The standing check only sweeps
# the upper cap so curbs beneath the feet don't pin a player in a crouch.
const STAND_HEIGHT=1.72
const LOW_HEIGHT=1.22
var stance_hit:CollisionShape3D
var torso:Node3D
var legs=[]
var crouched=false
var duck=0.
var exposure=0.
var headroom_blocked=0.

func _stance(low:bool):
	crouched=low
	if stance_hit==null:return
	var h=LOW_HEIGHT if low else STAND_HEIGHT
	stance_hit.shape.height=h
	stance_hit.position.y=.01+h*.5
	if low:
		running=false
		jump_buffer=0.
	headroom_blocked=0.

func toggle_crouch():
	if inside or sleeping or downed or climb!=0. or knockdown_t>0. or dodge_t>0.:return
	if crouched:
		var q=PhysicsShapeQueryParameters3D.new()
		q.collision_mask=collision_mask
		q.exclude=[get_rid()]
		var top=CapsuleShape3D.new()
		top.radius=.279
		top.height=STAND_HEIGHT-LOW_HEIGHT+.56
		q.shape=top
		q.transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(STAND_HEIGHT-top.height*.5+.01))
		if !get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			headroom_blocked=.85
			return
	_stance(!crouched)

func _bend_legs():
	# Two links with fixed ankles and knees bending forward.
	torso.position=Vector3(0,-.465*duck,.082*duck)
	torso.rotation.x=-.14*duck
	for pair in legs:
		var half_span=.29-.19*duck
		var bend=acos(clampf(half_span/.29,0.,1.))
		for i in 2:
			var link=pair[i]
			link.position.y=.105+half_span*(.5+i)
			link.position.z=-.145*sin(bend)
			link.rotation.x=bend*(1. if i==1 else -1.)

func setup(id,rv,local):
	peer=id
	car=rv
	collision_layer=0
	# collide with terrain/road (1), the RV (2) and solid structures/props (32);
	# loose rigid cargo / small yard props (layer 4) no longer snag or launch the capsule.
	collision_mask=35
	floor_max_angle=deg_to_rad(46.0)
	floor_snap_length=0.26
	floor_stop_on_slope=true
	floor_block_on_wall=false
	wall_min_slide_angle=deg_to_rad(10.0)
	max_slides=6
	var capsule=CapsuleShape3D.new()
	capsule.height=STAND_HEIGHT
	capsule.radius=.28
	var hit=CollisionShape3D.new()
	stance_hit=hit
	hit.shape=capsule
	add_child(hit)
	hit.position.y=.87
	avatar=G.group(self)
	avatar.visible=!local
	torso=G.group(avatar)
	var suit="eaa048" if id==1 else "24aaa8"
	for s in [-1,1]:
		legs.append([G.cyl(avatar,Vector3(.127*s,.25,0),.104,.32,"243a50"),
			G.cyl(avatar,Vector3(.127*s,.54,0),.115,.32,"243a50")])
		G.box(avatar,Vector3(.127*s,.094,-.052),Vector3(.22,.18,.33),"302d35")
		G.cyl(torso,Vector3(.29*s,.97,-.063),.104,.56,suit).rotation.x=.35
		G.oval(torso,Vector3(.29*s,.72,-.17),Vector3.ONE*.211,"304355")
	G.cyl(torso,Vector3(0,.927,0),.224,.697,suit,1.26)
	G.cyl(torso,Vector3(0,1.103,0),.274,.067,"fcf3bc")
	head=G.group(torso,Vector3(0,1.5,0))
	G.oval(head,Vector3.ZERO,Vector3(.53,.528,.52),"fff3cd")
	G.oval(head,Vector3(0,-.003,-.091),Vector3(.502,.352,.409),"234258")
	G.oval(head,Vector3(.077,.043,-.268),Vector3(.133,.045,.052),"6ecece")
	update_pose()

func driving():
	return car.driver==peer

func update_pose():
	if inside:
		if crouched:_stance(false)
		duck=0.
		exposure=0.
		if driving():
			offset=SEAT
		position=car.to_global(offset)
	rotation.y=yaw+(car.rotation.y if inside else 0)
	if sleeping:
		var bed=car.cabin.pieces[1]
		if bed.placed:
			avatar.global_transform=car.global_transform*Transform3D(bed.basis*Basis(Vector3.RIGHT,-PI/2),bed.pos+bed.basis*Vector3(0,.24,0))
		else:avatar.transform=Transform3D.IDENTITY
	else:avatar.transform=Transform3D.IDENTITY
	_bend_legs()
	head.rotation.x=pitch+.14*duck

func eye():
	var height=.46 if sleeping else 1.31 if driving() else 1.59-.50*duck
	if downed:height=.78
	if knockdown_t>0.0:height=.47+sin(shake_clock*7.0)*.028
	if inside and !roof and climb==0.:height=minf(height,2.67-offset.y)
	var at=position+Vector3.UP*height
	if knockdown_t>0.0 and !inside:
		at.x+=sin(shake_clock*5.0)*.065
		at.z+=cos(shake_clock*4.0)*.05
	return at

func hit_feedback(direction:Vector3,push:float,knock:float=0.0,sticky:float=0.0):
	# Attack feedback shared by all enemy attacks: melee is a light shove,
	# ram/charge knocks the player down briefly, sticky blasts slow movement.
	if downed:return
	var d=Vector3(direction.x,0.0,direction.z)
	if d.length()>0.01:d=d.normalized()
	if sticky>0.0:stick_t=maxf(stick_t,sticky)
	if inside or roof or climb!=0.0:return
	velocity.x+=d.x*push
	velocity.z+=d.z*push
	if knock>0.0:
		knockdown_t=maxf(knockdown_t,knock)
		dodge_t=0.0
		jump_buffer=0.0
		jump_held=false
		jump_speed=0.0
		grounded=true
		lift=0.0
		velocity.y=maxf(velocity.y,1.45)
		land_shake=maxf(land_shake,.82)
		shake_clock=0.0
	else:
		if push>=1.2 and grounded:velocity.y=maxf(velocity.y,.72)
		land_shake=maxf(land_shake,clampf(push*.08,.06,.34))
		shake_clock=0.0

var lift=0.
var jump_speed=0.
var grounded=true
var turn=0
var door_grace=0.
const JUMP_SPEED:=5.65
const DODGE_DURATION:=0.27
const DODGE_SPEED:=15.0
const DODGE_COOLDOWN:=0.68
var dodge_t:=0.0
var dodge_cd:=0.0
var dodge_dir:=Vector3.ZERO
var dodge_serial:=0
var dodge_cd_mult:=1.0
var exp_guard:=1.0
var exp_speed_mult:=1.0
var exp_stamina_drain_mult:=1.0
var exp_stamina_regen_mult:=1.0
var downed:=false
var knockdown_t:=0.0
var stick_t:=0.0
const STAMINA_MAX:=100.0
const STAMINA_SPRINT_DRAIN:=15.0
const STAMINA_JUMP_COST:=9.0
const STAMINA_DODGE_COST:=16.0
const STAMINA_REGEN:=24.0
const STAMINA_REGEN_DELAY:=0.38
const STAMINA_EXHAUST_CLEAR:=25.0
var stamina:=STAMINA_MAX
var stamina_exhausted:=false
var stamina_recover_delay:=0.0
const GRAVITY_RISE:=17.5
const GRAVITY_FALL:=22.0
const COYOTE_TIME:=0.14
const JUMP_BUFFER:=0.14
var jump_buffer:=0.0
var jump_held:=false
var coyote:=0.0
var air_time:=0.0
var was_grounded:=true
var land_shake:=0.0
var shake_clock:=0.0
var blocked_time:=0.0
var stuck_cooldown:=0.0

func aim():
	return -Basis.from_euler(Vector3(pitch,rotation.y,0)).z

func jump():
	if crouched:return
	if downed or knockdown_t>0.0 or driving() or sleeping or climb!=0.:return
	if stamina<STAMINA_JUMP_COST:return
	if inside:
		if !grounded:return
		stamina=maxf(0.0,stamina-STAMINA_JUMP_COST)
		stamina_recover_delay=STAMINA_REGEN_DELAY
		grounded=false
		jump_speed=2.94
		return
	# outside: buffered jump executed in step() (allows landing-buffer + coyote time)
	jump_held=true
	jump_buffer=JUMP_BUFFER

func _do_jump():
	stamina=maxf(0.0,stamina-STAMINA_JUMP_COST)
	stamina_recover_delay=STAMINA_REGEN_DELAY
	if stamina<=0.0:stamina_exhausted=true
	jump_buffer=0.0
	coyote=0.0
	grounded=false
	was_grounded=false
	air_time=0.0
	velocity.y=JUMP_SPEED

func can_dodge()->bool:
	if crouched:return false
	if downed or knockdown_t>0.0 or inside or sleeping or climb!=0.0 or dodge_t>0.0 or dodge_cd>0.0 or stamina<8.0:return false
	if car!=null and driving():return false
	if life.hp<=0.0:return false
	return grounded or air_time<0.14

func start_dodge_local(local_dir:Vector3)->bool:
	var v=Vector3(local_dir.x,0.0,local_dir.z)
	if v.length()<0.05:return false
	if !can_dodge():return false
	dodge_dir=v.normalized().rotated(Vector3.UP,yaw)
	dodge_t=DODGE_DURATION
	dodge_cd=DODGE_COOLDOWN*clampf(dodge_cd_mult,0.4,1.5)
	dodge_serial+=1
	stamina=maxf(0.0,stamina-STAMINA_DODGE_COST)
	stamina_recover_delay=STAMINA_REGEN_DELAY
	if stamina<=0.0:stamina_exhausted=true
	jump_buffer=0.0
	return true

func start_dodge(code:int)->bool:
	var d:Vector3
	match code:
		0:d=Vector3(-1.0,0.0,0.0)
		1:d=Vector3(1.0,0.0,0.0)
		2:d=Vector3(0.0,0.0,-1.0)
		3:d=Vector3(0.0,0.0,1.0)
		_:return false
	return start_dodge_local(d)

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
	jump_buffer=0.0;coyote=0.0;air_time=0.0;land_shake=0.0;blocked_time=0.0
	dodge_t=0.0;dodge_cd=0.0;downed=false;knockdown_t=0.0
	update_pose()
	return true

func exit_walk(q):
	inside=false
	door_grace=.28
	grounded=false
	position=_find_safe_exit(car.to_global(q),q)
	velocity=Vector3.FORWARD.rotated(Vector3.UP,car.rotation.y)*car.speed
	velocity.y=0.0
	yaw+=car.rotation.y
	jump_buffer=0.0;coyote=0.0;air_time=0.0;land_shake=0.0;blocked_time=0.0
	dodge_t=0.0;dodge_cd=0.0;downed=false
	update_pose()

func _find_safe_exit(wp:Vector3,local_q:Vector3)->Vector3:
	# step out along the door's outward axis while staying inside the door's lateral span,
	# so the capsule clears the RV collider yet can walk straight back in through the door.
	var space=get_world_3d().direct_space_state
	if space==null:return wp
	var shape=CapsuleShape3D.new();shape.radius=.29;shape.height=1.74
	var qshape=PhysicsShapeQueryParameters3D.new()
	qshape.shape=shape;qshape.collision_mask=1|32;qshape.exclude=[get_rid()]
	var out_local:=Vector3.ZERO
	if absf(local_q.x)>=absf(local_q.z) and absf(local_q.x)>0.55:
		out_local=Vector3(signf(local_q.x),0.0,0.0)
	elif absf(local_q.z)>0.55:
		out_local=Vector3(0.0,0.0,signf(local_q.z))
	else:
		out_local=Vector3(0.0,0.0,-1.0)
	var lat_local:=Vector3(-out_local.z,0.0,out_local.x)
	var basis:Basis=car.global_transform.basis
	var cands:Array=[local_q]
	for d in [0.08,0.22,0.36,0.50,0.66]:
		cands.append(local_q+out_local*d)
	for d in [0.22,0.38,0.54]:
		for lat in [-0.14,0.14,0.26,-0.26]:
			cands.append(local_q+out_local*d+lat_local*lat)
	for lq in cands:
		var cand:Vector3=car.to_global(lq)
		var gh=GameState.height_at(cand.x,cand.z)
		if cand.y<gh+0.015:cand.y=gh+0.015
		qshape.transform=Transform3D(Basis.IDENTITY,cand+Vector3.UP*.9)
		if space.intersect_shape(qshape,1).is_empty():return cand
	return wp

func _try_step_up(move_vec:Vector3,max_step:=0.30)->bool:
	# capsule-friendly step assist for curbs / small trimesh seams (never launches upward)
	if move_vec.length()<0.001:return false
	var col=KinematicCollision3D.new()
	var from=global_transform
	var up=Vector3.UP*max_step
	if test_move(from,up,col):
		up=col.get_travel()
		if up.y<0.055:return false
	var t=from.translated(up)
	var horiz=Vector3(move_vec.x,0.0,move_vec.z)
	if test_move(t,horiz,col):return false
	t=t.translated(horiz)
	var rq=PhysicsRayQueryParameters3D.create(t.origin+Vector3.UP*(max_step+0.06),t.origin-Vector3.UP*(max_step+0.18),1|2|32,[get_rid()])
	var hit=get_world_3d().direct_space_state.intersect_ray(rq)
	if hit.is_empty():return false
	var hp:Vector3=hit.position
	if hp.y<global_position.y+0.035 or hp.y>global_position.y+max_step+0.04:return false
	if Vector3(hit.normal).y<0.66:return false
	global_position=Vector3(t.origin.x,hp.y,t.origin.z)
	velocity.y=0.0
	grounded=true;was_grounded=true
	return true

func _unstuck_nudge(dir:Vector3):
	if stuck_cooldown>0.0:return
	var lat=Vector3(-dir.z,0.0,dir.x)
	if lat.length()<0.01:lat=Vector3.RIGHT
	lat=lat.normalized()
	for off in [0.14,-0.14,0.24,-0.24]:
		var m=lat*off+Vector3.UP*0.035
		if !test_move(global_transform,m):
			global_position+=m
			stuck_cooldown=1.2
			return
	stuck_cooldown=1.2

func step(dt):
	duck=move_toward(duck,1. if crouched else 0.,dt*6.)
	headroom_blocked=maxf(0.,headroom_blocked-dt)
	exposure=maxf(0.,exposure-dt*.72)
	if crouched:running=false
	welding=maxf(0.,welding-dt)
	strike=maxf(0.,strike-dt)
	shake_clock+=dt
	land_shake=maxf(0.0,land_shake-dt*4.6)
	stuck_cooldown=maxf(0.0,stuck_cooldown-dt)
	dodge_cd=maxf(0.0,dodge_cd-dt)
	stick_t=maxf(0.0,stick_t-dt)
	if downed:
		velocity=Vector3.ZERO
		dodge_t=0.0
		knockdown_t=0.0
		update_pose()
		return
	if plan>=0 and plan<car.cabin.pieces.size() and car.cabin.pieces[plan].placed:plan=-1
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
		dodge_t=0.0
		knockdown_t=0.0
		stamina_recover_delay=0.0
		stamina=minf(STAMINA_MAX,stamina+(STAMINA_REGEN*1.35 if sleeping else STAMINA_REGEN*1.1)*exp_stamina_regen_mult*dt)
		if stamina_exhausted and stamina>=STAMINA_EXHAUST_CLEAR:stamina_exhausted=false
		update_pose()
		return
	if knockdown_t>0.0:
		if inside or roof or climb!=0.0:
			knockdown_t=0.0
		else:
			knockdown_t=maxf(0.0,knockdown_t-dt)
			dodge_t=0.0
			jump_buffer=0.0
			jump_held=false
			velocity.x=move_toward(velocity.x,0.0,dt*12.0)
			velocity.z=move_toward(velocity.z,0.0,dt*12.0)
			velocity.y=maxf(velocity.y-GRAVITY_FALL*dt,-24.0)
			move_and_slide()
			grounded=is_on_floor()
			if grounded and velocity.y<0.0:velocity.y=0.0
			if knockdown_t<=0.0:
				land_shake=maxf(land_shake,.28);shake_clock=0.0
			position.z=clampf(position.z,GameState.WORLD_MIN_Z+1.,GameState.WORLD_MAX_Z-1.)
			position.x=clampf(position.x,GameState.WORLD_MIN_X+1.,GameState.WORLD_MAX_X-1.)
			update_pose()
			return
	door_grace-=dt
	var direction=Vector3(axes.x,0,axes.y).rotated(Vector3.UP,yaw)
	if inside:
		dodge_t=0.0
		stamina=minf(STAMINA_MAX,stamina+STAMINA_REGEN*exp_stamina_regen_mult*dt)
		if stamina_exhausted and stamina>=STAMINA_EXHAUST_CLEAR:stamina_exhausted=false
		jump_speed-=18.*dt
		lift=clampf(lift+jump_speed*dt,0.,.32)
		grounded=lift<=0.
		if grounded:jump_speed=0.
		if roof:
			var q=offset+direction*dt*2.85
			q.y=3.04+lift
			q=car.rig.roof_step(q,offset,lift)
			if car.cabin and car.cabin.pieces[2].placed and car.cabin.pieces[2].on:pass
			# roof hatch is no longer a fixed fixture; walking on the roof stops at edges.
			if absf(q.x)>car.rig.main_box().size.x*.5-.2 or q.z<-.4 or q.z>car.rig.main_box().end.z-.2:
				q=offset
			offset=q
			update_pose()
			return
		var room=car.rig.room_key_at(offset)
		if room=="":room="cabin"
		var floor_y=car.rig.room_floor(room)
		var q=offset+direction*dt*2.85
		# Floors / upper levels: pick the highest supporting floor below the head.
		var support=car.rig.floor_below(Vector3(q.x,offset.y,q.z),room,offset.y)
		q.y=support
		var mv=car.rig.inside_move(offset,q,room)
		if mv.get("exit",false):
			exit_walk(mv.point)
			return
		var nq:Vector3=mv.q
		var new_room=String(mv.room)
		var new_floor=car.rig.room_floor(new_room)
		# Keep the player's vertical offset relative to the floor.
		var rel_y=offset.y-(floor_y+0.) if new_room==room else 0.
		nq.y=new_floor+maxf(0.,lift)
		# Furniture + structural partition collision, with axis sliding.
		var blocked_now=car.cabin.blocked(nq) or car.rig.inside_blocked(nq,new_room)
		if blocked_now:
			var try_x=Vector3(nq.x,offset.y,offset.z)
			var try_z=Vector3(offset.x,offset.y,nq.z)
			if !car.cabin.blocked(try_x) and !car.rig.inside_blocked(try_x,new_room):
				nq=try_x;nq.y=new_floor+maxf(0.,lift)
			elif !car.cabin.blocked(try_z) and !car.rig.inside_blocked(try_z,new_room):
				nq=try_z;nq.y=new_floor+maxf(0.,lift)
			else:
				nq=offset
				nq.y=floor_y+maxf(0.,lift)
		offset=nq
	else:
		var local=car.to_local(position)
		var move=car.global_basis.inverse()*direction
		var enter={}
		if door_grace<=0 and local.y<1.45 and local.y>-.45:
			enter=car.rig.try_enter(local,move)
		if enter.get("enter",false):
			inside=true
			var room=String(enter.room)
			var pnt:Vector3=enter.q
			offset=Vector3(pnt.x,car.rig.room_floor(room),pnt.z)
			yaw-=car.rotation.y
			velocity=Vector3.ZERO
			lift=0.
			jump_speed=0.
			grounded=true
			jump_buffer=0.0;coyote=0.0;air_time=0.0;land_shake=0.0;blocked_time=0.0
			dodge_t=0.0
		else:
			# coyote time + jump buffering: jump() only queues a request, executed here when grounded / just left a ledge
			jump_buffer=maxf(0.0,jump_buffer-dt)
			if grounded:coyote=COYOTE_TIME
			else:coyote=maxf(0.0,coyote-dt)
			if jump_buffer>0.0 and coyote>0.0 and stamina>=STAMINA_JUMP_COST:
				_do_jump()
			var want_sprint=running and held<0 and !stamina_exhausted
			var sprinting=want_sprint and axes.length()>0.1 and grounded
			if sprinting:
				stamina=maxf(0.0,stamina-STAMINA_SPRINT_DRAIN*exp_stamina_drain_mult*dt)
				stamina_recover_delay=STAMINA_REGEN_DELAY
				if stamina<=0.0:stamina_exhausted=true
			else:
				if stamina_recover_delay>0.0:
					stamina_recover_delay=maxf(0.0,stamina_recover_delay-dt)
				else:
					var regen_rate=STAMINA_REGEN*(0.72 if running else 1.0)
					stamina=minf(STAMINA_MAX,stamina+regen_rate*exp_stamina_regen_mult*dt)
					if stamina_exhausted and stamina>=STAMINA_EXHAUST_CLEAR:stamina_exhausted=false
			var sticky_scale=0.56 if stick_t>0.0 else 1.0
			var goal=direction*(1.85 if crouched else (6.5 if want_sprint else 4.15))*clampf(exp_speed_mult,0.45,1.35)*sticky_scale
			var rate=dt*(42. if grounded else 15.)
			var was_dodging=dodge_t>0.0
			if was_dodging:
				var dk=clampf(dodge_t/DODGE_DURATION,0.0,1.0)
				var ds=DODGE_SPEED*(0.15+0.85*dk)*clampf(exp_speed_mult,0.7,1.0)*(0.6 if stick_t>0.0 else 1.0)
				velocity.x=dodge_dir.x*ds
				velocity.z=dodge_dir.z*ds
				dodge_t=maxf(0.0,dodge_t-dt)
			else:
				velocity.x=move_toward(velocity.x,goal.x,rate)
				velocity.z=move_toward(velocity.z,goal.z,rate)
			# physical jump arc: lighter gravity while rising & holding, heavier when falling or cut short
			var grav:=GRAVITY_RISE if (velocity.y>0.0 and jump_held) else (GRAVITY_RISE*2.7 if velocity.y>0.0 else GRAVITY_FALL)
			velocity.y=maxf(velocity.y-grav*dt,-24.0)
			var prev_pos=position
			var want_move=Vector2(velocity.x,velocity.z)*dt
			var vy_before=velocity.y
			var was_on_floor=grounded
			move_and_slide()
			for i in get_slide_collision_count():
				var hit=get_slide_collision(i)
				var other=hit.get_collider()
				if other is RigidBody3D and !other.get_meta("holder",0) and absf(hit.get_normal().y)<.6:
					var push=-hit.get_normal()
					var pressure=clampf(goal.dot(push)-other.linear_velocity.dot(push),0.,5.)
					other.apply_impulse(push*pressure*minf(other.mass*.26,1.4),hit.get_position()-other.global_position)
			var on_floor=is_on_floor()
			if on_floor:
				# landing impact -> subtle camera shake, scaled by fall speed
				if !was_on_floor and air_time>0.055 and vy_before<-1.8:
					var impact=clampf((-vy_before-1.0)/8.0,0.0,1.6)
					land_shake=maxf(land_shake,0.30+impact*0.62)
					shake_clock=0.0
				air_time=0.0
				if velocity.y<0.0:velocity.y=0.0
				grounded=true
			else:
				grounded=false
				air_time+=dt
			# anti-snag: step over small lips; if still wedged, gently nudge sideways (never pops upward)
			var dh=Vector2(position.x-prev_pos.x,position.z-prev_pos.z)
			var want_len=want_move.length()
			if was_dodging and want_len>0.02 and dh.length()<want_len*0.18:
				dodge_t=0.0
			if grounded and want_len>0.004:
				var along=dh.dot(want_move.normalized())
				if along<want_len*0.30:
					blocked_time+=dt
					if blocked_time>0.055:
						var move_dir=Vector3(want_move.x,0.0,want_move.y).normalized()
						if _try_step_up(move_dir*clampf(maxf(want_len*2.0,0.32),0.0,0.46)):
							blocked_time=0.0
					if blocked_time>0.38:
						_unstuck_nudge(Vector3(want_move.x,0.0,want_move.y).normalized())
						blocked_time=0.0
				else:
					blocked_time=0.0
			else:
				blocked_time=maxf(0.0,blocked_time-dt*2.5)
			position.z=clampf(position.z,GameState.WORLD_MIN_Z+1.,GameState.WORLD_MAX_Z-1.)
			position.x=clampf(position.x,GameState.WORLD_MIN_X+1.,GameState.WORLD_MAX_X-1.)
			var gh=GameState.height_at(position.x,position.z)
			if position.y<gh-12.:
				position.y=gh+1.
				velocity.y=0.0
	update_pose()

func pack():
	return [peer,inside,position,offset,yaw,pitch,held,turn,life.pack(),roof,climb,sleeping,hammer,strike,plan,place_rot,pin,reach,manual_reach,lock_rotation,gear,spin,welding,wire_tool,signal_mode,pin_a,cook,work.duplicate(),dodge_t,dodge_dir.x,dodge_dir.z,dodge_cd,dodge_serial,downed,stamina,stamina_exhausted,knockdown_t,stick_t,crouched,duck,exposure,headroom_blocked]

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
	if row.size()>32:
		dodge_t=float(row[28])
		dodge_dir=Vector3(float(row[29]),0.0,float(row[30]))
		dodge_cd=float(row[31])
		dodge_serial=int(row[32])
	else:
		dodge_t=0.0;dodge_cd=0.0
	downed=bool(row[33]) if row.size()>33 else false
	if row.size()>35:
		stamina=clampf(float(row[34]),0.0,STAMINA_MAX)
		stamina_exhausted=bool(row[35])
	if row.size()>37:
		knockdown_t=maxf(0.0,float(row[36]))
		stick_t=maxf(0.0,float(row[37]))
	var low=row.size()>38 and bool(row[38])
	if low!=crouched:_stance(low)
	duck=row[39] if row.size()>39 else 0.
	exposure=row[40] if row.size()>40 else 0.
	headroom_blocked=row[41] if row.size()>41 else 0.
	update_pose()
