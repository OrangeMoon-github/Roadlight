extends RefCounted
const G=preload("res://scripts/Geo.gd")
const DOOR=256
const PROPS=260

static func resolve(p,goods):
	if p.held in goods:return goods[p.held]
	if p.held in [DOOR,DOOR+1]:return p.car.doors[p.held-DOOR]
	return p.get_parent().props.bodies.get(p.held)

static func pick(p):
	if !p.life.has_kind(5) or p.wire_tool or p.driving() or p.hammer or p.sleeping or p.climb!=0.:return {}
	var ray=PhysicsRayQueryParameters3D.create(p.eye(),p.eye()+p.aim()*8.5,G.INTERACT_MASK|G.SECURED_LAYER)
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	if !hit:return {}
	var b=hit.collider
	if b==p.car:
		var shape=b.shape_owner_get_owner(b.shape_find_owner(hit.shape))
		if !shape.has_meta("leaf"):return {}
		var i=shape.get_meta("leaf")
		if b.hinges[i].holder:return {}
		return {"body":b.doors[i],"id":DOOR+i,"point":hit.position}
	if b.get_meta("holder",0):return {}
	if !b.has_meta("pid") and !b.has_meta("cid"):return {}
	return {"body":b,"id":b.get_meta("pid",b.get_meta("cid",-1)),"point":hit.position}

static func target(p):
	return pick(p).get("body")

static func grab(p):
	if p.held>=0:return false
	var hit=pick(p)
	if !hit:return false
	p.held=hit.id
	p.pin=hit.body.to_local(hit.point)
	p.turn=0
	p.reach=p.eye().distance_to(hit.point)
	p.manual_reach=p.held>=DOOR
	p.occluded=0.
	p.lock_rotation=false
	if p.held in [DOOR,DOOR+1]:
		return p.car.hinges[p.held-DOOR].take(p.peer)
	if hit.body.has_meta("drop"):p.get_parent().supplies.detach(hit.body)
	hit.body.set_meta("holder",p.peer)
	p.add_collision_exception_with(hit.body)
	hit.body.gravity_scale=0
	hit.body.sleeping=false
	if p.held<DOOR:p.reach=1.04 if p.inside else 2.16
	return true

static func controls(p,action):
	if p.held<0:return false
	if action in ["closer","farther"]:
		p.manual_reach=true
		p.reach=clampf(p.reach+(.36 if action=="farther" else -.36),.57,8.1)
		return true
	if action=="rotate" and p.held not in [DOOR,DOOR+1]:
		p.turn=(p.turn+1)%4
		p.lock_rotation=true
		return true
	return false

