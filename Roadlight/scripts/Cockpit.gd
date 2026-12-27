extends Node3D
const G=preload("res://scripts/Geo.gd")
const Instruments=preload("res://scripts/Instruments.gd")
const WOOD="cc884a"
const HONEY="dc9e60"
const EDGE="9b5c35"
const TEAL="44796f"
const SEA="83b5a0"
const DARK="254742"
const INK="26272a"
const STEEL="d7c6ad"
const IVORY="fff5d9"
const FONT=preload("res://assets/Roadlight.otf")
const KEYS=["side","rear","lamp","interior","fan","horn"]
const TEXT=["侧门","后门","车灯","顶灯","风扇","喇叭"]
var car
var cluster
var fascia
var wheel
var screen
var keys={}
var previous=[]
var dome_light:OmniLight3D
var dome_lens:MeshInstance3D
var dome_mat:StandardMaterial3D

func build(vehicle):
	car=vehicle
	name="Cockpit"
	build_body()
	build_cluster()
	build_wheel()
	build_console()
	build_seat()
	build_cupholder()
	build_canopy()

func lettering(n,pos,words,height,color=IVORY):
	var label=G.sign_text(n,pos,words,color,height)
	label.font=FONT
	label.cast_shadow=0
	return label

func disc(n,p,r,h,c,finish="steel"):
	var obj=G.cyl(n,p,r,h,c,1.,56)
	obj.rotation.x=PI*.5
	obj.material_override=G.finish(c,finish)
	return obj

func rim(n,p,r,width,c,finish="steel",flat=false):
	var torus=TorusMesh.new()
	torus.inner_radius=r-width
	torus.outer_radius=r+width
	torus.rings=64
	torus.ring_segments=12
	var obj=G.shape(n,torus,p,Vector3.ONE,c)
	if !flat:obj.rotation.x=PI*.5
	obj.material_override=G.finish(c,finish)
	return obj

