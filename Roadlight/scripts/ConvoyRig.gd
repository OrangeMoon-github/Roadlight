extends RefCounted
const G=preload("res://scripts/Geo.gd")
const GOLD="eabb6b"
const RUBBER="1b2833"
const STEEL="627889"
const CREAM="ffe4ad"
var dish:Node3D
var pods=[]
var hatches=[]
var wheels=[]
var boom:Node3D
var turn=0.
var tread_blocks=[]

static func torch(parent):
	var pilot=G.group(parent,Vector3.FORWARD*.54)
	var stream=G.group(parent,Vector3.FORWARD*.54)
	var bulb=G.oval(pilot,Vector3.ZERO,Vector3(.12,.115,.22),"ff8825")
	var lit=G.paint("ff8825").duplicate()
	lit.emission_enabled=true
	lit.emission=Color("ff5e17")
	lit.emission_energy_multiplier=3.
	bulb.material_override=lit
	var shader=Shader.new()
	shader.code="""shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
varying float distance_along;
void vertex(){
	float t=clamp((-VERTEX.y+2.73)/5.46,0.,1.);
	distance_along=t;
	float a=UV.x*6.283185;
	float swirl=sin(10.*a+TIME*23.-t*35.)*.08+cos(6.*a+t*21.-TIME*16.)*.1;
	VERTEX.xz*=.85+swirl;
	VERTEX.y+=swirl*t*2.;
	VERTEX.z-=t*t*.24;
}
void fragment(){
	float t=distance_along;
	float a=UV.x*6.283185;
	float f=.5+.25*sin(t*53.-TIME*29.+a*8.)+.25*sin(t*31.-TIME*17.-a*5.);
	ALBEDO=mix(vec3(1.2,1.4,2.4),vec3(2.,.48,.034),smoothstep(.0,.19,t));
	ALBEDO=mix(ALBEDO,vec3(1.7,.065,.008),smoothstep(.14,.8,t+f*.18));
	ALPHA=(.25+.56*f)*(1.-smoothstep(.42,1.06,t+f*.24));
}"""
	var mesh=CylinderMesh.new()
	mesh.height=5.46
	mesh.top_radius=.07
	mesh.bottom_radius=1.73
	mesh.cap_bottom=false
	mesh.cap_top=false
	mesh.rings=30
	mesh.radial_segments=32
	var fire=G.shape(stream,mesh,Vector3.FORWARD*2.73,Vector3.ONE,CREAM)
	fire.rotation.x=PI*.5
	fire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.material_override=ShaderMaterial.new()
	fire.material_override.shader=shader
	var light=OmniLight3D.new()
	light.light_color=Color("ff6d24")
	light.light_energy=2.4
	light.omni_range=3.5
	stream.add_child(light)
	light.position.z=-1.35
	return stream

func flight_gear(e):
	var v=e.visual
	if e.tactics.kind=="scout":
		dish=G.group(v,Vector3.UP*.83)
		e._disc(dish,Vector3.ZERO,.404,.082,RUBBER,.89)
		e._disc(dish,Vector3.UP*.032,.389,.038,GOLD,.95)
		e._orb(dish,Vector3.UP*.056,Vector3(.68,.124,.68),"9962ae")
		e._orb(dish,Vector3(0,0,-.396),Vector3(.127,.059,.044),"ff2023",true)
		for s in [-1,1]:
			var wing=G.group(v,Vector3(s*.34,.17,.21))
			wing.rotation.z=-s*.48
			G.part(wing,Vector3(0,.14,0),Vector3(.198,.51,.102),"815388","enamel",.043)
			for i in 4:
				G.part(wing,Vector3(0,.05+.076*i,-.061),Vector3(.15,.022,.033),GOLD,"alloy")
			e._disc(wing,Vector3.UP*.47,.014,.29,STEEL)
			e._orb(wing,Vector3.UP*.62,Vector3.ONE*.062,"ff2023",true)
	else:
		for s in [-1,1]:
			var tank=G.group(v,Vector3(.223*s,.12,.348))
			e._disc(tank,Vector3.ZERO,.145,.68,"bc3923")
			e._orb(tank,Vector3.UP*.34,Vector3(.286,.19,.286),"f58928")
			e._disc(tank,Vector3.UP*.45,.075,.074,GOLD)
			for y in [-.26,.21,.32]:e._disc(tank,Vector3.UP*y,.15,.046,RUBBER)
		var muzzle=G.group(v,Vector3(0,.05,-.37))
		muzzle.rotation.x=-PI*.5
		e._disc(muzzle,Vector3.UP*.065,.134,.29,RUBBER,1.15)
		for i in 4:e._disc(muzzle,Vector3.UP*(.038+i*.048),.169,.021,GOLD)
		e._disc(muzzle,Vector3.UP*.216,.098,.02,"ff4a09",true)
		e._disc(muzzle,Vector3.UP*.231,.069,.024,RUBBER)

