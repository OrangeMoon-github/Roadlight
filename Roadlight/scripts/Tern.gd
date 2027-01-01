extends RefCounted
## Lightweight sport marker. Panels are drawn in the side plane (z,y).
## Each edge has a separate chamfer so the broad faces stay optically flat.
const G=preload("res://scripts/Geo.gd")
const M=preload("res://scripts/WeaponModel.gd")
const INK="17181d"
const CARBON="35434a"
const JADE="336764"
const BRONZE="c39357"
const CREAM="e8d6ac"
const EDGE="5e5e67"
const DARK="24242b"
const ORANGE="e97232"

static func plate(root,coords,x,width,col,r=.003,mode="enamel"):
	var outline=PackedVector2Array()
	for j in range(0,coords.size(),2):outline.append(Vector2(coords[j],coords[j+1])*.001)
	# Ease only the contour corners. The long runs stay straight and the
	# bevel follows the changing outline, including around the magazine heel.
	var path=PackedVector2Array()
	for i in outline.size():
		var p=outline[i]
		var a=outline[i-1]-p
		var b=outline[(i+1)%outline.size()]-p
		var radius=minf(r*2.8,minf(a.length(),b.length())*.38)
		if radius<.003 or a.normalized().dot(b.normalized())<-.93:
			path.append(p)
			continue
		for j in 4:
			var t=j/3.
			path.append(p+radius*(a.normalized()*(1.-t)*(1.-t)+b.normalized()*t*t))
	if Geometry2D.is_polygon_clockwise(path):path.reverse()
	var bevel=minf(r,width*.43)
	var small=PackedVector2Array()
	for i in path.size():
		var u=(path[i]-path[i-1]).normalized()
		var v=(path[(i+1)%path.size()]-path[i]).normalized()
		var normal=-(u+v).orthogonal().normalized()
		small.append(path[i]+normal*bevel/maxf(.42,normal.dot(-u.orthogonal())))
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices=Geometry2D.triangulate_polygon(small)
	if indices.is_empty():
		small=path
		indices=Geometry2D.triangulate_polygon(small)
		if indices.is_empty():push_error("Invalid panel "+str(coords))
	var half=width*.5
	for s in [-1,1]:
		for j in indices.size():
			var pt=small[indices[j if s>0 else indices.size()-1-j]]
			st.set_normal(Vector3.RIGHT*s)
			st.add_vertex(Vector3(x+half*s,pt.y,pt.x))
	for i in path.size():
		var j=(i+1)%path.size()
		var n=(path[j]-path[i]).orthogonal().normalized()
		var normal=Vector3(0,n.y,n.x)
		for k in 3:
			var u=small if k==0 else path
			var v=small if k==2 else path
			var a=x+[-half,-half+bevel,half-bevel][k]
			var b=x+[-half+bevel,half-bevel,half][k]
			var pts=[Vector3(a,u[i].y,u[i].x),Vector3(b,v[i].y,v[i].x),Vector3(b,v[j].y,v[j].x),Vector3(a,u[j].y,u[j].x)]
			for t in [0,2,1,0,3,2]:
				st.set_normal((normal+Vector3.RIGHT*(k-1)).normalized())
				st.add_vertex(pts[t])
	var mesh=MeshInstance3D.new()
	st.index()
	mesh.mesh=st.commit()
	mesh.material_override=G.finish(col,mode)
	root.add_child(mesh)
	return mesh

static func rivet(root,at,d=.006):
	M._cyl(root,at,d,.004,"steel",Vector3(0,0,PI*.5),12)
	M._cyl(root,at+Vector3.RIGHT*signf(at.x)*.0025,d*.52,.002,"bore",Vector3(0,0,PI*.5),6)

# Layout is authored as a flat design sheet. Map each outline into the
# game's side plane before chamfering, keeping the animation origin fixed.
static func panel(node,points,x,w,color,r=.004,surface="alloy"):
	var shape=[]
	for i in range(0,points.size(),2):
		shape.append((820.-points[i])*.68)
		shape.append((510.-points[i+1])*.68)
	return plate(node,shape,x,w,color,r,surface)