func build_body():
	G.part(self,Vector3(0,1.044,-2.947),Vector3(2.866,.681,.422),TEAL,"hide",.077)
	G.part(self,Vector3(0,1.25,-2.893),Vector3(2.856,.249,.512),WOOD,"maple",.052)
	G.part(self,Vector3(0,1.39,-2.898),Vector3(2.879,.143,.566),SEA,"hide",.046)
	G.part(self,Vector3(0,1.156,-2.623),Vector3(2.803,.021,.019),EDGE,"maple",.009)
	G.part(self,Vector3(0,1.448,-2.931),Vector3(2.845,.047,.472),HONEY,"maple",.022)
	# A curved timber brow rises out of the end shelves and wraps over the clocks.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile=[Vector2(-.425,-.355),Vector2(-.425,-.031),Vector2(-.418,-.014),
		Vector2(-.407,-.005),Vector2(-.39,0),Vector2(.014,0),Vector2(.031,-.005),
		Vector2(.04,-.015),Vector2(.044,-.029),Vector2(.04,-.048),Vector2(.032,-.057),
		Vector2(.016,-.062),Vector2(-.023,-.062),Vector2(-.023,-.355)]
	var count=profile.size()
	for i in 97:
		var x=lerpf(-1.39,1.39,i/96.)
		var wing=smoothstep(.726,1.36,absf(x))
		var y=1.903-.026*x*x-.373*wing
		for j in count:
			var pt=profile[j]
			st.add_vertex(Vector3(x,maxf(1.365,y+pt.y),-2.756+pt.x*(.43 if pt.x<0 else 1.)+.044*wing))
			if i>0:
				var a=(i-1)*count+j
				var b=(i-1)*count+(j+1)%count
				for k in [a,a+count,b,b,a+count,b+count]:st.add_index(k)
	st.generate_normals()
	var brow=G.shape(self,st.commit(),Vector3.ZERO,Vector3.ONE,WOOD)
	brow.material_override=G.finish(WOOD,"maple")
	for side in [-1,1]:
		var end=G.group(self,Vector3(1.166*side,1.277,-2.636))
		G.part(end,Vector3.ZERO,Vector3(.335,.147,.054),"d8c7a5","alloy",.025)
		G.part(end,Vector3(0,0,.024),Vector3(.304,.119,.031),INK,"rubber",.015)
		for i in 4:
			G.part(end,Vector3(0,-.0375+i*.025,.043),Vector3(.277,.009,.021),"636560","alloy",.004)
		G.part(end,Vector3(0,0,.059),Vector3(.04,.026,.022),STEEL,"steel",.008)
		G.part(self,Vector3(1.403*side,1.355,-1.978),Vector3(.081,.216,1.36),TEAL,"hide",.036)
		G.part(self,Vector3(1.388*side,1.446,-1.97),Vector3(.088,.057,1.378),HONEY,"maple",.021)
	# Passenger side padded lining and curved ledge over the wheel housing.
	G.part(self,Vector3(1.07,1.0,-2.03),Vector3(.066,.589,1.502),TEAL,"hide",.064)
	G.part(self,Vector3(1.258,1.302,-2.048),Vector3(.436,.067,1.48),HONEY,"maple",.032)
	G.part(self,Vector3(1.291,1.338,-1.963),Vector3(.19,.026,.916),DARK,"rubber",.012)
	G.part(self,Vector3(1.345,1.378,-2.424),Vector3(.056,.142,.333),STEEL,"alloy",.022)
	G.part(self,Vector3(1.316,1.378,-2.424),Vector3(.014,.122,.295),DARK,"rubber",.006)
	for i in 12:
		G.part(self,Vector3(1.307,1.378,-2.555+.024*i),Vector3(.012,.108,.013),INK,"rubber",.005)
	for j in 2:
		var z=-1.638-j*.21
		var height=.164+j*.061
		G.cyl(self,Vector3(1.285,1.347+height*.5,z),.064,height,["b48f6b","263e3e"][j],1.,32)
		G.cyl(self,Vector3(1.285,1.348+height,z),.064,.038,["615a51","b2b09a"][j],1.,32)
	G.part(self,Vector3(1.187,1.386,-1.76),Vector3(.035,.117,.568),TEAL,"hide",.016)

# One viewport feeds three circular dials and two inset rectangular displays.
func surface(n,at,dim,rect,round_face=false):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count=64 if round_face else 4
	for i in count:
		for j in [-1,i,i+1]:
			var v=Vector2.ZERO
			if j>=0:
				v=Vector2.from_angle(TAU*j/count+(0. if round_face else PI*.25))
				if !round_face:v*=sqrt(2.)
			st.set_uv((rect.get_center()+rect.size*v*.5)/Vector2(Instruments.SIZE))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(v.x*dim.x,-v.y*dim.y,0)*.5)
	var obj=G.shape(n,st.commit(),at,Vector3.ONE,INK)
	obj.layers=car.mirrors.SURFACE
	obj.cast_shadow=0
	obj.material_override=screen
	return obj

func build_cluster():
	var view=SubViewport.new()
	view.size=Instruments.SIZE
	view.disable_3d=true
	view.gui_disable_input=true
	add_child(view)
	cluster=Instruments.new()
	view.add_child(cluster)
	cluster.size=view.size
	screen=StandardMaterial3D.new()
	screen.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.albedo_texture=view.get_texture()
	screen.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	fascia=G.group(self,Vector3(0,1.652,-2.741))
	fascia.rotation.x=-.251
	G.part(fascia,Vector3(0,0,-.054),Vector3(1.674,.41,.178),EDGE,"maple",.077)
	G.part(fascia,Vector3(0,0,-.008),Vector3(1.608,.387,.119),WOOD,"maple",.055)
	for row in [[-.584,.123,Instruments.TEMP],[-.243,.151,Instruments.SPEED],[.596,.141,Instruments.FUEL]]:
		var n=G.group(fascia,Vector3(row[0],0,.054))
		var r=row[1]
		disc(n,Vector3.ZERO,r+.019,.023,"624938","rubber")
		rim(n,Vector3(0,0,.017),r+.007,.010,STEEL)
		rim(n,Vector3(0,0,.016),r-.002,.005,INK,"rubber")
		surface(n,Vector3(0,0,.017),Vector2.ONE*r*2.,row[2],true)
	var nav=G.group(fascia,Vector3(.172,0,.056))
	G.part(nav,Vector3.ZERO,Vector3(.464,.337,.059),"594235","alloy",.028)
	G.part(nav,Vector3(0,0,.016),Vector3(.448,.324,.053),INK,"rubber",.026)
	surface(nav,Vector3(0,0,.044),Vector2(.399,.29),Instruments.DRIVE)

