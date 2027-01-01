extends RigidBody3D
## Physics-driven scrap puppet enemy. All knockback / tumbling comes from real RigidBody3D
## impulses & torque; an upright spring keeps it standing until a strong hit staggers it.
const G=preload("res://scripts/Geo.gd")
const LAYER_ENEMY=64
var world
var max_hp=90.0
var hp=90.0
var last_ink=-1
var scorch=0.
var acid=0.
var beacon=0.
var arc_cd=0.
var burn_tick=0.
var wound=Vector3.ZERO
var armor_cd=0.
var antenna_ok=true
var mast:Node3D
var blind=0.
var bent=0.
var lost_barrel=false
var crash_cd=0.
var wall_damage=0.
var dead=false
var invincible=false
var network_ghost=false
var ghost_target_pos=Vector3.ZERO
var ghost_target_yaw=0.0
var ghost_hp_ratio=1.0
var ghost_frost=0.0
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
var tyrant_coat:Array=[]
var tyrant_coat_base:Array=[]
var tyrant_core:Node3D
var tyrant_eyes:Array=[]
var tyrant_light:OmniLight3D
const TYRANT_STAGGER_NEED:=200.0
const TYRANT_DOWN_TIME:=2.4
const TYRANT_STAGGER_GRACE:=0.75
var tyrant_stagger:=0.0
var tyrant_down_t:=0.0
var tyrant_down_total:=2.4
var tyrant_stagger_idle:=0.0
var tyrant_stagger_grace:=0.0
var ghost_stagger_ratio:=0.0
var tyrant_light_back:OmniLight3D
var tyrant_halo:MeshInstance3D
var tyrant_halo_mat:ShaderMaterial
var tyrant_core_mat:StandardMaterial3D
var tyrant_eye_mat:StandardMaterial3D
var tyrant_eye_base:Array=[]
static var tyrant_mats={}
static var tyrant_glow_mats={}
var breached=false
var hull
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
	collision_mask=1|2|4|32|64
	max_contacts_reported=4
	continuous_cd=true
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
	elif tactics.kind=="tyrant":
		shape.radius=.6
		shape.height=2.1
		cs.position.y=.32
		cs.scale=Vector3(1.0,1.0,1.0)
		center_of_mass.y=-.25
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
func _alloy(color,glow=false):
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
	return metals[key]

func _metal(mesh,color,glow=false):
	mesh.material_override=_alloy(color,glow)
	return mesh

func _disc(root,pos,r,h,color,ratio=1.,glow=false):
	return _metal(G.cyl(root,pos,r,h,color,ratio,32),color,glow)

func _orb(root,pos,size,color,glow=false):
	return _metal(G.oval(root,pos,size,color),color,glow)

# Heavier PBR gunmetal / brass used by the tyrant: strong metalness, clearcoat
# and grazing rim so street lamps and its own furnace light rake across the plates.
func _tyr_mat(color:String,metal:=.92,rough:=.24,rim:=.62)->StandardMaterial3D:
	var key=color+"|"+str(metal)+"|"+str(rough)+"|"+str(rim)
	if !tyrant_mats.has(key):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(color)
		# keep it clearly metallic while still catching direct lamps at night
		m.metallic=clampf(metal*.66,0.0,.74)
		m.metallic_specular=.82
		m.roughness=clampf(rough+.035,.0,.55)
		m.clearcoat_enabled=true
		m.clearcoat=.76
		m.clearcoat_roughness=.11
		m.rim_enabled=true
		m.rim=maxf(rim,.98)
		m.rim_tint=.6
		tyrant_mats[key]=m
	return tyrant_mats[key]

func _tyr_glow_mat(color:String,energy:=2.6,shaded:=false)->StandardMaterial3D:
	var key=color+"|"+str(energy)+"|"+str(shaded)
	if !tyrant_glow_mats.has(key):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(color)
		m.emission_enabled=true
		m.emission=Color(color)
		m.emission_energy_multiplier=energy
		if shaded:
			m.metallic=.35
			m.roughness=.22
			m.clearcoat_enabled=true
			m.clearcoat=.5
		else:
			m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		tyrant_glow_mats[key]=m
	return tyrant_glow_mats[key]

func _tp(root,pos,size,color,radius:=.045,metal:=.92,rough:=.24,rim:=.62):
	var n=G.part(root,pos,size,color,"enamel",radius)
	n.material_override=_tyr_mat(color,metal,rough,rim)
	return n

func _to(root,pos,size,color,metal:=.94,rough:=.22):
	var n=G.oval(root,pos,size,color)
	n.material_override=_tyr_mat(color,metal,rough,.68)
	return n

func _tcyl(root,pos,r,h,color,ratio:=1.,metal:=.94,rough:=.22,rim:=.62):
	var n=G.cyl(root,pos,r,h,color,ratio,24)
	n.material_override=_tyr_mat(color,metal,rough,rim)
	return n