static func pin(node,s,x,y,depth,r=.005):
	rivet(node,Vector3(s*depth,(510.-y)*.00068,(820.-x)*.00068),r)

static func build(root,tint,compact,mod):
	M._ensure_mats()
	var stock=G.group(root)
	var mag=G.group(root)
	var fore=G.group(root)
	shoulder(stock,compact)
	grip(root)
	var valve=shroud(fore,compact)
	receiver(root,mod)
	var pod=hopper(root,compact)
	var indicator=magazine(mag,tint,compact)
	sights(root)
	return {"action":{},"head":null,"bellows":null,"rounds":[],"feeds":[],
		"mag":mag,"rotor":G.group(mag),"stock":stock,
		"muzzle_z":-.633 if compact else -.763,"pump_node":null,"sight_y":.104,
		"spinner":G.group(root),"fluid":indicator[0],"leds":indicator[1],
		"pod":pod,"valve":valve,"muzzle_y":0.}

static func shoulder(node,compact):
	if compact:
		node.scale.z=.73
		node.position.z=.04
	panel(node,[154,511,600,504,609,584,439,585,412,603,197,598,160,631],0,.04,DARK,.006)
	panel(node,[152,501,172,501,180,557,216,578,204,718,229,746,211,774,155,776],0,.042,INK,.006,"hide")
	panel(node,[164,575,361,575,325,600,242,639,200,652,167,647],0,.038,DARK,.006)
	panel(node,[173,737,220,729,364,616,389,579,489,575,427,622,397,624,230,757,215,777,177,777],0,.032,DARK,.006)
	panel(node,[124,505,135,496,162,497,168,527,178,751,165,784,135,785],0,.051,INK,.006,"rubber")
	panel(node,[209,509,221,495,496,495,464,547,442,556,199,557],0,.053,"68493a",.007,"hide")
	for s in [-1,1]:
		panel(node,[499,517,581,517,581,541,557,541,551,564,455,564],s*.020,.004,CARBON,.002)
		panel(node,[252,710,371,617,380,619,259,716],s*.016,.003,INK,.001)
		panel(node,[226,536,235,518,464,518,448,536],s*.026,.002,"503a32",.0008,"hide")
		pin(node,s,544,532,.022,.004)
		for i in 3:
			G.part(node,Vector3(s*.020,-.036,.274+.053*i),Vector3(.003,.009,.043),INK,"rubber",.003)
		M._cyl(node,Vector3(s*.019,-.078,.412),.017,.009,"bore",Vector3(0,0,PI*.5))
		pin(node,s,211,624,.024,.007)
		pin(node,s,408,598,.019)
		pin(node,s,200,749,.022)
	for i in 15:
		G.part(node,Vector3(0,-.005-i*.012,.473-i*.00051),Vector3(.042,.005,.005),CARBON,"rubber",.002)

static func grip(root):
	panel(root,[566,546,797,561,780,614,736,702,720,738,684,855,714,880,710,892,559,860,642,684,651,632,613,599,579,582],0,.055,"3c3230",.01,"hide")
	panel(root,[562,850,716,880,717,892,702,899,552,873],0,.061,INK,.005,"rubber")
	panel(root,[584,877,687,895,683,910,579,891],0,.048,ORANGE,.004,"enamel")
	panel(root,[741,673,779,605,795,580,813,580,786,614,763,685,843,715,902,705,917,687,916,585,935,583,929,694,911,715,833,726,748,704],0,.028,INK,.0025)
	panel(root,[848,585,836,610,818,664,827,696,808,682,793,618,811,583],0,.016,ORANGE,.004,"enamel")
	for s in [-1,1]:
		panel(root,[593,835,651,721,672,691,715,669,651,808,633,850],s*.027,.004,INK,.002,"rubber")
		for i in 7:
			G.part(root,Vector3(.029*s,-.144-i*.011,.098+.005*i),Vector3(.002,.003,.021),CARBON,"rubber",.0008).rotation.x=.08
		panel(root,[767,688,787,614,805,592,817,592,794,627,778,682,786,696],s*.015,.003,ORANGE,.001)

