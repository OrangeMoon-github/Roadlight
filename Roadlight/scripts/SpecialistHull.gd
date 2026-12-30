extends RefCounted
const G=preload("res://scripts/Geo.gd")
const Form=preload("res://scripts/FormMesh.gd")
const INK="1a3348"
const COPPER="d47543"
const ICE="4bd7ff"
const ROSE="ff6b92"
var e
var rotor
var vane
var plates=[]
var phase=0.
var charge=0.
var spin=0.
var bank=0.
var pitch=0.
var core
var jets=[]
var pods=[]
# A hit on a duct cuts only that drive. Remaining motors throttle up to compensate.
var drives=[]
var lift_factor=1.
var list_angle=0.

func drive(node,side):
	node.set_meta("drive",drives.size())
	drives.append({"node":node,"side":side,"cut":0.,"power":1.})

func cut_drive(index):
	if index<0 or index>=drives.size():return
	drives[index].cut=.79
	e.stagger=maxf(e.stagger,.64)

func balance(dt):
	var net=0.
	var torque=0.
	for d in drives:
		d.cut=maxf(0.,d.cut-dt)
		var power=1.-smoothstep(0.,.29,d.cut) if d.node.is_visible_in_tree() else 0.
		d.power=power
		net+=power
		torque+=power*d.side
	lift_factor=clampf(net*1.09/drives.size(),0.,1.)
	list_angle=lerpf(list_angle,torque*.31,1.-exp(-dt*9.))

var yaw_last=0.
var turn=0.
var ports=[]
const MID="355466"
const BRONZE="b38254"
const ENAMEL="ece0bb"
const HOT="ff6239"
func material(color):
	return e._alloy(color)

func ring(root,at,r,t,color,vertical=false,lit=false):
	var torus=TorusMesh.new()
	torus.inner_radius=r-t
	torus.outer_radius=r+t
	torus.rings=48
	torus.ring_segments=10
	var rim=e._metal(G.shape(root,torus,at,Vector3.ONE,color),color,lit)
	if vertical:rim.rotation.x=PI*.5
	return rim

func setup(body):
	e=body
	e._make_exhaust(false)
	# Only the standard drones use a centre jet. The light follows the thrust budget.
	e.plume.position.y=-.27
	match e.tactics.kind:
		"prism":kite()
		"chime":bell()
		"scout":blimp()
	for mi in e.visual.find_children("*","MeshInstance3D",true,false):e.flash_parts.append(mi)

func port(node,center,radius):
	# Keep moving hit proxies out of the physical hover spring and the wreck copies.
	var hit=Area3D.new()
	hit.collision_layer=1<<22
	hit.collision_mask=0
	hit.monitoring=false
	hit.monitorable=false
	hit.set_meta("hull",e)
	hit.set_meta("part",node)
	e.add_child(hit)
	var shape=CollisionShape3D.new()
	shape.shape=SphereShape3D.new()
	shape.shape.radius=radius
	hit.add_child(shape)
	ports.append([hit,node,center])

func update_ports():
	for row in ports:
		if !row[1].is_visible_in_tree() or e.dead:
			row[0].collision_layer=0
		else:row[0].global_position=row[1].to_global(row[2])