func _temit(root,pos,r,h,color,energy:=3.0):
	var n=G.cyl(root,pos,r,h,color,1.,24)
	n.material_override=_tyr_glow_mat(color,energy,false)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _tglowbox(root,pos,size,color,energy:=1.8):
	var n=G.box(root,pos,size,color)
	n.material_override=_tyr_glow_mat(color,energy,false)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _tyr_chain(root,from:Vector3,to:Vector3,count:int,color:="b28e56"):
	for i in count:
		var t=float(i)/maxf(1.0,float(count-1))
		var link=MeshInstance3D.new()
		var tm=TorusMesh.new()
		tm.inner_radius=.026
		tm.outer_radius=.047
		tm.rings=18
		tm.ring_segments=6
		link.mesh=tm
		link.material_override=_tyr_mat(color,.96,.2,.72)
		root.add_child(link)
		link.position=from.lerp(to,t)
		link.rotation=Vector3(PI*.5,.25*i,.62*i)

func _dial(center,r,case_color):
	for layer in [[0.,1.,case_color],[.022,.86,DARK],[.038,.66,BRASS],[.048,.55,"153347"]]:
		var ring=_disc(visual,center+Vector3.FORWARD*layer[0],r*layer[1],.032,layer[2])
		ring.rotation.x=PI*.5
	tactics.radar.eye(visual,center+Vector3.FORWARD*.063,r*.95,.049,"65fff2")

func _build_visual():
	visual=G.group(self)
	var kind=tactics.kind
	if kind in ["prism","chime","scout"]:
		hull=preload("res://scripts/SpecialistHull.gd").new()
		hull.setup(self)
		return
	if tactics.vehicle:
		kit.vehicle(self)
		for mi in visual.find_children("*","MeshInstance3D",true,false):flash_parts.append(mi)
		return
	var tone=tactics.TYPES[kind][4]
	if kind=="tyrant":tone="5c2620"
	var enamel={"runner":"147578","ram":"962f25","lobber":"364969","repair":"178779","burner":"9a3421","tyrant":"24272c"}[kind]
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
	mast=G.group(visual,Vector3(0,.738,.018))
	_disc(mast,Vector3.UP*.072,.015,.15,NICKEL,.57)
	for i in 4:_disc(mast,Vector3.UP*(.009+i*.011),.023,.006,BRASS)
	_disc(mast,Vector3.UP*.131,.025,.018,DARK)
	_orb(mast,Vector3.UP*.162,Vector3.ONE*.083,"ff762d",true)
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
	if kind=="burner":kit.flight_gear(self)
	# Ceramic thermal barrier, copper cooling fins and flared turbine bell.
	for band in [[-.275,.226,.043,1.18,DARK],[-.317,.183,.045,1.2,BRASS],
			[-.354,.159,.038,1.,NICKEL],[-.404,.213,.082,.73,DARK],
			[-.438,.225,.035,.95,BRASS],[-.461,.194,.018,1.,"ff802c"]]:
		_disc(visual,Vector3.UP*band[0],band[1],band[2],band[4],band[3],band[4]=="ff802c")
	for mi in visual.find_children("*","MeshInstance3D",true,false):
		flash_parts.append(mi)
	_make_exhaust()
	if kind=="tyrant":
		# no rocket flame on the walker; furnace core and coat carry the silhouette
		if plume!=null:plume.hide()
		if jet_light!=null:jet_light.visible=false

