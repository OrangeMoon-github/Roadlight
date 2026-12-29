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

var tactics=preload("res://scripts/EnemyTactics.gd").new()
var boots=[]
func setup(w,kind="runner",side=1.):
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
	_build_bar()
	add_child(tactics)
	tactics.setup(self,kind,side)
	_build_visual()
	flash_mat=StandardMaterial3D.new()
	flash_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color=Color(1.0,.86,.62,.30)
	set_physics_process(true)

func _build_visual():
	visual=G.group(self)
	# Legs pivot at the body rather than sliding together.
	for sx in [-1,1]:
		var leg=G.group(visual,Vector3(.155*sx,-.27,0))
		boots.append(leg)
		G.cyl(leg,Vector3(0,-.2,0),.105,.42,"243a50")
		G.part(leg,Vector3(0,-.422,-.04),Vector3(.22,.15,.31),"302d35")
		G.box(leg,Vector3(0,-.28,0),Vector3(.16,.05,.17),"ee4933")
	# barrel torso
	var shell_color={"runner":"308b91","ram":"ae4237","lobber":"414e71","repair":"429e98"}[tactics.kind]
	G.cyl(visual,Vector3(0,-.07,0),.33,.54,shell_color,1.03,24)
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
	_outfit()
	for mi in visual.find_children("*","MeshInstance3D",true,false):
		(flash_parts as Array).append(mi)