static var optic:Shader
func lens(parent,at,r,tint):
	var p=G.group(parent,at)
	p.scale=Vector3.ONE*r
	var tube=G.group(p)
	tube.rotation.x=-PI*.5
	Form.lathe(tube,[[-.63,.66],[-.36,1.08],[-.23,1.14],[.05,1.09],[.18,1.01],[.22,.79]],material(INK))
	for d in [[-.22,1.11,.059,MID],[.09,1.02,.052,BRONZE],[.206,.825,.055,e.NICKEL],[.25,.65,.045,e.DARK]]:
		ring(tube,Vector3.UP*d[0],d[1],d[2],d[3])
	e._orb(p,Vector3.FORWARD*.17,Vector3(1.61,1.61,.56),"122432")
	if !optic:
		optic=Shader.new()
		optic.code="""
shader_type spatial;
render_mode unshaded;
uniform vec4 tint : source_color;
varying vec2 disk;
void vertex(){disk=VERTEX.xy*2.;}
void fragment(){
	float r=length(disk);
	float annulus=smoothstep(.36,.53,r)*(1.-smoothstep(.70,.92,r));
	float bezel=1.-smoothstep(.015,.06,abs(r-.93));
	float dot_light=1.-smoothstep(.05,.153,length(disk-vec2(-.28,.3)));
	ALBEDO=vec3(.016,.036,.053)+tint.rgb*(.14+annulus*1.46+bezel*.69)+vec3(dot_light);
}
"""
	var mat=ShaderMaterial.new()
	mat.shader=optic
	mat.set_shader_parameter("tint",Color(tint))
	e._orb(p,Vector3.FORWARD*.388,Vector3(1.13,1.13,.266),tint).material_override=mat
	e._orb(p,Vector3(-.341,.297,-.46),Vector3(.264,.171,.046),ENAMEL,true)
	for i in 6:
		var a=i*PI/3.
		e._disc(p,Vector3(.913*cos(a),.913*sin(a),-.18),.049,.09,e.NICKEL).rotation.x=PI*.5
	return p

func nozzle(parent,at,r,s,fore,paint):
	var socket=G.group(parent,at)
	socket.scale=Vector3.ONE*r
	e._orb(socket,Vector3.UP*.29,Vector3(2.27,1.84,2.24),e.DARK)
	var motor=G.group(socket)
	Form.lathe(motor,[[-1.31,.77],[-1.27,.92],[-1.05,.99],[-.83,.91],[-.72,1.01],[.14,1.19],[.51,1.03],[.74,.82],[.84,.2]],material(paint))
	for row in [[-.99,.95,.059,BRONZE],[-.79,.964,.038,e.NICKEL],[.27,1.146,.048,BRONZE],[-1.27,.851,.086,e.DARK]]:
		ring(motor,Vector3.UP*row[0],row[1],row[2],row[3])
	for j in 8:
		var fin=G.group(motor)
		fin.rotation.y=TAU*j/8.
		G.part(fin,Vector3(0,-.234,1.102),Vector3(.236,.676,.077),INK,"alloy",.036).rotation.x=.192
		G.part(fin,Vector3(0,-.234,1.149),Vector3(.085,.448,.046),BRONZE,"alloy").rotation.x=.192
	e._disc(motor,Vector3.DOWN*1.3,.79,.06,INK)
	ring(motor,Vector3.DOWN*1.336,.651,.046,ICE,false,true)
	var flame=CylinderMesh.new()
	flame.top_radius=.671
	flame.bottom_radius=.07
	flame.height=.55
	flame.radial_segments=20
	flame.rings=10
	flame.cap_bottom=false
	flame.cap_top=false
	var flow=G.group(motor,Vector3.DOWN*1.337)
	flow.name="Exhaust"
	var exhaust=G.shape(flow,flame,Vector3.DOWN*.275,Vector3.ONE,ICE)
	exhaust.material_override=e.fire_material
	exhaust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drive(motor,s)
	port(motor,Vector3.DOWN*.41,.158)
	jets.append([motor,flow,s,fore])

