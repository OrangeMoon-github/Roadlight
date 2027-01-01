extends Node3D
## The palm faces -Z. A shared wrist frame lets the suit cuff and all five
## chains follow the hand without scaling the bones when reach changes.
const G=preload("res://scripts/Geo.gd")
var palm
var sleeve
var digits=[]
var tips=[]
var light=StandardMaterial3D.new()
var phase=0.
var extend=0.
var tension=0.
var launch=1.
var grab=1.
var twist=0.
var sweep=0.
var was_holding=false
var flex=[.65,.64,.63,.62,.61]
var halos=[]
var first=false

func build(suit,first_person):
	first=first_person
	name="FieldGlove"
	light.albedo_color=Color("397c78")
	light.emission_enabled=true
	light.emission=Color("68fadc")
	light.emission_energy_multiplier=.08
	if first:sleeve=suit._sleeve(self,-1,true)
	palm=G.group(self)
	# Tapered leather gauntlet, thenar pad, flexible knuckle web and seams.
	suit._shell(palm,[[-.019,.035,.025],[.011,.044,.028],[.045,.054,.029],[.076,.056,.024],[.094,.049,.018],[.103,.027,.007],[.104,.001,.001]],suit.PALM,"hide",.73)
	suit._shell(palm,[[.008,.043,.026],[.026,.05,.03],[.061,.056,.028],[.079,.055,.024],[.086,.048,.021]],suit.LEATHER)
	for i in 4:
		var x=-.039+.026*i
		var y=[.080,.092,.098,.093][i]
		suit._piping(palm,[Vector3(.65*x,.013,.024),Vector3(.86*x,.056,.027),Vector3(x,y,.017)],.003,suit.INK)
		var pad=G.part(palm,Vector3(x*.94,y-.012,.019),Vector3(.023,.029,.016),suit.BLUE,"hide",.007)
		pad.rotation.x=-.2
		G.part(pad,Vector3(0,.002,.008),Vector3(.013,.003,.002),suit.MINT,"alloy",.0008).material_override=light
	# Fingertip lengths and axes differ. Thumb leaves the base of the palm,
	# opposing the index with its own oblique saddle and two shorter joints.
	for i in 5:
		var thumb=i==4
		var base=Vector3(.038,.032,-.005) if thumb else Vector3(-.039+.026*i,[.078,.089,.094,.089][i],0.)
		var lengths=[[.031,.021,.019],[.041,.026,.021],[.045,.028,.023],[.041,.025,.022],[.041,.031,.025]][i]
		var joint=palm
		var chain=[]
		for j in 3:
			var h=lengths[j]
			var r=[.0113,.0127,.0131,.0127,.016][i]*(1.-j*.085)
			joint=G.group(joint,base if !j else Vector3.UP*lengths[j-1])
			chain.append(joint)
			suit._shell(joint,[[-r*.69,.001,.001],[-r*.42,r*.91,r*.89],[.004,r,r],[h*.71,r*.94,r*.95],[h,r*.82,r*.81],[h+r*.54,r*.58,r*.56],[h+r*.76,.001,.001]],suit.PALM if j==2 else suit.LEATHER)
			var plate=G.part(joint,Vector3(0,h*.48,r*.79),Vector3(r*1.58,h*.74,r*.5),suit.BLUE if j!=2 else suit.INK,"hide",r*.23)
			suit._shell(joint,[[.001,r,r],[.003,r*1.05,r*1.05],[.006,r,r]],suit.GOLD if j==2 else suit.INK,"alloy")
			if j==2:
				G.part(plate,Vector3(0,.002,r*.27),Vector3(r*.39,h*.52,.002),suit.MINT,"enamel",.0009).material_override=light
				tips.append(G.group(joint,Vector3.UP*(h+r*.75)))
		digits.append(chain)
	var brace=G.group(palm,Vector3(0,.041,.029))
	brace.rotation.x=-.07
	for v in [[.064,.043,.008,0.,suit.INK],[.057,.035,.006,.005,suit.GOLD],[.051,.030,.005,.009,suit.BLUE]]:
		G.part(brace,Vector3.BACK*v[3],Vector3(v[0],v[1],v[2]),v[4],"enamel",.004)
	for i in 3:
		var stripe=G.part(brace,Vector3((i-1)*.011,0,.012),Vector3(.005,.013 if i!=1 else .021,.002),suit.MINT,"enamel",.0008)
		stripe.rotation.z=-.33
		stripe.material_override=light
	if first:
		var gradient=GradientTexture2D.new()
		gradient.width=48
		gradient.height=48
		gradient.gradient=Gradient.new()
		gradient.gradient.offsets=PackedFloat32Array([0.,.13,.38,1.])
		gradient.gradient.colors=PackedColorArray([Color("e8fff9"),Color("72ffdcaa"),Color("4df8ca35"),Color("00ffba00")])
		gradient.fill=GradientTexture2D.FILL_RADIAL
		gradient.fill_from=Vector2(.5,.5)
		gradient.fill_to=Vector2(1.,.5)
		for tip in tips:
			var glow=Sprite3D.new()
			glow.texture=gradient
			glow.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			glow.pixel_size=.001
			glow.layers=2
			glow.position=Vector3(0,.001,.005)
			glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tip.add_child(glow)
			halos.append(glow)
	suit._layer(self,first)
	pose(0.,false,false,0.)
	return self

var enter_time=1.
var withdraw=0.

