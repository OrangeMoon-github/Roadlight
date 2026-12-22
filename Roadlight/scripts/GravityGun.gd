extends RefCounted
const G=preload("res://scripts/Geo.gd")

static func target(player):
	if player.inside:
		return null
	var ray=PhysicsRayQueryParameters3D.create(player.eye(),player.eye()+player.aim()*8.5,7)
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
	return true

static func pull(player,goods):
	if player.held not in goods:
		player.held=-1
		return
	var body=goods[player.held]
	var desired=player.eye()+player.aim()*2.16-Vector3.UP*.16
	desired.y=maxf(desired.y,.29)
	body.linear_velocity=((desired-body.position)*11.0).limit_length(24.0)
	body.angular_velocity=Vector3(0,1.25,0)
	if body.position.distance_to(player.eye())>9:
		release(player,goods,false)

static func release(player,goods,launch):
	if player.held in goods:
		var body=goods[player.held]
		body.set_meta("holder",0)
		body.gravity_scale=1.0
		body.linear_velocity=player.aim()*15+Vector3.UP*2.5 if launch else Vector3.ZERO
	player.held=-1

static func view_model(camera):
	var n=G.group(camera,Vector3(.294,-.244,-.508))
	n.rotation.y=.187
	n.rotation.x=.117
	G.box(n,Vector3(0,-.02,.03),Vector3(.149,.17,.41),"284351")
	for j in 5:
		G.cyl(n,Vector3(0,0,.085-j*.064),.103,.048,"e7943d" if j%2==0 else "33ffce").rotation.x=PI/2
	for j in 3:
		var t=G.group(n)
		t.rotation.z=j*TAU/3
		G.box(t,Vector3(0,.131,-.17),Vector3(.067,.053,.26),"223a49")
		G.box(t,Vector3(0,.13,-.28),Vector3(.078,.069,.083),"fdb74f")
		G.box(t,Vector3(0,.124,-.337),Vector3(.047,.043,.036),"72ffda")
	return n