func kite():
	var root=e.visual
	root.name="PrismKite"
	var teal=material("22637b")
	var white=material(ENAMEL)
	var dark=material(INK)
	# Wide delta fuselage, recessed telescope, overhanging brow and split tail.
	var hull=G.group(root,Vector3.UP*.142)
	hull.rotation.x=PI*.5
	hull.scale=Vector3(1.24,1.,.82)
	Form.lathe(hull,[[-.48,.082],[-.359,.251],[-.22,.314],[-.06,.345],[.164,.33],[.525,.144],[.757,.007]],teal)
	core=lens(root,Vector3(0,.163,-.448),.188,ICE)
	rotor=G.group(root,Vector3(0,.163,-.465))
	for j in 6:
		var tab=G.group(rotor)
		tab.rotation.z=TAU*j/6.
		G.part(tab,Vector3(0,.22,0),Vector3(.088,.033,.088),BRONZE,"alloy")
	for s in [-1,1]:
		var cheek=G.group(root)
		cheek.scale.x=s
		Form.foil(cheek,[[0,.354,-.173,.076,.364],[.155,.342,-.199,.068,.371],[.362,.27,-.182,.042,.262],[.499,.206,-.082,.005,.056]],white)
		Form.foil(cheek,[[.038,.016,-.254,.038,.152],[.18,.031,-.199,.078,.298],[.319,.08,-.17,.046,.181],[.38,.066,-.084,.003,.034]],dark)
		Form.hose(cheek,[Vector3(.036,.41,-.378),Vector3(.127,.398,-.304),Vector3(.23,.377,-.17),Vector3(.35,.308,.014)],.012,material(BRONZE))
		for j in 3:
			G.part(cheek,Vector3(.262+.041*j,.193-.008*j,-.409+.062*j),Vector3(.077,.033,.025),INK).rotation.y=-.49
		# Canted vertical stabilisers.
		var tail=G.group(cheek,Vector3(.174,.283,.216))
		tail.rotation.z=1.14
		Form.foil(tail,[[0,0,.049,.044,.266],[.203,.014,.19,.03,.152],[.352,.026,.332,.015,.089],[.373,.024,.372,.002,.006]],teal)
		Form.foil(tail,[[.262,.024,.246,.032,.139],[.314,.027,.294,.028,.115]],white)
		var hinge=G.group(root,Vector3(.223*s,.141,.021))
		e.arm_roots.append(hinge)
		var wing=G.group(hinge)
		wing.scale.x=s
		Form.foil(wing,[[.01,0,0,.139,.328],[.268,.056,.056,.116,.41],[.457,.071,.111,.087,.346],[.767,.126,.319,.057,.216],[1.021,.167,.567,.025,.127],[1.133,.243,.725,.002,.006]],teal)
		Form.foil(wing,[[.062,.113,-.123,.031,.189],[.234,.142,-.131,.053,.239],[.399,.136,-.076,.036,.212],[.651,.147,.127,.015,.144],[.972,.187,.471,.005,.088]],white)
		Form.foil(wing,[[.069,-.086,.21,.089,.121],[.317,-.093,.369,.052,.258],[.813,.019,.741,.006,.016]],dark)
		Form.hose(wing,[Vector3(.033,.002,-.344),Vector3(.266,.04,-.358),Vector3(.469,.064,-.239),Vector3(.77,.124,.101),Vector3(1.022,.167,.439),Vector3(1.13,.237,.722)],.013,material(BRONZE))
		# Separated feather panels and tip navigation light.
		for j in 3:
			var feather=G.group(wing,Vector3(.569+j*.119,.076+j*.016,.285+j*.084))
			feather.rotation.y=-.4
			Form.foil(feather,[[0,0,0,.016,.174],[.096,.026,.091,.016,.214],[.149,.033,.221,.006,.062]],white if j==1 else dark)
		e._orb(wing,Vector3(.964,.174,.393),Vector3(.084,.048,.127),HOT,true)
		nozzle(wing,Vector3(.346,-.093,-.072),.127,s,0,"20465a")
		port(hinge,Vector3(.346*s,.095,.025),.157)
		port(hinge,Vector3(.71*s,.126,.29),.175)
	e.get_child(0).shape.height=.73
	e.get_child(0).position.y=.153