static func pull(player,goods,dt):
	var body=resolve(player,goods)
	if !body:
		player.held=-1
		return
	var pin=body.to_global(player.pin)
	# Give a rapidly swinging leaf a little grace when the handle passes a jamb.
	var ray=PhysicsRayQueryParameters3D.create(player.eye(),pin,G.INTERACT_MASK|G.SECURED_LAYER)
	var hit=player.get_world_3d().direct_space_state.intersect_ray(ray)
	var door=player.held in [DOOR,DOOR+1]
	var hidden=hit and hit.collider!=body
	if door and hit and hit.collider==player.car:
		var shape=player.car.shape_owner_get_owner(player.car.shape_find_owner(hit.shape))
		hidden=shape!=player.car.leaf_hits[player.held-DOOR]
	player.occluded=player.occluded+dt if hidden else 0.
	if player.occluded>.36 or player.eye().distance_to(pin)>9.3:
		release(player,goods,false)
		return
	if door:return
	var cargo=player.held<DOOR
	var length=player.reach if player.manual_reach else (1.04 if player.inside else 2.16)
	var desired=player.eye()+player.aim()*length
	var local=player.car.to_local(player.eye())
	var parcel=cargo and body.get_meta("kind") in range(3,19)
	var passage=player.car.rig.skin.passage(local)
	var fuel=cargo and player.car.refinery.opened and player.car.refinery.aimed(player)
	if cargo and !player.manual_reach:desired.y-=.16
	if parcel and !player.inside and !player.manual_reach and passage and absf(local.x)<4.1 and player.aim().dot(player.car.global_basis.x)*passage<-.81:
		# Use the narrow side of a large crate. Pull through by force, without
		# bypassing contacts or changing the shape at the threshold.
		var frame=player.car.rig.skin
		var z=frame.center
		for i in frame.tracks:
			if frame.extra[i][0]==0 and frame.extra[i][1]==passage and absf(frame.extra[i][3]-local.z)<.36:z=frame.extra[i][3]
		var staging=player.car.to_local(desired)
		staging.z=z
		staging.x=passage*clampf(absf(local.x)-2.88,.68,1.8)
		staging.y=clampf(staging.y,1.32,2.20)
		desired=player.car.to_global(staging)
		if body.get_meta("kind") in [3,4,9,10,14,16]:player.turn=0
		player.lock_rotation=true
	elif fuel:
		desired=player.car.refinery.staged()
	elif cargo and !player.manual_reach and player.inside and local.z>1.55 and local.x> -1.2 and player.car.to_local(desired).x> -1.44:
		# Carry to the side of the reticle on the deck, keeping the case
		# between the wheel wells as the player turns towards a wall.
		var local_goal=player.car.to_local(desired)
		if local_goal.z>2.45:
			var lateral=player.aim().cross(Vector3.UP).normalized()
			var shift=smoothstep(2.45,2.74,local_goal.z)
			var offset=player.car.global_basis.inverse()*lateral*(.71*shift)
			local_goal-=offset
			local_goal.x=clampf(local_goal.x,-.92,.92)
			local_goal.z=clampf(local_goal.z,2.46,5.36)
			desired=player.car.to_global(local_goal)
	elif cargo and !player.manual_reach and !player.inside and local.z>5.5 and local.z<8.1 and absf(local.x)<1.6 and player.car.opening[1]>.8:
		# Stage the box above the sill while the player picks a floor location.
		var staging=player.car.to_local(desired)
		var rear=player.car.rig.skin.rear
		staging.x=rear+clampf(staging.x-rear,-.44,.44)
		staging.y=clampf(staging.y,1.19,2.24)
		desired=player.car.to_global(staging)
	elif cargo and !player.manual_reach and !player.inside and local.x*player.car.rig.skin.side>1.4 and absf(local.x)<3.7 and absf(local.z-player.car.rig.skin.center)<1.1 and player.car.opening[0]>.85:
		var staging=player.car.to_local(desired)
		staging.z=player.car.rig.skin.center
		staging.y=clampf(staging.y,1.18,2.24)
		desired=player.car.to_global(staging)
	# Damped spring attached to the actual hit point. The translational and
	# angular limits keep a blocked target from accumulating unlimited energy.
	var arm=body.global_basis*player.pin
	var target_pin=desired
	if cargo and (!player.manual_reach or fuel):target_pin+=arm
	var follow=Vector3.FORWARD.rotated(Vector3.UP,player.car.rotation.y)*player.car.speed if player.inside else Vector3.ZERO
	var velocity=body.linear_velocity+body.angular_velocity.cross(arm)
	var delta=target_pin-pin
	var rate=clampf(14.-body.mass*.35,6.,13.)
	var accel=((delta*rate).limit_length(13.)+follow-velocity)*18.
	var force=accel.limit_length(minf(112.,540./body.mass))*body.mass
	# Split off a central stabilizer for small objects without overriding contacts.
	body.apply_force(force*.32,arm)
	body.apply_central_force(force*.68)
	var align=parcel or player.lock_rotation or fuel or (cargo and player.inside)
	body.angular_damp=6. if !align else 9.
	if align:
		var goal=player.car.global_basis*Basis(Vector3.UP,player.turn*PI*.5)
		var diff=(goal*body.global_basis.inverse()).get_rotation_quaternion()
		if diff.w<0:diff=-diff
		var torque=Vector3(diff.x,diff.y,diff.z)*133.-body.angular_velocity*4.7
		var inertia=body.get_inverse_inertia_tensor()
		if absf(inertia.determinant())>.000001:
			body.apply_torque(inertia.inverse()*torque-arm.cross(force*.32))
	if body.angular_velocity.length()>13.:body.angular_velocity=body.angular_velocity.limit_length(13.)

static func release(player,goods,launch):
	var body=resolve(player,goods)
	if player.held in [DOOR,DOOR+1]:
		var hinge=player.car.hinges[player.held-DOOR]
		if hinge.holder==player.peer:hinge.let_go()
	elif body and body.get_meta("holder",0)==player.peer:
		player.remove_collision_exception_with(body)
		body.set_meta("holder",0)
		body.gravity_scale=1.
		body.angular_damp=2. if player.held<DOOR else .72
		body.set_meta("released",Engine.get_physics_frames())
		if launch:
			var velocity=player.aim()*clampf(18.-body.mass*.67,6.,16.)+Vector3.UP*2.5
			body.apply_central_impulse((velocity-body.linear_velocity)*body.mass)
	player.held=-1
	player.pin=Vector3.ZERO
	player.manual_reach=false
	player.lock_rotation=false
	player.occluded=0.

static func view_model(camera):
	var n=G.group(camera,Vector3(.294,-.244,-.508))
	n.rotation.y=.187
	n.rotation.x=.117
	G.part(n,Vector3(0,-.02,.03),Vector3(.149,.17,.41),"284351","alloy",.024)
	G.part(n,Vector3(0,.085,.125),Vector3(.107,.04,.1),"1f3340","rubber")
	for i in 3:
		G.part(n,Vector3((i-1)*.026,.107,.125),Vector3(.014,.006,.05),"80ffde","enamel")
	for j in 5:
		G.cyl(n,Vector3(0,0,.085-j*.064),.103,.048,"e7943d" if j%2==0 else "33ffce").rotation.x=PI/2
	for j in 3:
		var t=G.group(n)
		t.rotation.z=j*TAU/3
		G.part(t,Vector3(0,.131,-.17),Vector3(.067,.053,.26),"223a49")
		G.part(t,Vector3(0,.13,-.28),Vector3(.078,.069,.083),"fdb74f")
		G.part(t,Vector3(0,.124,-.337),Vector3(.047,.043,.036),"72ffda")
	return n