static func shroud(node,compact):
	if compact:
		node.scale.z=.74
		node.position.z=-.068
	G.part(node,Vector3(0,-.011,-.267),Vector3(.052,.061,.052),INK,"alloy",.006)
	# Upper and lower silhouettes separate beyond the fore-end.
	M._cyl(node,Vector3(0,0,-.553),.014,.314,"gunmetal_dark")
	# Sliding relief collar over the air return. The guide and front block
	# stay fixed; the bronze seal is exposed as the collar cycles.
	M._cyl(node,Vector3(0,.034,-.495),.0125,.094,"gunmetal_dark")
	M._ring(node,Vector3(0,.034,-.502),.0126,.015,"brass")
	var valve=G.group(node)
	valve.name="PressureSleeve"
	M._cyl(valve,Vector3(0,.034,-.493),.016,.042,"gunmetal_dark")
	for z in [-.511,-.48,-.474]:
		M._ring(valve,Vector3(0,.034,z),.016,.017,"bore")
	M._cyl(node,Vector3(0,.034,-.53),.017,.033,"bore")
	M._cyl(node,Vector3(0,0,-.529),.022,.045,"bore")
	G.part(node,Vector3(0,.012,-.532),Vector3(.038,.065,.024),DARK,"steel",.004)
	G.part(node,Vector3(0,-.023,-.488),Vector3(.025,.006,.097),INK,"steel",.002)
	M._cyl(node,Vector3(0,0,-.712),.018,.073,"gunmetal_dark")
	for band in [[.669,.023,.029],[.696,.022,.024],[.724,.021,.024],[.741,.019,.038]]:
		M._cyl(node,Vector3(0,0,-band[0]),band[1],band[2],"bore")
	var collar=G.cyl(node,Vector3(0,0,-.654),.022,.019,CARBON,.67)
	collar.rotation.x=PI*.5
	for j in 16:
		var a=TAU*j/16.
		G.part(node,Vector3(sin(a)*.022,cos(a)*.022,-.697),Vector3(.005,.004,.024),CARBON,"alloy",.001).rotation.z=-a
	for z in [-.713,-.681,-.758]:M._ring(node,Vector3(0,0,z),.019,.022,"brass" if z==-.681 else "gunmetal_dark")
	M._cyl(node,Vector3(0,0,-.761),.016,.004,"bore")
	panel(node,[1177,488,1488,488,1488,571,1301,574,1220,597,1177,591],0,.06,DARK,.009,"hide")
	G.part(node,Vector3(0,.017,-.375),Vector3(.044,.024,.146),INK,"alloy",.003)
	panel(node,[1265,425,1479,425,1485,475,1260,475],0,.048,JADE,.007,"enamel")
	for i in 9:
		G.part(node,Vector3(0,.057,-.315-i*.015),Vector3(.045,.009,.01),INK,"steel",.002)
		G.part(node,Vector3(0,-.047,-.335-i*.012),Vector3(.047,.007,.008),INK,"rubber",.002)
	for s in [-1,1]:
		panel(node,[1181,489,1482,489,1482,534,1280,534,1224,519,1181,517],s*.029,.005,"405153",.003)
		pin(node,s,1206,508,.032,.004)
		pin(node,s,1467,552,.031,.004)
		for i in 6:
			G.part(node,Vector3(.030*s,-.030,-.342-i*.014),Vector3(.003,.012,.005),INK,"rubber",.001).rotation.x=-.38
		for v in [[-.329,.077],[-.411,.048]]:
			G.part(node,Vector3(s*.031,0,v[0]),Vector3(.008,.019,v[1]+.007),INK,"rubber",.006)
			G.part(node,Vector3(s*.034,0,v[0]),Vector3(.006,.009,v[1]),ORANGE,"enamel",.004)
		G.part(node,Vector3(s*.019,.019,-.361),Vector3(.009,.006,.031),ORANGE,"enamel",.002)
		G.part(node,Vector3(s*.019,.019,-.419),Vector3(.009,.006,.016),ORANGE,"enamel",.002)
	return valve