func bell():
	var root=e.visual
	root.name="SoundingBell"
	var plum=material("692f46")
	# Four separate outriggers support the cast bronze bell. A suspended striker
	# swings clear when the skirt opens.
	Form.lathe(root,[[-.23,.29],[-.221,.478],[-.173,.502],[-.111,.436],[.009,.348],[.161,.303],[.326,.31],[.406,.288],[.488,.215],[.511,.081]],plum)
	for band in [[-.21,.483,.033],[-.14,.471,.014],[.014,.355,.017],[.327,.312,.024],[.408,.29,.014]]:
		ring(root,Vector3.UP*band[0],band[1],band[2],BRONZE)
	rotor=G.group(root)
	ring(rotor,Vector3.DOWN*.108,.435,.013,ROSE,false,true)
	for j in 12:
		var rail=G.group(rotor)
		rail.rotation.y=j*TAU/12.
		Form.hose(rail,[Vector3(0,.49,.222),Vector3(0,.313,.313),Vector3(0,.106,.323),Vector3(0,.01,.357),Vector3(0,-.175,.479)],.013,material(BRONZE))
		var flap=G.group(rail,Vector3(0,-.213,.408))
		plates.append(flap)
		G.part(flap,Vector3(0,-.105,0),Vector3(.169,.221,.058),INK,"enamel",.026)
		G.part(flap,Vector3(0,-.188,.026),Vector3(.169,.021,.031),e.BRASS,"alloy")
		for s in [-1,1]:
			G.part(flap,Vector3(s*.03,-.115,.034),Vector3(.022,.093,.016),e.IVORY).rotation.z=s*.688
	# Caged revolving warning lantern.
	vane=G.group(root,Vector3(0,.52,0))
	e._disc(vane,Vector3.ZERO,.231,.103,INK,.97)
	e._disc(vane,Vector3.UP*.13,.157,.184,ROSE,1.,true)
	e._disc(vane,Vector3.UP*.233,.215,.085,BRONZE,.71)
	e._orb(vane,Vector3.UP*.258,Vector3(.32,.11,.32),INK)
	for i in 8:
		var f=G.group(vane)
		f.rotation.y=i*TAU/8.
		G.part(f,Vector3(0,.123,.173),Vector3(.064,.171,.041),INK,"alloy",.012)
	core=G.group(root,Vector3.DOWN*.165)
	e._disc(core,Vector3.DOWN*.17,.095,.285,INK)
	e._orb(core,Vector3.DOWN*.298,Vector3(.302,.279,.301),COPPER)
	ring(core,Vector3.DOWN*.299,.152,.016,ROSE,false,true)
	lens(root,Vector3(0,.183,-.335),.139,ROSE)
	for s in [-1,1]:
		for fore in [-1,1]:
			var strut=Vector3(s*.465,-.061,fore*.314)
			Form.hose(root,[Vector3(.203*s,.321,.093*fore),Vector3(.414*s,.22,.269*fore),strut],.057,material(MID))
			nozzle(root,strut,.126,s,fore,"a34b3e")
		var arm=G.group(root,Vector3(.253*s,.343,0))
		e.arm_roots.append(arm)
		var yoke=G.group(arm)
		yoke.scale.x=s
		Form.foil(yoke,[[0,0,0,.111,.091],[.184,.096,0,.122,.151],[.403,.106,0,.103,.139],[.52,-.029,0,.058,.063]],material(INK))
		Form.hose(yoke,[Vector3(.136,.215,0),Vector3(.333,.24,0),Vector3(.453,.185,0),Vector3(.537,.056,0)],.026,material(BRONZE))
		var hammer=G.group(yoke,Vector3(.502,-.246,0))
		Form.lathe(hammer,[[-.295,.096],[-.224,.139],[-.117,.144],[-.091,.167],[.026,.177],[.103,.152],[.22,.062],[.331,.052]],material(BRONZE))
		for j in 6:ring(hammer,Vector3.UP*(j*.051-.2),.159 if j<2 else .175,.014,e.DARK)
		e._disc(hammer,Vector3.DOWN*.31,.163,.09,INK)
		ring(hammer,Vector3.DOWN*.338,.163,.012,ROSE,false,true)
		port(arm,Vector3(.502*s,-.316,0),.212)
	e.get_child(0).shape.radius=.4

