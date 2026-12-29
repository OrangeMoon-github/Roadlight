extends RigidBody3D
## Physics-driven scrap puppet enemy. All knockback / tumbling comes from real RigidBody3D
## impulses & torque; an upright spring keeps it standing until a strong hit staggers it.
const G=preload("res://scripts/Geo.gd")
const LAYER_ENEMY=64
var world
var max_hp=90.0
var hp=90.0
var dead=false
var stagger=0.0
var sticky=0.
var flinch=Vector3.ZERO
var flinch_rate=Vector3.ZERO
var gum:Node3D
var guard_time=0.
var trail_bar:MeshInstance3D
var delayed_hp=1.

var attack_cd=0.0
var flash_t=0.0
var spawn_pos=Vector3.ZERO
var death_timer=0.0
var visual:Node3D
var bar_root:Node3D
var bar_bg:MeshInstance3D
var bar_fill:MeshInstance3D
var bar_fill_mat:StandardMaterial3D
var flash_mat:StandardMaterial3D
var pending_impulses:Array=[]
var flash_parts:Array=[]
var last_hit_impulse=0.0
var visual_yaw=0.0
var upright_stiffness=78.0
var upright_damp=17.0
var move_speed_max=2.5
var arm_roots:Array=[]
var walk_phase:float=0.0
var move_anim:float=0.0
var attack_anim:float=0.0
const ATTACK_TIME=0.36

func setup(w):
	world=w
	name="ScrapPuppet"
	add_to_group("enemy")
	mass=18.0
	gravity_scale=1.0
	linear_damp=.45
	angular_damp=1.25
	collision_layer=LAYER_ENEMY
	collision_mask=1|2|4|32
	center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass=Vector3(0,-.20,0)
	physics_material_override=PhysicsMaterial.new()
	physics_material_override.friction=.42
	physics_material_override.bounce=.06
	var shape=CapsuleShape3D.new()
	shape.radius=.32
	shape.height=1.5
	var cs=CollisionShape3D.new()
	cs.shape=shape
	add_child(cs)
	_build_visual()
	_build_bar()
	flash_mat=StandardMaterial3D.new()
	flash_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color=Color(1.0,.86,.62,.30)
	set_physics_process(true)

func _build_visual():
	visual=G.group(self)
	# stubby legs and boots
	for sx in [-1,1]:
		G.cyl(visual,Vector3(.155*sx,-.47,0),.105,.42,"243a50")
		G.box(visual,Vector3(.155*sx,-.705,-.04),Vector3(.22,.15,.31),"302d35")
		G.box(visual,Vector3(.155*sx,-.55,0),Vector3(.16,.05,.17),"ee4933")
	# barrel torso
	G.cyl(visual,Vector3(0,-.07,0),.33,.54,"429e98",1.03,16)
	G.cyl(visual,Vector3(0,-.31,0),.305,.08,"274450")
	G.box(visual,Vector3(0,-.02,-.315),Vector3(.27,.25,.07),"f5edda")
	G.box(visual,Vector3(0,-.02,-.355),Vector3(.10,.09,.025),"ffa742")
	# shoulders & articulated arm pivots (for walk swing / attack lunge)
	for sx in [-1,1]:
		G.oval(visual,Vector3(.35*sx,.14,0),Vector3(.21,.21,.26),"ee4933")
		var pivot=G.group(visual,Vector3(.40*sx,.12,0))
		var arm=G.cyl(pivot,Vector3(0,-.21,0),.095,.42,"274450")
		arm.rotation.x=.10
		G.oval(pivot,Vector3(0,-.42,-.055),Vector3(.19,.18,.20),"f5edda")
		arm_roots.append(pivot)
	# neckerchief & head
	G.cyl(visual,Vector3(0,.275,0),.18,.10,"ee4933")
	G.cyl(visual,Vector3(0,.36,0),.14,.12,"274450")
	G.oval(visual,Vector3(0,.52,0),Vector3(.45,.43,.44),"f5edda")
	G.box(visual,Vector3(0,.54,-.185),Vector3(.30,.13,.075),"234258")
	G.box(visual,Vector3(-.075,.55,-.228),Vector3(.066,.05,.022),"86ebce")
	G.box(visual,Vector3(.075,.55,-.228),Vector3(.066,.05,.022),"86ebce")
	G.box(visual,Vector3(0,.44,-.20),Vector3(.13,.025,.02),"274450")
	# antenna with honey bulb
	G.cyl(visual,Vector3(0,.76,.03),.022,.19,"274450")
	G.oval(visual,Vector3(0,.87,.03),Vector3(.085,.085,.085),"ffa742")
	# scrap backpack crate
	G.box(visual,Vector3(0,-.06,.33),Vector3(.35,.38,.19),"c98752")
	G.box(visual,Vector3(0,.02,.435),Vector3(.15,.04,.022),"ffa742")
	G.box(visual,Vector3(0,-.12,.435),Vector3(.24,.028,.022),"7a4c2c")
	for mi in visual.find_children("*","MeshInstance3D",true,false):
		(flash_parts as Array).append(mi)

