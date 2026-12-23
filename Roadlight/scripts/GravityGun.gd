extends RefCounted
const G=preload("res://scripts/Geo.gd")

static func target(player):
	if player.driving():
		return null
	var ray=PhysicsRayQueryParameters3D.create(player.eye(),player.eye()+player.aim()*8.5,G.INTERACT_MASK)
	var hit=player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and hit.collider.has_meta("cid") and !hit.collider.get_meta("holder"):
		return hit.collider
	return null

static func grab(player):
	if player.held>=0:
		return false
	var body=target(player)
	if !body:
		return false
	body.set_meta("holder",player.peer)
	player.held=body.get_meta("cid")
	body.gravity_scale=0
	body.sleeping=false
	player.turn=0
	return true

static func pull(player,goods):
	if player.held not in goods:
		player.held=-1
		return
	var body=goods[player.held]
	var length=1.04 if player.inside else 2.16
	var desired=player.eye()+player.aim()*length-Vector3.UP*.16
	var local=player.car.to_local(player.eye())
	if player.car.refinery.opened and player.car.refinery.aimed(player):
		desired=player.car.refinery.staged()
	elif player.inside and local.z>1.55:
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
	elif !player.inside and local.z>5.5 and local.z<8.1 and absf(local.x)<1.6 and player.car.opening[1]>.8:
		# Stage the box above the sill while the player picks a floor location.
		var staging=player.car.to_local(desired)
		staging.x=clampf(staging.x,-.44,.44)
		staging.y=clampf(staging.y,1.19,2.24)
		desired=player.car.to_global(staging)
	elif !player.inside and local.x>1.4 and local.x<3.7 and absf(local.z+.51)<1.1 and player.car.opening[0]>.85:
		var staging=player.car.to_local(desired)
		staging.z=-.51
		staging.y=clampf(staging.y,1.18,2.24)
		desired=player.car.to_global(staging)
	body.linear_velocity=((desired-body.position)*9.).limit_length(14.)
	if player.inside:body.linear_velocity+=Vector3.FORWARD.rotated(Vector3.UP,player.car.rotation.y)*player.car.speed
	var goal=player.car.global_basis*Basis(Vector3.UP,player.turn*PI*.5)
	var diff=(goal*body.global_basis.inverse()).get_rotation_quaternion()
	if diff.w<0:diff=-diff
	body.angular_velocity=Vector3(diff.x,diff.y,diff.z)*14.
	if body.position.distance_to(player.eye())>9:
		release(player,goods,false)

static func release(player,goods,launch):
	if player.held in goods:
		var body=goods[player.held]
		body.set_meta("holder",0)
		body.gravity_scale=1.0
		body.set_meta("released",Engine.get_physics_frames())
		body.linear_velocity=player.aim()*15+Vector3.UP*2.5 if launch else Vector3.ZERO
	player.held=-1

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