func build_wheel():
	wheel=G.group(self,Vector3(-.42,1.388,-2.335))
	wheel.rotation.x=-.447
	disc(wheel,Vector3(0,0,-.253),.087,.448,INK,"rubber")
	rim(wheel,Vector3.ZERO,.243,.026,"302a29","hide")
	rim(wheel,Vector3(0,0,-.006),.241,.024,"936344","hide")
	for angle in [0.,PI,-1.57]:
		var spoke=G.group(wheel)
		spoke.rotation.z=angle
		G.part(spoke,Vector3(.145,0,-.002),Vector3(.193,.065,.048),INK,"hide",.021)
		G.part(spoke,Vector3(.157,0,.016),Vector3(.128,.033,.021),STEEL,"alloy",.01)
	disc(wheel,Vector3.ZERO,.11,.082,"302b27","hide")
	rim(wheel,Vector3(0,0,.041),.093,.012,STEEL)
	disc(wheel,Vector3(0,0,.045),.083,.019,DARK,"enamel")
	rim(wheel,Vector3(0,0,.055),.064,.003,SEA,"alloy")
	emblem(wheel,Vector3(0,0,.057))
	for s in [-1,1]:
		var lever=G.group(wheel,Vector3(s*.102,0,-.122))
		lever.rotation.z=s*.197
		G.part(lever,Vector3(.087*s,0,0),Vector3(.211,.022,.023),INK,"rubber",.011)
		G.part(lever,Vector3(.191*s,0,0),Vector3(.098,.036,.037),INK,"rubber",.017)

func emblem(n,where):
	var mark=G.group(n,where)
	G.part(mark,Vector3.ZERO,Vector3(.077,.039,.004),IVORY)
	for s in [-1,1]:
		G.box(mark,Vector3(.017*s,.006,.004),Vector3(.024,.013,.003),DARK)
		disc(mark,Vector3(.023*s,-.019,.003),.008,.005,IVORY)

