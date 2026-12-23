extends RefCounted
const G=preload("res://scripts/Geo.gd")
const TEAL="225363"
const IRON="9faaa4"
const WOOD="c58750"
const GOLD="e9a649"
const CREAM="ffebbc"

static func rod(n,a,b,r,col):
	var part=G.cyl(n,(a+b)*.5,r,a.distance_to(b),col,1.,10)
	part.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return part

static func locker(n,j):
	var width=[2.28,1.34][j]
	var count=[3,2][j]
	G.part(n,Vector3(-.036,0,0),Vector3(.361,.345,width),"865837","oak",.026)
	G.part(n,Vector3(.144,0,0),Vector3(.014,.317,width-.036),"233c40","rubber",.006)
	for i in count:
		var z=width*((i+.5)/count-.5)
		var panel=G.group(n,Vector3(.169,0,z))
		G.part(panel,Vector3.ZERO,Vector3(.042,.286,width/count-.023),"cc9963","oak",.019)
		G.part(panel,Vector3(.019,.004,0),Vector3(.014,.233,width/count-.093),"f0d8ad","hide",.007)
		for signum in [-1,1]:
			G.part(panel,Vector3(.034,-.076,.082*signum),Vector3(.023,.032,.029),"c59051","alloy",.006)
			G.part(panel,Vector3(.026,.12,(width/count-.186)*.5*signum),Vector3(.015,.023,.085),IRON,"steel",.006)
		G.part(panel,Vector3(.047,-.076,0),Vector3(.022,.022,.186),TEAL,"alloy",.009)
		for j2 in 3:
			G.part(panel,Vector3(.028,.028+j2*.02,0),Vector3(.005,.008,.186),"936642","oak",.002)
	G.part(n,Vector3(.12,-.172,0),Vector3(.04,.012,width-.09),"ffde9a","enamel",.005)

static func console_locker(n):
	G.part(n,Vector3(0,0,-.02),Vector3(.59,.495,.37),"264b51","enamel",.024)
	G.part(n,Vector3(0,0,.164),Vector3(.538,.445,.041),"bf935b","oak",.018)
	G.part(n,Vector3(0,0,.18),Vector3(.493,.406,.022),"417774","enamel")
	G.part(n,Vector3(0,.111,.192),Vector3(.196,.058,.021),"143442","rubber")
	G.part(n,Vector3(0,.125,.21),Vector3(.167,.014,.018),"e3b769","alloy",.006)
	for i in 4:
		G.part(n,Vector3(0,-.142+.035*i,.192),Vector3(.314,.012,.012),"173c48","rubber",.005)

static func trim(n):
	for side in [-1,1]:
		G.part(n,Vector3(side*1.42,1.493,3.98),Vector3(.044,.365,3.22),"c99060","oak",.012)
		for offset in [[3.09,1.44],[5.45,.28]]:
			G.part(n,Vector3(side*1.42,1.03,offset[0]),Vector3(.044,.563,offset[1]),"c99060","oak",.012)
		G.part(n,Vector3(side*1.393,1.603,3.98),Vector3(.072,.049,3.22),"79462f","oak")
		G.part(n,Vector3(side*1.394,1.44,3.98),Vector3(.012,.009,3.216),"956039","oak")
		G.part(n,Vector3(side*1.35,2.788,4.04),Vector3(.143,.12,3.03),"bb8050","oak",.032)
		G.part(n,Vector3(side*.86,2.84,1.13),Vector3(.043,.036,2.73),"c28850","oak")
	# Narrow timber ceiling seams, a woven threshold mat and a warm backsplash.
	for z in [2.59,3.61,4.63,5.46]:
		G.part(n,Vector3(0,2.848,z),Vector3(2.63,.023,.053),"d39e6c","oak",.008)
	G.part(n,Vector3(.93,.713,-.51),Vector3(.87,.012,.77),"266466","hide",.005)
	for side in [-1,1]:
		for i in 3:
			G.box(n,Vector3(.93,.72,-.51+side*(.27+i*.036)),Vector3(.84,.002,.014),"ffd498")
	G.part(n,Vector3(1.431,2.03,1.29),Vector3(.026,.84,2.26),"b87649","oak")
	for j in 7:
		G.box(n,Vector3(1.416,1.68+j*.109,1.29),Vector3(.006,.007,2.25),"8a542f")
	# Small ceramic tiles along the sink and stove, framed by a timber rail.
	for j in 2:
		for i in 15:
			G.part(n,Vector3(1.412,1.678+j*.119,.292+i*.142),Vector3(.017,.113,.136),"d1dfc1" if (i+j)%4 else "76aaa0","enamel",.007)
	G.part(n,Vector3(1.403,1.87,1.288),Vector3(.036,.024,2.228),"9a5c35","oak",.008)
	# Window sill and rail beside the bed.
	G.part(n,Vector3(-1.39,1.577,.225),Vector3(.106,.039,1.6),"bd8455","oak")
	G.part(n,Vector3(-1.42,1.319,.78),Vector3(.046,.46,2.65),"417370","hide",.02)
	for i in 11:
		G.part(n,Vector3(-1.39,1.32,-.4+i*.235),Vector3(.03,.423,.221),"508681","hide",.014)

