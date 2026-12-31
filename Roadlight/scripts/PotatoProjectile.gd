extends RigidBody3D
## Physical potato projectile: flies as a RigidBody3D, transfers its real momentum to hit
## enemies (RigidBody impulses => knockback / tumble), bounces off the world, splats on impact.
var world
var life=0.0
var bounces=0
var splatted=false
var last_pos=Vector3.ZERO
var hit_guard=0.0
var mesh:MeshInstance3D
var damage_scale=0.058
var payload_id="plain"
var tint=Color("d6a35e")
const FX=preload("res://scripts/FieldEffects.gd")
var platform=""
var precision=false
var field_spent=false
var field_source=true
var trail:MeshInstance3D
var incoming=Vector3.ZERO

var head_id="open"
var vented=false
static var strip_mesh:ArrayMesh

func process_round(head:Dictionary):
	head_id=head.id
	if head_id=="fries":
		if !strip_mesh:strip_mesh=preload("res://scripts/Geo.gd").rounded(Vector3(.042,.042,.256),.009)
		mesh.mesh=strip_mesh
		mesh.scale=Vector3.ONE
		mesh.material_override.albedo_color=tint.lerp(Color("ffcd58"),.47)
		get_child(0).shape.radius=.027
	elif head_id!="open":
		var skin=mesh.material_override
		var hue=Color(head.color)
		skin.albedo_color=tint.lerp(hue,.65)
		skin.emission_enabled=true
		skin.emission=hue
		skin.emission_energy_multiplier=.52
		var band=TorusMesh.new()
		band.inner_radius=.075
		band.outer_radius=.097
		band.rings=16
		band.ring_segments=6
		var collar=MeshInstance3D.new()
		collar.mesh=band
		collar.rotation.x=PI*.5
		collar.material_override=skin
		mesh.add_child(collar)

