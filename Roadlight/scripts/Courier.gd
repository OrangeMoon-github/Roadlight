extends RefCounted
## Roadside courier. Geometry in metres. Local +Y follows each limb from
## its distal joint towards its parent, keeping cuffs aligned with the wrists.
const G=preload("res://scripts/Geo.gd")
const F=preload("res://scripts/FormMesh.gd")
const INK="20343f"
const BLUE="34636a"
const IVORY="fce5b5"
const GOLD="d79546"
const LEATHER="633c32"
const PALM="302d32"
const MINT="73efcb"
var accent="da6736"
var local=false
var body
var head
var hips
var limbs=[]
var weapon
var peer_rig={}
var peer_jet
var peer_eye
var gun_pivot
var model_code=-1
var model_valve=-1
var walk=0.
var pace=0.
var previous=Vector3.INF
var shot=0.
var serial=0
var swing=0.
var field_hand
var last_swing=0
var mag_cycle=0.
var reload_elapsed=0.
var glove
var trigger
var cradle
var support_digits=[]
var sleeves=[]
var needles=[]
var backpack
var pulse=0.
var burst
var support=Vector3.ZERO
var sport_mag:Node3D

static func _band(parent,pos,r,h,color,axis=0):
	var n=G.cyl(parent,pos,r,h,color,1.,24)
	n.rotation.z=axis*PI*.5
	n.material_override=G.finish(color,"alloy")
	return n

# Rounded elliptical cross sections with independent offsets for heels,
# knuckles, the chin guard and the garment folds.
static func _shell(root,profile,color,mode="hide",roundness=.82):
	var rings=[]
	for p in profile:
		var ring=PackedVector3Array()
		for j in 24:
			var angle=TAU*j/24.
			var x=cos(angle)
			var z=-sin(angle)
			ring.append(Vector3(signf(x)*pow(absf(x),roundness)*p[1],p[0],signf(z)*pow(absf(z),roundness)*p[2]+(p[3] if p.size()>3 else 0.)))
		rings.append(ring)
	return F.loft(root,rings,G.finish(color,mode))

static func _piping(root,path,r,c,mode="hide"):
	return F.hose(root,path,r,G.finish(c,mode))

static func _span(n,a:Vector3,b:Vector3,length:float):
	var axis=b-a
	var y=axis.normalized()
	var x=Vector3.RIGHT.slide(y)
	if x.length_squared()<.002:x=Vector3.BACK.slide(y)
	x=x.normalized()
	n.transform=Transform3D(Basis(x,axis/length,x.cross(y)),a)

