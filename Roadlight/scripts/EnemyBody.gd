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
var breached=false
var hover_phase:float=0.0
var move_anim:float=0.0
var attack_anim:float=0.0
const ATTACK_TIME=0.36

var kit=preload("res://scripts/ConvoyRig.gd").new()
var flight=0.
var tactics=preload("res://scripts/EnemyTactics.gd").new()

func setup(w,kind="runner",side=1.):
	world=w
	hover_phase=float(get_instance_id()%83)*.077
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
	shape.height=1.16
	can_sleep=false
	var cs=CollisionShape3D.new()
	cs.shape=shape
	cs.position.y=.11
	add_child(cs)
	_build_bar()
	add_child(tactics)
	tactics.setup(self,kind,side)
	if tactics.vehicle:
		var chassis=CylinderShape3D.new()
		chassis.radius=1.04
		chassis.height=1.46
		cs.position=Vector3.ZERO
		cs.shape=chassis
		physics_material_override.friction=.19
		center_of_mass.y=-.42
	_build_visual()
	flash_mat=StandardMaterial3D.new()
	flash_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color=Color(1.0,.86,.62,.30)
	set_physics_process(true)

const BRASS="edb969"
const NICKEL="bdcdd2"
const DARK="253744"
const IVORY="ffebbc"
static var metals={}
static var fire_material:ShaderMaterial
var plume:Node3D
var jet_light:OmniLight3D
var nozzle_off=0.
var lift=1.
var grounded=false

# Shared brushed alloys with a broad horizon reflection, including in the dim arena.
func _metal(mesh,color,glow=false):
	var key=color+str(glow)
	if !metals.has(key):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(color)
		m.metallic=.76 if color in [BRASS,NICKEL,DARK] else .37
		m.roughness=.23 if color!=DARK else .34
		m.clearcoat_enabled=true
		m.clearcoat=.6
		m.clearcoat_roughness=.19
		m.rim_enabled=true
		m.rim=.38
		m.rim_tint=.55
		if glow:
			m.emission_enabled=true
			m.emission=Color(color)
			m.emission_energy_multiplier=2.4
		metals[key]=m
	mesh.material_override=metals[key]
	return mesh

func _disc(root,pos,r,h,color,ratio=1.,glow=false):
	return _metal(G.cyl(root,pos,r,h,color,ratio,32),color,glow)

func _orb(root,pos,size,color,glow=false):
	return _metal(G.oval(root,pos,size,color),color,glow)

func _dial(center,r,case_color):
	for layer in [[0.,1.,case_color],[.022,.86,DARK],[.038,.66,BRASS],[.048,.55,"153347"]]:
		var ring=_disc(visual,center+Vector3.FORWARD*layer[0],r*layer[1],.032,layer[2])
		ring.rotation.x=PI*.5
	_orb(visual,center+Vector3.FORWARD*.061,Vector3(r*.85,r*.85,.048),"65fff2",true)
	_orb(visual,center+Vector3(-r*.19,r*.17,-.081),Vector3.ONE*r*.21,"fffbe1",true)

