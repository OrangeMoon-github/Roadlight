extends RefCounted
const G=preload("res://scripts/Geo.gd")
const Lob=preload("res://scripts/ScrapLob.gd")

static func line(root,a,b,color,width=.018,noise=.11):
	var bolt=MeshInstance3D.new()
	root.add_child(bolt)
	bolt.global_position=a
	var mesh=ImmediateMesh.new()
	var material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color(color)*1.8
	material.albedo_color.a=1.
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	bolt.mesh=mesh
	bolt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var offset=b-a
	var prev=Vector3.ZERO
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
	for j in range(1,13):
		var next=offset*j/12.
		if j<12:next+=Vector3(sin(12.3*j),cos(j*2.3),sin(j*1.7))*noise
		for axis in [Vector3.UP,Vector3.RIGHT,Vector3.BACK]:
			var h=axis*width
			for v in [prev-h,prev+h,next-h,prev+h,next+h,next-h]:mesh.surface_add_vertex(v)
		prev=next
	mesh.surface_end()
	var t=bolt.create_tween()
	t.tween_property(bolt,"transparency",1.,.2)
	t.tween_callback(bolt.queue_free)

static func pulse(root,point,radius,color,inward=false):
	var band=Lob.ring(root,1.,color)
	band.global_position=point
	band.scale=Vector3(radius,.78,radius) if inward else Vector3.ONE*.1
	var tween=band.create_tween().set_parallel()
	tween.tween_property(band,"scale",Vector3.ONE*.08 if inward else Vector3(radius,.6,radius),.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if inward else Tween.EASE_OUT)
	tween.tween_property(band,"transparency",1.,.28).set_delay(.1)
	tween.chain().tween_callback(band.queue_free)

static func visible_from(root,a,b):
	var ray=PhysicsRayQueryParameters3D.create(a,b,Lob.SOLIDS)
	return root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

static func chain(c,first,power):
	var hit=[first]
	var from=first.global_position
	for hop in 2:
		var next=null
		var best=36.
		for bot in c.enemies:
			if !is_instance_valid(bot) or bot.dead or bot in hit or bot.get("invincible")==true:continue
			var dist=bot.global_position.distance_squared_to(from)
			if dist<best and visible_from(c.w,from,bot.global_position):
				best=dist
				next=bot
		if !next:break
		hit.append(next)
		var to=next.global_position
		line(c.w,from,to,"63e9ff")
		line(c.w,from,to,"ddffff",.009,.04)
		power*=.57
		next.take_hit(to,from.direction_to(to),Vector3.UP*1.5,5.,power,.1,false)
		c.impact_fx(to,10.,false)
		from=to

static func pull(c,at,strength):
	pulse(c.w,at,5.,"ffad57",true)
	for bot in c.enemies:
		if !is_instance_valid(bot) or bot.dead or bot.get("invincible")==true:continue
		var delta=at-bot.global_position
		var d=delta.length()
		if d>=5. or !visible_from(c.w,at,bot.global_position):continue
		delta.y=0.
		line(c.w,bot.global_position,at,"ffc580",.011,.036)
		var power=minf(delta.length()*2.8,10.)*strength
		bot.pending_impulses.append([(delta.normalized()*power+Vector3.UP*1.4)*minf(bot.mass,24.),Vector3.ZERO])
		bot.sleeping=false
		bot.stagger=maxf(bot.stagger,.42*strength)

static func detach(c,part,outward):
	if !is_instance_valid(part) or !part.visible:return
	var pose=part.global_transform
	var copy=part.duplicate(0)
	part.hide()
	for flow in copy.find_children("Exhaust","Node3D",true,false):flow.hide()
	for mesh in copy.find_children("*","MeshInstance3D",true,false):mesh.material_overlay=null
	var chunk=RigidBody3D.new() if NetworkManager.online else preload("res://scripts/WreckPart.gd").new()
	chunk.collision_layer=0
	chunk.collision_mask=Lob.SOLIDS
	var hull=CollisionShape3D.new()
	hull.shape=SphereShape3D.new()
	hull.shape.radius=.18
	chunk.add_child(hull)
	chunk.add_child(copy)
	copy.transform=Transform3D.IDENTITY
	chunk.transform=c.w.global_transform.affine_inverse()*pose
	chunk.linear_velocity=outward+Vector3.UP*3.45
	chunk.angular_velocity=Vector3(7.,-4.,3.)+outward*2.
	c.w.call_deferred("add_child",chunk)
	c.debris.append(chunk)
	c.debris=c.debris.filter(func(x):return is_instance_valid(x))
	if c.debris.size()>24:
		for old in c.debris:
			if old.get_meta("holder",0):continue
			c.debris.erase(old)
			old.queue_free()
			break
	if NetworkManager.online:
		var fade=c.w.get_tree().create_tween().bind_node(chunk)
		fade.tween_interval(2.81)
		fade.tween_property(copy,"scale",Vector3.ONE*.001,.39).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fade.tween_callback(chunk.queue_free)
	c.impact_fx(pose.origin,22.,false,outward)

static func explode(c,e):
	var at=e.global_position
	c.ink.audio.cue(c.w,"crash",at,.73 if e.tactics.vehicle else 1.,3,-2.)
	c.ink.surface.short_circuit(c.w,at,Vector3.UP,true)
	pulse(c.w,at,2.15 if e.tactics.vehicle else 1.3,"ffaa51")
	c.impact_fx(at,35.,false)
	c.impact_fx(at,10.,true,Vector3.UP,Color("354051"))
	var flare=OmniLight3D.new()
	c.w.add_child(flare)
	flare.global_position=at+Vector3.UP*.32
	flare.light_color=Color("ff9748")
	flare.light_energy=8.
	flare.omni_range=4.
	var t=flare.create_tween()
	t.tween_property(flare,"light_energy",0.,.24)
	t.tween_callback(flare.queue_free)
	var pieces=e.kit.wheels if e.tactics.vehicle else e.arm_roots
	for i in pieces.size():
		if e.tactics.vehicle and i%2:continue
		detach(c,pieces[i],(pieces[i].global_position-at).normalized()*3.1)
	if e.jet_light:e.jet_light.hide()