func blimp():
	var root=e.visual
	root.name="SignalAerostat"
	var balloon=G.group(root,Vector3.UP*.35)
	balloon.rotation.x=PI*.5
	var profile=[[-.612,.002],[-.579,.141],[-.514,.231],[-.398,.309],[-.238,.357],[-.04,.376],[.164,.369],[.4,.322],[.615,.237],[.803,.106],[.883,.002]]
	Form.lathe(balloon,profile,material("c7562d"))
	for j in 12:
		var rail=G.group(balloon)
		rail.rotation.y=j*TAU/12.
		var path=[]
		for row in profile:path.append(Vector3(0,row[0],row[1]+.002))
		Form.hose(rail,path,.006,material("ad432a"))
	for y in [-.395,.39]:
		var trim=G.group(balloon,Vector3.UP*y)
		var r=.312 if y<0 else .331
		e._disc(trim,Vector3.ZERO,r+(.041 if y>0 else -.024),.152,ENAMEL,.843 if y>0 else 1.219)
		ring(trim,Vector3.UP*.016,r+.016,.02,INK)
	e._disc(balloon,Vector3.DOWN*.567,.11,.144,INK,2.34)
	ring(balloon,Vector3.DOWN*.558,.188,.017,BRONZE)
	for j in 4:
		var fin=G.group(balloon,Vector3.UP*.632)
		fin.rotation.y=j*PI*.5+PI*.25
		Form.foil(fin,[[0,0,0,.156,.068],[.219,.032,0,.169,.051],[.369,.173,0,.09,.026],[.395,.247,0,.006,.004]],material(INK))
		Form.foil(fin,[[.31,.128,.002,.125,.042],[.348,.158,.001,.112,.037]],material(ENAMEL))
	for s in [-1,1]:
		Form.hose(root,[Vector3(.289*s,.195,-.323),Vector3(.17*s,-.097,-.18),Vector3(.16*s,-.097,.211),Vector3(.301*s,.21,.276)],.017,material(BRONZE))
		G.part(root,Vector3(.344*s,-.046,0),Vector3(.49,.069,.146),e.DARK,"alloy")
		var nacelle=G.group(root,Vector3(.65*s,-.04,0))
		e.arm_roots.append(nacelle)
		Form.lathe(nacelle,[[-.094,.208],[-.083,.226],[.057,.245],[.086,.226],[.087,.197],[.054,.189],[-.094,.194]],material(INK))
		ring(nacelle,Vector3.UP*.068,.232,.013,ENAMEL)
		ring(nacelle,Vector3.DOWN*.046,.223,.011,COPPER)
		var fan=G.group(nacelle)
		drive(nacelle,s)
		pods.append(fan)
		e._disc(fan,Vector3.ZERO,.06,.14,BRONZE,.81)
		for j in 6:
			var blade=G.group(fan)
			blade.rotation.y=j*TAU/6.
			blade.rotation.x=.33
			Form.foil(blade,[[.033,0,0,.009,.019],[.094,0,.009,.011,.041],[.179,0,.041,.006,.026]],material(e.NICKEL))
		port(nacelle,Vector3.ZERO,.208)
	G.part(root,Vector3(0,-.146,.024),Vector3(.369,.257,.56),INK,"enamel",.088)
	for j in 4:
		G.part(root,Vector3(0,-.193,.042+j*.053),Vector3(.384,.079,.019),BRONZE,"alloy")
	rotor=G.group(root,Vector3(0,-.159,-.217))
	e._orb(rotor,Vector3.ZERO,Vector3(.419,.39,.43),MID)
	core=lens(rotor,Vector3(0,0,-.176),.154,"ff3443")
	e.get_child(0).shape.height=1.086
	e.get_child(0).position.y=.198
	port(balloon,Vector3(0,.453,0),.261)
	port(balloon,Vector3(0,-.333,0),.285)
	port(rotor,Vector3.FORWARD*.112,.201)