func _build_visual():
	visual=G.group(self)
	var kind=tactics.kind
	if tactics.vehicle:
		kit.vehicle(self)
		for mi in visual.find_children("*","MeshInstance3D",true,false):flash_parts.append(mi)
		return
	var tone=tactics.TYPES[kind][4]
	var enamel={"runner":"147578","ram":"962f25","lobber":"364969","repair":"178779","scout":"68438b","burner":"9a3421","prism":"216084","chime":"6a3660"}[kind]
	# Streamlined boiler with chrome rub rails and riveted lower seam.
	_orb(visual,Vector3(0,-.035,0),Vector3(.745,.64,.695),enamel)
	_disc(visual,Vector3(0,.158,0),.317,.039,NICKEL,.93)
	_disc(visual,Vector3(0,-.205,0),.31,.082,DARK,1.13)
	_disc(visual,Vector3(0,-.166,0),.35,.017,BRASS)
	_disc(visual,Vector3(0,-.249,0),.306,.023,NICKEL)
	for i in 14:
		var a=TAU*i/14.
		_orb(visual,Vector3(.332*sin(a),-.206,.332*cos(a)),Vector3.ONE*.032,BRASS)
	# Telescoping neck, teardrop helmet, radio mast and optical assemblies.
	for i in 4:_disc(visual,Vector3.UP*(.226+i*.036),.155,.03,BRASS if i%2 else DARK)
	_orb(visual,Vector3(0,.495,0),Vector3(.525,.445,.484),IVORY)
	_orb(visual,Vector3(0,.571,.02),Vector3(.552,.325,.524),tone)
	_disc(visual,Vector3(0,.606,.015),.286,.032,BRASS,.94)
	_disc(visual,Vector3(0,.721,.018),.085,.04,DARK,.74)
	_disc(visual,Vector3(0,.81,.018),.015,.15,NICKEL,.57)
	_orb(visual,Vector3(0,.9,.018),Vector3.ONE*.083,"ff762d",true)
	G.part(visual,Vector3(0,.487,-.183),Vector3(.457,.222,.152),DARK,"steel",.065)
	if kind=="lobber":
		for s in [-1,1]:_dial(Vector3(.106*s,.49,-.249),.101,BRASS)
	else:
		_dial(Vector3(0,.49,-.252),.131,NICKEL)
		for s in [-1,1]:
			for j in 3:
				_disc(visual,Vector3(s*.174,.451+j*.037,-.262),.01,.054,BRASS).rotation.z=PI*.5
	for s in [-1,1]:
		for layer in [[.243,.105,DARK],[.27,.083,BRASS],[.29,.05,NICKEL]]:
			_disc(visual,Vector3(layer[0]*s,.5,0),layer[1],.034,layer[2]).rotation.z=PI*.5
		_orb(visual,Vector3(.351*s,.116,0),Vector3(.235,.234,.25),tone)
		_disc(visual,Vector3(.393*s,.116,0),.098,.15,NICKEL).rotation.z=PI*.5
		var arm=G.group(visual,Vector3(.406*s,.115,0))
		arm_roots.append(arm)
		_disc(arm,Vector3.DOWN*.155,.069,.304,DARK)
		for j in 4:_disc(arm,Vector3.DOWN*(.082+j*.048),.087,.026,BRASS if j==1 else NICKEL)
		_orb(arm,Vector3(0,-.394,-.046),Vector3(.21,.21,.22),DARK)
	# Rear reactor pack and heat sinks.
	G.part(visual,Vector3(0,-.012,.323),Vector3(.376,.405,.195),enamel,"enamel",.05)
	for j in 5:G.part(visual,Vector3(0,-.126+j*.059,.428),Vector3(.293,.024,.038),NICKEL,"alloy")
	if kind in ["runner","lobber"]:
		_disc(visual,Vector3(0,0,-.339),.149,.05,BRASS).rotation.x=PI*.5
		_disc(visual,Vector3(0,0,-.37),.13,.019,DARK).rotation.x=PI*.5
		# Crossed orbital tracks in relief on the reactor face.
		var track=TorusMesh.new()
		track.inner_radius=.102
		track.outer_radius=.115
		track.rings=32
		track.ring_segments=6
		for j in 3:
			var orbit=G.group(visual,Vector3(0,0,-.39))
			orbit.rotation.z=j*PI/3.
			_metal(G.shape(orbit,track,Vector3.ZERO,Vector3(1,1,.37),BRASS),BRASS).rotation.x=PI*.5
		_orb(visual,Vector3(0,0,-.4),Vector3.ONE*.056,"ff913d",true)
	_outfit()
	if kind in ["prism","chime"]:_resonator(kind)
	if kind in ["scout","burner"]:kit.flight_gear(self)
	# Ceramic thermal barrier, copper cooling fins and flared turbine bell.
	for band in [[-.275,.226,.043,1.18,DARK],[-.317,.183,.045,1.2,BRASS],
			[-.354,.159,.038,1.,NICKEL],[-.404,.213,.082,.73,DARK],
			[-.438,.225,.035,.95,BRASS],[-.461,.194,.018,1.,"ff802c"]]:
		_disc(visual,Vector3.UP*band[0],band[1],band[2],band[4],band[3],band[4]=="ff802c")
	for mi in visual.find_children("*","MeshInstance3D",true,false):
		flash_parts.append(mi)
	_make_exhaust()