func build_console():
	var bank=G.group(self,Vector3(.314,1.203,-2.517))
	bank.rotation=Vector3(-.462,-.132,0)
	G.part(bank,Vector3(0,0,-.165),Vector3(.831,.716,.443),TEAL,"hide",.058)
	G.part(bank,Vector3(0,0,.018),Vector3(.805,.675,.134),EDGE,"maple",.052)
	G.part(bank,Vector3(0,0,.052),Vector3(.783,.658,.104),HONEY,"maple",.044)
	for i in 6:
		var key=KEYS[i]
		var n=G.group(bank,Vector3((i%3-1)*.224,.192 if i<3 else -.009,.111))
		var cap=G.group(n)
		var led
		if i<2:
			G.part(n,Vector3.ZERO,Vector3(.206,.145,.03),"755443","rubber",.014)
			G.part(cap,Vector3(0,0,.023),Vector3(.193,.134,.061),TEAL,"hide",.025)
			lettering(cap,Vector3(0,.005,.056),TEXT[i],.058)
			led=G.part(cap,Vector3(0,-.044,.056),Vector3(.074,.008,.005),SEA)
		elif i==2 or i==5:
			var radius=.082 if i==2 else .062
			disc(n,Vector3.ZERO,radius+.009,.021,"6e5643","rubber")
			rim(n,Vector3(0,0,.01),radius+.002,.006,STEEL)
			disc(cap,Vector3(0,0,.026),radius-.005,.049,INK,"rubber")
			rim(cap,Vector3(0,0,.046),radius-.012,.007,"483a32","hide")
			lettering(cap,Vector3(0,.004,.053),TEXT[i],.048 if i==2 else .038)
			led=G.part(cap,Vector3(0,-radius*.48,.053),Vector3(.041,.006,.004),SEA)
		else:
			disc(n,Vector3.ZERO,.066,.023,"594539","rubber")
			disc(cap,Vector3(0,0,.039),.055,.066,"ad9d89")
			rim(cap,Vector3(0,0,.069),.052,.005,"eed9bd")
			disc(cap,Vector3(0,0,.073),.047,.007,STEEL,"alloy")
			led=G.part(cap,Vector3(0,.028,.079),Vector3(.011,.036,.005),TEAL)
			for tick in 7:
				var mark=G.group(n)
				mark.rotation.z=-.94+tick*.313
				G.part(mark,Vector3(0,.077,.002),Vector3(.005,.013,.003),EDGE,"maple",.001)
			lettering(n,Vector3(0,-.092,0),TEXT[i],.035,"402e28")
		var at=to_local(n.to_global(Vector3(0,0,.05)))
		car.control(key,at,.096 if i<3 else .079)
		keys[key]=[cap,led]
	var strip=G.group(bank,Vector3(0,-.218,.11))
	G.part(strip,Vector3.ZERO,Vector3(.683,.139,.037),"534338","alloy",.018)
	G.part(strip,Vector3(0,0,.015),Vector3(.668,.128,.031),INK,"rubber",.015)
	surface(strip,Vector3(0,0,.032),Vector2(.62,.096),Instruments.STRIP)

func build_cupholder():
	var tray=G.group(self,Vector3(.331,.82,-2.134))
	tray.rotation.y=-.132
	G.part(tray,Vector3(0,-.028,-.117),Vector3(.717,.249,.77),TEAL,"hide",.057)
	G.part(tray,Vector3(0,.092,-.02),Vector3(.713,.083,.531),WOOD,"maple",.038)
	G.part(tray,Vector3(0,.13,.043),Vector3(.571,.033,.271),STEEL,"steel",.016)
	G.part(tray,Vector3(0,.144,.043),Vector3(.544,.023,.247),INK,"rubber",.011)
	for s in [-1,1]:
		var p=Vector3(s*.147,.156,.043)
		G.cyl(tray,p,.11,.01,"14171b",1.,48)
		rim(tray,p,.112,.008,STEEL,"steel",true)
	var mug=G.group(tray,Vector3(.147,.162,.043))
	mug.rotation.y=-.45
	mug.scale=Vector3(.90,.79,.90)
	G.cyl(mug,Vector3(0,.116,0),.078,.23,INK,1.08,48)
	G.cyl(mug,Vector3(0,.119,0),.081,.129,DARK,1.047,48)
	G.cyl(mug,Vector3(0,.205,0),.085,.023,SEA,1.,48)
	G.cyl(mug,Vector3(0,.239,0),.089,.038,INK,1.,48)
	rim(mug,Vector3(0,.26,0),.081,.006,"534944","rubber",true)
	G.part(mug,Vector3(0,.262,.044),Vector3(.076,.012,.024),"111617","rubber",.006)
	emblem(mug,Vector3(0,.122,.086))
	G.collider(car,Vector3(.31,1.023,-2.345),Vector3(.743,.595,.836))