func _make_exhaust(centered=true):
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
	if centered:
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
	if kind=="tyrant":tone="4a1d19"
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
			"ram","tyrant":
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
	if kind in ["ram","tyrant"]:
		G.part(visual,Vector3(0,-.015,-.344),Vector3(.57,.37,.19),ink,"alloy",.065)
		for i in 4:G.part(visual,Vector3(0,.092-.069*i,-.44),Vector3(.434,.038,.05),brass,"alloy")
	if kind=="tyrant":
		# Hulking furnace-masked stalker: layered gunmetal cuirass, brass trim,
		# chained pauldrons, spiked crown horns, glowing furnace cage, towering
		# silhouette and ember lights that pulse with its gait.
		var steel="4d5a68"
		var steel_hi="8796a6"
		var steel_dark="2e3741"
		var brass_t="edc478"
		# cowl, layered helmet and crown horns
		_tp(visual,Vector3(0,.54,.015),Vector3(.62,.41,.60),"2f3944",.15,.93,.24,.62)
		_tp(visual,Vector3(0,.71,.07),Vector3(.55,.085,.48),"521f22",.035,.28,.55,.35)
		_tp(visual,Vector3(0,.635,-.275),Vector3(.5,.07,.1),steel_hi,.025,.96,.2,.72)
		_tp(visual,Vector3(0,.505,-.255),Vector3(.47,.235,.16),"414d59",.055,.95,.22,.68)
		for si in [-1,1]:
			_tp(visual,Vector3(.155*si,.44,-.318),Vector3(.17,.06,.045),steel_dark,.025,.95,.24,.55).rotation.z=.22*si
			_tcyl(visual,Vector3(.135*si,.405,-.325),.027,.105,brass_t,.3,.96,.2,.72).rotation.x=.2
			_tcyl(visual,Vector3(.135*si,.405,-.325),.027,.105,brass_t,.3,.96,.2,.72)
			var horn=Node3D.new()
			visual.add_child(horn)
			horn.position=Vector3(.235*si,.675,.035)
			horn.rotation.z=-.48*si
			_tcyl(horn,Vector3(0,.16,0),.062,.34,"414d59",.5,.95,.21,.72)
			var horn2=Node3D.new()
			horn.add_child(horn2)
			horn2.position=Vector3(.035*si,.315,.02)
			horn2.rotation.z=-.34*si
			_tcyl(horn2,Vector3(0,.10,0),.036,.24,brass_t,.25,.96,.19,.75)
		_tcyl(visual,Vector3(0,.80,.035),.05,.2,brass_t,.22,.96,.19,.75)
		for i in 3:
			_tglowbox(visual,Vector3(0,.49-.045*i,-.342),Vector3(.18-.03*i,.012,.018),"ff5a2a",1.15)
		_tglowbox(visual,Vector3(0,.635,-.327),Vector3(.05,.05,.018),"ff8a45",1.8).rotation.z=PI*.25
		for si in [-1,1]:
			_tglowbox(visual,Vector3(.195*si,.565,-.33),Vector3(.016,.13,.016),"ff5a2a",1.2).rotation.z=-.25*si
		for si in [-1,1]:
			var eye=_orb(visual,Vector3(.112*si,.555,-.33),Vector3(.108,.058,.05),"ff2a1a",true)
			# brighter custom eye material with cold metal socket rim
			tyrant_eye_mat=StandardMaterial3D.new()
			tyrant_eye_mat.albedo_color=Color("ff3a24")
			tyrant_eye_mat.metallic=.25
			tyrant_eye_mat.roughness=.16
			tyrant_eye_mat.clearcoat_enabled=true
			tyrant_eye_mat.clearcoat=.65
			tyrant_eye_mat.emission_enabled=true
			tyrant_eye_mat.emission=Color("ff2a18")
			tyrant_eye_mat.emission_energy_multiplier=3.0
			eye.material_override=tyrant_eye_mat
			eye.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tyrant_eyes.append(eye)
			tyrant_eye_base.append(Vector3(.108,.058,.05))
			_tp(visual,Vector3(.178*si,.565,-.305),Vector3(.1,.022,.05),steel_hi,.014,.96,.18,.75).rotation.z=-.22*si
			_tp(visual,Vector3(.105*si,.605,-.30),Vector3(.17,.03,.055),steel_hi,.018,.96,.18,.72).rotation.z=-.18*si
		# layered pauldrons, spikes, rivets, vents and hanging chains
		for si in [-1,1]:
			_tp(visual,Vector3(.48*si,.255,.0),Vector3(.255,.47,.58),steel,.075,.94,.22,.64)
			_tp(visual,Vector3(.555*si,.385,.02),Vector3(.185,.22,.5),steel_hi,.055,.96,.19,.76).rotation.z=-.14*si
			_tp(visual,Vector3(.625*si,.315,.02),Vector3(.05,.075,.49),brass_t,.022,.96,.18,.74).rotation.z=-.12*si
			for k in 3:
				var sp=G.cyl(visual,Vector3((.49+.108*k)*si,.52+.052*k,.155-.17*k),.048,.25+.035*k,"47535f",.2,14)
				sp.material_override=_tyr_mat("47535f",.96,.19,.75)
				sp.rotation.z=-(.5+.13*k)*si
				sp.rotation.x=.08
				var spt=_tcyl(visual,Vector3((.49+.108*k)*si,.52+.052*k,.155-.17*k),.028,.08,brass_t,.1,.96,.17,.78)
				spt.rotation.z=-(.5+.13*k)*si
			for rv in 4:
				_to(visual,Vector3((.655+.0)*si,.16+rv*.085,.205-.135*(rv%2)),Vector3(.026,.026,.026),brass_t)
			for vi in 2:
				_tglowbox(visual,Vector3((.60)*si,.25+.055*vi,.23),Vector3(.025,.018,.15),"ff5a2a",1.5)
			_orb(visual,Vector3(.585*si,.30,-.205),Vector3.ONE*.06,"ff3a24",true)
		_tyr_chain(visual,Vector3(.57,.27,-.25),Vector3(.62,.015,-.30),5,brass_t)
		_tyr_chain(visual,Vector3(-.57,.25,-.22),Vector3(-.60,.035,-.27),4,brass_t)
		# layered cuirass and shoulder collar
		_tp(visual,Vector3(0,.28,-.25),Vector3(.54,.46,.145),steel,.07,.94,.22,.64)
		_tp(visual,Vector3(0,.435,-.285),Vector3(.47,.115,.145),steel_hi,.04,.95,.2,.72)
		for si in [-1,1]:
			_tp(visual,Vector3(.245*si,.255,-.25),Vector3(.195,.37,.14),"3e4a56",.05,.93,.24,.6).rotation.z=-.1*si
			_tp(visual,Vector3(.275*si,.24,-.33),Vector3(.03,.3,.045),brass_t,.016,.95,.2,.72).rotation.z=-.1*si
		# furnace chest cage: brass ring, nested glowing furnace, white-hot core and crossbars
		var core=Node3D.new()
		visual.add_child(core)
		core.position=Vector3(0,.185,-.40)
		var ring_o=_tcyl(core,Vector3(0,0,-.015),.172,.075,brass_t,1.,.96,.19,.75)
		ring_o.rotation.x=PI*.5
		var ring_i=_tcyl(core,Vector3(0,0,-.058),.14,.045,"20262d",1.,.95,.23,.6)
		ring_i.rotation.x=PI*.5
		tyrant_core_mat=_tyr_glow_mat("ff5a26",2.7,true)
		var furnace=_tcyl(core,Vector3(0,0,-.08),.108,.025,"ff5a26",1.,.2,.2,.2)
		furnace.material_override=tyrant_core_mat
		furnace.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_temit(core,Vector3(0,0,-.096),.05,.016,"ffd28c",4.0).rotation.x=PI*.5
		for bi in 3:
			var bar=Node3D.new()
			core.add_child(bar)
			bar.position=Vector3(0,0,-.112)
			bar.rotation.z=float(bi)*PI/3.
			_tp(bar,Vector3(0,0,0),Vector3(.235,.022,.02),"a58451",.01,.95,.22,.62)
		for ri in 8:
			var ang=TAU*float(ri)/8.0
			_to(core,Vector3(cos(ang)*.155,sin(ang)*.155,-.048),Vector3(.023,.023,.023),brass_t)
		tyrant_core=core
		# abdominal furnace vents
		for vi in 2:
			_tglowbox(visual,Vector3(0,.02-.045*vi,-.335),Vector3(.14-.025*vi,.012,.02),"ff6a2e",1.25)
		for si in [-1,1]:
			for vi in 2:
				_tglowbox(visual,Vector3(.255*si,.09-.06*vi,-.31),Vector3(.045,.012,.026),"ff5a2a",1.0)
		# diagonal chest chains
		_tyr_chain(visual,Vector3(.36,.40,-.315),Vector3(-.12,.05,-.34),6,brass_t)
		_tyr_chain(visual,Vector3(-.36,.39,-.30),Vector3(.17,.02,-.335),5,"b9bec5")
		# rear reactor block with glowing exhaust stacks
		_tp(visual,Vector3(0,.17,.35),Vector3(.43,.5,.23),"2d3742",.065,.93,.24,.58)
		for si in [-1,0,1]:
			var stack=_tcyl(visual,Vector3(.145*si,.54,.37),.052,.37,"3e4a56",.82,.95,.21,.68)
			stack.position.x=.145*si
			_tcyl(visual,Vector3(.145*si,.725,.37),.064,.05,brass_t,1.,.96,.19,.72)
			_temit(visual,Vector3(.145*si,.752,.37),.034,.012,"ff8a3a",3.0)
		for vi in 2:
			_tglowbox(visual,Vector3(0,.22-.13*vi,.478),Vector3(.17,.016,.02),"ff5a2a",1.1)
		# waist, plate tassets, belt and hanging chains
		for si in [-1,1]:
			_tp(visual,Vector3(.27*si,-.055,-.07),Vector3(.205,.3,.34),"36414c",.05,.93,.25,.58).rotation.z=-.13*si
			_tglowbox(visual,Vector3(.34*si,-.07,-.245),Vector3(.02,.13,.018),"ff6a2e",1.15).rotation.z=-.13*si
			_tp(visual,Vector3(.315*si,-.095,-.15),Vector3(.035,.2,.08),brass_t,.018,.95,.2,.7).rotation.z=-.13*si
			_tyr_chain(visual,Vector3(.33*si,-.16,-.22),Vector3(.36*si,-.4,-.28),4,"9a835d")
		_tp(visual,Vector3(0,-.16,-.275),Vector3(.4,.115,.17),"3c4853",.045,.94,.22,.64)
		var buckle=_tcyl(visual,Vector3(0,-.16,-.375),.088,.045,brass_t,1.,.96,.18,.76)
		buckle.rotation.x=PI*.5
		var bgem=_temit(visual,Vector3(0,-.16,-.402),.042,.018,"ff6a30",2.3)
		bgem.rotation.x=PI*.5
		# tattered crimson coat tails with brass clasps and weighted torn tips
		var angles=[-1.24,-.84,-.44,0.0,.44,.84,1.24]
		for idx in angles.size():
			var ang:float=angles[idx]
			var tail=Node3D.new()
			visual.add_child(tail)
			tail.position=Vector3(sin(ang)*.255,-.18,.16+cos(ang)*.14)
			tail.rotation.y=ang*.72
			tail.rotation.x=.13+absf(ang)*.08
			var tlen=.58+.14*(1.0-absf(ang))
			G.part(tail,Vector3(0,-tlen*.5,0),Vector3(.215-.026*absf(ang),tlen,.045),"5e2226","hide",.035)
			G.part(tail,Vector3(0,-tlen*.5,-.024),Vector3(.13-.018*absf(ang),tlen*.88,.02),"3c1519","hide",.028)
			var torn=G.part(tail,Vector3(.03*(1 if idx%2==0 else -1),-tlen-.048,0),Vector3(.11,.125,.036),"3c1519","hide",.026)
			torn.rotation.z=.27*(1 if idx%2==0 else -1)
			_tp(tail,Vector3(0,-.058,-.012),Vector3(.17,.052,.06),brass_t,.012,.95,.2,.72)
			_tp(tail,Vector3(.025*(1 if idx%2==0 else -1),-tlen-.085,-.012),Vector3(.05,.055,.04),"2a3038",.01,.94,.24,.6)
			tyrant_coat.append(tail)
			tyrant_coat_base.append(tail.rotation.x)
		# oversized claw gauntlets riding the existing arm roots
		for ai in arm_roots.size():
			var arm=arm_roots[ai] as Node3D
			if arm==null:continue
			var sgn=1.0 if ai==1 else -1.0
			if sgn>0:arm.scale=Vector3(1.12,1.08,1.12)
			_tp(arm,Vector3(0,-.22,0),Vector3(.31,.41,.33),steel_dark,.07,.95,.22,.62)
			_tp(arm,Vector3(0,-.395,0),Vector3(.35,.165,.37),"3e4a56",.055,.95,.2,.7)
			_tp(arm,Vector3(0,-.335,0),Vector3(.34,.052,.36),brass_t,.018,.96,.18,.74)
			for pi in [-1,1]:
				_tcyl(arm,Vector3(.165*pi,-.27,.09),.022,.2,"c9a36a",.7,.95,.2,.7)
			_tglowbox(arm,Vector3(0,-.415,-.195),Vector3(.032,.14,.018),"ff5a2a",1.1)
			if sgn>0:
				_tp(arm,Vector3(.035,-.29,0),Vector3(.37,.38,.39),"252d35",.072,.96,.22,.72)
				_tglowbox(arm,Vector3(.16,-.44,-.15),Vector3(.075,.014,.022),"ff5a2a",1.4)
			else:
				_to(arm,Vector3(-.085,-.31,-.04),Vector3(.3,.32,.075),"2d353f",.92,.25)
				for ki in 3:_to(arm,Vector3(-.18+.06*ki,-.44,-.12),Vector3(.055,.055,.055),brass_t)
			var claw_count=4 if sgn>0 else 3
			for cl in claw_count:
				var spread=(float(cl)-(float(claw_count)-1.)*.5)
				var claw=G.part(arm,Vector3(spread*.092*(1.06 if sgn>0 else .95),-.565,-.022),Vector3(.068*(1.08 if sgn>0 else .96),.3 if sgn>0 else .265,.095),"aeb6bd","alloy",.032)
				claw.material_override=_tyr_mat("7a8794",.96,.17,.82)
				claw.rotation.x=-.2
				var tip=G.cyl(claw,Vector3(0,-.175,-.03),.025,.15,brass_t,.12,12)
				tip.material_override=_tyr_mat(brass_t,.97,.16,.82)
				tip.rotation.x=.32
				var ember=_tglowbox(claw,Vector3(0,-.03,-.052),Vector3(.014,.09,.01),"ff5a2a",1.15)
				ember.rotation.x=.05
		# ember lights: furnace front, rear reactor glow and additive furnace halo
		tyrant_light=OmniLight3D.new()
		tyrant_light.light_color=Color("ff6a36")
		tyrant_light.omni_range=4.9
		tyrant_light.light_energy=.52
		tyrant_light.position=Vector3(0,.19,-.64)
		tyrant_light.light_specular=2.2
		visual.add_child(tyrant_light)
		tyrant_light_back=OmniLight3D.new()
		tyrant_light_back.light_color=Color("ff3f22")
		tyrant_light_back.omni_range=3.4
		tyrant_light_back.light_energy=.36
		tyrant_light_back.position=Vector3(0,.36,.58)
		tyrant_light_back.light_specular=1.6
		visual.add_child(tyrant_light_back)
		var halo_mesh=QuadMesh.new()
		halo_mesh.size=Vector2(1.0,1.0)
		tyrant_halo=MeshInstance3D.new()
		tyrant_halo.mesh=halo_mesh
		var hs=Shader.new()
		hs.code="""shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0,0.28,0.10,1.0);
uniform float energy = 0.62;
void vertex(){
	float sx=length(MODEL_MATRIX[0].xyz);
	float sy=length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX=mat4(vec4(sx,0.,0.,0.),vec4(0.,sy,0.,0.),vec4(0.,0.,1.,0.),vec4(MODELVIEW_MATRIX[3].xyz,1.));
}
void fragment(){
	vec2 uv=UV*2.0-1.0;
	float d=length(uv);
	float a=pow(clamp(1.0-d,0.0,1.0),2.35);
	ALBEDO=tint.rgb*a*energy*2.4;
	ALPHA=clamp(a*1.25,0.0,1.0);
}
"""
		tyrant_halo_mat=ShaderMaterial.new()
		tyrant_halo_mat.shader=hs
		tyrant_halo_mat.set_shader_parameter("tint",Color(1.0,.32,.13,1.0))
		tyrant_halo_mat.set_shader_parameter("energy",.44)
		tyrant_halo.material_override=tyrant_halo_mat
		tyrant_halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tyrant_halo.position=Vector3(0,.185,-.525)
		visual.add_child(tyrant_halo)
		visual.scale=Vector3.ONE*1.84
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
	if invincible:return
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
	if invincible:return
	frost=0.
	if crystals:crystals.hide()
	stagger=maxf(stagger,.86)
	world.combat.impact_fx(global_position,35.,true,Vector3.UP,Color("68deff"))