static func receiver(root,mod):
	panel(root,[594,506,669,483,716,439,1190,430,1265,443,1265,493,1185,496,1169,583,961,587,930,602,678,602,640,579,594,579],0,.060,DARK,.007)
	panel(root,[636,506,707,443,742,432,1148,432,1174,449,1186,485,966,487,940,508],0,.064,JADE,.006,"enamel")
	panel(root,[665,481,699,453,1141,452,1147,459,977,463,944,481],0,.067,"447674",.003,"enamel")
	panel(root,[598,506,784,505,823,477,964,476,948,520,931,557,932,589,685,589,654,564,601,560],0,.065,CARBON,.004)
	panel(root,[903,538,967,510,1159,511,1180,527,1168,577,974,577,951,597,925,597],0,.071,"38434a",.005)
	panel(root,[916,588,973,588,959,657,919,655],0,.032,INK,.004)
	G.part(root,Vector3(0,.052,-.117),Vector3(.042,.01,.33),INK,"steel",.003)
	for j in 16:
		G.part(root,Vector3(0,.06,.018-j*.019),Vector3(.046,.009,.012),DARK,"alloy",.002)
	# Recessed spine behind the rail replaces the projecting gauge.
	panel(root,[602,506,655,472,706,443,745,431,812,431,808,455,749,462,678,496],0,.048,INK,.004)
	G.part(root,Vector3(0,.055,.044),Vector3(.039,.008,.049),DARK,"steel",.003)
	for i in 4:
		G.part(root,Vector3(0,.059,.029+i*.009),Vector3(.029,.002,.003),EDGE,"alloy",.0007)
	for s in [-1,1]:
		panel(root,[728,461,749,450,887,450,877,461],s*.034,.002,INK,.0008)
		panel(root,[627,522,643,511,717,511,729,522,720,550,668,550],s*.033,.002,"303036",.0009)
		for j in 4:
			G.part(root,Vector3(s*.034,-.016,.083+j*.009),Vector3(.003,.014,.004),INK,"alloy",.001).rotation.x=-.39
		# A continuous enamel cheek with a painted horizon and rising sun.
		panel(root,[788,499,856,458,1146,455,1176,485,1158,504,916,507],s*.033,.005,JADE,.002,"enamel")
		panel(root,[838,492,861,488,1145,488,1139,492],s*.036,.001,BRONZE,.0003)
		for k in 3:
			var z=-.118+k*.011
			G.part(root,Vector3(s*.036,.021,z),Vector3(.0015,.002,.019-k*.004),CREAM,"enamel",.0005).rotation.x=.61
		var sun=G.cyl(root,Vector3(s*.036,.022,-.148),.007,.0017,CREAM,1.,24)
		sun.rotation.z=PI*.5
		for k in 3:
			G.part(root,Vector3(s*.036,.022,-.173-.01*k),Vector3(.001,.011,.003),BRONZE,"alloy",.0004).rotation.x=-.34
		panel(root,[740,516,772,499,930,508,960,524,837,538,764,558,740,546],s*.035,.006,DARK,.004)
		M._cyl(root,Vector3(s*.038,-.012,.036),.012,.006,"bore",Vector3(0,0,PI*.5))
		pin(root,s,767,528,.042,.006)
		for pos in [[621,542],[658,523],[718,521],[938,574],[1144,528],[934,644]]:
			pin(root,s,pos[0],pos[1],.036 if pos[0]>900 and pos[1]<600 else (.017 if pos[1]>600 else .033))
		G.part(root,Vector3(s*.036,-.032,-.134),Vector3(.006,.016,.031),DARK,"rubber",.003)
		for i in 3:
			G.part(root,Vector3(s*.036,-.03,-.162-.007*i),Vector3(.004,.004,.004),ORANGE if mod&(1<<i) else EDGE,"enamel",.001)