func vehicle(e):
	var v=e.visual
	var heavy=e.tactics.kind=="crawler"
	var enamel="ad5428" if heavy else "196a70"
	var cab=G.group(v,Vector3(0,.14,-.61))
	G.part(v,Vector3(0,-.214,0),Vector3(1.51,.44,2.26),RUBBER,"alloy",.097)
	G.part(v,Vector3(0,.026,0),Vector3(1.66,.36,2.17),enamel,"enamel",.088)
	G.part(cab,Vector3.ZERO,Vector3(1.39,.81,.94),enamel,"enamel",.18)
	G.part(cab,Vector3(0,.22,-.41),Vector3(1.25,.32,.216),GOLD,"alloy",.096)
	G.part(cab,Vector3(0,.22,-.46),Vector3(1.205,.266,.16),RUBBER,"steel",.064)
	for x in [-.345,.345]:
		e._dial(Vector3(x,.36,-1.157),.109,GOLD)
	for j in 4:G.part(cab,Vector3(0,-.205+j*.071,-.493),Vector3(.67,.038,.085),STEEL,"alloy")
	G.part(cab,Vector3(0,-.42,-.52),Vector3(1.61,.17,.21),STEEL,"steel",.049)
	for s in [-1,1]:
		G.part(cab,Vector3(s*.628,-.427,-.553),Vector3(.148,.25,.196),GOLD,"alloy")
		var gear=G.group(v,Vector3(.807*s,-.405,0))
		if heavy:
			G.part(gear,Vector3.ZERO,Vector3(.42,.565,2.37),RUBBER,"rubber",.152)
			for y in [-1,1]:
				for j in 13:
					var tread=G.part(gear,Vector3(0,.268*y,-1.02+j*.17),Vector3(.46,.082,.122),STEEL,"steel",.015)
					tread_blocks.append([tread,y,j])
		for j in (5 if heavy else 3):
			var wheel=G.group(gear,Vector3(0,0,-.884+j*(.442 if heavy else .884)))
			wheels.append(wheel)
			var r=.225 if heavy else .32
			for layer in [[0.,r,.39,RUBBER],[.195,r*.76,.047,STEEL],[.226,r*.54,.037,GOLD],[.25,r*.28,.04,RUBBER]]:
				e._disc(wheel,Vector3.RIGHT*s*layer[0],layer[1],layer[2],layer[3]).rotation.z=PI*.5
			for k in 4:
				var a=k*PI*.5
				e._orb(wheel,Vector3(.252*s,cos(a)*r*.41,sin(a)*r*.41),Vector3.ONE*.034,CREAM)
		G.part(v,Vector3(.818*s,-.015,0),Vector3(.493,.148,2.34),enamel,"enamel",.056)
		G.part(v,Vector3(1.057*s,.0,0),Vector3(.023,.042,2.17),CREAM)
		var pod=G.group(v,Vector3(s*.37,.26,.466))
		pods.append(pod)
		e._disc(pod,Vector3.UP*.152,.292,.484,"344757")
		for y in [-.011,.315]:e._disc(pod,Vector3.UP*y,.315,.04,GOLD)
		e._orb(pod,Vector3.UP*.413,Vector3(.55,.35,.55),CREAM)
		e._disc(pod,Vector3.UP*.448,.287,.054,enamel)
		e._orb(pod,Vector3(.227*s,.448,-.166),Vector3.ONE*.083,"67fff3",true)
		var lid=G.group(v,Vector3(s*.739,.253,.465))
		hatches.append(lid)
		G.part(lid,Vector3(0,.286,0),Vector3(.103,.677,1.047),enamel,"enamel",.041)
		for j in 3:
			G.part(lid,Vector3(.06*s,.285,-.19+j*.19),Vector3(.045,.358,.098),GOLD).rotation.x=-.44
		if heavy:
			var turret=G.group(v,Vector3(s*.52,.696,-.516))
			turret.rotation.x=-1.17
			e._disc(turret,Vector3.ZERO,.179,.896,STEEL)
			for y in [-.364,.205,.44]:e._disc(turret,Vector3.UP*y,.21,.072,GOLD)
			e._disc(turret,Vector3.UP*.484,.154,.023,RUBBER)
			e._disc(turret,Vector3.UP*.501,.073,.018,"ff4905",true)
		else:
			e._disc(cab,Vector3(.492*s,.427,-.146),.086,.14,"ff7124",true)
	boom=G.group(v,Vector3(0,.405,.96))
	G.part(boom,Vector3(0,.27,0),Vector3(.125,.88,.114),STEEL,"alloy")
	G.part(boom,Vector3(0,.64,0),Vector3(1.36,.083,.155),GOLD,"alloy")
	for s in [-1,1]:e._orb(boom,Vector3(.67*s,.64,0),Vector3.ONE*.12,"fc5522",true)

func update(e,dt):
	if dish and e.frost<=0.:dish.rotation.y+=dt*4.4
	if !boom:return
	var speed=e.linear_velocity.dot(Vector3.FORWARD.rotated(Vector3.UP,e.visual_yaw))
	turn-=dt*speed/.29
	for wheel in wheels:wheel.rotation.x=turn
	for block in tread_blocks:
		block[0].position.z=fposmod(block[2]*.17+turn*.29*block[1],2.21)-1.105
	var t=e.tactics
	var opening=t.state==t.DEPLOY
	var progress=1.-t.timer/maxf(.01,t.total) if opening else 0.
	for j in 2:
		var lid=hatches[j]
		lid.rotation.z=move_toward(lid.rotation.z,(1. if j==0 else -1.)*2.1 if opening else 0.,dt*4.)
		pods[j].visible=j>=2-t.cargo.size()
		pods[j].position.y=.26+(.42*progress if j==2-t.cargo.size() else 0.)
	boom.rotation.x=-progress*1.26