func gum_up(at:Vector3):
	if invincible:return
	sticky=2.6
	if !is_instance_valid(gum):
		gum=G.group(visual)
		for i in 6:
			var phi=TAU*i/6.
			G.oval(gum,Vector3(cos(phi)*.064,sin(phi)*.057,0),Vector3(.094,.13,.105),"ffedc1")
	gum.position=visual.to_local(at)
	gum.show()

func _integrate_forces(state:PhysicsDirectBodyState3D):
	if invincible:pending_impulses.clear()
	if !pending_impulses.is_empty():
		for row in pending_impulses:
			state.apply_impulse(row[0],row[1])
		pending_impulses.clear()
	if dead:return
	if crash_cd<=0. and stagger>.12 and !invincible:
		for i in state.get_contact_count():
			var normal=state.transform.basis*state.get_contact_local_normal(i)
			if absf(normal.y)>.5:continue
			var speed=-normal.dot(state.linear_velocity-state.get_contact_collider_velocity_at_position(i))
			speed=maxf(speed,state.get_contact_impulse(i).length()/mass)
			if speed>4.:
				wall_damage=clampf((speed-3.)*4.,4.,28.)
				crash_cd=.7
				break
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
			if hull:accel*=hull.lift_factor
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

func tyrant_stagger_ratio()->float:
	if tactics==null or tactics.kind!="tyrant":return 0.0
	if tyrant_down_t>0.0:return 0.0
	return clampf(tyrant_stagger/TYRANT_STAGGER_NEED,0.0,1.0)