static func kitchenette(n):
	G.part(n,Vector3(0,-.549,0),Vector3(.55,.082,1.50),"253b41")
	G.part(n,Vector3(0,-.13,0),Vector3(.60,.756,1.56),"22474a")
	G.part(n,Vector3(0,.264,0),Vector3(.67,.077,1.64),"d49658","oak",.027)
	for j in 2:
		var z=-.37+j*.517
		G.part(n,Vector3(-.307,-.124,z),Vector3(.035,.70,.493),"407f7c")
		G.part(n,Vector3(-.335,.117,z),Vector3(.017,.024,.177),"edb464","alloy",.007)
	for i in 3:
		var y=.113-i*.236
		G.part(n,Vector3(-.307,y,.526),Vector3(.035,.217,.45),"eec592","oak")
		G.part(n,Vector3(-.333,y,.526),Vector3(.018,.024,.13),TEAL,"alloy",.007)
	G.part(n,Vector3(-.306,-.125,-.716),Vector3(.036,.70,.145),"407f7c")
	# A cutting board with inlaid strips, recessed hob and burner grates.
	for i in 5:
		G.part(n,Vector3(-.244,.311,-.655+i*.113),Vector3(.106,.018,.111),"ac6a3b" if i%2 else "f6c689","oak",.006)
	for z in [.22,.503]:
		for i in 4:
			var arm=G.group(n,Vector3(.019,.357,z))
			arm.rotation.y=i*PI*.5
			G.part(arm,Vector3(.095,0,0),Vector3(.088,.02,.016),"1b2d33","steel",.005)
		G.cyl(n,Vector3(.019,.353,z),.073,.014,"0e2027",1.,30)
	# Inset basin with chrome rim and a bent mixer tap.
	G.part(n,Vector3(-.028,.309,-.407),Vector3(.452,.027,.54),"c2c4b7","steel",.012)
	G.part(n,Vector3(-.028,.323,-.407),Vector3(.383,.012,.466),"3f5b61","alloy",.006)
	G.cyl(n,Vector3(.032,.33,-.407),.039,.005,"bbc1b8")
	rod(n,Vector3(.239,.30,-.407),Vector3(.239,.535,-.407),.018,"bfc7b9")
	rod(n,Vector3(.239,.535,-.407),Vector3(.051,.535,-.407),.019,"bfc7b9")
	rod(n,Vector3(.051,.535,-.407),Vector3(.051,.486,-.407),.02,"aabfbb")
	G.cyl(n,Vector3(.239,.318,-.407),.041,.035,TEAL)
	G.part(n,Vector3(0,.314,.364),Vector3(.496,.032,.669),"182e39","alloy")
	for z in [.22,.503]:
		G.cyl(n,Vector3(.019,.334,z),.129,.012,"768988",1.,28)
		G.cyl(n,Vector3(.019,.341,z),.112,.009,"203641",1.,28)
		G.cyl(n,Vector3(-.177,.348,z),.031,.039,GOLD)