static func _layer(root,first,shadow=false):
	for m in root.find_children("*","MeshInstance3D",true,false):
		m.layers=2 if first else 1
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if first else (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

func _sleeve(parent,side,detail):
	var anchor=G.group(parent)
	var n=G.group(anchor)
	var bulk=1.36 if detail else 1.22
	n.scale=Vector3(bulk,1.,bulk)
	_shell(n,[[0,.041,.04],[.045,.048,.045],[.073,.057,.053],[.084,.056,.05],[.10,.066,.061],[.15,.068,.062],[.18,.065,.064],[.202,.076,.069],[.211,.074,.064],[.224,.066,.062],[.246,.074,.07],[.285,.059,.061],[.309,.03,.038]],accent)
	_shell(n,[[.004,.042,.042],[.009,.05,.05],[.066,.059,.056],[.072,.057,.053]],INK)
	for y in [.016,.057,.079]:
		_band(n,Vector3.UP*y,.051+y*.106,.006,GOLD if y<.07 else IVORY)
	_shell(n,[[.108,.068,.063],[.117,.070,.064],[.148,.071,.065],[.157,.07,.066]],IVORY)
	# Bellows are individual, uneven, padded folds narrowing into the elbow.
	for i in 5:
		var dy=.166+i*.024
		var r=.069+.009*sin(i*.92)
		var seam=G.group(n,Vector3.UP*dy)
		seam.rotation.x=.061*cos(i*1.8)
		seam.rotation.z=side*.069*sin(i*2.)
		_shell(seam,[[-.012,r*.91,r*.91],[-.004,r*1.06,r],[.005,r*1.08,r*1.05],[.012,r*.96,r*.94]],accent)
	_band(n,Vector3.UP*.087,.066,.012,INK)
	_band(n,Vector3.UP*.095,.067,.005,GOLD)
	for s in [-1,1]:
		var buckle=G.group(n,Vector3(s*.054,.039,.006))
		G.part(buckle,Vector3.ZERO,Vector3(.015,.046,.041),BLUE,"enamel",.007)
		G.part(buckle,Vector3(.009*s,0,0),Vector3(.01,.027,.021),GOLD,"alloy",.003)
	if detail:
		for i in 7:
			var tab=G.group(n)
			tab.rotation.y=i*.24-1.2
			G.part(tab,Vector3(0,.132,.071),Vector3(.009,.011,.002),accent if i%3 else INK,"hide",.001)
		for y in [.118,.145]:_band(n,Vector3.UP*y,.0705,.003,BLUE)
		_piping(n,[Vector3(.036*side,.082,-.041),Vector3(.042*side,.148,-.05),Vector3(.045*side,.206,-.053)],.0025,LEATHER)
		var dial=G.group(n,Vector3(0,.041,.055))
		dial.rotation.x=PI*.5
		for layer in [[0,.026,.012,INK],[.008,.023,.006,GOLD],[.012,.019,.004,BLUE]]:
			_band(dial,Vector3.UP*layer[0],layer[1],layer[2],layer[3])
		for i in 6:
			var a=TAU*i/6.
			G.part(dial,Vector3(sin(a)*.015,.015,cos(a)*.015),Vector3(.002,.002,.004),IVORY,"enamel",.0006).rotation.y=a
		var pointer=G.group(dial,Vector3.UP*.017)
		G.part(pointer,Vector3(0,0,.006),Vector3(.003,.003,.018),MINT,"enamel",.001)
		needles.append(pointer)
	return anchor

func make_hands(root,parts,feed=null):
	sport_mag=feed
	# The stock hand wraps around the grip. The other palm cups the actual
	# barrel/rail; finger arcs run under the shroud and turn up its far side.
	glove=G.group(root,Vector3(0,-.163,.193 if parts.barrel=="tide" else .14))
	if sport_mag:
		glove.position=Vector3(-.004,-.151,.113)
	glove.name="TriggerHand"
	glove.rotation.x=-.22
	G.part(glove,Vector3(.057,0,.021),Vector3(.058,.125,.113),PALM,"hide",.026)
	G.part(glove,Vector3(.08,0,.029),Vector3(.024,.101,.088),LEATHER,"hide",.011)
	for i in 4:
		var joint=G.group(glove,Vector3(.053,.042-i*.028,-.011))
		if i==0:trigger=joint
		if sport_mag:
			# The fingertips turn around the front edge, then lie along
			# the near side of the narrow grip. Keep the index independent.
			var end=Vector3(-.09,-.003,-.032+i*.006)
			var arc=[Vector3.ZERO,Vector3(-.004,0,-.035),Vector3(-.017,0,-.061),Vector3(-.052,0,-.069),Vector3(-.078,0,-.061),end]
			if i==0:
				end=Vector3(-.068,.036,-.108)
				arc=[Vector3.ZERO,Vector3(0,.014,-.034),Vector3(-.006,.033,-.071),Vector3(-.029,.036,-.105),end]
			_piping(joint,arc,.013,INK)
			G.oval(joint,end,Vector3.ONE*.026,INK)
			if i!=0:G.part(joint,Vector3(-.088,0,-.042+i*.004),Vector3(.012,.019,.02),LEATHER,"hide",.005)
			continue
		var tip=-.103 if i==0 else -.052
		_piping(joint,[Vector3.ZERO,Vector3(.004,0,tip+.022),Vector3(-.017,0,tip),Vector3(-.049,0,tip-.006),Vector3(-.073,0,tip+.004)],.014,INK)
		G.part(joint,Vector3(.013,0,-.019),Vector3(.014,.022,.036),LEATHER,"hide",.006)
	_piping(glove,[Vector3(.061,.017,.047),Vector3(.025,.045,.066),Vector3(-.029,.052,.054),Vector3(-.052,.05,.003),Vector3(-.052,.045,-.03)],.019,LEATHER)
	G.oval(glove,Vector3(-.052,.045,-.03),Vector3(.039,.04,.041),INK)
	var tube=parts.mag=="mag_tube"
	var wide=parts.barrel=="barrel_multi"
	var r=.058 if wide else .046
	var y=-.129 if tube else (-.093 if !wide else -.055)
	var z=-.40 if parts.barrel=="barrel_pump" else -.326
	if parts.barrel=="arc" and !tube:y=-.041
	if parts.barrel=="tide":
		y=-.217 if tube else -.194
		z=-.41
		r=.06
	if wide and !tube:r=.096
	if sport_mag:r=.032
	support=Vector3(0,-.024,-.342) if sport_mag else Vector3(0,y,z)
	cradle=G.group(root,support)
	cradle.name="SupportHand"
	G.part(cradle,Vector3(-r-.025,-.021,.008),Vector3(.068,.101,.146),PALM,"hide",.033)
	G.part(cradle,Vector3(-r-.047,-.018,.013),Vector3(.034,.092,.132),LEATHER,"hide",.016)
	for i in 4:
		var finger=G.group(cradle,Vector3(0,0,-.052+i*.031))
		support_digits.append(finger)
		var depth=.05-absf(i-1.5)*.003
		_piping(finger,[Vector3(-r-.033,-.024,0),Vector3(-r*.91,-depth,0),Vector3(-.011,-depth-.008,0),Vector3(r*.65,-depth,0),Vector3(r+.009,-.022,0),Vector3(r+.009,.016-i*.005,0)],.015,INK)
		G.oval(finger,Vector3(r+.009,.016-i*.005,0),Vector3(.03,.033,.03),INK)
		G.part(finger,Vector3(-r-.06,-.017,0),Vector3(.016,.049,.024),GOLD if i==0 else BLUE,"hide",.007)
	var thumb=.032 if sport_mag else .064
	_piping(cradle,[Vector3(-r-.028,-.005,.051),Vector3(-r-.035,thumb*.59,.032),Vector3(-r-.033,thumb-.002,-.008),Vector3(-r-.033,thumb,-.063)],.021,LEATHER)
	G.oval(cradle,Vector3(-r-.033,thumb,-.064),Vector3(.043,.044,.045),INK)
	for i in 3:
		G.part(cradle,Vector3(-r-.054,thumb-.001,-.016-i*.012),Vector3(.006,.024,.006),IVORY,"hide",.002)
	for side in [-1,1]:
		sleeves.append(_sleeve(root,side,true))
	for group in [glove,cradle,sleeves[0],sleeves[1]]:_layer(group,true)
	pose_hands(root,0.,0.,0.,0.,0.)

func pose_hands(root,kick,rack,reload_arc,eject,seat,handling=null):
	trigger.rotation.y=.29*kick
	for pointer in needles:pointer.rotation.y=lerpf(pointer.rotation.y,-.7+kick*1.2+eject*1.8,.38)
	cradle.position=support+Vector3(-.076*reload_arc,-.055*reload_arc-.12*eject+.016*seat,rack+.175*reload_arc)
	cradle.rotation=Vector3(.28*eject,.34*reload_arc,-.4*reload_arc)
	if handling:
		var fingers=handling.relax
		if handling.hand_target!=null:cradle.transform=handling.hand_target
		cradle.position.z+=.011*handling.brace-.007*kick
		cradle.rotation.x+=.16*handling.brace-.04*kick
		trigger.rotation.y-=.38*reload_arc+.21*handling.brace
		for i in support_digits.size():
			support_digits[i].rotation.z=-fingers*(.38+i*.064)
			support_digits[i].position.y=-fingers*.014
	elif sport_mag and reload_arc>0.:
		# The palm moves to the floorplate before extraction. Follow the
		# actual cassette transform until the latch seats a fresh magazine.
		var point=sport_mag.transform*sport_mag.get_meta("palm")
		var grip=smoothstep(.06,.88,reload_arc)
		cradle.position=(support+Vector3(-.106,-.08,0.)*sin(grip*PI)).lerp(point,grip)
		cradle.rotation=(sport_mag.rotation+Vector3(sport_mag.get_meta("tilt"),0.,0.))*grip
	var left=cradle.transform*Vector3(-.069 if sport_mag else -.083,-.031,.043)
	var right=glove.transform*Vector3(.064,-.033,.071)
	# The elbows are camera-relative, so a canted barrel doesn't rotate
	# the entire arm rigidly. Keep the proximal ends below the frustum.
	var inv=root.transform.affine_inverse()
	var elbow_l=Vector3(-.31,-.392,-.19)
	var elbow_r=Vector3(.402,-.414,-.11)
	if handling:
		elbow_l+=handling.left_elbow
		elbow_r+=handling.right_elbow
	_span(sleeves[0],left,inv*elbow_l,.3)
	_span(sleeves[1],right,inv*elbow_r,.3)

func build(root,is_local,id):
	local=is_local
	if id!=1:accent="278d91"
	hips=G.group(root)
	body=G.group(hips)
	_shell(body,[[-.09,.157,.117],[.018,.194,.128],[.08,.17,.108],[.14,.171,.121],[.18,.18,.123],[.31,.198,.134,-.012],[.422,.224,.134,-.01],[.491,.203,.112],[.532,.13,.094]],accent)
	_shell(body,[[.039,.19,.133],[.05,.192,.136],[.115,.182,.131],[.12,.172,.119]],LEATHER)
	G.part(body,Vector3(0,.082,-.135),Vector3(.107,.063,.018),GOLD,"alloy")
	G.part(body,Vector3(0,.082,-.147),Vector3(.065,.039,.012),INK,"enamel",.005)
	G.part(body,Vector3(0,.288,-.142),Vector3(.015,.335,.016),IVORY,"hide",.006)
	# External frame, bedroll, radio battery and crossed webbing.
	backpack=G.group(body)
	G.part(backpack,Vector3(0,.302,.173),Vector3(.355,.418,.178),INK,"hide",.054)
	G.part(backpack,Vector3(0,.303,.247),Vector3(.295,.328,.081),BLUE,"enamel",.036)
	G.part(backpack,Vector3(0,.364,.292),Vector3(.215,.113,.023),IVORY,"enamel",.011)
	for i in 4:G.part(backpack,Vector3(0,.189+.023*i,.29),Vector3(.16,.013,.012),INK,"rubber",.004)
	_band(body,Vector3(0,.51,.19),.066,.411,LEATHER,1)
	for side in [-1,1]:
		_band(body,Vector3(.123*side,.51,.19),.071,.033,GOLD,1)
		_piping(body,[Vector3(.09*side,.117,-.11),Vector3(.111*side,.325,-.131),Vector3(.143*side,.451,-.111),Vector3(.147*side,.505,-.046),Vector3(.141*side,.518,.072),Vector3(.134*side,.45,.14)],.022,INK)
		G.part(body,Vector3(.111*side,.334,-.15),Vector3(.059,.049,.017),GOLD,"alloy",.007)
		G.part(body,Vector3(.158*side,.052,-.101),Vector3(.091,.119,.084),LEATHER,"hide",.017)
		G.part(body,Vector3(.158*side,.075,-.145),Vector3(.089,.052,.021),BLUE,"hide",.009)
		var leg=G.group(root)
		var boot=G.group(leg)
		_shell(boot,[[0,.001,.001],[.002,.084,.144,-.046],[.039,.089,.157,-.048],[.051,.087,.156,-.048]],PALM,"rubber",.62)
		_shell(boot,[[.04,.087,.151,-.047],[.073,.089,.152,-.048],[.097,.083,.142,-.042],[.132,.078,.093],[.202,.075,.077],[.214,.001,.001]],LEATHER)
		_band(boot,Vector3.UP*.158,.084,.032,INK)
		for i in 3:G.part(boot,Vector3(0,.095+i*.016,-.15+i*.022),Vector3(.094,.012,.019),IVORY,"hide",.005)
		var thigh=G.group(leg)
		var shin=G.group(leg)
		_shell(thigh,[[-.061,.043,.046],[0,.087,.087],[.061,.09,.091],[.124,.084,.087],[.231,.105,.114],[.33,.107,.123],[.407,.091,.10],[.434,.005,.005]],INK)
		_shell(shin,[[.01,.06,.055],[.079,.068,.073],[.156,.079,.09,.016],[.223,.084,.09,.01],[.286,.074,.08],[.338,.079,.086],[.384,.048,.051]],BLUE)
		_band(shin,Vector3.UP*.12,.084,.029,IVORY)
		G.part(shin,Vector3(0,.327,-.064),Vector3(.148,.152,.078),INK,"rubber",.036)
		G.part(shin,Vector3(0,.33,-.106),Vector3(.112,.094,.02),accent,"enamel",.01)
		var arm=G.group(root)
		var upper=G.group(arm)
		_shell(upper,[[-.05,.035,.04],[.01,.072,.072],[.142,.082,.075],[.235,.092,.099],[.295,.087,.088],[.347,.064,.069],[.371,.001,.001]],accent)
		_band(upper,Vector3.UP*.195,.097,.042,IVORY)
		_shell(upper,[[.219,.09,.098],[.234,.108,.11],[.29,.111,.114],[.34,.094,.091],[.378,.06,.055],[.39,.001,.001]],IVORY,"enamel")
		for j in 3:_band(upper,Vector3.UP*(.067+j*.027),.088+j*.003,.012,BLUE)
		G.part(upper,Vector3(side*.107,.272,0),Vector3(.021,.072,.076),BLUE,"enamel",.01)
		G.part(upper,Vector3(side*.119,.272,0),Vector3(.007,.046,.017),GOLD,"alloy",.003)
		var fore=_sleeve(arm,side,false)
		var fist=G.group(arm)
		G.part(fist,Vector3.ZERO,Vector3(.102,.125,.121),LEATHER,"hide",.041)
		for i in 4:G.part(fist,Vector3(-side*.025,.036-i*.024,-.046),Vector3(.076,.024,.046),PALM,"hide",.011)
		limbs.append([side,boot,thigh,shin,upper,fore,fist])
		if local:_layer(arm,false,true)
	_shell(body,[[.486,.125,.122],[.51,.167,.164],[.55,.164,.154],[.571,.132,.121]],BLUE)
	_band(body,Vector3.UP*.55,.151,.014,GOLD)
	for s in [-1,1]:
		_piping(body,[Vector3(.147*s,.453,-.104),Vector3(.14*s,.482,-.174),Vector3(.213*s,.472,-.171),Vector3(.222*s,.38,-.112),Vector3(.223*s,.295,.063),Vector3(.19*s,.258,.182)],.019,INK,"rubber")
		for i in 3:_band(body,Vector3(s*.142,.45+i*.012,-.139),.028,.009,GOLD)
		G.part(backpack,Vector3(.136*s,.274,.285),Vector3(.031,.296,.034),IVORY,"enamel",.012)
		G.part(body,Vector3(.119*s,.122,-.131),Vector3(.086,.098,.053),LEATHER,"hide",.017)
		G.part(body,Vector3(.119*s,.151,-.161),Vector3(.086,.038,.015),GOLD,"alloy",.007)
	G.part(body,Vector3(0,.317,-.153),Vector3(.215,.131,.052),IVORY,"enamel",.019)
	G.part(body,Vector3(0,.318,-.182),Vector3(.176,.096,.018),INK,"rubber",.008)
	for i in 5:G.part(body,Vector3(-.058+.027*i,.321,-.194),Vector3(.018,.047,.008),MINT if i<4 else accent,"enamel",.003)
	head=G.group(body,Vector3.UP*.692)
	_shell(head,[[-.152,.002,.002],[-.145,.118,.121],[-.09,.16,.158],[.046,.173,.177],[.101,.152,.154],[.143,.1,.106],[.161,.04,.052],[.163,.001,.001]],IVORY,"enamel")
	for i in 2:
		var visor=G.oval(head,Vector3(0,-.004,-.097-i*.013),Vector3(.341-i*.021,.223-i*.021,.237),INK)
		visor.material_override=G.finish("143442" if i else "714633","enamel" if i else "alloy")
	var glass=G.oval(head,Vector3(0,-.004,-.123),Vector3(.327,.216,.249),INK)
	var film=G.paint("5accde").duplicate()
	film.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	film.albedo_color.a=.21
	film.roughness=.095
	film.clearcoat_enabled=true
	film.clearcoat=.8
	glass.material_override=film
	for s in [-1,1]:
		for r in [[.16,.082,INK],[.181,.065,accent],[.194,.038,GOLD],[.205,.025,IVORY]]:
			_band(head,Vector3(s*r[0],-.012,0),r[1],.026,r[2],1)
		G.part(head,Vector3(s*.052,-.009,-.224),Vector3(.021,.044,.014),MINT,"enamel",.007).rotation.y=-s*.23
	G.part(head,Vector3(0,.098,-.146),Vector3(.26,.033,.112),accent,"enamel")
	_piping(head,[Vector3(-.184,-.032,0),Vector3(-.203,-.072,-.056),Vector3(-.166,-.11,-.149),Vector3(-.099,-.121,-.189)],.009,INK)
	G.part(head,Vector3(-.085,-.12,-.19),Vector3(.065,.028,.027),INK,"rubber")
	if local:_layer(hips,false,true)
	gun_pivot=G.group(root)

func _weapon(code,valve=0):
	if model_code==code and model_valve==valve:return
	model_valve=valve
	model_code=code
	if is_instance_valid(weapon):weapon.queue_free()
	weapon=G.group(gun_pivot)
	var parts=preload("res://scripts/WeaponParts.gd")
	var kit=parts.DEFAULTS.duplicate()
	kit.barrel=parts.PARTS.barrel[mini(code,4)].id
	peer_rig={}
	peer_jet=null
	if code in range(37,42):peer_rig=preload("res://scripts/PaintRig.gd").build(weapon,code,valve,0)
	else:preload("res://scripts/WeaponModel.gd").build(weapon,kit.barrel,kit.body,kit.mag,kit)
	weapon.scale=Vector3.ONE*.69
	_layer(weapon,false,local)

# Use the existing confirmed paint event for remote actors. Pose serials
# alone carry no information about the current dye or point of impact.
func peer_discharge(view,id,color,point):
	if local or id!=model_code or !is_instance_valid(weapon) or !gun_pivot.visible or peer_rig.is_empty():return
	if view.global_position.distance_squared_to(weapon.global_position)>1600.:return
	if !peer_jet:
		peer_jet=preload("res://scripts/MarkerBurst.gd").new()
		weapon.add_child(peer_jet)
		peer_jet.layers=1
	peer_eye=view
	var bore=Vector3(0.,peer_rig.get("muzzle_y",.028),peer_rig.muzzle_z)
	peer_jet.emit(weapon,bore,peer_rig.spinner,id,color,point,false,serial)

func animate(p,dt):
	var pos=p.offset if p.inside else p.position
	var delta=Vector3.ZERO if !previous.is_finite() else pos-previous
	previous=pos
	var speed=Vector2(delta.x,delta.z).length()/maxf(.001,dt)
	pace=lerpf(pace,clampf(speed*.32,0.,1.),1.-exp(-dt*11.))
	walk+=dt*(5.+minf(5.,speed)*1.52)
	var seated=p.driving()
	var low=maxf(p.duck,1. if p.downed or p.knockdown_t>0. else 0.)
	if seated or p.sleeping:pace=0.
	hips.position=Vector3(0,.846-.434*low-.27*float(seated)+.023*pace*absf(sin(walk)),.099*low)
	body.rotation.x=-.19*low-.092*pace
	pulse+=dt
	backpack.position.y=sin(walk*2.-.7)*.011*pace
	body.rotation.z=.03*sin(walk)*pace+.085*sin(PI*swing)
	body.position.y=.004*sin(pulse*2.6)
	if p.downed:
		body.rotation.x=-.94
		hips.position.y=.22
	head.rotation.x=clampf(p.pitch,-.78,.83)-body.rotation.x*.7
	var bits=p.visual_pose
	var armed=(bits&1)!=0 and p.held<0 and !p.hauling and !p.downed and !seated and !p.sleeping and p.knockdown_t<=0.
	gun_pivot.visible=armed
	var current=(bits>>5)&255
	var melee=(bits>>13)&15
	shot=maxf(0.,shot-dt*7.)
	swing=maxf(0.,swing-dt/.34)
	if current!=serial and armed:shot=1.
	if melee!=last_swing and armed:swing=1.
	serial=current
	last_swing=melee
	var attack=preload("res://scripts/Handling.gd").drive((1.-swing)*.34,.117,.34)
	var pulling=(p.held>=0 or p.hauling) and !armed and !seated and !p.downed and !p.sleeping
	if pulling and !field_hand:
		field_hand=preload("res://scripts/FieldHand.gd").new()
		hips.get_parent().add_child(field_hand)
		field_hand.build(self,false)
		if local:_layer(field_hand,false,true)
	if field_hand:field_hand.visible=pulling
	if armed:
		var weapon_code=36+(bits>>17) if bits>>17 else ((bits>>1)&7)
		_weapon(weapon_code,p.life.valves[weapon_code-37] if weapon_code in range(37,42) else 0)
		reload_elapsed=reload_elapsed+dt if bits&16 else 0.
		var duration=preload("res://scripts/PaintRig.gd").Frames[weapon_code][6] if weapon_code>=37 else .88
		var u=clampf(reload_elapsed/duration,0.,1.)
		mag_cycle=smoothstep(0.,.22,u)*(1.-smoothstep(.61,.85,u))
		var reload_dip=.24*mag_cycle
		gun_pivot.position=hips.position+Vector3(.106-.13*attack,.42+.058*attack,-.16-.098*attack)
		var kick=shot*shot
		if peer_rig.has("valve"):peer_rig.valve.position.z=.018*preload("res://scripts/Handling.gd").beat((1.-shot)/7.,0.,.033,.096)
		gun_pivot.rotation=Vector3(clampf(p.pitch,-1.,1.)+.147*kick-reload_dip,.95*attack+.24*mag_cycle,.07+.75*attack-.48*mag_cycle)
		weapon.position=Vector3(0,.021*kick,-.24+.092*kick-.12*attack)
	if peer_jet and is_instance_valid(peer_eye):peer_jet.step(peer_eye,dt)
	for limb in limbs:
		var s=limb[0]
		var phase=walk+PI if s<0 else walk
		var step=cos(phase)*pace
		var ankle=Vector3(.11*s,.103+maxf(0.,sin(phase))*.093*pace,-.26*step-.32*float(seated))
		var hip=hips.position+Vector3(.099*s,0,0)
		var bend=sqrt(maxf(.0001,.379*.379-hip.distance_squared_to(ankle)*.25))
		var knee=(hip+ankle)*.5+Vector3(.12*s,0,-1.).slide((hip-ankle).normalized()).normalized()*bend
		limb[1].position=ankle-Vector3.UP*.103
		_span(limb[2],knee,hip,.39)
		_span(limb[3],ankle,knee,.34)
		var shoulder=hips.position+body.transform*Vector3(.223*s,.429,0)
		var hand=shoulder+Vector3(.071*s,-.545,.21*step-.116)
		if armed:hand=gun_pivot.transform*weapon.transform*(Vector3(.038,-.174,.15) if s>0 else Vector3(-.052,-.095,-.336))
		if armed and s<0:hand=hand.lerp(gun_pivot.transform*Vector3(-.086,-.18,-.23),mag_cycle)+Vector3(-.04,-.21,.10)*sin(PI*mag_cycle)
		elif !armed and seated:hand=shoulder+Vector3(-.056*s,-.103,-.49)
		elif p.hauling:hand=shoulder+Vector3(.046*s,-.15,-.51)
		if s<0:
			limb[6].visible=!pulling
			if pulling:
				var pitch=clampf(p.pitch,-1.22,1.22)
				hand=shoulder+Vector3(.043,0.,-.56).rotated(Vector3.RIGHT,pitch)
				field_hand.position=hand
				field_hand.rotation=Vector3(pitch-.28,-.16,-.19)
				field_hand.pose(dt,true,true,.67)
		var reach=hand-shoulder
		var out=Vector3(.66*s,-1.,.33).slide(reach.normalized()).normalized()
		var elbow=shoulder+reach*.5+out*sqrt(maxf(.001,.325*.325-reach.length_squared()*.25))
		limb[6].position=hand
		_span(limb[4],elbow,shoulder,.30)
		_span(limb[5],hand,elbow,.303)