func add_tyrant_stagger(amount:float):
	if dead or tactics==null or tactics.kind!="tyrant":return
	if tyrant_down_t>0.0 or tyrant_stagger_grace>0.0:return
	if amount<=0.0:return
	tyrant_stagger_idle=0.0
	tyrant_stagger+=amount
	if tyrant_stagger<TYRANT_STAGGER_NEED:return
	tyrant_stagger=0.0
	tyrant_stagger_idle=0.0
	tyrant_down_t=TYRANT_DOWN_TIME
	tyrant_down_total=TYRANT_DOWN_TIME
	tactics.interrupt()
	attack_cd=maxf(attack_cd,.55)
	var fx=preload("res://scripts/FieldEffects.gd")
	if world!=null:fx.pulse(world,global_position+Vector3.UP*.35,3.0,"ffd27a")
	if world!=null and world.expedition!=null and world.expedition.has_method("_say"):
		world.expedition._say("暴君失衡倒地 · 输出窗口 %.1f 秒"%TYRANT_DOWN_TIME,"gold")

# Packed as side (0 intact, 1 left, 2 right) and radio. Late joiners
# reconstruct the visible damage without replaying gameplay impulses.
func damage_flags()->int:
	return (0 if !breached else (1 if bent<0. else 2)) | (0 if antenna_ok else 4)