func _make_exhaust():
	plume=G.group(visual,Vector3.DOWN*.47)
	plume.name="IonBurner"
	if !fire_material:
		var fx=Shader.new()
		fx.code="""shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled;
varying float travel;
void vertex(){
	float t=clamp((.275-VERTEX.y)/.55,0.,1.);
	travel=t;
	float a=UV.x*6.283185;
	float wave=sin(a*5.0+TIME*23.0-14.0*t)+0.5*sin(a*9.0-TIME*34.0);
	VERTEX.xz*=1.0+t*(0.21*wave+0.15*sin(t*23.0-TIME*11.0));
	VERTEX.x+=.03*t*t*sin(TIME*20.0+t*6.0);
	VERTEX.y-=t*t*0.073*wave;
}
void fragment(){
	float t=travel;
	float edge=abs(dot(NORMAL,VIEW));
	float plume=sin(UV.x*31.4159-TIME*18.0+t*11.0)*.085;
	plume+=sin(UV.x*56.5487+TIME*24.0-t*9.0)*.063;
	t+=.26*(1.0-edge);
	vec3 heat=mix(vec3(.09,.7,1.6),vec3(1.9,.66,.07),smoothstep(.19,.52,t+plume));
	vec3 tint=mix(heat,vec3(1.6,.042,.002),smoothstep(.45,.87,t+plume));
	ALBEDO=tint+vec3(1.05,1.0,.71)*smoothstep(.67,.99,edge)*(1.-smoothstep(.25,.7,t));
	EMISSION=tint*.66;
	ALPHA=(.65+.35*edge)*(1.-smoothstep(.53,1.07,t+plume));
}"""
		fire_material=ShaderMaterial.new()
		fire_material.shader=fx
	var flame=CylinderMesh.new()
	flame.top_radius=.162
	flame.bottom_radius=.026
	flame.height=.55
	flame.cap_top=false
	flame.cap_bottom=false
	flame.radial_segments=24
	flame.rings=16
	var fire=G.shape(plume,flame,Vector3.DOWN*.275,Vector3.ONE,IVORY)
	fire.material_override=fire_material
	fire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet_light=OmniLight3D.new()
	jet_light.light_color=Color("ff8839")
	jet_light.omni_range=1.13
	jet_light.position.y=-.23
	jet_light.light_energy=.62
	plume.add_child(jet_light)