# Cross sections of the hopper run around a rounded rectangle. Using the same
# profile for the rim and shells keeps the narrow gasket continuous at the ends.
static func pod_skin(node,sections,finish,material):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COUNT=48
	for row in sections.size():
		var slice=sections[row]
		var y=slice[0]
		var r=slice[1]
		var angle=slice[2]
		for k in COUNT:
			var a=(k/12+float(k%12)/11.)*PI*.5
			var n=Vector3(cos(a),0,sin(a))
			var center=Vector3(0,y,.128 if k<24 else -.128)
			st.set_normal(n*cos(angle)+Vector3.UP*sin(angle))
			st.add_vertex(center+n*r)
			if row>0:
				var i=(row-1)*COUNT+k
				var j=(row-1)*COUNT+(k+1)%COUNT
				for idx in [i,j,i+COUNT,j,j+COUNT,i+COUNT]:st.add_index(idx)
	var mesh=MeshInstance3D.new()
	mesh.mesh=st.commit()
	mesh.material_override=G.finish(finish,material)
	node.add_child(mesh)

static func hopper(root,compact):
	var mount=G.group(root,Vector3(.012,.002,0))
	mount.name="OffsetFeed"
	mount.rotation.z=-PI*.25
	var pod=G.group(mount,Vector3(0,.098,-.087))
	pod.scale=Vector3(.78,.83,.76 if compact else .94)
	G.part(mount,Vector3(0,.041,-.098),Vector3(.024,.035,.16),DARK,"alloy",.005)
	G.part(mount,Vector3(-.012,.047,-.098),Vector3(.003,.004,.106),BRONZE,"alloy",.001)
	for z in [-.166,-.03]:
		G.part(mount,Vector3(0,.034,z),Vector3(.028,.061,.036),INK,"alloy",.005)
		G.part(mount,Vector3(0,.061,z),Vector3(.036,.012,.046),CARBON,"alloy",.004)
		rivet(mount,Vector3(-.018,.061,z))
		rivet(mount,Vector3(.018,.061,z))
	pod_skin(pod,[[-.041,0,-PI*.5],[-.041,.017,-PI*.5],[-.039,.028,-1.1],[-.033,.037,-.66],[-.025,.042,-.32],[-.016,.043,0],[.009,.043,0]],"263039","alloy")
	pod_skin(pod,[[.009,.043,0],[.0095,.044,0],[.012,.044,0],[.0125,.043,0]],INK,"rubber")
	pod_skin(pod,[[.0125,.043,0],[.022,.041,.32],[.032,.035,.8],[.039,.023,1.22],[.041,.014,PI*.5],[.041,0,PI*.5]],"315e60","enamel")
	for s in [-1,1]:G.part(pod,Vector3(s*.044,.011,0),Vector3(.0015,.0017,.235),ORANGE,"enamel",.0005)
	for band in [[.042,.025,.011],[.05,.014,.009],[.056,.018,.007]]:
		var cap=G.cyl(pod,Vector3(0,band[0],.094),band[1],band[2],INK,1.,32)
		cap.material_override=G.finish(DARK if band[0]>.05 else INK,"steel")
	var rim=G.cyl(pod,Vector3(0,.049,.094),.019,.003,BRONZE,1.,32)
	rim.material_override=G.finish(BRONZE,"alloy")
	for k in 4:
		G.part(pod,Vector3(0,.041,-.065-.011*k),Vector3(.038,.003,.004),DARK,"rubber",.001)
	G.part(pod,Vector3(0,.06,.094),Vector3(.004,.002,.022),EDGE,"alloy",.0005)
	return mount