func break_radio():
	if !antenna_ok:return
	antenna_ok=false
	if mast:
		mast.hide()
		if world and world.combat:world.combat.ink.surface.short_circuit(world,mast.global_position,Vector3.UP)

func break_side(right:bool,impact:Vector3):
	if breached:return
	breached=true
	bent=.18 if right else -.18
	lost_barrel=true
	var pieces=kit.wheels if tactics.vehicle else arm_roots
	var index=int(pieces.size()/2) if right else 0
	if index>=pieces.size():return
	var chunk=pieces[index]
	if !world or !world.combat or (network_ghost and world.camera.global_position.distance_squared_to(global_position)>1600.):
		chunk.hide()
		return
	var outward=visual.global_basis.x*(2. if right else -2.)
	preload("res://scripts/FieldEffects.gd").detach(world.combat,chunk,outward+impact,self,index)
	world.combat.ink.surface.short_circuit(world,chunk.global_position,-impact,true)
	world.combat.ink.audio.cue(world,"fault",chunk.global_position,.86,2,-3.)

func take_hit(hit_pos:Vector3, hit_dir:Vector3, impulse:Vector3, speed:float, damage:float, _proj_mass:float, headshot:bool) -> void:
	if dead:return
	if invincible:
		# 暴君追猎者：免疫伤害、击退与硬直（霸体），但持续受击会累积失衡值；
		# 打满失衡条后会被击倒一小段时间，为队伍创造输出窗口。
		flash_t=.09
		for mi in flash_parts:
			if is_instance_valid(mi):mi.material_overlay=flash_mat
		guard_time=.1
		if tactics!=null and tactics.kind=="tyrant":add_tyrant_stagger(clampf(damage,0.0,220.0))
		return
	var light_hit=_proj_mass<.06
	var interruptible=!light_hit or armor_cd<=0.
	if light_hit and interruptible:armor_cd=.58
	var local=visual.to_local(hit_pos)
	wound=local
	if headshot:
		blind=.78
		if hp-damage<=max_hp*.7:break_radio()
	if world and world.combat and (headshot or damage>=18.) and arc_cd<=0.:
		arc_cd=.22
		world.combat.ink.surface.short_circuit(world,hit_pos,-hit_dir)
	if tactics.memory<=0.:
		var bearing=Vector3(hit_dir.x,0,hit_dir.z).normalized()
		tactics.radar.receive(global_position-bearing*4.,false)
	if tactics.radar!=null:tactics.radar.share(tactics.last_seen,false)
	if interruptible:tactics.interrupt()
	hp=maxf(0.0,hp-damage)
	if !breached and hp<=max_hp*.48 and hp>0.:
		break_side(local.x>=0.,hit_dir)
		move_speed_max*=.8
		tactics.damage_mult*=.74
	var rel:Vector3=hit_pos-global_position
	pending_impulses.append([impulse,rel])
	sleeping=false
	guard_time=.15
	if interruptible:
		attack_anim=0.
		attack_cd=maxf(attack_cd,.20 if light_hit else .44)
	var torque=rel.cross(impulse)
	flinch_rate+=(global_basis.inverse()*torque*.64).limit_length(11.)
	if interruptible and !hull and !tactics.vehicle and to_local(hit_pos).y<-.27:
		nozzle_off=.66
		if plume:plume.hide()
		stagger=maxf(stagger,.84)
	last_hit_impulse=impulse.length()
	# real momentum drives stagger duration: heavier / faster hits disable upright spring longer
	var imp_v:float=impulse.length()/maxf(mass,1.0)
	if interruptible:stagger=maxf(stagger,(.13 if headshot else .075) if light_hit else clampf(.34+imp_v*.14+(0.22 if headshot else 0.0),.34,1.25))
	flash_t=.044 if light_hit else .11
	for mi in flash_parts:
		if is_instance_valid(mi):mi.material_overlay=flash_mat
	if hp<=0.0:
		_die()