static func bed(n):
	G.part(n,Vector3(0,.092,-.988),Vector3(.836,.577,.071),"775034","oak",.027)
	for i in 6:
		G.part(n,Vector3((i-2.5)*.134,.196,-.952),Vector3(.128,.348,.05),"3d7878","hide",.024)
	# The mattress, quilt and drawers move with the floor-mounted bed.
	G.part(n,Vector3(0,-.355,0),Vector3(.71,.07,1.92),"573b2b","oak")
	G.part(n,Vector3(0,-.161,0),Vector3(.776,.324,2.01),"885435","oak")
	for side in [-1,1]:
		for j in 3:
			var z=(j-1)*.647
			G.part(n,Vector3(.393*side,-.17,z),Vector3(.034,.251,.622),"d59a60","oak")
			G.part(n,Vector3(.412*side,-.117,z),Vector3(.016,.034,.125),TEAL,"alloy")
	G.part(n,Vector3(0,.011,0),Vector3(.84,.054,2.06),"f0c489","oak",.016)
	G.part(n,Vector3(0,.12,0),Vector3(.811,.178,2.018),"fff3d8","hide",.071)
	G.part(n,Vector3(0,.241,.291),Vector3(.834,.12,1.457),"297473","hide",.053)
	G.part(n,Vector3(0,.293,-.343),Vector3(.833,.079,.236),"9ccfc1","hide",.034)
	G.part(n,Vector3(0,.289,-.726),Vector3(.664,.177,.434),"fff4dc","hide",.085)
	G.part(n,Vector3(0,.308,.69),Vector3(.837,.04,.48),"e28b43","hide",.018)
	for s in [-1,1]:
		for i in 2:
			G.part(n,Vector3(0,.329,.69+s*(.146+.042*i)),Vector3(.818,.006,.021),CREAM,"hide",.002)
	for j in 3:
		G.part(n,Vector3(.02,.38,-.734+j*.029),Vector3(.51,.007,.009),"dfb087","hide",.003)
	for i in 6:
		G.part(n,Vector3((i-2.5)*.125,.302,.09),Vector3(.006,.004,.493),"52948c","hide",.001)

static func build(n,k):
	match k:
		6,7:locker(n,k-6)
		8:console_locker(n)
		0:kitchenette(n)
		1:bed(n)
		2:
			G.cyl(n,Vector3(0,.046,0),.224,.077,TEAL,1.,40)
			G.cyl(n,Vector3(0,.003,0),.225,.031,GOLD,1.,40)
			var glass=G.oval(n,Vector3(0,-.006,0),Vector3(.386,.148,.386),CREAM)
			glass.name="Bulb"
			glass.material_override=glass.material_override.duplicate()
			glass.material_override.emission=Color("ffcc84")
			glass.material_override.emission_energy_multiplier=2.4
			var l=OmniLight3D.new()
			l.name="Light"
			l.light_color=Color("ffdb99")
			l.light_energy=2.2
			l.omni_range=4.
			l.position.y=-.21
			n.add_child(l)
		3:
			G.part(n,Vector3(-.077,0,0),Vector3(.124,.53,.53),"788677","alloy",.04)
			G.cyl(n,Vector3(-.009,0,0),.246,.084,TEAL,1.,44).rotation.z=PI/2
			var rotor=G.group(n,Vector3(.053,0,0))
			rotor.name="Rotor"
			for i in 5:
				var a=i*TAU/5.
				G.oval(rotor,Vector3(0,.121,0).rotated(Vector3.RIGHT,a),Vector3(.032,.212,.086),"cb964e").rotation.x=a+.21
			G.cyl(n,Vector3(.097,0,0),.062,.061,GOLD).rotation.z=PI/2
			for i in 8:
				var v=Vector3(0,.24,0).rotated(Vector3.RIGHT,i*PI/8)
				rod(n,Vector3(.12,0,0)-v,Vector3(.12,0,0)+v,.006,IRON)
			for r in [.123,.23]:
				var ring=TorusMesh.new()
				ring.inner_radius=r-.007
				ring.outer_radius=r+.007
				G.shape(n,ring,Vector3(.124,0,0),Vector3.ONE,IRON).rotation.z=PI/2
		4:
			G.part(n,Vector3.ZERO,Vector3(.073,.37,.3),CREAM)
			G.part(n,Vector3(.04,0,0),Vector3(.018,.29,.255),"102934","rubber")
			var l=G.sign_text(n,Vector3(.051,0,0),"22°C","89ffe4",.071,PI/2)
			l.name="Degrees"
			l.shaded=false
		5:
			for s in [-1,1]:
				for t in [-1,1]:G.part(n,Vector3(s*.136,-.024,t*.136),Vector3(.045,.38,.045),WOOD,"oak")
			G.part(n,Vector3(0,.17,0),Vector3(.42,.1,.42),GOLD,"hide",.043)

static func hammer(camera):
	var n=G.group(camera,Vector3(.277,-.22,-.48))
	G.part(n,Vector3.ZERO,Vector3(.045,.42,.048),WOOD,"oak")
	G.part(n,Vector3(0,-.086,0),Vector3(.052,.18,.057),TEAL,"rubber")
	G.part(n,Vector3(0,.196,0),Vector3(.089,.089,.232),"6b8289","steel")
	G.part(n,Vector3(0,.196,0),Vector3(.098,.1,.082),GOLD)
	n.rotation.z=-.2
	n.hide()
	return n
