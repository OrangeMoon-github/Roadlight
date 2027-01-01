extends RefCounted
## Lightweight sport marker. Panels are drawn in the side plane (z,y).
## Each edge has a separate chamfer so the broad faces stay optically flat.
const G=preload("res://scripts/Geo.gd")
const M=preload("res://scripts/WeaponModel.gd")
const INK="17222e"
const CARBON="2a3745"
const EDGE="647480"
const SHELL="ad9b79"
const ORANGE="cd602a"

static func plate(root,coords,x,width,col,r=.003,mode="enamel"):
	var path=PackedVector2Array()
	for j in range(0,coords.size(),2):path.append(Vector2(coords[j],coords[j+1])*.001)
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
	mesh.mesh=st.commit()
	mesh.material_override=G.finish(col,mode)
	root.add_child(mesh)
	return mesh

static func rivet(root,at,d=.006):
	M._cyl(root,at,d,.004,"steel",Vector3(0,0,PI*.5),12)
	M._cyl(root,at+Vector3.RIGHT*signf(at.x)*.0025,d*.52,.002,"bore",Vector3(0,0,PI*.5),6)

static func build(root,tint,compact,mod):
	M._ensure_mats()
	var accent="b39e69" if compact else ORANGE
	var shell="5c7169" if compact else SHELL
	var mag=G.group(root)
	var slide=G.group(root)
	var stock=G.group(root)
	var front=G.group(root)
	var graphite="33393a"
	# Bridge beam and crossed rear stays, open between the cheek plate and heel.
	plate(root,[-515,57,-151,91,100,89,195,50,183,-25,73,-62,-104,-53,-182,12,-505,31],0,.068,CARBON,.007,"steel")
	for s in [-1,1]:
		plate(stock,[98,75,318,70,422,37,424,13,331,39,140,46],s*.031,.021,graphite,.004,"steel")
		plate(stock,[121,32,211,-29,389,51,421,45,219,-57,199,-55,113,-3],s*.028,.019,INK,.004,"steel")
		plate(stock,[234,52,266,52,389,-37,388,-62],s*.029,.016,EDGE)
		plate(stock,[368,54,419,43,417,-73,392,-81,379,-63,397,-35,397,19,365,29],s*.038,.021,shell)
		rivet(stock,Vector3(s*.05,.034,.4))
	plate(stock,[164,81,304,81,335,55,320,37,211,44,157,58],0,.081,graphite,.006,"rubber")
	for s in [-1,1]:
		plate(stock,[186,76,304,76,319,62,311,53,201,57],s*.041,.009,shell,.003,"hide")
		rivet(stock,Vector3(.048*s,.064,.291),.005)
		G.part(stock,Vector3(.041*s,-.038,.415),Vector3(.01,.035,.012),INK,"rubber",.004)
	plate(stock,[413,43,434,38,437,-65,421,-79,411,-75],0,.096,INK,.006,"rubber")
	if compact:stock.scale.z=.77
	# Rubber grip, interrupted hand loop and short actuator.
	plate(root,[81,-24,148,-26,211,-223,191,-243,127,-236,100,-122,74,-88],0,.072,INK,.007,"rubber")
	for s in [-1,1]:
		plate(root,[97,-82,139,-77,185,-209,143,-216],s*.036,.008,CARBON)
		for i in 4:
			G.part(root,Vector3(.041*s,-.132-i*.018,.137+i*.006),Vector3(.004,.006,.038),INK,"rubber",.002).rotation.x=-.27
	plate(root,[-56,-31,-30,-49,0,-130,91,-135,109,-110,113,-141,93,-153,-16,-145],0,.027,EDGE,.004,"steel")
	plate(root,[17,-51,46,-56,50,-101,33,-112,29,-76],0,.018,EDGE)
	# Floating foregrip carried by an angled truss. Barrel and lower bow never meet in the middle.
	plate(front,[-549,10,-502,16,-432,-62,-267,-62,-157,31,-133,10,-249,-92,-453,-92],0,.062,INK,.007,"steel")
	for s in [-1,1]:
		plate(front,[-515,25,-467,17,-383,-82,-423,-82],s*.041,.017,graphite)
		plate(front,[-285,-81,-249,-80,-146,16,-207,21],s*.04,.018,shell,.004,"steel")
	plate(front,[-424,-56,-261,-56,-238,-76,-265,-99,-410,-99,-437,-79],0,.093,CARBON,.006,"rubber")
	for j in 5:
		G.part(front,Vector3(0,-.098,-.392+j*.026),Vector3(.086,.009,.012),INK,"rubber",.004)
	# Exposed satin tube, vented fore-end and a shallow ribbed top rail.
	M._cyl(front,Vector3(0,.025,-.491),.026,.493,"gunmetal_dark")
	for z in [-.622,-.577,-.521,-.472]:
		M._cyl(front,Vector3(0,.025,z),.029,.006,"steel")
	for s in [-1,1]:
		var x=s*.041
		plate(front,[-571,41,-542,79,-202,79,-155,51,-247,48,-285,61,-527,61,-556,32],x,.015,graphite,.003,"steel")
		plate(front,[-567,11,-503,4,-182,5,-161,27,-233,39,-481,20,-536,26],x,.015,shell,.003)
		for j in 3:
			plate(front,[-535+76*j,18,-512+76*j,18,-476+76*j,66,-498+76*j,66],x,.014,graphite,.002,"steel")
		for j in [0,1,2]:rivet(front,Vector3(s*.049,.015,-.503+j*.074),.004)
		G.part(front,Vector3(s*.042,-.084,-.326),Vector3(.016,.019,.184),shell,"rubber",.004)
	for i in 8:
		G.part(front,Vector3(0,-.097,-.394+i*.019),Vector3(.085,.009,.009),EDGE,"rubber",.002)
	M._cyl(front,Vector3(0,.025,-.548),.051,.039,"gunmetal_dark")
	M._cyl(front,Vector3(0,.025,-.693),.033,.127,"gunmetal_dark")
	for z in [-.719,-.692,-.665]:
		M._ring(front,Vector3(0,.025,z),.033,.036,"gunmetal_dark")
	G.cyl(front,Vector3(0,.025,-.742),.035,.023,accent).rotation.x=PI*.5
	M._cyl(front,Vector3(0,.025,-.757),.03,.012,"bore")
	if compact:front.scale.z=.83
	# Short polymer receiver. The service door, selector and fasteners sit on
	# separate planes, clear of the moving side catch.
	plate(root,[-220,50,-193,86,134,86,172,63,177,-24,117,-57,-156,-57,-204,-22],.002,.112,graphite,.006,"steel")
	plate(root,[-239,60,-194,89,116,89,165,65,156,42,-177,42],-.004,.124,shell,.004,"hide")
	plate(root,[-171,28,155,28,161,-31,130,-61,62,-61,47,-37,-156,-36],0,.121,CARBON,.005,"alloy")
	G.part(root,Vector3(0,.09,-.034),Vector3(.07,.015,.31),INK,"steel",.004)
	for j in 13:
		G.part(root,Vector3(0,.102,-.173+j*.022),Vector3(.077,.013,.015),graphite,"alloy",.003)
	for s in [-1,1]:
		plate(root,[-148,15,17,15,3,-22,-140,-22],s*.06,.008,INK,.002,"rubber")
		for i in 4:rivet(root,Vector3(s*.063,-.016+i%2*.031,.078+.053*(i/2)),.005)
		G.part(root,Vector3(s*.065,.06,-.039),Vector3(.01,.023,.19),INK,"rubber",.004)
		G.part(slide,Vector3(s*.074,.061,.014),Vector3(.022,.022,.046),EDGE,"steel",.004)
		G.part(slide,Vector3(s*.085,.061,.004),Vector3(.009,.027,.023),graphite,"rubber",.004)
		for j in 4:
			G.part(root,Vector3(s*.062,.066,.076+j*.013),Vector3(.014,.029,.005),graphite,"steel",.002).rotation.x=-.27
		M._cyl(root,Vector3(s*.066,.004,.037),.019,.012,"gunmetal_dark",Vector3(0,0,PI/2.))
		G.part(root,Vector3(s*.074,-.004,.053),Vector3(.009,.011,.047),EDGE,"alloy",.004).rotation.x=.39
		G.part(root,Vector3(s*.077,.017,.025),Vector3(.003,.007,.007),accent,"enamel",.002)
	var cassette=magazine(root,mag,tint,compact,shell,accent)
	var fluid=cassette[0]
	var leds=cassette[1]
	# Small analogue tank gauge recessed in the back left corner.
	G.part(root,Vector3(-.05,.022,.151),Vector3(.045,.055,.049),graphite,"rubber",.006)
	var dial=G.group(root,Vector3(-.066,.025,.166))
	dial.rotation.y=-.58
	var needle=M._instrument(dial,"958466","arc")
	needle.get_parent().position=Vector3.ZERO
	needle.get_parent().rotation=Vector3.ZERO
	needle.get_parent().scale=Vector3.ONE*.54
	# Floating chevron. The bridge stays below the sight line in ADS.
	var reticle=G.group(root,Vector3(0,.164,-.122))
	G.part(reticle,Vector3(0,-.047,0),Vector3(.096,.021,.063),INK,"rubber",.005)
	M._part(reticle,Vector3.ZERO,Vector3(.078,.083,.004),"glass",.002)
	for s in [-1,1]:
		G.part(reticle,Vector3(.039*s,-.006,0),Vector3(.008,.082,.032),CARBON,"steel",.003).rotation.z=-s*.08
		M._part(reticle,Vector3(s*.004,-.003,.003),Vector3(.011,.0025,.002),"hot",.0007,Vector3(0,0,-s*.58))
	for i in 3:
		G.part(root,Vector3(-.066,.008,-.072-i*.018),Vector3(.003,.01,.007),accent if mod&(1<<i) else EDGE,"steel",.001)
	return {"action":{},"head":null,"bellows":null,"rounds":[],"feeds":[],"mag":mag,"needle":needle,"rotor":G.group(mag),"stock":stock,"muzzle_z":-.633 if compact else -.763,"pump_node":null,"sight_y":.164,"spinner":G.group(root),"bolt":slide,"fluid":fluid,"leds":leds}