func _die():
	dead=true
	tactics.radar.animate_eyes(0.)
	if hull:
		hull.update_ports()
		for jet in hull.jets:jet[1].hide()
	tactics.radar.disable()
	if plume:plume.hide()
	can_sleep=true
	death_timer=4.0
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
		if death_timer<.52:visual.scale=Vector3.ONE*maxf(.001,smoothstep(0.,.52,death_timer))
		if is_instance_valid(bar_root):bar_root.visible=false
		if death_timer<=0.0:queue_free()
		return
	armor_cd=maxf(0.,armor_cd-dt)
	crash_cd=maxf(0.,crash_cd-dt)
	blind=maxf(0.,blind-dt)
	beacon=maxf(0.,beacon-dt)
	scorch=maxf(0.,scorch-dt)
	acid=maxf(0.,acid-dt)
	burn_tick-=dt
	arc_cd-=dt
	var fire=0.
	if scorch>0. and burn_tick<=0.:
		burn_tick=.48
		fire=4.
	if fire+wall_damage>0.:
		hp=maxf(0.,hp-fire-wall_damage)
		wall_damage=0.
		if hp<=0.:
			_die()
			return
	if arc_cd<=0. and (breached or scorch>0. or acid>0. or beacon>0.) and world and world.combat:
		arc_cd=.18 if scorch>0. else .63+absf(sin(hover_phase))*.43
		if world.camera.global_position.distance_squared_to(global_position)<1600.:
			var studio=world.combat.ink.surface
			var at=visual.to_global(wound)
			if breached:studio.short_circuit(world,at,wound)
			if scorch>0. or acid>0.:studio.burst(at,Vector3.UP,Color("ff7543" if scorch>0. else "c9ff44"),7)
			if beacon>0.:preload("res://scripts/FieldEffects.gd").pulse(world,global_position,.86,"ff57af")
	stagger=maxf(0.0,stagger-dt)
	attack_cd=maxf(0.0,attack_cd-dt)
	attack_anim=maxf(0.0,attack_anim-dt)
	var a=exp(-dt*15.)
	var v=flinch_rate+15.*flinch
	flinch=(flinch+v*dt)*a
	flinch_rate=(flinch_rate-v*15.*dt)*a
	guard_time=maxf(guard_time-dt,0.)
	if tactics!=null and tactics.kind=="tyrant":
		if tyrant_down_t>0.0:
			tyrant_down_t=maxf(0.0,tyrant_down_t-dt)
			linear_velocity.x=move_toward(linear_velocity.x,0.0,dt*14.0)
			linear_velocity.z=move_toward(linear_velocity.z,0.0,dt*14.0)
			if tyrant_down_t<=0.0:
				tyrant_stagger_grace=TYRANT_STAGGER_GRACE
				tyrant_stagger=0.0
				attack_cd=maxf(attack_cd,.45)
				if world!=null and world.expedition!=null and world.expedition.has_method("_say"):
					world.expedition._say("暴君重新站起","alert")
		else:
			if tyrant_stagger_grace>0.0:
				tyrant_stagger_grace=maxf(0.0,tyrant_stagger_grace-dt)
			else:
				tyrant_stagger_idle+=dt
				if tyrant_stagger_idle>2.2:
					tyrant_stagger=maxf(0.0,tyrant_stagger-dt*26.0)
	frost=maxf(frost-dt,0.)
	if crystals and frost<=0.:crystals.hide()
	sticky=maxf(sticky-dt,0.)
	if gum and sticky<=0.:gum.hide()
	# health bar follows the body
	if is_instance_valid(bar_root):
		bar_root.global_transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(1.36 if tactics.vehicle else (2.14 if tactics.kind=="tyrant" else 1.09)))
		var ratio:=clampf(hp/max_hp,0.001,1.0)
		if guard_time<=0.:delayed_hp=move_toward(delayed_hp,ratio,dt*1.36)
		trail_bar.scale.x=delayed_hp
		bar_fill.scale.x=ratio
		if frost>0.:bar_fill_mat.albedo_color=Color("76e6ff")
		elif ratio>.5:bar_fill_mat.albedo_color=Color("ffbc52")
		elif ratio>.25:bar_fill_mat.albedo_color=Color("ff9a4d")
		else:bar_fill_mat.albedo_color=Color("ff6a4b")
		var cam=get_viewport().get_camera_3d()
		if invincible:
			bar_root.visible=cam!=null and global_position.distance_to(cam.global_position)<20.0
		elif cam:bar_root.visible=(global_position.distance_to(cam.global_position)<16.0) or hp<max_hp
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
		plume.visible=frost<=0. and nozzle_off<=0. and (grounded or freeze) and tactics.kind!="tyrant"
		var power=clampf(.76+.21*lift+.13*move_anim+.08*sin(hover_phase*9.),.6,1.37)
		if tactics.state==tactics.RUSH:power*=1.35
		plume.scale.y=power
		if jet_light!=null:jet_light.light_energy=0.0 if tactics.kind=="tyrant" else .59*power
		_animate_visual()
	if !tactics.vehicle:
		var local_speed=visual.global_basis.inverse()*linear_velocity
		visual.rotation.z+=bent-clampf(local_speed.x*.038,-.2,.2)
	tactics.radar.animate_eyes(dt)
	if flight>0.:return
	if frost>0. or stagger>0.03 or global_basis.y.y<.62:
		tactics.radar.disable()
		if tactics.state!=tactics.SEEK:tactics.interrupt()
		return
	if world.combat.arena_active and !world.combat.arena_started:return
	tactics.step(dt)

