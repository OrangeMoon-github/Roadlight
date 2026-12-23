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
		var left=true
		var c=4.407 if left else 3.98
		var width=2.35 if left else 3.22
		G.part(n,Vector3(side*1.42,1.493,c),Vector3(.044,.365,width),"c99060","oak",.012)
		for offset in [[3.516,.58] if left else [3.09,1.44],[5.45,.28]]:
			G.part(n,Vector3(side*1.42,1.03,offset[0]),Vector3(.044,.563,offset[1]),"c99060","oak",.012)
		G.part(n,Vector3(side*1.393,1.603,c),Vector3(.072,.049,width),"79462f","oak")
		G.part(n,Vector3(side*1.394,1.44,c),Vector3(.012,.009,width),"956039","oak")
		G.part(n,Vector3(side*1.35,2.788,4.04),Vector3(.143,.12,3.03),"bb8050","oak",.032)
		G.part(n,Vector3(side*.86,2.84,1.13),Vector3(.043,.036,2.73),"c28850","oak")
	# Narrow timber ceiling seams, a woven threshold mat and a warm backsplash.
	for z in [2.59,3.61,4.63,5.46]:
		G.part(n,Vector3(0,2.848,z),Vector3(2.63,.023,.053),"d39e6c","oak",.008).set_meta("ceiling",true)
	var tiles=G.group(n)
	tiles.set_meta("backsplash",true)
	G.part(tiles,Vector3(1.431,2.03,1.29),Vector3(.026,.84,2.26),"b87649","oak")
	for j in 7:
		G.box(tiles,Vector3(1.416,1.68+j*.109,1.29),Vector3(.006,.007,2.25),"8a542f")
	# Small ceramic tiles along the sink and stove, framed by a timber rail.
	for j in 2:
		for i in 15:
			G.part(tiles,Vector3(1.412,1.678+j*.119,.292+i*.142),Vector3(.017,.113,.136),"d1dfc1" if (i+j)%4 else "76aaa0","enamel",.007)
	G.part(tiles,Vector3(1.403,1.87,1.288),Vector3(.036,.024,2.228),"9a5c35","oak",.008)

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
		0:pass
		9,10,11,12,13,14,15:extra(n,k)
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
	for j in 7:G.part(n,Vector3(0,-.158+j*.024,0),Vector3(.055,.009,.061),"214843","rubber",.003)
	for s in [-1,1]:
		G.part(n,Vector3(0,.196,s*.124),Vector3(.082,.084,.022),"bfced1","alloy",.006)
		G.part(n,Vector3(s*.051,.196,0),Vector3(.011,.029,.029),"273843","steel",.004)
	n.rotation.z=-.2
	n.hide()
	return n

static func island(room):
	var n=room.models[0]
	for child in n.get_children():
		child.hide()
		child.queue_free()
	var transform=n.transform.affine_inverse()
	var drawer=room.pieces[9]
	var stove=room.pieces[10]
	var pos=transform*drawer.pos
	var top=transform*stove.pos
	var holes=[Rect2(pos.z-.515,pos.y-.294,1.03,.588)] if drawer.placed else []
	var mount=preload("res://scripts/Mount.gd")
	for rect in mount.subtract(Rect2(-.789,-.51,1.578,.744),holes):
		var c=rect.get_center()
		G.part(n,Vector3(-.294,c.y,c.x),Vector3(.035,rect.size.y,rect.size.x),TEAL,"enamel",.007)
	for rect in mount.subtract(Rect2(-.335,-.82,.67,1.64),[Rect2(top.x-.248,top.z-.334,.496,.668)] if stove.placed else []):
		var c=rect.get_center()
		G.part(n,Vector3(c.x,.264,c.y),Vector3(rect.size.x,.077,rect.size.y),"ddaa72","oak",.009)
	G.part(n,Vector3(0,-.55,0),Vector3(.57,.08,1.51),IRON)
	G.part(n,Vector3(.29,-.135,0),Vector3(.04,.74,1.573),TEAL)
	for s in [-1,1]:
		G.part(n,Vector3(0,-.135,s*.784),Vector3(.625,.74,.038),TEAL)
		for j in 5:G.part(n,Vector3(-.18+j*.09,-.13,s*.806),Vector3(.026,.56,.012),"467f73")
	for y in [-.49,.214]:G.part(n,Vector3(-.32,y,0),Vector3(.022,.025,1.565),GOLD,"alloy")