func enter_field(armed):
	# The previous support hand has to clear the frame before the wrist rises.
	enter_time=-.048 if armed else 0.
	withdraw=0.
	launch=1.
	was_holding=false
	tension=0.
	extend=0.
	twist=0.
	sweep=0.

func intent(action,holding):
	if action=="throw" and holding:launch=0.
	elif action=="grab" and !holding:grab=0.
	elif action=="rotate" and holding:twist=1.
	elif action in ["closer","farther"] and holding:sweep=1. if action=="farther" else -1.

func pose(dt,holding,focus,load_factor):
	phase+=dt
	enter_time=minf(1.,enter_time+dt)
	if holding and !was_holding and grab>.55:grab=0.
	was_holding=holding
	grab=minf(1.,grab+dt*2.65)
	launch=minf(1.,launch+dt*2.5)
	twist=move_toward(twist,0.,dt*3.3)
	sweep=lerpf(sweep,0.,1.-exp(-dt*8.))
	var push=smoothstep(.014,.195,launch)*(1.-smoothstep(.24,.81,launch))
	var brake=sin(PI*smoothstep(.218,.478,launch))
	var reach=sin(PI*smoothstep(.1,.69,grab))
	var catch_load=sin(PI*smoothstep(.426,.915,grab))*tension
	var opening=1. if holding or grab<.55 or launch<.65 else (.58 if focus else 0.)
	extend=lerpf(extend,opening,1.-exp(-dt*(17. if opening>extend else 8.)))
	tension=lerpf(tension,load_factor if holding else 0.,1.-exp(-dt*9.))
	var flick=sin(PI*twist)
	light.emission_energy_multiplier=.08+extend*.36+tension*1.15+reach*1.15+push*2.2+.09*extend*sin(phase*5.)
	if first:
		var wrist=Vector3(-.237,-.316,-.367).lerp(Vector3(-.199,-.185,-.477),extend)
		wrist+=Vector3(.023*push,.018*push-.01*tension,-.149*push+.034*brake-.072*reach+.094*catch_load-.034*sweep+.018*tension)
		wrist+=Vector3(.003*sin(phase*1.8),.005*sin(phase*2.5),.004*cos(phase*2.1))
		var lowered=maxf(withdraw,1.-smoothstep(0.,.14,enter_time))
		wrist+=Vector3(-.052,-.313,.064)*lowered+Vector3(.018,-.025,.008)*catch_load
		palm.position=wrist
		palm.rotation=Vector3(-1.08+.78*extend+.16*push-.075*tension,-.47+.255*extend,-.12-.13*extend-.31*flick+.025*sin(phase*2.4))
		palm.rotation+=Vector3(-.63*lowered-.105*brake-.136*catch_load,.085*push,-.137*push+.097*brake)
		var arm=Vector3(-.335,-.42,-.135)-wrist
		var y=arm.normalized()
		var x=Vector3.RIGHT.slide(y).normalized()
		sleeve.transform=Transform3D(Basis(x,arm/.3,x.cross(y)),wrist)
	for i in 5:
		var chain=digits[i]
		var wave=.028*sin(phase*(2.6+.09*i)+1.18*i)
		var desired=clampf(.64*(1.-extend)+tension*.226+[.18,.11,.055,.015,.025][i]*(1.-.66*extend)-.42*reach-.46*push+.1*flick+wave,-.05,.94)
		var lag=[.063,.052,.042,.033,.058][i] if desired<flex[i] else [.034,.043,.051,.06,.069][i]
		flex[i]=lerpf(flex[i],desired,1.-exp(-dt/lag))
		var curl=flex[i]
		var fan=(.26+.9*extend+.21*push+.1*reach)
		if first:
			var power=clampf(tension+.92*push+reach+.13*extend,0.,1.)
			halos[i].modulate.a=power
			halos[i].pixel_size=.0006+.00074*power+.00009*sin(phase*9.+i)
		var spread=[.48,.19,-.065,-.33,-.81][i]*fan
		if i==4:
			chain[0].rotation=Vector3(-.45-curl*.68,.41,spread-.16)
			chain[1].rotation.x=-.14-.48*curl
			chain[2].rotation.x=-.08-.64*curl
		else:
			var roll=(3-i)*.036
			chain[0].rotation=Vector3(-.86*curl+.04+wave,-roll,spread)
			chain[1].rotation.x=-.04-1.24*curl
			chain[2].rotation.x=-.08-.71*curl+wave

static func icon():
	var image=Image.new()
	var svg="""<svg width="256" height="256" xmlns="http://www.w3.org/2000/svg">
	<rect width="256" height="256" rx="25" fill="#16303c"/>
	<g transform="rotate(-12 128 128)" stroke-linejoin="round" stroke="#081e28" stroke-width="6">
	<path fill="#93634b" d="M71 196L49 141L35 88Q32 68 50 71L75 118L60 48Q60 29 79 34L100 106L98 28Q104 8 123 22L129 103L144 42Q154 25 168 39L158 131L185 104Q207 86 214 107L178 166L144 201Z"/>
	<path fill="#35666b" d="M61 119L148 106L158 157L135 193L80 191Z"/>
	<path fill="#d19b4f" d="M61 192L152 180L162 219L70 235Z"/>
	<path stroke="#83f5d6" fill="none" d="M86 144L110 128L137 140M91 158L112 144L134 153M40 84L54 80M65 50L81 47M101 38L121 36M147 52L164 55M91 207L134 201"/>
	</g></svg>"""
	if image.load_svg_from_string(svg)!=OK:return null
	return ImageTexture.create_from_image(image)