func build_seat():
	var seat=G.group(self,Vector3(-.42,0,-1.66))
	G.part(seat,Vector3(0,.752,0),Vector3(.533,.081,.525),INK,"rubber",.032)
	G.cyl(seat,Vector3(0,.864,0),.174,.208,INK,1.,40)
	G.part(seat,Vector3(0,1.006,0),Vector3(.676,.156,.714),DARK,"hide",.066)
	G.part(seat,Vector3(0,1.103,-.026),Vector3(.622,.129,.669),"bf804e","hide",.062)
	for s in [-1,1]:
		G.part(seat,Vector3(s*.265,1.13,-.02),Vector3(.081,.117,.598),"cc905c","hide",.039)
		G.part(seat,Vector3(s*.216,1.169,-.03),Vector3(.005,.003,.511),"f4c48b","hide",.001)
	var back=G.group(seat,Vector3(0,1.523,.322))
	back.rotation.x=.125
	G.part(back,Vector3.ZERO,Vector3(.658,.918,.176),DARK,"hide",.078)
	G.part(back,Vector3(0,0,-.074),Vector3(.571,.815,.103),"bd8256","hide",.051)
	for s in [-1,1]:
		G.part(back,Vector3(s*.269,0,.079),Vector3(.018,.743,.021),WOOD,"maple",.009)
		G.part(back,Vector3(s*.265,0,-.125),Vector3(.087,.76,.115),"cb8e57","hide",.04)
		G.cyl(back,Vector3(s*.125,.477,0),.015,.11,STEEL)
	G.part(back,Vector3(0,.592,0),Vector3(.472,.244,.198),"c18250","hide",.067)
	G.part(back,Vector3(0,.592,.03),Vector3(.473,.245,.009),"e2a874","hide",.004)
	lettering(back,Vector3(0,.158,.092),"DRIVE",.097,"ffe1af")
	car.control("seat",Vector3(-.42,1.54,-1.46),.53)
	car.control("seat",Vector3(-.42,1.06,-1.76),.38)
	car.control("leave",wheel.position,.29)

func build_canopy():
	var panel=G.group(self,Vector3(.867,2.705,-2.547))
	panel.rotation.x=.32
	G.part(panel,Vector3.ZERO,Vector3(.635,.223,.21),TEAL,"hide",.045)
	G.part(panel,Vector3(0,0,.103),Vector3(.563,.165,.033),DARK,"enamel",.016)
	lettering(panel,Vector3(0,.031,.122),"室内灯     12 V     风扇",.043)
	for i in 2:
		var lamp=G.part(panel,Vector3(-.166+i*.336,-.036,.122),Vector3(.067,.019,.01),SEA)
		keys[["interior","fan"][i]].append(lamp)
	lettering(panel,Vector3(0,-.038,.122),"ROADLIGHT",.026,"d6e5cc")
	# cab ceiling dome lamp: visible housing + emissive lens; the practical light lives inside the lens
	var dome=G.group(self,Vector3(.074,1.944,-1.869))
	G.cyl(dome,Vector3(0,.055,0),.090,.040,"eadcc2",1.,24)
	G.cyl(dome,Vector3(0,.028,0),.072,.014,"b58f5e",1.,24)
	dome_lens=G.cyl(dome,Vector3(0,.012,0),.062,.016,"ffdfbc",1.,24)
	dome_mat=G.paint("ffdfbc").duplicate()
	dome_mat.emission_enabled=true
	dome_mat.emission=Color("ffd8a6")
	dome_mat.emission_energy_multiplier=1.6
	dome_lens.material_override=dome_mat
	dome_light=OmniLight3D.new()
	dome_light.name="DomeLampLight"
	dome.add_child(dome_light)
	dome_light.position=Vector3(0,-.03,0)
	dome_light.light_color=Color("ffdfbc")
	dome_light.light_energy=.55
	dome_light.omni_range=1.75
	dome_light.omni_attenuation=1.2

func refresh():
	var state=[car.opened[0],car.opened[1],car.headlights,car.cabin.pieces[2].on,car.cabin.pieces[3].on,car.horn_time>0.]
	if state==previous:return
	previous=state
	for i in KEYS.size():
		var parts=keys[KEYS[i]]
		var on=state[i]
		var knob=i in [3,4]
		if knob:parts[0].rotation.z=-.69 if on else .69
		else:parts[0].position.z=-.009 if on else 0.
		for j in range(1,parts.size()):
			parts[j].material_override=G.paint("ffaf30" if on else "283b36" if knob else "93b6a9")
	if dome_light:
		dome_light.visible=state[3]
		dome_mat.emission_energy_multiplier=1.6 if state[3] else 0.0