# Only the first contact vents the jacket, even with a bouncing green potato.
func _vent(at:Vector3,speed:float):
	vented=true
	var query=PhysicsShapeQueryParameters3D.new()
	var sphere=SphereShape3D.new()
	sphere.radius=3.
	query.shape=sphere
	query.transform.origin=at
	query.collision_mask=4|64
	var seen={}
	var space=get_world_3d().direct_space_state
	for hit in space.intersect_shape(query,48):
		var body=hit.collider
		if !(body is RigidBody3D) or body.freeze or seen.has(body) or body.get("invincible")==true:continue
		seen[body]=true
		var offset=body.global_position-at
		var power=clampf(speed*2.,12.,102.)*clampf(1.-offset.length()/3.,0.,1.)
		if power<=0.:continue
		var barrier=PhysicsRayQueryParameters3D.create(at,body.global_position,1|2|32)
		if space.intersect_ray(barrier):continue
		var away=(offset.normalized()+Vector3.UP*.48).normalized()
		if body.has_method("take_hit"):
			if !body.dead:
				body.pending_impulses.append([away*power,Vector3.DOWN*.21])
				body.stagger=maxf(body.stagger,.55)
				body.sleeping=false
		else:body.apply_central_impulse(away*minf(power,body.mass*12.))
	# Expanding vapour ring follows the pressure front.
	var ring=MeshInstance3D.new()
	var torus=TorusMesh.new()
	torus.inner_radius=.955
	torus.outer_radius=1.045
	torus.rings=48
	torus.ring_segments=6
	ring.mesh=torus
	var steam=StandardMaterial3D.new()
	steam.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	steam.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	steam.albedo_color=Color("ffe4ba")
	ring.material_override=steam
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ring)
	ring.global_position=at+Vector3.UP*.06
	ring.scale=Vector3.ONE*.12
	var t=ring.create_tween().set_parallel()
	t.tween_property(ring,"scale",Vector3(3.,.55,3.),.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(steam,"albedo_color:a",0.,.32)
	t.chain().tween_callback(ring.queue_free)
	world.combat.impact_fx(at,speed,true,Vector3.UP,Color("fff0dd"))

func set_payload(payload:Dictionary):
	payload_id=payload.id
	tint=Color(payload.color)
	mesh.material_override.albedo_color=tint
	physics_material_override.bounce=payload.bounce
	if payload_id=="heavy":mesh.scale=Vector3.ONE*1.14
	if payload_id=="rubber":mesh.scale=Vector3.ONE*.9

func _integrate_forces(state:PhysicsDirectBodyState3D):
	if state.get_contact_count()==0:incoming=state.linear_velocity


func setup(w,p_mass:=0.8,p_gravity:=1.0,p_damage_scale:=0.058):
	world=w
	mass=p_mass
	gravity_scale=p_gravity
	damage_scale=p_damage_scale
	linear_damp=.02
	angular_damp=.18
	continuous_cd=true
	# Collides physically with world/RV/structures only; enemies & loose cargo are handled
	# by the swept ray so momentum transfer is exact and never lost to a pre-bounce solver step.
	collision_layer=128
	collision_mask=1|2|32
	physics_material_override=PhysicsMaterial.new()
	physics_material_override.friction=.68
	physics_material_override.bounce=.22
	var shape=SphereShape3D.new()
	shape.radius=.075
	var cs=CollisionShape3D.new()
	cs.shape=shape
	add_child(cs)
	mesh=MeshInstance3D.new()
	mesh.mesh=_potato_mesh()
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("c99a55")
	mat.roughness=.86
	mat.metallic_specular=.30
	mesh.material_override=mat
	add_child(mesh)
	contact_monitor=true
	max_contacts_reported=4
	body_entered.connect(_on_body_entered)
	life=0.0

func _on_body_entered(body:Node):
	if splatted or body==null:return
	var point:=global_position
	var n:Vector3=Vector3.UP
	if body is Node3D:
		var d:Vector3=global_position-(body as Node3D).global_position
		if d.length_squared()>.0001:n=d.normalized()
	_handle_impact(body,point,n)

func _potato_mesh()->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var su=12;var sv=8
	var seed:=float(randi()%1000)
	var verts:Array=[]
	var grid:Array=[]
	for j in sv+1:
		var v:float=-PI*.5+PI*float(j)/float(sv)
		var row:Array=[]
		for i in su+1:
			var u:=TAU*float(i)/float(su)
			var lump:=1.0+.11*sin(u*3.0+seed+v*2.1)+.07*sin(v*5.0-seed*.7)+.05*cos(u*5.0-v*3.0)
			var x:=.112*lump*cos(v)*cos(u)
			var y:=.086*lump*sin(v)
			var z:=.145*lump*cos(v)*sin(u)
			row.append(Vector3(x,y,z))
		grid.append(row)
	var base:=0
	for j in sv+1:
		for i in su+1:
			var p:Vector3=grid[j][i]
			var uu:=float(i)/float(su);var vv:=float(j)/float(sv)
			st.set_uv(Vector2(uu,vv))
			st.set_color(Color(1.0,0.95+.05*sin(uu*19.0+vv*13.0),0.82))
			st.add_vertex(p)
	for j in sv:
		for i in su:
			var a=j*(su+1)+i;var b=a+1;var c=a+su+1;var d=c+1
			st.add_index(a);st.add_index(c);st.add_index(b)
			st.add_index(b);st.add_index(c);st.add_index(d)
	st.generate_normals()
	return st.commit()

func _physics_process(dt:float):
	if world and world.paused and !NetworkManager.online:return
	life+=dt
	if splatted:return
	if platform in ["arc","tide"]:_trail()
	if life>8.0 or global_position.y<GameState.height_at(global_position.x,global_position.z)-12.0:
		_splat(global_position,false)
		return
	hit_guard=maxf(0.0,hit_guard-dt)
	# swept ray catches fast impacts reliably against enemies and loose cargo/props
	# (their physics masks are separate so the RigidBody solver cannot pre-bounce the potato)
	if last_pos==Vector3.ZERO:last_pos=global_position
	var delta:Vector3=global_position-last_pos
	var dist:float=delta.length()
	if dist>0.0002:
		var space=get_world_3d().direct_space_state
		var q:=PhysicsRayQueryParameters3D.create(last_pos,global_position,1|2|4|32|64)
		q.exclude=[get_rid()]
		var hit:Dictionary=space.intersect_ray(q)
		# Cosmetic limbs have independent query-only areas, bounded by the first solid hit.
		var proxy=PhysicsRayQueryParameters3D.create(last_pos,hit.get("position",global_position),1<<22)
		proxy.collide_with_bodies=false
		proxy.collide_with_areas=true
		var part=null
		var limb=space.intersect_ray(proxy)
		if limb and limb.collider.has_meta("hull"):
			var owner_bot=limb.collider.get_meta("hull")
			if is_instance_valid(owner_bot) and !owner_bot.dead and limb.collider.get_meta("part").is_visible_in_tree():
				part=limb.collider.get_meta("part")
				hit=limb
				hit.collider=owner_bot
		if !hit.is_empty():
			var cbody=hit.collider
			if cbody!=null and (cbody.has_method("take_hit") or (cbody is RigidBody3D and cbody!=self)):
				_handle_impact(cbody,hit.position as Vector3,hit.normal as Vector3,part)
				if splatted:return
	last_pos=global_position
	# slow roll eventually splats
	if life>2.2 and linear_velocity.length()<.55:
		_splat(global_position,false)

func _handle_impact(body:Object,point:Vector3,normal:Vector3,part=null):
	if splatted:return
	var speed:=maxf(linear_velocity.length(),incoming.length())
	if head_id=="kettle" and !vented:_vent(point,speed)
	if platform=="tide" and !field_spent:
		field_spent=true
		FX.pull(world.combat,point+normal*.08,.28 if head_id=="fries" else 1.)
		if field_source:world.combat.place_field("tide",point+normal*.08)
	elif platform=="arc" and field_source and !field_spent and body is StaticBody3D:
		field_spent=true
		world.combat.place_field("arc",point+normal*.08)
	if body!=null and body.has_method("take_hit"):
		if body.dead:
			_splat(point,true)
			return
		# Kinetic damage (same formula as host). Effects like brittle bonus/chill are
		# resolved at the host for ghost enemies so both peers stay in sync.
		var approach=incoming if incoming.length_squared()>linear_velocity.length_squared() else linear_velocity
		var speed_now:float=approach.length()
		var dir:Vector3=approach.normalized() if speed_now>.1 else -global_transform.basis.z
		var kinetic:float=0.5*mass*speed_now*speed_now
		var damage:float=clampf(kinetic*damage_scale,.6 if head_id=="fries" else 3.,140.)
		if world!=null and world.expedition!=null and world.expedition.active_run():
			damage*=clampf(float(world.expedition.damage_mult),0.5,2.5)
		# momentum transfer follows the projectile's own momentum (mass * velocity)
		var impulse:Vector3=approach*mass*(.16 if platform=="tide" else .94)
		var rel:Vector3=body.to_local(point)
		var drive=part!=null and part.has_meta("drive")
		var headshot:bool=rel.y>.30 and (part==null or part==body.hull.rotor)
		if headshot and precision:damage*=1.5
		# The tyrant has armour, but potato impacts still contribute to stagger.
		if body.get("invincible")==true and !(body.get("tactics")!=null and body.tactics.kind=="tyrant"):
			if world and world.combat:
				world.combat.impact_fx(point,speed_now,false,normal)
			if world and world.audio and world.audio.has_method("cannon_bounce"):world.audio.cannon_bounce(.7)
			_splat(point,true)
			return
		if body.get("network_ghost")==true:
			var drive_id=String(part.get_meta("drive")) if drive else ""
			if world and world.expedition!=null:
				world.expedition.client_fire_hit(body,point,normal,dir,impulse,speed_now,damage,mass,headshot,head_id,platform,payload_id,drive_id)
			_splat(point,true)
			return
		if body.get("invincible")==true:
			body.take_hit(point,dir,impulse,speed_now,damage,mass,headshot)
			world.combat.register_hit(body,point,damage,headshot,false,"body")
			world.combat.impact_fx(point,speed_now,false,normal)
			_splat(point,true)
			return
		var shattered=body.has_method("shatter") and body.frost>0.
		if shattered:
			body.shatter()
			damage+=24.
		elif head_id=="brine" and body.has_method("chill"):
			body.chill()
		if drive:body.hull.cut_drive(part.get_meta("drive"))
		body.set_meta("exp_attacker",world.multiplayer.get_unique_id())
		body.take_hit(point,dir,impulse,speed_now,damage,mass,headshot)
		if platform=="arc":FX.chain(world.combat,body,damage)
		if payload_id=="mash" and !body.dead and body.has_method("gum_up"):body.gum_up(point)
		if world and world.combat:
			var zone="head" if headshot else ("jet" if drive or (!body.hull and rel.y<-.27 and !body.tactics.vehicle) else "body")
			world.combat.register_hit(body,point,damage,headshot,body.dead,zone)
			world.combat.impact_fx(point,speed_now,false,normal)

		_splat(point,true)
		return
	if hit_guard>0.0:return
	hit_guard=.09
	var hard:bool=speed>4.0
	if body is RigidBody3D and body!=self:
		var rb:=body as RigidBody3D
		if !rb.freeze:
			# loose cargo / physics props receive real momentum and the potato splats
			rb.apply_impulse(linear_velocity*mass*.82,point-rb.global_position)
		if world and world.combat:world.combat.impact_fx(point,speed,false,normal)
		if world and world.audio and world.audio.has_method("cannon_bounce"):world.audio.cannon_bounce(clampf(speed/40.0,.25,1.0))
		_splat(point,false)
		return
	if hard:
		bounces+=1
		if world and world.combat:world.combat.impact_fx(point,speed,false,normal)
		if world and world.audio and world.audio.has_method("cannon_bounce"):world.audio.cannon_bounce(clampf(speed/40.0,.25,1.0))
		# lose some energy for heavier physical feel
		linear_velocity*=.99 if payload_id=="rubber" else .84
		if payload_id=="mash" or bounces>=(6 if payload_id=="rubber" else 3) or speed<7.0:
			_splat(point,false)

func _splat(point:Vector3,mashed:bool):
	if splatted:return
	splatted=true
	if mashed and world and world.combat:
		world.combat.impact_fx(point,linear_velocity.length(),true,Vector3.UP,tint)
	queue_free()

# Tapered velocity streak independent of the spinning rigid body.
func _trail():
	if !trail:
		trail=MeshInstance3D.new()
		var taper=CylinderMesh.new()
		taper.top_radius=.026 if head_id!="fries" else .01
		taper.bottom_radius=.001
		taper.height=1.
		taper.radial_segments=8
		trail.mesh=taper
		trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light=StandardMaterial3D.new()
		light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color=Color("70e8ff" if platform=="arc" else "ffc465")
		trail.material_override=light
		add_child(trail)
	var speed=linear_velocity.length()
	trail.visible=speed>8. and bounces==0
	if !trail.visible:return
	var direction=linear_velocity/speed
	var length=minf(life,.037)*speed
	var frame=Basis(Quaternion(Vector3.UP,direction))*Basis.from_scale(Vector3(1.,maxf(length,.001),1.))
	trail.global_transform=Transform3D(frame,global_position-direction*length*.5)
