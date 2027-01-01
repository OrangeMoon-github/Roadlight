extends RefCounted
## Pneumatic frames share the courier grip, optic rail and trigger only.
const G=preload("res://scripts/Geo.gd")
const M=preload("res://scripts/WeaponModel.gd")
const Frames={
	# name, capacity, rpm, damage, scatter, impulse, reload, recoil, palette, length
	37:["潮汐 · 高压彩弹",32,600,15.,.012,3.8,1.08,.37,"27c7bf",.797],
	38:["蜂鸟 · 冲锋",48,900,10.,.022,2.2,1.22,.24,"ffad40",.565],
	39:["浪涌 · 散射",8,100,13.,.086,4.,1.45,.91,"ed6753",.59],
	40:["白鹭 · 精密",12,220,43.,.004,10.,1.32,.66,"91a9fd",.92],
	41:["风车 · 转轮",100,1200,9.,.027,2.1,2.18,.28,"df799e",.77]
}
const MODS=["原装","回收阀","双路供料","脉冲机匣","旋流喷嘴","混色舱","过压瓶","磁性聚束"]
const DETAILS=["均衡供气","击毁回填四分之一弹仓","特殊色剂间隔消耗","连续命中加速","扇面三股分流","命中异色标记触发额外伤害","提高冲量和威力，射速降低","开镜收束散射"]
const AMMO=["海蓝","电解","凝胶","燃剂","冰盐","酸蚀","荧光"]
const TINT=["21c6ed","aa87ff","64e79b","ff703e","adefff","d3f549","ff57af"]

static func configure(st,id,mod):
	var f=Frames[id]
	st.capacity=f[1]
	st.barrel_name=f[0]
	st.full_auto=id!=40
	st.charge=false
	st.pump=id==39
	st.fire_delay=60./f[2]*(1.22 if mod==6 else 1.)
	st.reload=f[6]
	st.spread=f[4]
	st.precision=.16 if mod==7 else (.27 if id==40 else .53)
	st.kick=f[7]*(1.23 if mod==6 else 1.)
	st.recovery=1.24
	st.ads_time=.19 if id in [40,41] else .115
	st.zoom=.48 if id==40 else .78
	st.mode=MODS[mod]
	return st

static func pipe(parent,z,r,h,color,offset=Vector2.ZERO):
	var m=G.cyl(parent,Vector3(offset.x,.028+offset.y,z),r,h,color,1.,24)
	m.material_override=G.finish(color,"alloy")
	m.rotation.x=PI*.5
	return m