func _build_bar():
	bar_root=Node3D.new()
	add_child(bar_root)
	bar_bg=MeshInstance3D.new()
	var qb=QuadMesh.new();qb.size=Vector2(.70,.085)
	bar_bg.mesh=qb
	var mb=StandardMaterial3D.new()
	mb.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.albedo_color=Color("102833")
	mb.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mb.billboard_keep_scale=true
	mb.no_depth_test=true
	mb.render_priority=0
	bar_bg.material_override=mb
	bar_root.add_child(bar_bg)
	bar_fill=MeshInstance3D.new()
	var qf=QuadMesh.new();qf.size=Vector2(.64,.05)
	bar_fill.mesh=qf
	bar_fill_mat=StandardMaterial3D.new()
	bar_fill_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_fill_mat.albedo_color=Color("ffbc52")
	bar_fill_mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	bar_fill_mat.billboard_keep_scale=true
	bar_fill_mat.no_depth_test=true
	bar_fill_mat.render_priority=1
	bar_fill.material_override=bar_fill_mat
	bar_root.add_child(bar_fill)

	trail_bar=bar_fill.duplicate()
	trail_bar.material_override=bar_fill_mat.duplicate()
	trail_bar.material_override.albedo_color=Color("fff4db")
	trail_bar.material_override.render_priority=1
	bar_fill_mat.render_priority=2
	bar_root.add_child(trail_bar)

var frost=0.
var crystals:Node3D

func chill():
	frost=2.5
	if !is_instance_valid(crystals):
		crystals=G.group(visual)
		for i in 11:
			var a=i*2.4
			var ice=G.oval(crystals,Vector3(cos(a)*.28,-.5+i*.085,sin(a)*.24),
				Vector3(.17,.30+.11*cos(a),.15),"85e4f4" if i%2 else "ddfaff")
			ice.rotation.z=.54*sin(a)
			ice.rotation.x=.43*cos(a)
	crystals.show()
	attack_anim=0.
	attack_cd=maxf(attack_cd,.45)

func shatter():
	frost=0.
	if crystals:crystals.hide()
	stagger=maxf(stagger,.86)
	world.combat.impact_fx(global_position,35.,true,Vector3.UP,Color("68deff"))

func gum_up(at:Vector3):
	sticky=2.6
	if !is_instance_valid(gum):
		gum=G.group(visual)
		for i in 6:
			var phi=TAU*i/6.
			G.oval(gum,Vector3(cos(phi)*.064,sin(phi)*.057,0),Vector3(.094,.13,.105),"ffedc1")
	gum.position=visual.to_local(at)
	gum.show()