const DARK_SLOT="08141e"

static func magazine(root,mag,tint,compact,shell,accent):
	var sled=G.group(mag,Vector3(0,-.046,-.097))
	sled.rotation.x=.13
	var h=149 if compact else 187
	plate(root,[-183,-32,-15,-32,-24,-83,-173,-83],0,.113,INK,.006,"rubber")
	plate(root,[-177,-32,-34,-32,-40,-73,-168,-73],0,.12,shell,.005,"hide")
	# A dark polymer shell around a transparent two-column inspection port.
	plate(sled,[-60,0,59,0,59,-h+10,40,-h,-49,-h,-61,-h+18],0,.081,CARBON,.005,"hide")
	var dye=M._std(tint,.04,.29,.22)
	dye.emission_enabled=true
	dye.emission=Color(tint)
	dye.emission_energy_multiplier=.055
	var cells=[]
	var glass=M._std("303c41",.21,.23,.35)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a=.59
	var port=(h-69)*.001
	for s in [-1,1]:
		var window=G.group(sled,Vector3(.041*s,-.04-port*.5,0))
		G.part(window,Vector3.ZERO,Vector3(.006,port+.008,.066),INK,"rubber",.003)
		for i in 6:
			var y=(i/2-1)*port*.30+(i%2-.5)*.007
			var ball=G.oval(window,Vector3(.002*s,y,.014*(1 if i%2 else -1)),Vector3(.019,.028,.028),tint)
			ball.material_override=dye
			cells.append(ball)
		var pane=G.part(window,Vector3(.012*s,0,0),Vector3(.005,port,.059),DARK_SLOT,"enamel",.002)
		pane.material_override=glass
		for k in [-1,1]:
			G.part(window,Vector3(.006*s,0,k*.043),Vector3(.012,port+.012,.012),CARBON,"rubber",.004)
			G.part(window,Vector3(.007*s,k*port*.5,0),Vector3(.013,.009,.081),EDGE,"alloy",.004)
	plate(sled,[-67,-h+24,63,-h+24,66,-h+3,43,-h-9,-61,-h-9],0,.102,INK,.005,"rubber")
	for s in [-1,1]:
		G.part(sled,Vector3(.051*s,-h*.001+.008,-.017),Vector3(.004,.008,.058),accent,"enamel",.002)
	var witness=G.part(root,Vector3(-.064,-.008,-.065),Vector3(.004,.007,.071),SHELL,"enamel",.001)
	witness.material_override=dye
	return [witness,cells]