static func build(root,id,mod,ammo):
	attachment(root,id,mod)
	if id in [37,38]:return preload("res://scripts/Tern.gd").build(root,TINT[ammo],id==38,mod)
	var f=Frames[id]
	var paint=f[8]
	var kit={"sight":"survey" if id==40 else ("iron" if id==39 else "reflex"),"stock":"walnut" if id!=41 else "bare","finish":"rust" if id==39 else "night"}
	var rig=M.build(root,"barrel_single","body_single","mag_single",kit)
	var old=root.get_node("Barrel")
	old.free()
	rig.rounds=[]
	rig.feeds=[]
	var tube=G.group(root)
	var dark="20313f"
	var brass="dfa45b"
	var bone="f7e4bb"
	var end=f[9]
	var length=end-.17
	var rotor=G.group(tube,Vector3(0,.028,0))
	rig.spinner=rotor
	rig.muzzle_z=-end
	if id==41:
		for i in 6:
			var slot=G.group(rotor)
			slot.rotation.z=TAU*i/6.
			pipe(slot,-end+length*.5,.024,length,dark,Vector2(0,.027))
			pipe(slot,-end,.024,.04,brass,Vector2(0,.027))
			pipe(slot,-end-.021,.017,.003,"0b1a26",Vector2(0,.027))
		for z in [-.23,-.54,-.69]:
			pipe(tube,z,.086,.05,dark)
			pipe(tube,z,.088,.018,paint)
	else:
		for j in ([-1,1] if id==39 else [0]):
			var off=Vector2(.049*j,0.)
			var r=.046 if id==39 else (.033 if id==40 else .05)
			pipe(tube,-end+length*.5,r,length,dark,off)
			for i in (9 if id==40 else 4):
				pipe(tube,-.237-i*.033,r+.004,.016,brass if i==0 else paint,off)
			for ring in [[.081,1.14,.086,paint],[.034,1.16,.014,brass],[.012,1.05,.03,dark],[-.004,.81,.004,"081928"]]:
				pipe(tube,-end+ring[0],r*ring[1],ring[2],ring[3],off)
		var guard=G.group(tube)
		if id==39:
			rig.pump_node=guard
			rig.pump_base_z=0.
		for s in [-1,1]:
			var x=(.089 if id==39 else .058)*s
			G.part(guard,Vector3(x,-.006,-.32),Vector3(.029,.087,.24),paint,"enamel",.014)
			for j in 5:
				G.part(guard,Vector3(x+s*.015,.006,-.24-.036*j),Vector3(.004,.042,.014),dark,"rubber",.002).rotation.x=.29
		G.part(guard,Vector3(0,-.066,-.324),Vector3(.113,.055,.235),dark,"rubber",.02)
	# Colour cartridge, visible fluid level and crimped collars.
	var rail=G.group(rig.mag,Vector3(-.104,.055,-.07))
	rig.reservoir=rail
	var fluid=pipe(rail,0.,.036,.244,TINT[ammo])
	rig.fluid=fluid
	fluid.material_override=G.paint(TINT[ammo]).duplicate()
	fluid.material_override.emission_enabled=true
	fluid.material_override.emission_energy_multiplier=.42
	fluid.material_override.emission=Color(TINT[ammo])
	for s in [-1,1]:
		pipe(rail,s*.128,.043,.038,dark)
		pipe(rail,s*.113,.044,.009,brass)
		G.part(rail,Vector3(s*.027,.028,0),Vector3(.011,.065,.23),bone,"enamel",.005)
	for j in 5:G.part(rail,Vector3(0,.065,-.084+j*.042),Vector3(.024 if j%2==0 else .014,.004,.005),bone)
	if id in [40,41]:
		var tank=G.group(root,Vector3(.096,-.045,-.102))
		pipe(tank,0.,.052,.254,paint)
		for s in [-1,1]:
			G.oval(tank,Vector3(0,.028,s*.127),Vector3(.104,.104,.086),paint)
			pipe(tank,s*.096,.056,.017,brass)
	# Back of the breech is the most visible surface in first person.
	# Distinct stock shapes and feed indicators stay below the sight line.
	for ring in [[.149,.037,.005,brass],[.153,.03,.005,bone],[.157,.022,.006,dark]]:
		pipe(rail,ring[0],ring[1],ring[2],ring[3])
	var bolt=G.group(root)
	rig.bolt=bolt
	var badge=G.group(bolt,Vector3(0,.057,.24))
	G.part(badge,Vector3.ZERO,Vector3(.104,.043,.015),paint,"enamel",.007)
	for i in range(id-36):
		G.part(badge,Vector3(.013*(i-(id-37)*.5),0,.009),Vector3(.006,.023,.004),bone,"enamel",.001).rotation.z=-.32
	match id:
		39:
			for s in [-1,1]:
				pipe(bolt,.086,.036,.276,paint,Vector2(.081*s,.057))
				for ring in [[.198,.039,.015,dark],[.225,.032,.012,brass],[.234,.021,.009,bone],[.24,.009,.006,dark]]:
					pipe(bolt,ring[0],ring[1],ring[2],ring[3],Vector2(.081*s,.057))
				G.part(root,Vector3(.074*s,.09,.279),Vector3(.022,.021,.129),brass,"alloy",.009).rotation.x=.32
		40:
			for s in [-1,1]:
				G.part(root,Vector3(.075*s,.058,.084),Vector3(.047,.091,.32),bone,"enamel",.021)
				G.part(root,Vector3(.075*s,.06,.246),Vector3(.032,.064,.012),brass,"alloy",.005)
			pipe(bolt,.17,.016,.15,brass,Vector2(-.118,.075))
			G.oval(bolt,Vector3(-.118,.103,.249),Vector3(.048,.048,.048),dark)
		41:
			var drum=G.group(root,Vector3(-.162,.01,.069))
			drum.rotation.y=-.12
			pipe(drum,0.,.083,.193,paint)
			for z in [-.092,.091,.105]:pipe(drum,z,.089,.012,brass if z<.1 else dark)
			var fan=G.group(drum,Vector3(0,.028,.119))
			rig.fan=fan
			for i in 9:
				var blade=G.group(fan)
				blade.rotation.z=TAU*i/9.
				G.part(blade,Vector3(.047,0,0),Vector3(.056,.017,.012),bone,"alloy",.005).rotation.z=.33
			pipe(drum,.13,.023,.033,brass)
	for i in 3:
		G.part(root,Vector3(-.092,.014,.07-i*.026),Vector3(.017,.036,.011),brass if mod&(1<<i) else dark,"alloy",.005)
	return rig