func _integrate_forces(state:PhysicsDirectBodyState3D):
	if !pending_impulses.is_empty():
		for row in pending_impulses:
			state.apply_impulse(row[0],row[1])
		pending_impulses.clear()
	if dead:return
	if stagger<=0.0:
		var up:=global_transform.basis.y.normalized()
		var ang:float=acos(clampf(up.dot(Vector3.UP),-1.0,1.0))
		if ang>0.008:
			var axis:Vector3=up.cross(Vector3.UP)
			if axis.length_squared()>0.000001:
				var av:Vector3=state.angular_velocity
				var torque:Vector3=axis.normalized()*minf(ang,1.35)*upright_stiffness - Vector3(av.x,0.0,av.z)*upright_damp
				state.apply_torque(torque)

func take_hit(hit_pos:Vector3, hit_dir:Vector3, impulse:Vector3, speed:float, damage:float, _proj_mass:float, headshot:bool) -> void:
	if dead:return
	hp=maxf(0.0,hp-damage)
	var rel:Vector3=hit_pos-global_position
	pending_impulses.append([impulse,rel])
	sleeping=false
	guard_time=.15
	attack_anim=0.
	attack_cd=maxf(attack_cd,.44)
	var torque=rel.cross(impulse)
	flinch_rate+=(global_basis.inverse()*torque*.64).limit_length(11.)
	if to_local(hit_pos).y<-.31:stagger=maxf(stagger,.84)
	last_hit_impulse=impulse.length()
	# real momentum drives stagger duration: heavier / faster hits disable upright spring longer
	var imp_v:float=impulse.length()/maxf(mass,1.0)
	stagger=maxf(stagger,clampf(.34+imp_v*.14+(0.22 if headshot else 0.0),.34,1.25))
	flash_t=.11
	for mi in flash_parts:
		if is_instance_valid(mi):mi.material_overlay=flash_mat
	if hp<=0.0:
		_die()

func _die():
	dead=true
	death_timer=9.0
	bar_root.visible=false
	stagger=999.0
	linear_damp=1.0
	angular_damp=1.5
	for mi in flash_parts:
		if is_instance_valid(mi):mi.material_overlay=flash_mat
	if world and world.combat:world.combat.register_kill(self)
	else:queue_free()