func animate(dt):
	balance(dt)
	var t=e.tactics
	var charging=t.state in [t.SNIPE,t.PULSE]
	var goal=1.-t.timer/maxf(t.total,.01) if charging else 0.
	charge=lerpf(charge,goal,1.-exp(-dt*(14. if charging else 6.)))
	var running=0. if e.frost>0. or e.nozzle_off>0. else 1.
	spin=lerpf(spin,running*(1.5+charge*11.+e.move_anim*2.),1.-exp(-dt*8.))
	phase+=dt*spin
	var local=e.linear_velocity.rotated(Vector3.UP,-e.visual_yaw)
	var yaw_speed=angle_difference(yaw_last,e.visual_yaw)/maxf(.001,dt)
	yaw_last=e.visual_yaw
	turn=lerpf(turn,clampf(yaw_speed*.18,-1.,1.),1.-exp(-dt*9.))
	bank=lerpf(bank,clampf(-local.x*.079+.21*turn,-.41,.41),1.-exp(-dt*6.))
	pitch=lerpf(pitch,clampf(-local.z*.04,-.21,.21),1.-exp(-dt*7.))
	var hit=sin(e.attack_anim/e.ATTACK_TIME*PI)
	var y=0.
	match t.kind:
		"prism":
			rotor.rotation.z=.52+phase
			for i in 2:
				var s=-1 if i==0 else 1
				var wing=e.arm_roots[i]
				wing.rotation.y=s*(.28+.065*sin(phase)-.5*charge)
				wing.rotation.z=s*(.089*sin(phase+1.)+.46*charge-.22*hit)
			core.position.z=-.448-.105*charge+.052*hit
			y=.105*charge
		"chime":
			rotor.rotation.y=phase*.46
			vane.rotation.y=phase*1.62
			core.rotation.z=.29*sin(phase*1.22)
			for flap in plates:flap.rotation.x=-.18-charge*1.32+.09*cos(phase*2.)
			for i in 2:e.arm_roots[i].rotation.z=(1 if i else -1)*(.11+.96*charge-.63*hit)
			y=.17*charge-.18*hit
		"scout":
			rotor.rotation.y=sin(phase*.91)*(.15 if is_instance_valid(t.target) else 1.1)
			for i in 2:
				var sign_side=1 if i else -1
				e.arm_roots[i].rotation=Vector3(-.69+pitch*2.+.22*sign_side*turn,0,.17*sign_side-bank)
				pods[i].rotation.y+=dt*sign_side*drives[i].power*spin*(13.+turn*sign_side*3.)
			e.jet_light.light_color=Color("ff3521")
			e.jet_light.light_energy=.19+.38*float(t.radar.moving)
	var agility=1. if t.kind=="prism" else .43
	e.visual.position=Vector3(0,y,hit*.087)
	e.visual.rotation=Vector3(pitch*agility,e.visual_yaw-e.global_rotation.y,bank*agility+list_angle)+e.flinch
	for j in jets.size():
		var data=jets[j]
		var motor=data[0]
		var flow=data[1]
		var side=data[2]
		var trim=side*turn*.32+data[3]*pitch*.74
		motor.rotation.x=lerpf(motor.rotation.x,-.23+pitch*1.5+side*turn*.4-.24*hit,1.-exp(-dt*9.))
		motor.rotation.z=side*.24-bank*.7
		flow.visible=e.plume.visible and drives[j].power>.01
		flow.scale.y=maxf(.001,drives[j].power)*clampf(e.plume.scale.y*4.6+trim*5.+sin(e.hover_phase*6.+j)*.42+charge*1.74,1.4,8.)
	update_ports()