func _animate_visual():
	if hull:
		hull.animate(get_physics_process_delta_time())
		return
	var swing:float=0.0
	if attack_anim>0.0:
		var ph=clampf(1.0-attack_anim/ATTACK_TIME,0.0,1.0)
		swing=sin(ph*PI)
	var down_pose=0.0
	if tactics.kind=="tyrant" and tyrant_down_t>0.0:
		var into=clampf((tyrant_down_total-tyrant_down_t)*5.5,0.0,1.0)
		var out=clampf(tyrant_down_t/0.45,0.0,1.0)
		down_pose=minf(into,out)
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
		if down_pose>0.001:rot_x=lerpf(rot_x,.34+sin(hover_phase*2.2+float(i)*1.8)*.08,down_pose)
		root.rotation.x=lerp_angle(root.rotation.x,rot_x,1.-exp(-get_physics_process_delta_time()*19.))
		root.rotation.z=sgn*((.10+.34*swing)*(1.0-down_pose)+.30*down_pose)
	var bob:float=0.
	if tactics.state==tactics.WIND_UP:bob-=.115
	visual.position=Vector3(0.0,bob,-0.20*swing)
	var tilt=-.40 if tactics.state==tactics.RUSH else -.24*swing-.15*move_anim
	visual.rotation=Vector3(tilt,visual_yaw-global_rotation.y,sin(hover_phase)*.047)+flinch
	if tactics.kind=="tyrant":
		# heavy stalking gait, armoured coat sway, furnace/eye pulse and RUSH lunge
		var gait=hover_phase
		var chase=move_anim
		var rush=tactics.state==tactics.RUSH
		var base_pos=Vector3(sin(gait*1.12)*.036*chase,.09+sin(gait*1.86)*.056*chase-.028-.135*swing+(.06 if rush else 0.0),-.24*swing)
		var ttilt=-.44 if rush else (-.31*swing-.155*chase+(.05 if tactics.state==tactics.WIND_UP else 0.0))
		var base_rot=Vector3(ttilt,visual_yaw-global_rotation.y,sin(gait*1.86)*.078*chase+sin(gait)*.022)+flinch
		if down_pose>0.001:
			# knocked down: knees buckle forward, arms hang, furnace flickers low
			base_pos=base_pos.lerp(Vector3(.04,-.19,-.12),down_pose)
			base_rot=base_rot.lerp(Vector3(-.98,visual_yaw-global_rotation.y,.34),down_pose)
		visual.position=base_pos
		visual.rotation=base_rot
		var glow_k=1.0-.58*down_pose
		for ci in tyrant_coat.size():
			var tail=tyrant_coat[ci] as Node3D
			if tail==null:continue
			var base=float(tyrant_coat_base[ci])
			tail.rotation.x=base+.22*chase+.18*swing+(.14 if rush else 0.0)+sin(gait*1.86+float(ci)*.92)*.065*chase-.12*down_pose
			tail.rotation.z=sin(gait*1.56+float(ci)*1.14)*.038*chase
		if tyrant_core!=null:
			tyrant_core.scale=Vector3.ONE*((1.0+.085*sin(gait*2.75))*(1.0-.22*down_pose))
			tyrant_core.rotation.y=sin(gait*.72)*.09
		for ei in tyrant_eyes.size():
			var eye=tyrant_eyes[ei]
			if eye!=null:
				var base=Vector3(.078,.043,.036)
				if ei<tyrant_eye_base.size():base=tyrant_eye_base[ei]
				(eye as MeshInstance3D).scale=base*((1.0+.16*sin(gait*3.15+float(ei)*.7))*(1.0-.24*down_pose))
		if tyrant_light!=null:
			tyrant_light.light_energy=(.48+.14*sin(gait*2.75))*glow_k+.05*sin(gait*19.0)*down_pose
		if tyrant_light_back!=null:
			tyrant_light_back.light_energy=(.34+.10*sin(gait*2.75+1.4))*glow_k+.03*sin(gait*16.0)*down_pose
		if tyrant_halo_mat!=null:
			tyrant_halo_mat.set_shader_parameter("energy",(.43+.12*sin(gait*2.75))*glow_k+.06*sin(gait*17.0)*down_pose)
		if tyrant_core_mat!=null:
			tyrant_core_mat.emission_energy_multiplier=(2.35+.5*sin(gait*2.75))*glow_k+.25*sin(gait*18.0)*down_pose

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