func _outfit():
	var kind=tactics.kind
	var tone=tactics.TYPES[kind][4]
	var ink="263d4b"
	var brass="f6be73"
	# Stamped cap, headlamp visor and rolled rims on the reclaimed boiler.
	G.cyl(visual,Vector3(0,.69,0),.228,.125,tone,.78)
	G.cyl(visual,Vector3(0,.636,0),.249,.036,ink)
	G.part(visual,Vector3(0,.625,-.17),Vector3(.38,.035,.22),tone)
	for y in [-.265,.156]:
		G.cyl(visual,Vector3(0,y,0),.346,.036,brass)
	for s in [-1,1]:
		G.cyl(visual,Vector3(.224*s,.522,0),.076,.057,ink).rotation.z=PI*.5
		G.cyl(visual,Vector3(.255*s,.522,0),.044,.02,brass).rotation.z=PI*.5
		var arm=arm_roots[0 if s<0 else 1]
		match kind:
			"runner":
				# Blade-like fins, leather gauntlets with three brass knuckles.
				G.part(visual,Vector3(.31*s,.43,.33),Vector3(.105,.79,.16),tone).rotation=Vector3(.5,0,-.38*s)
				G.part(visual,Vector3(.425*s,.728,.488),Vector3(.111,.065,.17),brass).rotation=Vector3(.5,0,-.38*s)
				G.cyl(arm,Vector3(0,-.34,-.05),.129,.195,"a64f32",.87)
				for x in [-1,0,1]:
					G.part(arm,Vector3(.06*x,-.43,-.155),Vector3(.05,.108,.065),brass,"alloy")
			"ram":
				var pad=G.group(visual,Vector3(.395*s,.205,0))
				pad.rotation.z=-s*.26
				G.part(pad,Vector3.ZERO,Vector3(.42,.29,.64),tone,"enamel",.095)
				G.part(pad,Vector3(0,.03,-.312),Vector3(.33,.15,.06),ink)
				for x in [-1,0,1]:
					G.part(pad,Vector3(.092*x,.03,-.349),Vector3(.052,.128,.026),brass).rotation.z=-.4
				G.cyl(arm,Vector3(0,-.37,-.055),.175,.28,ink,.85)
				G.cyl(arm,Vector3(0,-.485,-.055),.184,.072,brass)
			"lobber":
				var tube=G.group(visual,Vector3(s*.255,.32,.35))
				tube.rotation.x=-.46
				G.cyl(tube,Vector3.ZERO,.128,.77,ink)
				for y in [-.25,.21,.39]:G.cyl(tube,Vector3.UP*y,.151,.07,tone)
				G.cyl(tube,Vector3.UP*.431,.115,.016,"15222d")
				G.cyl(arm,Vector3(0,-.38,-.06),.133,.26,tone)
				for y in [-.46,-.31]:G.cyl(arm,Vector3(0,y,-.06),.139,.03,ink)
			"repair":
				G.cyl(visual,Vector3(s*.244,.08,.36),.117,.68,tone,.93)
				for y in [-.19,.35,.45]:G.cyl(visual,Vector3(s*.244,y,.36),.124 if y<.4 else .067,.07,ink)
				var claw=G.group(arm,Vector3(0,-.46,-.06))
				for j in [-1,1]:
					G.part(claw,Vector3(.076*j,-.07,0),Vector3(.06,.18,.074),brass,"alloy").rotation.z=j*.27
	if kind=="ram":
		G.part(visual,Vector3(0,-.015,-.344),Vector3(.57,.37,.19),ink,"alloy",.065)
		for i in 4:G.part(visual,Vector3(0,.092-.069*i,-.44),Vector3(.434,.038,.05),brass,"alloy")
	if kind=="repair":
		G.part(visual,Vector3(0,0,-.36),Vector3(.29,.28,.05),"fff2cb")
		for i in 2:G.part(visual,Vector3(0,0,-.394),Vector3(.20,.068,.02),"159276").rotation.z=i*PI*.5
		G.cyl(visual,Vector3(.24,.60,0),.18,.055,brass).rotation.z=PI*.5
		G.cyl(visual,Vector3(.272,.60,0),.146,.021,ink).rotation.z=PI*.5
		G.cyl(visual,Vector3(.293,.60,0),.09,.027,tone).rotation.z=PI*.5
		for j in 8:
			var angle=TAU*j/8.
			G.cyl(visual,Vector3(.291,.60+cos(angle)*.119,sin(angle)*.119),.013,.02,brass,.98,8).rotation.z=PI*.5
	if kind=="lobber":
		G.cyl(visual,Vector3(0,.71,0),.314,.035,tone)
		for s in [-1,1]:
			G.cyl(visual,Vector3(.091*s,.54,-.234),.086,.056,brass).rotation.x=PI*.5
			G.cyl(visual,Vector3(.091*s,.54,-.27),.066,.026,ink).rotation.x=PI*.5
			G.oval(visual,Vector3(.091*s,.54,-.288),Vector3(.079,.08,.028),"94ebfa")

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
	mb.no_depth_test=false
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
	bar_fill_mat.no_depth_test=false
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
	tactics.interrupt()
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
	tactics.interrupt()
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
	if is_queued_for_deletion():return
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
		bar_root.global_transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*1.09)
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
	if frost>0. or stagger>0.03 or global_basis.y.y<.62:
		if tactics.state!=tactics.SEEK:tactics.interrupt()
		return
	if world.combat.arena_active and !world.combat.arena_started:return
	tactics.step(dt)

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
		match tactics.state:
			tactics.SWING:rot_x=-.87
			tactics.THROW:rot_x=2.55
			tactics.WIND_UP,tactics.RUSH:rot_x=1.42
			tactics.MEND:rot_x=1.16+sin(tactics.timer*15.)*.17
		boots[i].rotation.x=-sin(walk_phase)*sgn*.53*move_anim
		root.rotation.x=rot_x
		root.rotation.z=sgn*(.10+.34*swing)
	var bob:float=absf(sin(walk_phase))*.050*move_anim
	if tactics.state==tactics.WIND_UP:bob-=.115
	visual.position=Vector3(0.0,bob,-0.20*swing)
	var tilt=-.40 if tactics.state==tactics.RUSH else -.24*swing
	visual.rotation=Vector3(tilt,visual_yaw-global_rotation.y,sin(walk_phase)*.045*move_anim)+flinch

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