func _outfit():
	var kind=tactics.kind
	var tone=tactics.TYPES[kind][4]
	var ink="263d4b"
	var brass="f6be73"
	for s in [-1,1]:
		var arm=arm_roots[0 if s<0 else 1]
		match kind:
			"runner":
				# Blade-like fins, leather gauntlets with three brass knuckles.
				G.part(visual,Vector3(.31*s,.43,.33),Vector3(.105,.79,.16),tone).rotation=Vector3(.5,0,-.38*s)
				G.part(visual,Vector3(.425*s,.728,.488),Vector3(.111,.065,.17),brass).rotation=Vector3(.5,0,-.38*s)
				_disc(arm,Vector3(0,-.34,-.05),.129,.195,"a64f32",.87)
				for x in [-1,0,1]:
					G.part(arm,Vector3(.06*x,-.43,-.155),Vector3(.05,.108,.065),brass,"alloy")
			"ram":
				var pad=G.group(visual,Vector3(.395*s,.205,0))
				pad.rotation.z=-s*.26
				G.part(pad,Vector3.ZERO,Vector3(.42,.29,.64),tone,"enamel",.095)
				G.part(pad,Vector3(0,.03,-.312),Vector3(.33,.15,.06),ink)
				for x in [-1,0,1]:
					G.part(pad,Vector3(.092*x,.03,-.349),Vector3(.052,.128,.026),brass).rotation.z=-.4
				_disc(arm,Vector3(0,-.37,-.055),.175,.28,ink,.85)
				_disc(arm,Vector3(0,-.485,-.055),.184,.072,brass)
			"lobber":
				var tube=G.group(visual,Vector3(s*.255,.32,.35))
				tube.rotation.x=-.46
				_disc(tube,Vector3.ZERO,.128,.77,ink)
				for y in [-.25,.21,.39]:_disc(tube,Vector3.UP*y,.151,.07,tone)
				_disc(tube,Vector3.UP*.431,.115,.016,"15222d")
				_disc(arm,Vector3(0,-.38,-.06),.133,.26,tone)
				for y in [-.46,-.31]:_disc(arm,Vector3(0,y,-.06),.139,.03,ink)
			"repair":
				_disc(visual,Vector3(s*.244,.08,.36),.117,.68,tone,.93)
				for y in [-.19,.35,.45]:_disc(visual,Vector3(s*.244,y,.36),.124 if y<.4 else .067,.07,ink)
				var claw=G.group(arm,Vector3(0,-.46,-.06))
				for j in [-1,1]:
					G.part(claw,Vector3(.076*j,-.07,0),Vector3(.06,.18,.074),brass,"alloy").rotation.z=j*.27
	if kind=="ram":
		G.part(visual,Vector3(0,-.015,-.344),Vector3(.57,.37,.19),ink,"alloy",.065)
		for i in 4:G.part(visual,Vector3(0,.092-.069*i,-.44),Vector3(.434,.038,.05),brass,"alloy")
	if kind=="repair":
		G.part(visual,Vector3(0,0,-.36),Vector3(.29,.28,.05),"fff2cb")
		for i in 2:G.part(visual,Vector3(0,0,-.394),Vector3(.20,.068,.02),"159276").rotation.z=i*PI*.5
		_disc(visual,Vector3(.24,.60,0),.18,.055,brass).rotation.z=PI*.5
		_disc(visual,Vector3(.272,.60,0),.146,.021,ink).rotation.z=PI*.5
		_disc(visual,Vector3(.293,.60,0),.09,.027,tone).rotation.z=PI*.5
		for j in 8:
			var angle=TAU*j/8.
			_disc(visual,Vector3(.291,.60+cos(angle)*.119,sin(angle)*.119),.013,.02,brass,.98).rotation.z=PI*.5
	if kind=="lobber":
		_disc(visual,Vector3(0,.61,0),.32,.035,tone)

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
	if plume:plume.hide()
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
	# Ground-relative hover spring. No invisible legs or midair support over drops.
	grounded=false
	lift=0.
	if !tactics.vehicle and flight<=0. and frost<=0. and nozzle_off<=0. and state.transform.basis.y.y>.48:
		var at=state.transform.origin
		var ray=PhysicsRayQueryParameters3D.create(at,at+Vector3.DOWN*1.85,1|2|32)
		var ground=state.get_space_state().intersect_ray(ray)
		if ground and ground.normal.y>.5:
			grounded=true
			var altitude=at.y-ground.position.y
			var goal=1.01+.052*sin(hover_phase)
			var accel=clampf(-state.total_gravity.y+(goal-altitude)*91.-state.linear_velocity.y*13.,0.,34.)
			lift=accel/9.8
			state.apply_central_force(Vector3.UP*mass*accel)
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
	if tactics.memory<=0.:
		var bearing=Vector3(hit_dir.x,0,hit_dir.z).normalized()
		tactics.radar.receive(global_position-bearing*4.)
	tactics.interrupt()
	hp=maxf(0.0,hp-damage)
	if !breached and hp<=max_hp*.48 and hp>0.:
		breached=true
		var index=0 if visual.to_local(hit_pos).x<0. else 1
		var pieces=kit.wheels if tactics.vehicle else arm_roots
		if tactics.vehicle:index*=pieces.size()/2
		var chunk=pieces[index]
		preload("res://scripts/FieldEffects.gd").detach(world.combat,chunk,visual.global_basis.x*(-2. if index==0 else 2.)+hit_dir)
		move_speed_max*=.8
	var rel:Vector3=hit_pos-global_position
	pending_impulses.append([impulse,rel])
	sleeping=false
	guard_time=.15
	attack_anim=0.
	attack_cd=maxf(attack_cd,.44)
	var torque=rel.cross(impulse)
	flinch_rate+=(global_basis.inverse()*torque*.64).limit_length(11.)
	if !tactics.vehicle and to_local(hit_pos).y<-.27:
		nozzle_off=.66
		if plume:plume.hide()
		stagger=maxf(stagger,.84)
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
	tactics.radar.disable()
	if plume:plume.hide()
	can_sleep=true
	death_timer=4.0
	if crown:crown.hide()
	set_deferred("collision_layer",0)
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
		bar_root.global_transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(1.36 if tactics.vehicle else 1.09))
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
	nozzle_off=maxf(nozzle_off-dt,0.)
	var hv0:=Vector2(linear_velocity.x,linear_velocity.z)
	var spd:=hv0.length()
	var moving:=spd>.18 and stagger<=.03
	move_anim=lerpf(move_anim,1.0 if moving else 0.0,1.0-exp(-dt*7.0))
	hover_phase+=dt*(3.25+spd*.32)
	if flight>0.:
		flight=maxf(0.,flight-dt)
		if flight<=0.:linear_damp=.45
	kit.update(self,dt)
	if tactics.vehicle:
		visual.rotation=Vector3(0,visual_yaw-global_rotation.y,0)+flinch*.22
	else:
		plume.visible=frost<=0. and nozzle_off<=0. and (grounded or freeze)
		var power=clampf(.76+.21*lift+.13*move_anim+.08*sin(hover_phase*9.),.6,1.37)
		if tactics.state==tactics.RUSH:power*=1.35
		plume.scale.y=power
		jet_light.light_energy=.59*power
		_animate_visual()
	if flight>0.:return
	if frost>0. or stagger>0.03 or global_basis.y.y<.62:
		tactics.radar.disable()
		if tactics.state!=tactics.SEEK:tactics.interrupt()
		return
	if world.combat.arena_active and !world.combat.arena_started:return
	tactics.step(dt)