static func extra(n,k):
	match k:
		9:
			G.part(n,Vector3(.036,0,0),Vector3(.363,.58,1.025),IRON)
			for s in [-1,1]:
				var leaf=G.group(n,Vector3(-.159,0,s*.509))
				leaf.name="Leaf"+str(s)
				G.part(leaf,Vector3(0,0,-s*.252),Vector3(.049,.579,.502),"c88c52","oak")
				G.part(leaf,Vector3(-.026,0,-s*.252),Vector3(.012,.492,.426),"d9a86d","oak")
				G.part(leaf,Vector3(-.049,.094,-s*.45),Vector3(.03,.157,.024),GOLD,"alloy")
		10:
			G.part(n,Vector3.ZERO,Vector3(.496,.06,.668),IRON,"steel",.022)
			for z in [-.15,.15]:
				for j in 4:
					var arm=G.group(n,Vector3(.02,.044,z))
					arm.rotation.y=j*PI*.5
					G.part(arm,Vector3(.105,.002,0),Vector3(.062,.021,.014),"849999","steel")
				G.cyl(n,Vector3(.02,.032,z),.124,.009,"090f1a",1.,32)
				for r in [.047,.084]:
					var ring=TorusMesh.new()
					ring.inner_radius=r-.004
					ring.outer_radius=r+.004
					G.shape(n,ring,Vector3(.02,.04,z),Vector3.ONE,"df7044")
				G.cyl(n,Vector3(-.176,.042,z),.027,.026,GOLD)
		11:
			G.part(n,Vector3.ZERO,Vector3(.49,.86,.525),CREAM,"enamel",.04)
			for i in 2:
				G.part(n,Vector3(.25,.267 if !i else -.151,0),Vector3(.047,.287 if !i else .529,.496),TEAL)
				G.part(n,Vector3(.286,.175 if !i else .047,0),Vector3(.043,.022,.321),GOLD,"alloy")
			for j in 4:G.part(n,Vector3(.281,-.38,.117-j*.077),Vector3(.01,.025,.056),IRON)
		12:
			solar(n,Vector3(.74,.084,1.16))
		13:
			G.part(n,Vector3.ZERO,Vector3(.118,.135,2.18),CREAM)
			var sail=G.group(n)
			sail.name="Sail"
			sail.scale.x=.01
			for j in 16:
				G.part(sail,Vector3(.82,-.12,(j-7.5)*.134),Vector3(1.65,.017,.134),TEAL if j%2 else CREAM,"hide",.005).rotation.z=-.147
			G.part(sail,Vector3(1.64,-.25,0),Vector3(.06,.055,2.16),WOOD,"oak")
			for s in [-1,1]:rod(sail,Vector3(0,0,s),Vector3(1.64,-.26,s),.026,"c89052")
		14:
			build(n,3)
			G.part(n,Vector3(.136,-.208,0),Vector3(.029,.063,.144),"72ffbf")
		15:
			G.part(n,Vector3.ZERO,Vector3(.038,.45,.63),WOOD,"oak")
			G.part(n,Vector3(.02,0,0),Vector3(.01,.385,.57),"76afa1")
			G.cyl(n,Vector3(.031,.063,.108),.081,.014,GOLD).rotation.z=PI/2
			for j in 3:G.part(n,Vector3(.033,-.122+j*.033,0),Vector3(.015,.026,.561),CREAM)

static func solar(n,size):
	G.part(n,Vector3.ZERO,size,"92aaaa","alloy")
	for i in 5:
		for j in 8:
			var cell=Vector3((i-2)*size.x/5.,size.y*.5,(j-3.5)*size.z/8.)
			G.part(n,cell,Vector3(size.x*.187,.016,size.z*.119),"203957" if (j+i)%2 else "244362","alloy",.006)
			G.box(n,cell+Vector3.UP*.009,Vector3(.003,.002,size.z*.117),"94baca")