static func magazine(mag,tint,compact):
	# The two edges share a taper and a quadratic sweep. Track the actual
	# curve for the grip anchor, spine ribs, window and toe cap.
	var length=.155 if compact else .211
	var sweep=.032 if compact else .058
	var dye=M._std(tint,.03,.32,.18)
	var balls=[]
	var spine=[]
	for i in 13:
		var u=i/12.
		var dr=sweep*(.22*u+.78*u*u)
		var center=Vector2(-.134-dr,-.044-length*u)
		var normal=Vector2(length,-sweep*(.22+1.56*u)).normalized()
		spine.append([center,normal,lerpf(.036,.034,u)])
	var shell=plate(mag,ribbon(spine,0.,1.),0,.040,"292a31",.004,"alloy")
	shell.name="MagazineShell"
	plate(mag,ribbon(spine,0.,1.06,0,2),0,.044,INK,.002,"rubber")
	for s in [-1,1]:
		plate(mag,ribbon(spine,-.22,.39,2,11),s*.020,.002,DARK,.0008,"rubber")
		plate(mag,ribbon(spine,-.73,.04,2,11),s*.020,.002,"50515a",.0007,"alloy")
		plate(mag,ribbon(spine,.51,.152,2,11),s*.020,.003,INK,.001)
		for i in range(3,11):
			var v=spine[i]
			var p=v[0]-v[1]*v[2]*.27
			G.part(mag,Vector3(s*.021,p.y,p.x),Vector3(.002,.003,.020),CARBON,"rubber",.0007).rotation.x=-v[1].angle()+.12
		for i in 6:
			var v=spine[9-i]
			var p=v[0]+v[1]*v[2]*.51
			var ball=G.oval(mag,Vector3(.0216*s,p.y,p.x),Vector3(.002,.0045,.0045),tint)
			ball.material_override=dye
			balls.append(ball)
			if i%2==0:
				var tick=p-v[1]*.010
				G.part(mag,Vector3(s*.021,tick.y,tick.x),Vector3(.0015,.0016,.006),EDGE,"alloy",.0004).rotation.x=-v[1].angle()
	var grip=spine[10]
	mag.set_meta("palm",Vector3(0,grip[0].y,grip[0].x))
	mag.set_meta("tilt",-grip[1].angle())
	var foot=spine.back()
	var boot=G.group(mag,Vector3(0,foot[0].y,foot[0].x))
	boot.rotation.x=-foot[1].angle()
	G.part(boot,Vector3.ZERO,Vector3(.046,.012,.077),INK,"rubber",.003)
	G.part(boot,Vector3(0,-.006,0),Vector3(.039,.003,.062),CARBON,"alloy",.001)
	var witness=G.part(mag,Vector3(-.023,-.070,-.138),Vector3(.002,.002,.020),EDGE,"enamel",.0007)
	witness.material_override=dye
	return [witness,balls]

static func ribbon(spine,offset,width,first=0,last=12):
	var path=[]
	for j in [0,1]:
		for i in range(first,last+1):
			var v=spine[i if j==0 else first+last-i]
			var pt=v[0]+v[1]*v[2]*(offset+(width if j==0 else -width))
			path.append_array([pt.x*1000.,pt.y*1000.])
	return path

static func sights(root):
	var sight=G.group(root,Vector3(0,.104,-.215))
	G.part(sight,Vector3(0,-.032,0),Vector3(.063,.015,.055),INK,"alloy",.004)
	M._part(sight,Vector3.ZERO,Vector3(.055,.050,.003),"glass",.002)
	for s in [-1,1]:
		plate(sight,[-32,-32,-16,8,-6,18,9,17,17,-32],s*.028,.005,INK,.002,"alloy")
		M._part(sight,Vector3(s*.004,-.003,.003),Vector3(.011,.0025,.002),"hot",.0007,Vector3(0,0,-s*.58))