func _physics_process(dt:float):
	if world and world.paused and !NetworkManager.online:return
	if flash_t>0.0:
		flash_t-=dt
		if flash_t<=0.0:
			for mi in flash_parts:
				if is_instance_valid(mi):mi.material_overlay=null
	if dead:
		death_timer-=dt
		if is_instance_valid(bar_root):bar_root.visible=false
		if death_timer<=0.0:queue_free()
		return
	stagger=maxf(0.0,stagger-dt)
	attack_cd=maxf(0.0,attack_cd-dt)
	attack_anim=maxf(0.0,attack_anim-dt)
	var a=exp(-dt*15.)
	var v=flinch_rate+15.*flinch
	flinch=(flinch+v*dt)*a
	flinch_rate=(flinch_rate-v*15.*dt)*a
	guard_time=maxf(guard_time-dt,0.)
	frost=maxf(frost-dt,0.)
	if crystals and frost<=0.:crystals.hide()
	sticky=maxf(sticky-dt,0.)
	if gum and sticky<=0.:gum.hide()
	# health bar follows the body
	if is_instance_valid(bar_root):
		bar_root.global_position=global_position+Vector3.UP*1.18
		var ratio:=clampf(hp/max_hp,0.001,1.0)
		if guard_time<=0.:delayed_hp=move_toward(delayed_hp,ratio,dt*1.36)
		trail_bar.scale.x=delayed_hp
		bar_fill.scale.x=ratio
		if frost>0.:bar_fill_mat.albedo_color=Color("76e6ff")
		elif ratio>.5:bar_fill_mat.albedo_color=Color("ffbc52")
		elif ratio>.25:bar_fill_mat.albedo_color=Color("ff9a4d")
		else:bar_fill_mat.albedo_color=Color("ff6a4b")
		var cam=get_viewport().get_camera_3d()
		if cam:bar_root.visible=(global_position.distance_to(cam.global_position)<16.0) or hp<max_hp
		else:bar_root.visible=(hp<max_hp)
	# procedural physical-look motion: walk bob / arm swing / attack lunge
	var hv0:=Vector2(linear_velocity.x,linear_velocity.z)
	var spd:=hv0.length()
	var moving:=spd>.18 and stagger<=.03
	move_anim=lerpf(move_anim,1.0 if moving else 0.0,1.0-exp(-dt*7.0))
	walk_phase+=dt*(4.4+spd*2.2)
	_animate_visual()
	if frost>0. or stagger>0.03 or global_basis.y.y<.62:return
	# pick nearest available player (not inside RV / sleeping)
	var target:Node3D=null
	var best:=1e9
	if world:
		for pl in world.players.values():
			if !is_instance_valid(pl) or pl.sleeping or pl.inside:continue
			var d:float=global_position.distance_to(pl.global_position)
			if d<best:best=d;target=pl
	if target==null:
		# idle hover around spawn point
		var home:Vector3=spawn_pos-global_position;home.y=0.0
		if home.length()>3.2:
			var dir:Vector3=home.normalized()
			_face(dir,dt)
			_move(dir,dt,.45)
		return
	var to:Vector3=target.global_position-global_position;to.y=0.0
	var dist:float=to.length()
	if dist<.02:return
	var dir:Vector3=to/dist
	_face(dir,dt)
	if dist>1.72 and dist<26.0:
		_move(dir,dt,1.0)
	if dist<=2.25 and attack_cd<=0.0:
		attack_cd=1.35
		attack_anim=ATTACK_TIME
		if target.has_method("update_pose") and target.life!=null:
			# incoming momentum affects melee too: a charging puppet hits harder than a standing one
			var charge:=Vector2(linear_velocity.x,linear_velocity.z).length()
			var atk_dmg:float=clampf(2.4+charge*1.25,3.0,7.0)
			target.life.hurt(atk_dmg)
			if target is CharacterBody3D:
				target.velocity+=dir*(2.4+atk_dmg*.45)+Vector3.UP*(.55+atk_dmg*.06)
			if world.combat:world.combat.enemy_attacked(self,target,atk_dmg)

func _animate_visual():
	var swing:float=0.0
	if attack_anim>0.0:
		var ph=clampf(1.0-attack_anim/ATTACK_TIME,0.0,1.0)
		swing=sin(ph*PI)
	for i in arm_roots.size():
		var root=arm_roots[i] as Node3D
		if root==null:continue
		var sgn=-1.0 if i==0 else 1.0
		var rot_x:float=sin(walk_phase)*sgn*.55*move_anim+.16
		if attack_anim>0.0:
			rot_x=1.55*swing+.16*(1.0-swing)
		elif stagger>0.03:
			rot_x=sin(walk_phase*1.6+float(i)*2.1)*.85
		root.rotation.x=rot_x
		root.rotation.z=sgn*(.10+.34*swing)
	var bob:float=absf(sin(walk_phase))*.050*move_anim
	visual.position=Vector3(0.0,bob,-0.20*swing)
	visual.rotation=Vector3(-0.24*swing,visual_yaw,sin(walk_phase)*.045*move_anim)+flinch

func _face(dir:Vector3,dt:float):
	if dir.length_squared()<.001:return
	var want:float=atan2(-dir.x,-dir.z)
	visual_yaw=lerp_angle(visual_yaw,want,clampf(dt*7.0,0.0,1.0))

func _move(dir:Vector3,_dt:float,scale:float):
	# velocity-error force controller: strong enough to overcome ground friction and reach chase speed
	var want:Vector3=dir*move_speed_max*scale*(.32 if sticky>0. else 1.)
	var hv:Vector3=Vector3(linear_velocity.x,0.0,linear_velocity.z)
	var force:Vector3=(want-hv)*mass*11.0
	var max_force:float=mass*24.0*scale
	if force.length()>max_force:force=force.normalized()*max_force
	apply_central_force(force)
