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
var incoming=Vector3.ZERO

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
		if !hit.is_empty():
			var cbody=hit.collider
			if cbody!=null and (cbody.has_method("take_hit") or (cbody is RigidBody3D and cbody!=self)):
				_handle_impact(cbody,hit.position as Vector3,hit.normal as Vector3)
				if splatted:return
	last_pos=global_position
	# slow roll eventually splats
	if life>2.2 and linear_velocity.length()<.55:
		_splat(global_position,false)

func _handle_impact(body:Object,point:Vector3,normal:Vector3):
	if splatted:return
	var speed:=maxf(linear_velocity.length(),incoming.length())
	if body!=null and body.has_method("take_hit"):
		if body.dead:
			_splat(point,true)
			return
		# ---- damage is decided purely by THIS projectile's own kinetic energy E = 1/2 m v^2 ----
		var speed_now:float=linear_velocity.length()
		var dir:Vector3=linear_velocity.normalized() if speed_now>.1 else -global_transform.basis.z
		var kinetic:float=0.5*mass*speed_now*speed_now
		var damage:float=clampf(kinetic*damage_scale,3.0,140.0)
		# momentum transfer follows the projectile's own momentum (mass * velocity)
		var impulse:Vector3=linear_velocity*mass*.94
		var rel:Vector3=body.to_local(point)
		var headshot:bool=rel.y>.30
		body.take_hit(point,dir,impulse,speed_now,damage,mass,headshot)
		if payload_id=="mash" and !body.dead and body.has_method("gum_up"):body.gum_up(point)
		if world and world.combat:
			var zone="head" if headshot else ("leg" if rel.y<-.31 else "body")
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