# Physical valve packs sit under the fore-end, clear of the offset hopper.
# The two optical / flow collars wrap the original end, retaining its tip.
static func attachment(root,id,mod):
	if !mod:return
	var mount=G.group(root)
	mount.name="ValvePack"
	var end=[.763,.633,.59,.92,.77][id-37]
	var dark="24333d"
	var brass="cf934d"
	var rim="50646b"
	if mod in [4,7]:
		var radius=[.022,.022,.045,.04,.088][id-37]
		var y=0. if id<=38 else .028
		for x in ([-.049,.049] if id==39 else [0.]):
			var axis=Vector2(x,y-.028)
			pipe(mount,-end+.056,radius+.004,.099,dark,axis)
			for i in 3:pipe(mount,-end+.019+i*.037,radius+.006,.009,brass if i==1 else rim,axis)
			if mod==7:
				for i in 6:pipe(mount,-end+.024+.011*i,radius+.005,.004,"7dcfc6",axis)
			else:
				for i in 8:
					var rib=G.group(mount,Vector3(x,y,-end+.056))
					rib.rotation.z=TAU*i/8.
					G.part(rib,Vector3(0,radius+.005,0),Vector3(.009,.009,.058),brass,"alloy",.003).rotation.y=.21
		return
	mount.position=Vector3(0,[-.048,-.048,-.091,-.091,-.062][id-37],[-.405,-.368,-.396,-.441,-.39][id-37])
	G.part(mount,Vector3.ZERO,Vector3(.052,.019,.127),dark,"alloy",.005)
	if mod==3:
		G.part(mount,Vector3.DOWN*.023,Vector3(.064,.038,.128),rim,"enamel",.008)
		for j in 6:
			G.part(mount,Vector3(0,-.023,.044-j*.017),Vector3(.067,.042,.008),brass if j==0 else dark,"alloy",.003).rotation.x=-.18
	else:
		var twin=mod==2 or mod==5
		var r=.015 if twin else (.031 if mod==6 else .02)
		for s in ([-1,1] if twin else [0]):
			var off=Vector2(s*.017,-.035-r)
			var dye=("34b5ae" if s<0 else "f28248") if mod==5 else ("aa5638" if mod==6 else "347472")
			pipe(mount,0.,r,.136,dye,off)
			for signum in [-1,1]:
				pipe(mount,signum*.053,r+.003,.008,brass,off)
				pipe(mount,signum*.068,r*.96,.01,dark,off)
				pipe(mount,signum*.077,r*.52,.009,brass,off)
			if mod==1:
				for j in 6:pipe(mount,-.036+j*.014,r+.002,.006,rim,off)
			if mod==5:
				for j in 4:pipe(mount,-.024+j*.016,r+.001,.003,"ffdfaa",off)

static func icon(id):
	var f=Frames[id]
	var img=Image.new()
	var svg="""<svg width="480" height="320" xmlns="http://www.w3.org/2000/svg">
	<g stroke="#132637" stroke-width="8" stroke-linejoin="round">
	<path fill="#224558" d="M192 136H412L448 112V199L338 170L362 231H301L265 168H192Z"/>
	<rect x="%d" y="119" width="%d" height="%d" rx="12" fill="#%s"/>
	<path d="M200 107H335V177H282L227 210L192 194Z" fill="#%s"/>
	<rect x="210" y="93" width="105" height="39" rx="16" fill="#ffe4b0"/>
	<path d="M232 111H293M227 161H275" stroke="#2d5360"/>
	</g></svg>"""%[185-int(f[9]*175),int(f[9]*175)+32,63 if id in [39,41] else 39,f[8],f[8]]
	if id in [37,38]:
		svg="""<svg width="480" height="320" xmlns="http://www.w3.org/2000/svg">
		<g stroke="#14171d" stroke-linejoin="round" stroke-width="6">
		<path d="M17 124H151V137H17Z M96 101H153V114H96Z" fill="#666870"/>
		<path d="M15 117H48V144H15Z M84 111H96V143H84Z" fill="#33343c"/>
		<path d="M295 130H447V190H428L363 146H295Z" fill="none" stroke-width="14" stroke="#545863"/>
		<path d="M107 112H178L203 94H294L341 127L343 150L314 155L342 229L303 238L275 160H117Z" fill="#41444c"/>
		<path d="M192 156Q190 196 171 %dL196 %dQ214 206 216 156Z" fill="#525660"/>
		<path d="M226 157V181H284L268 156M219 86V105M274 86V105" fill="none"/>
		<rect x="193" y="61" rx="14" width="118" height="34" fill="#427976"/>
		<path d="M204 77H300M113 130H147M154 130H172M303 237L330 232M254 159L260 173" stroke="#ff712d"/>
		<path fill="#386b69" stroke="none" d="M178 119L205 96H294L322 120Z"/><circle cx="235" cy="109" r="6" stroke="none" fill="#e8d6ac"/>
		<path d="M364 132H425" stroke="#a5a7af" stroke-width="12"/>
		<path d="M204 177L194 211" stroke="#%s" stroke-width="5" stroke-dasharray="5 5"/>
		</g></svg>"""%[232 if id==37 else 213,245 if id==37 else 226,f[8]]
	if img.load_svg_from_string(svg)==OK:return ImageTexture.create_from_image(img)
	return null