func _animate_visual():
	if crown:
		var charging=tactics.state in [tactics.SNIPE,tactics.PULSE]
		crown.rotation.z+=get_physics_process_delta_time()*(1.12 if !charging else 5.+8.*(1.-tactics.timer/tactics.total))
	var swing:float=0.0
	if attack_anim>0.0:
		var ph=clampf(1.0-attack_anim/ATTACK_TIME,0.0,1.0)
		swing=sin(ph*PI)
	for i in arm_roots.size():
		var root=arm_roots[i] as Node3D
		if root==null:continue
		var sgn=-1.0 if i==0 else 1.0
		var rot_x:float=.16-.36*move_anim+.076*sin(hover_phase+sgn)
		if attack_anim>0.0:
			rot_x=1.55*swing+.16*(1.0-swing)
		elif stagger>0.03:
			rot_x=sin(hover_phase*1.6+float(i)*2.1)*.85
		match tactics.state:
			tactics.SWING:rot_x=-.87
			tactics.SNIPE:rot_x=1.47
			tactics.PULSE:rot_x=1.12+.18*sin(tactics.timer*19.)
			tactics.THROW:rot_x=2.55
			tactics.WIND_UP,tactics.RUSH:rot_x=1.42
			tactics.MEND:rot_x=1.16+sin(tactics.timer*15.)*.17
		root.rotation.x=rot_x
		root.rotation.z=sgn*(.10+.34*swing)
	var bob:float=0.
	if tactics.state==tactics.WIND_UP:bob-=.115
	visual.position=Vector3(0.0,bob,-0.20*swing)
	var tilt=-.40 if tactics.state==tactics.RUSH else -.24*swing-.15*move_anim
	visual.rotation=Vector3(tilt,visual_yaw-global_rotation.y,sin(hover_phase)*.047)+flinch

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

var crown:Node3D
func _resonator(kind):
	var sniper=kind=="prism"
	var accent=tactics.TYPES[kind][4]
	crown=G.group(visual,Vector3(0,.49,-.354) if sniper else Vector3(0,.36,.35))
	var radius=.18 if sniper else .57
	var rim=TorusMesh.new()
	rim.inner_radius=radius-.022
	rim.outer_radius=radius+.022
	_metal(G.shape(crown,rim,Vector3.ZERO,Vector3.ONE,BRASS),BRASS).rotation.x=PI*.5
	for j in 12:
		var fin=G.group(crown)
		fin.rotation.z=j*TAU/12.
		_disc(fin,Vector3.UP*radius,.018 if sniper else .04,.08 if sniper else .16,DARK)
		_disc(fin,Vector3.UP*(radius+(.04 if sniper else .08)),.019 if sniper else .045,.022,accent,1.,true)
	for s in [-1,1]:
		var arm=arm_roots[0 if s<0 else 1]
		var tool=G.group(arm,Vector3(0,-.37,-.05))
		if !sniper:
			_disc(tool,Vector3.DOWN*.06,.19,.23,BRASS,.64)
			_disc(tool,Vector3.DOWN*.17,.202,.034,DARK)
			_disc(tool,Vector3.DOWN*.195,.181,.023,accent,1.,true)
			_orb(tool,Vector3.DOWN*.216,Vector3.ONE*.125,NICKEL)
		else:
			_disc(tool,Vector3.ZERO,.117,.57,DARK,.76)
			for j in 7:_disc(tool,Vector3.DOWN*(j*.04),.118,.017,BRASS if j%2 else accent,1.,j%2==0)
			_disc(tool,Vector3.DOWN*.296,.091,.03,accent,1.,true)
			var wing=G.group(visual,Vector3(s*.29,.315,.24))
			wing.rotation.z=-s*.47
			for j in 3:
				var x=j*s*.09
				G.part(wing,Vector3(x,.14,0),Vector3(.073,.78-j*.14,.13),DARK,"alloy",.035)
				G.part(wing,Vector3(x,.14,-.07),Vector3(.018,.63-j*.14,.022),accent)
