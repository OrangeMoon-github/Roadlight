extends RefCounted
## High-fidelity procedural first-person potato launcher builder.
## Minimalist China-Lake-inspired silhouette, project glass barrels, satin gunmetal/polymer chassis,
## polished steel/brass trim, and usable iron sights.
const G=preload("res://scripts/Geo.gd")
const Form=preload("res://scripts/FormMesh.gd")
const SIGHT_Y=0.200
static var mats={}
static var _built=false

static func _std(col:String,metal:float,rough:float,coat:=0.0,coat_r:=0.25)->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(col)
	m.metallic=metal
	m.roughness=rough
	m.metallic_specular=0.55
	if coat>0.0:
		m.clearcoat_enabled=true
		m.clearcoat=coat
		m.clearcoat_roughness=coat_r
	return m

static func _ensure_mats():
	if _built:return
	_built=true
	mats["gunmetal"]=_std("354f5a",0.72,0.32,0.28,0.22)
	mats["gunmetal_dark"]=_std("1d3139",0.62,0.38,0.18,0.26)
	mats["polymer"]=_std("22363d",0.03,0.50)
	mats["polymer_soft"]=_std("192a31",0.0,0.66)
	mats["teal"]=_std("369791",0.50,0.30,0.32,0.22)
	mats["cream"]=_std("ece4d2",0.05,0.28,0.30,0.22)
	mats["brass"]=_std("d8a95c",0.95,0.20)
	mats["steel"]=_std("bccad0",0.94,0.18)
	mats["chrome"]=_std("e2eaec",1.0,0.09)
	mats["bore"]=_std("0a1418",0.75,0.35)
	mats["potato"]=_std("c58f47",0.0,0.78)
	var glow=_std("ffcb70",0.0,0.32)
	glow.emission_enabled=true
	glow.emission=Color("ffb95e")
	glow.emission_energy_multiplier=2.4
	mats["glow"]=glow
	var neon=glow.duplicate()
	neon.albedo_color=Color("4adbdc")
	neon.emission=Color("42d5fa")
	mats["ion"]=neon
	mats["copper"]=_std("ca7148",.81,.28,.3)
	var glass=ShaderMaterial.new()
	glass.shader=preload("res://shaders/glass.gdshader")
	# clear blue-tinted project glass, no sun/sky blow-out on the near-camera viewmodel
	glass.set_shader_parameter("tint",Color(0.34,0.74,0.88))
	glass.set_shader_parameter("tint_strength",0.80)
	glass.set_shader_parameter("opacity",0.050)
	glass.set_shader_parameter("edge_opacity",0.66)
	glass.set_shader_parameter("fresnel_power",2.7)
	glass.set_shader_parameter("roughness",0.04)
	glass.set_shader_parameter("refraction",0.032)
	glass.set_shader_parameter("reflection",0.18)
	glass.set_shader_parameter("sky_variation",0.0)
	glass.set_shader_parameter("sun_glint",0.0)
	glass.set_shader_parameter("ssr_strength",0.0)
	mats["glass"]=glass
	for pair in [["hot","ff903b"],["ice","67eaff"]]:
		var mat=_std(pair[1],.21,.18,.7)
		mat.emission_enabled=true
		mat.emission=Color(pair[1])
		mat.emission_energy_multiplier=1.65
		mats[pair[0]]=mat

static func _part(parent:Node3D,pos:Vector3,size:Vector3,mat:String,rad:=0.012,rot:=Vector3.ZERO)->MeshInstance3D:
	var mi=MeshInstance3D.new()
	parent.add_child(mi)
	var r=minf(rad,minf(size.x,minf(size.y,size.z))*.45)
	mi.mesh=G.rounded(size,r)
	mi.material_override=mats[mat]
	mi.layers=2
	mi.position=pos
	mi.rotation=rot
	return mi

static func _cyl(parent:Node3D,pos:Vector3,r:float,h:float,mat:String,rot:=Vector3(PI*.5,0,0),sides:=24)->MeshInstance3D:
	var mi=G.cyl(parent,pos,r,h,"ffffff",1.0,sides)
	mi.rotation=rot
	mi.material_override=mats[mat]
	mi.layers=2
	return mi

static func _oval(parent:Node3D,pos:Vector3,size:Vector3,mat:String)->MeshInstance3D:
	var mi=G.oval(parent,pos,size,"ffffff")
	mi.material_override=mats[mat]
	mi.layers=2
	return mi

static func _ring(parent:Node3D,pos:Vector3,inner:float,outer:float,mat:String,rot:=Vector3(PI*.5,0,0))->MeshInstance3D:
	var mi=MeshInstance3D.new()
	parent.add_child(mi)
	var tm=TorusMesh.new()
	tm.inner_radius=inner
	tm.outer_radius=outer
	tm.rings=40
	tm.ring_segments=12
	mi.mesh=tm
	mi.material_override=mats[mat]
	mi.layers=2
	mi.position=pos
	mi.rotation=rot
	return mi

## Clear project-glass tube with dark steel chamber at the breech, metallic lip rings and a visible potato.
static func _glass_tube(parent:Node3D,pos:Vector3,r:float,length:float,bore_r:float,potato:=true):
	var outer=G.cyl(parent,pos,r,length,"ffffff",1.0,40)
	outer.rotation.x=PI*.5
	outer.material_override=mats["glass"]
	outer.layers=2
	outer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# dark breech chamber sleeve inside the rear (+z) end
	var ch_len=length*.25
	var rear_in=length*.5-.016
	var ch_front=rear_in-ch_len
	_cyl(parent,pos+Vector3(0,0,length*.5-.016-ch_len*.5),bore_r,ch_len,"bore",Vector3(PI*.5,0,0),20)
	_ring(parent,pos+Vector3(0,0,ch_front),bore_r-.006,bore_r+.003,"steel")
	if potato:
		var round_mesh=_oval(parent,pos+Vector3(0,0,ch_front-bore_r*1.15),Vector3(bore_r*1.42,bore_r*1.04,bore_r*1.55),"potato")
		round_mesh.name="Chamber%d"%parent.get_child_count()

# Open-ended lathed sleeves keep the bore visible from either end.
static func _sleeve(parent,at,r,h,mat):
	var mesh=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.height=h
	mesh.radial_segments=40
	mesh.cap_top=false
	mesh.cap_bottom=false
	var wall=MeshInstance3D.new()
	parent.add_child(wall)
	wall.mesh=mesh
	wall.material_override=mats[mat]
	wall.position=at
	wall.rotation.x=PI*.5
	wall.layers=2

static func _crown(parent,x,y,z,r):
	var center=Vector3(x,y,z)
	_cyl(parent,center,.84*r,.004,"bore")
	_ring(parent,center+Vector3.FORWARD*.003,.74*r,.87*r,"steel")
	_ring(parent,center+Vector3.FORWARD*.004,.52*r,.57*r,"gunmetal_dark")

static func _front_sight(parent:Node3D,z:float,mount_top_y:float):
	# compact base block + slim post + honey glowing bead, all aligned to SIGHT_Y
	_part(parent,Vector3(0,mount_top_y-.010,z),Vector3(.030,.020,.044),"steel",.007)
	var bottom=mount_top_y-.002
	var post_h=SIGHT_Y-bottom-.006
	_part(parent,Vector3(0,bottom+post_h*.5,z),Vector3(.0085,post_h,.013),"gunmetal_dark",.0035)
	_oval(parent,Vector3(0,SIGHT_Y-.002,z),Vector3(.015,.015,.015),"glow")

static func _rear_sight(parent:Node3D):
	# low mount + slim tower + ghost ring aperture + small brass adjustment knob
	_part(parent,Vector3(0,.126,.10),Vector3(.052,.014,.058),"steel",.006)
	_part(parent,Vector3(0,.158,.10),Vector3(.038,.060,.038),"gunmetal_dark",.010)
	_ring(parent,Vector3(0,SIGHT_Y,.10),.0105,.0155,"steel")
	_cyl(parent,Vector3(-.027,.160,.10),.011,.012,"brass",Vector3(0,0,PI*.5),16)

static func build(parent:Node3D,b_id:String,bo_id:String,m_id:String,config:Dictionary={})->Dictionary:
	_ensure_mats()
	var db=preload("res://scripts/WeaponParts.gd")
	var kit=db.normalize(config)
	var finish=db.part("finish",kit.finish)
	# Never recolour a live gun when building a different preview.
	mats["gunmetal"]=G.finish(finish.shell,"enamel")
	mats["cream"]=G.finish(finish.trim,"enamel")
	mats["brass"]=_std(finish.metal,.84,.24,.30,.17)
	mats["wood"]=G.finish("ac6340","oak")
	mats["polymer_soft"]=G.finish("28373a","hide")
	mats["potato"]=_std(db.part("payload",kit.payload).color,.02,.68)
	var pump_node:Node3D=null
	var pump_base_z:=0.0
	var muzzle_z:=-.675
	if b_id=="arc":_bow_frame(parent)
	elif b_id=="tide":_pump_frame(parent)
	else:
		# ================= common chassis =================
		# slim trigger guard & trigger
		_part(parent,Vector3(0,-.176,.048),Vector3(.022,.013,.146),"steel",.0055)
		_part(parent,Vector3(0,-.132,-.020),Vector3(.016,.098,.014),"steel",.006)
		_part(parent,Vector3(0,-.122,.008),Vector3(.011,.052,.011),"gunmetal_dark",.004,Vector3(-.28,0,0))
		# sculpted pistol grip (no long stock, China-Lake style)
		_part(parent,Vector3(0,-.160,.135),Vector3(.078,.185,.098),"polymer_soft",.028,Vector3(-.26,0,0))
		_part(parent,Vector3(0,-.246,.183),Vector3(.088,.020,.086),"steel",.008,Vector3(-.26,0,0))
		_part(parent,Vector3(0,-.168,.186),Vector3(.018,.145,.011),"steel",.005,Vector3(-.26,0,0))
		_part(parent,Vector3(0,-.088,.118),Vector3(.086,.016,.060),"gunmetal_dark",.005,Vector3(-.26,0,0))
		# lower chassis + upper receiver (satin gunmetal, crisp chamfers)
		_part(parent,Vector3(0,-.050,.035),Vector3(.148,.085,.30),"polymer",.020)
		_part(parent,Vector3(0,.030,.035),Vector3(.178,.135,.34),"gunmetal",.028)
		_part(parent,Vector3(0,.103,.015),Vector3(.118,.032,.288),"gunmetal_dark",.012)
		# clean inset side panels (teal left / cream right) + polished metal trim strips
		_part(parent,Vector3(-.091,.030,.030),Vector3(.012,.078,.185),"cream",.006)
		_part(parent,Vector3(.091,.030,.030),Vector3(.012,.078,.185),"teal",.006)
		_part(parent,Vector3(-.089,-.024,.030),Vector3(.008,.012,.246),"brass",.004)
		_part(parent,Vector3(.089,-.024,.030),Vector3(.008,.012,.246),"steel",.004)
		_part(parent,Vector3(-.089,.074,.030),Vector3(.006,.008,.205),"steel",.003)
		_part(parent,Vector3(.089,.074,.030),Vector3(.006,.008,.205),"brass",.003)
		# tiny flush steel pins on the camera-facing side panel
		_cyl(parent,Vector3(-.098,.058,.100),.0065,.007,"steel",Vector3(0,0,PI*.5),12)
		_cyl(parent,Vector3(-.098,.058,-.038),.0065,.007,"steel",Vector3(0,0,PI*.5),12)
	# front barrel nut / receiver collar
	_cyl(parent,Vector3(0,.028,-.146),.088,.074,"gunmetal_dark",Vector3(PI*.5,0,0),28)
	_cyl(parent,Vector3(0,.028,-.170),.092,.012,"brass",Vector3(PI*.5,0,0),28)
	_cyl(parent,Vector3(0,.028,-.184),.074,.018,"steel",Vector3(PI*.5,0,0),28)
	# low-profile top rail with 5 slim steel cross ribs
	_part(parent,Vector3(0,.126,.020),Vector3(.036,.014,.292),"polymer",.005)
	for zz in [.115,.050,-.015,-.080,-.130]:
		_part(parent,Vector3(0,.134,zz),Vector3(.038,.010,.012),"steel",.003)
	# rear iron sight (ghost ring)
	var optic=G.group(parent)
	optic.name="Sight"
	if kit.sight=="iron":_rear_sight(optic)
	else:_optic(optic,kit.sight)
	var barrel=G.group(parent)
	barrel.name="Barrel"
	# ================= barrel variants =================
	var action={}
	if b_id in ["arc","tide"]:
		muzzle_z=-.708 if b_id=="arc" else -.586
		action=_arc_bow(barrel,muzzle_z) if b_id=="arc" else _salvage_pump(barrel,muzzle_z)
		if kit.sight=="iron":_front_sight(barrel,muzzle_z+.082,.122)
	elif b_id=="barrel_multi":
		muzzle_z=-.535
		# compact brace linking three glass tubes
		_part(barrel,Vector3(0,.028,-.195),Vector3(.175,.155,.030),"gunmetal_dark",.012)
		var offs=[Vector2(0,.066),Vector2(-.058,-.026),Vector2(.058,-.026)]
		for o in offs:
			var cpos=Vector3(o.x,.028+o.y,-.35)
			_glass_tube(barrel,cpos,.044,.34,.030,true)
			_cyl(barrel,Vector3(o.x,.028+o.y,-.515),.049,.020,"brass",Vector3(PI*.5,0,0),24)
			_cyl(barrel,Vector3(o.x,.028+o.y,-.200),.048,.016,"steel",Vector3(PI*.5,0,0),24)
		_cyl(barrel,Vector3(0,.028+.066,-.42),.048,.030,"gunmetal_dark",Vector3(PI*.5,0,0),24)
		for o in offs:_crown(barrel,o.x,.028+o.y,-.526,.049)
		if kit.sight=="iron":_front_sight(barrel,-.42,.157)
	elif b_id=="barrel_pump":
		muzzle_z=-.805
		_glass_tube(barrel,Vector3(0,.028,-.49),.066,.62,.044,true)
		_cyl(barrel,Vector3(0,.028,-.790),.075,.026,"brass",Vector3(PI*.5,0,0),28)
		_cyl(barrel,Vector3(0,.028,-.770),.072,.012,"steel",Vector3(PI*.5,0,0),28)
		# sliding pump sleeve: under-barrel grip + two slim collar bands (no clutter)
		pump_node=G.group(barrel,Vector3(0,0,-.40))
		pump_base_z=-.40
		_part(pump_node,Vector3(0,-.078,0),Vector3(.094,.060,.205),"polymer",.020)
		for zz in [-.066,-.022,.022,.066]:
			_part(pump_node,Vector3(0,-.078,zz),Vector3(.098,.064,.010),"gunmetal_dark",.0035)
		_part(pump_node,Vector3(0,-.074,.101),Vector3(.090,.056,.012),"brass",.004)
		_cyl(pump_node,Vector3(0,.028,-.078),.082,.022,"gunmetal_dark",Vector3(PI*.5,0,0),28)
		_cyl(pump_node,Vector3(0,.028,.078),.082,.022,"gunmetal_dark",Vector3(PI*.5,0,0),28)
		_cyl(pump_node,Vector3(0,.028,-.092),.086,.008,"steel",Vector3(PI*.5,0,0),28)
		_cyl(pump_node,Vector3(0,.028,.092),.086,.008,"brass",Vector3(PI*.5,0,0),28)
		# front sight clamped near the muzzle
		_cyl(barrel,Vector3(0,.028,-.725),.072,.028,"gunmetal_dark",Vector3(PI*.5,0,0),28)
		_crown(barrel,0.,.028,-.804,.075)
		if kit.sight=="iron":_front_sight(barrel,-.725,.115)
	else:
		muzzle_z=-.675
		_glass_tube(barrel,Vector3(0,.028,-.43),.068,.48,.046,true)
		_cyl(barrel,Vector3(0,.028,-.660),.077,.028,"brass",Vector3(PI*.5,0,0),28)
		_cyl(barrel,Vector3(0,.028,-.640),.072,.012,"steel",Vector3(PI*.5,0,0),28)
		_cyl(barrel,Vector3(0,.028,-.285),.071,.012,"chrome",Vector3(PI*.5,0,0),28)
		# minimalist slim polymer foregrip with brass end trim (skipped when a tube mag replaces it)
		if m_id!="mag_tube":
			for z in [-.285,-.39]:
				_ring(barrel,Vector3(0,.028,z),.067,.074,"brass")
				_part(barrel,Vector3(0,-.051,z),Vector3(.061,.046,.023),"gunmetal_dark",.005)
			_part(barrel,Vector3(0,-.088,-.31),Vector3(.090,.062,.215),"polymer",.022)
			_part(barrel,Vector3(0,-.120,-.398),Vector3(.086,.012,.024),"brass",.004)
			_part(barrel,Vector3(0,-.120,-.300),Vector3(.086,.010,.014),"gunmetal_dark",.003)
		# front sight clamp near the muzzle
		_cyl(barrel,Vector3(0,.028,-.595),.073,.026,"gunmetal_dark",Vector3(PI*.5,0,0),28)
		_crown(barrel,0.,.028,-.675,.077)
		if kit.sight=="iron":_front_sight(barrel,-.595,.115)
	# ================= body variants =================
	if bo_id=="body_auto":
		# compact side feed housing + brass selector + slim vent slots
		_part(parent,Vector3(-.104,.048,-.058),Vector3(.024,.076,.112),"polymer",.010)
		_part(parent,Vector3(-.117,.040,-.058),Vector3(.008,.012,.090),"brass",.004)
		_part(parent,Vector3(-.117,.063,-.058),Vector3(.006,.008,.070),"steel",.003)
		_cyl(parent,Vector3(-.094,.090,.100),.016,.012,"brass",Vector3(0,0,PI*.5),16)
		for i in 3:
			_part(parent,Vector3(.086,.040,-.040-float(i)*.026),Vector3(.006,.010,.014),"gunmetal_dark",.002)
	elif bo_id=="body_pressure":
		# sleek pressure reservoir: gunmetal cylinder, thin brass rings, steel straps & valve, feed pipe
		_cyl(parent,Vector3(-.066,.146,.005),.038,.250,"gunmetal",Vector3(PI*.5,0,0),24)
		for zz in [-.112,.122]:
			_oval(parent,Vector3(-.066,.146,zz),Vector3(.068,.068,.040),"steel")
		for zz in [-.085,.055]:
			_ring(parent,Vector3(-.066,.146,zz),.039,.045,"brass",Vector3(PI*.5,0,0))
			_cyl(parent,Vector3(-.066,.146,zz),.043,.010,"steel",Vector3(PI*.5,0,0),24)
		_part(parent,Vector3(-.066,.112,.070),Vector3(.036,.026,.085),"gunmetal_dark",.008)
		_part(parent,Vector3(-.040,.124,-.090),Vector3(.014,.014,.155),"steel",.004,Vector3(.10,0,0))
		_cyl(parent,Vector3(-.066,.184,.038),.016,.020,"brass",Vector3(0,0,0),16)
		_cyl(parent,Vector3(-.066,.190,.038),.022,.008,"steel",Vector3(0,0,0),16)
	# ================= magazine variants =================
	var mag=G.group(parent)
	mag.name="Magazine"
	if m_id=="mag_tube":
		# slim armoured glass tube magazine under the barrel, four visible potatoes
		_part(mag,Vector3(0,-.074,-.19),Vector3(.078,.055,.080),"gunmetal_dark",.014)
		_glass_tube(mag,Vector3(0,-.128,-.35),.044,.40,.028,false)
		for i in 4:
			_oval(mag,Vector3(0,-.128,-.215-float(i)*.080),Vector3(.060,.060,.060),"potato").name="Round%d"%i
		_cyl(mag,Vector3(0,-.128,-.555),.050,.026,"brass",Vector3(PI*.5,0,0),24)
		for zz in [-.235,-.430]:
			_part(mag,Vector3(0,-.088,zz),Vector3(.060,.050,.030),"steel",.008)
			_cyl(mag,Vector3(0,-.128,zz),.048,.012,"steel",Vector3(PI*.5,0,0),24)
	elif m_id=="mag_cell":
		_part(mag,Vector3(0,-.129,-.111),Vector3(.132,.193,.136),"gunmetal_dark",.028)
		for y in [-.211,-.063]:
			_part(mag,Vector3(0,y,-.111),Vector3(.143,.024,.15),"brass",.011)
		for side in [-1,1]:
			_part(mag,Vector3(.068*side,-.137,-.111),Vector3(.012,.112,.118),"gunmetal",.006)
			for i in 8:
				var at=Vector3(.076*side,-.1-.024*(i%4),-.136+(i/4)*.05)
				_part(mag,at,Vector3(.006,.018,.041),"bore",.003)
				if side<0:
					var row=G.group(mag)
					row.name="Round"+str(i)
					for s in [-1,1]:_part(row,Vector3(.08*s,at.y,at.z),Vector3(.004,.01,.03),"glow" if i==0 else "ion",.002)
	elif m_id=="mag_drum":
		# clean rotary drum (China-Lake cue): gunmetal body, brass rims, steel hub, 6 dark chambers
		_part(mag,Vector3(0,-.028,-.135),Vector3(.080,.060,.155),"gunmetal_dark",.012)
		_cyl(mag,Vector3(0,-.105,-.135),.100,.132,"gunmetal",Vector3(0,0,PI*.5),32)
		for sx in [-1,1]:
			_ring(mag,Vector3(.066*sx,-.105,-.135),.096,.109,"brass",Vector3(0,0,PI*.5))
			_ring(mag,Vector3(.067*sx,-.105,-.135),.062,.068,"steel",Vector3(0,0,PI*.5))
			_cyl(mag,Vector3(.072*sx,-.105,-.135),.026,.014,"steel",Vector3(0,0,PI*.5),20)
			for k in 6:
				var a:=TAU*float(k)/6.0
				_cyl(mag,Vector3(.072*sx,-.105+cos(a)*.061,-.135+sin(a)*.061),.019,.010,"bore",Vector3(0,0,PI*.5),16)
		for zz in [-.028,.028]:
			_ring(mag,Vector3(zz,-.105,-.135),.098,.104,"steel",Vector3(0,0,PI*.5))
	else:
		# single-shot breech loader: flush dark plate + round brass loading cap
		_part(mag,Vector3(.092,.030,-.085),Vector3(.010,.072,.105),"gunmetal_dark",.006)
		_cyl(mag,Vector3(.098,.030,-.085),.025,.010,"brass",Vector3(0,0,PI*.5),24)
		_cyl(mag,Vector3(.103,.030,-.085),.012,.008,"steel",Vector3(0,0,PI*.5),16)
		_part(mag,Vector3(.098,.078,-.085),Vector3(.008,.012,.032),"brass",.003)
	if b_id=="tide" and m_id=="mag_tube":
		for tube in mag.get_children():tube.position.y-=.088
		for z in [-.19,-.46]:
			_part(mag,Vector3(0,-.159,z),Vector3(.048,.078,.038),"brass",.01)
	var head=_processing_head(parent,kit.head,muzzle_z,b_id=="barrel_multi")
	muzzle_z-={"open":0.,"fries":.105,"brine":.155,"kettle":.22}[kit.head]
	var bellows=_bellows(parent) if bo_id=="bellows" else null
	var stock=G.group(parent)
	stock.name="Stock"
	_finish_stock(stock,kit.stock)
	var needle=_instrument(parent,finish.metal,b_id)
	# Reparent around the drum axis for physical indexing between shots.
	var rotor=G.group(mag,Vector3(0,-.105,-.135))
	if m_id=="mag_drum":
		for mi in mag.get_children():
			if mi!=rotor and mi is MeshInstance3D and absf(mi.position.x)>.05:
				mi.reparent(rotor,false)
				mi.position-=rotor.position
	var rounds=barrel.get_children().filter(func(n):return str(n.name).begins_with("Chamber"))
	var feeds=mag.get_children().filter(func(n):return str(n.name).begins_with("Round"))
	return {"action":action,"head":head,"bellows":bellows,"rounds":rounds,"feeds":feeds,"mag":mag,"needle":needle,"rotor":rotor,"stock":stock,"muzzle_z":muzzle_z,"pump_node":pump_node,"pump_base_z":pump_base_z,"sight_y":SIGHT_Y}

static func _optic(p:Node3D,id:String):
	var survey=id=="survey"
	var r=.049 if survey else .043
	var depth=.184 if survey else .028
	var center=Vector3(0,SIGHT_Y,.004)
	_part(p,Vector3(0,.148,0),Vector3(.054,.038,.119),"gunmetal_dark")
	# Open bore. A solid cylinder here would obscure the point of aim.
	if id=="iris":
		for j in 8:
			var fin=G.group(p,center)
			fin.rotation.z=j*TAU/8.
			_part(fin,Vector3(0,.047,0),Vector3(.022,.014,.044),"brass" if j%2 else "gunmetal",.006)
			_part(fin,Vector3(0,.039,.023),Vector3(.002,.009 if j%2 else .016,.002),"ion",.0008)
	if survey:_sleeve(p,center,r,depth,"gunmetal")
	for i in (5 if survey else 1):
		var z=depth*(i*.25-.5) if survey else 0.
		_ring(p,center+Vector3(0,0,z),r-.009,r+.006,"gunmetal_dark")
	for z in [-depth*.54,depth*.54]:
		_ring(p,center+Vector3(0,0,z),r-.005,r+.002,"brass")
	if survey:
		_cyl(p,center+Vector3.UP*.058,.022,.024,"steel",Vector3.ZERO)
		_cyl(p,center+Vector3.UP*.071,.025,.005,"brass",Vector3.ZERO)
		for side in [-1.,1.]:
			_part(p,center+Vector3(.023*side,0,.075),Vector3(.029,.0012,.0012),"bore")
			_part(p,center+Vector3(0,.023*side,.075),Vector3(.0012,.029,.0012),"bore")
	else:
		_oval(p,center,Vector3(.077,.077,.003),"glass")
	_oval(p,center+Vector3(0,0,.015),Vector3.ONE*.0028,"glow")

static func _finish_stock(p:Node3D,id:String):
	_part(p,Vector3(0,.026,.209),Vector3(.155,.127,.025),"gunmetal_dark",.012)
	_part(p,Vector3(0,.026,.223),Vector3(.13,.098,.009),"brass",.004)
	_part(p,Vector3(0,.026,.229),Vector3(.12,.088,.008),"gunmetal",.003)
	if id=="bare":return
	var timber=id=="walnut"
	if timber:
		_part(p,Vector3(0,-.005,.281),Vector3(.092,.096,.138),"wood",.026,Vector3(.26,0,0))
		_part(p,Vector3(0,-.046,.36),Vector3(.097,.164,.094),"wood",.032)
		_part(p,Vector3(0,.027,.337),Vector3(.099,.035,.122),"polymer_soft")
	else:
		for x in [-.041,.041]:
			_cyl(p,Vector3(x,.012,.306),.011,.17,"steel")
			_cyl(p,Vector3(x,.012,.27),.017,.077,"gunmetal_dark")
		for i in 8:_ring(p,Vector3(0,.011,.25+i*.017),.019,.024,"brass")
		_part(p,Vector3(0,-.035,.387),Vector3(.106,.168,.032),"gunmetal")
	_part(p,Vector3(0,-.039,.411),Vector3(.099,.167,.014),"brass",.006)
	_part(p,Vector3(0,-.039,.426),Vector3(.106,.174,.022),"polymer_soft",.01)

static func _instrument(p:Node3D,accent:String,id):
	# Side-mounted enamel load gauge faces the player; a separate needle moves
	# with the live magazine. Inlaid ribs catch the grazing viewmodel light.
	var dial=G.group(p,Vector3(-.107,.022,.138))
	dial.rotation.y=-.54
	_cyl(dial,Vector3.ZERO,.044,.03,"gunmetal_dark")
	_cyl(dial,Vector3(0,0,.016),.038,.006,"cream")
	_ring(dial,Vector3(0,0,.019),.036,.043,"brass")
	for j in 11:
		var a=lerpf(-1.95,1.95,j*.1)
		_part(dial,Vector3(sin(a)*.03,cos(a)*.03,.020),Vector3(.002,.008 if j%5==0 else .004,.002),"bore",.0006,Vector3(0,0,-a))
	var needle=G.group(dial,Vector3(0,0,.022))
	_part(needle,Vector3(0,.012,0),Vector3(.003,.028,.002),"bore",.0007)
	_cyl(needle,Vector3.ZERO,.005,.005,"brass")
	_oval(dial,Vector3(0,0,.026),Vector3(.076,.076,.009),"glass")
	if id in ["arc","tide"]:return needle
	for i in 6:
		_part(p,Vector3(0,.001+i*.01,.235),Vector3(.069,.004,.006),"gunmetal_dark",.0018)
	for side in [-1.,1.]:
		for i in 5:
			_part(p,Vector3(side*.04,-.121-i*.024,.122+i*.006),Vector3(.005,.005,.083),"wood",.002,Vector3(-.26,0,0))
		for x in [-.053,.053]:
			_cyl(p,Vector3(x,.026+.032*side,.235),.005,.006,"steel",Vector3(PI*.5,0,0),8)
	for side in [-1.,1.]:
		_part(p,Vector3(side*.099,.032,.046),Vector3(.005,.046,.124),"gunmetal_dark",.002)
		var badge=G.sign_text(p,Vector3(side*.103,.032,.046),"RL   /   07",accent,.024,side*PI*.5)
		badge.layers=2
		badge.shaded=false
		for z in [.151,-.097]:
			_cyl(p,Vector3(side*.09,.022,z),.012,.008,"brass",Vector3(0,0,PI*.5),12)
			_cyl(p,Vector3(side*.095,.022,z),.006,.003,"bore",Vector3(0,0,PI*.5),6)
		for i in 5:
			_part(p,Vector3(.074*side,-.055,.068-i*.026),Vector3(.009,.036,.011),"gunmetal_dark",.003,Vector3(.24,0,0))
	return needle

# Common bayonet thread. The cutter rotates a quarter turn when sighted.
static func _processing_head(parent,id:String,z:float,triple:bool):
	var stage=G.group(parent)
	stage.name="ProcessingHead"
	var nose=G.group(stage,Vector3(0,.028,z))
	if id=="open":return nose
	var r=.111 if triple else .078
	var reach=.105 if id=="fries" else .155
	var paint="steel" if id=="brine" else "gunmetal"
	_sleeve(nose,Vector3(0,0,-reach*.50),r,reach,paint)
	for end in [.003,-reach]:
		_ring(nose,Vector3(0,0,end),r-.009,r+.009,"brass")
		_ring(nose,Vector3(0,0,end-.009),r-.004,r+.002,"gunmetal_dark")
	_cyl(nose,Vector3(0,0,-reach+.007),r-.005,.004,"bore")
	for j in 12:
		var spoke=G.group(nose)
		spoke.rotation.z=TAU*j/12.
		_cyl(spoke,Vector3(0,r-.003,-reach-.006),.0035,.008,"steel",Vector3(PI*.5,0,0),6)
		if id=="fries":
			_part(spoke,Vector3(0,r,-.052),Vector3(.019,.014,.068),"wood" if j%2 else "cream",.004)
		elif id=="kettle":
			_part(spoke,Vector3(0,r,-.070),Vector3(.024,.013,.108),"gunmetal_dark",.005)
			_part(spoke,Vector3(0,r+.007,-.069),Vector3(.011,.004,.078),"hot",.002)
	if id=="fries":
		for j in [-3,-1,1,3]:
			var x=r*j*.18
			_part(nose,Vector3(x,0,-reach-.007),Vector3(.004,1.76*sqrt(r*r-x*x),.021),"steel",.001)
		for j in [-1,1]:
			_part(nose,Vector3(j*(r+.009),0,-.05),Vector3(.016,.042,.058),"brass",.006)
		return nose
	if id=="brine":
		for i in 7:
			_ring(nose,Vector3(0,0,-.025-.017*i),r-.004,r+.008,"gunmetal_dark" if i%2 else "steel")
		# Two fluted inspection vials with ice inside the glass.
		for flank in [-1,1]:
			var x=flank*(r+.019)
			var vial=G.group(nose,Vector3(x,0,-.076))
			_cyl(vial,Vector3.ZERO,.022,.120,"glass")
			_cyl(vial,Vector3.ZERO,.014,.108,"ice")
			for side in [-1,1]:
				_cyl(vial,Vector3(0,0,side*.057),.027,.022,"brass")
				_oval(vial,Vector3(0,0,side*.065),Vector3(.043,.043,.024),"gunmetal")
			for i in 5:
				_part(vial,Vector3(flank*.021,0,-.032+i*.016),Vector3(.003,.011 if i%2 else .02,.003),"cream",.001)
		_ring(nose,Vector3(0,0,-reach-.004),r*.69,r*.8,"ice")
	else:
		# Flared steam bell and a pair of squat pressure whistles.
		var bell=G.group(nose,Vector3(0,0,-reach-.033))
		_sleeve(bell,Vector3.ZERO,r,.064,"brass")
		var wall=bell.get_child(0)
		wall.mesh.bottom_radius=r*1.23
		wall.mesh.top_radius=r*.79
		_ring(bell,Vector3(0,0,-.032),r*1.17,r*1.28,"brass")
		for side in [-1,1]:
			var valve=G.group(nose,Vector3(side*(r+.022),0,-.075))
			_cyl(valve,Vector3.ZERO,.026,.097,"brass",Vector3.ZERO)
			for h in [-.037,.02,.041]:
				_cyl(valve,Vector3(0,h,0),.027,.009,"gunmetal_dark",Vector3.ZERO)
			_oval(valve,Vector3(0,.051,0),Vector3(.053,.026,.053),"wood")
	return nose

static func _bellows(parent):
	var rack=G.group(parent,Vector3(-.121,.05,.004))
	for z in [-.104,.097]:
		_part(rack,Vector3(.017,0,z),Vector3(.091,.079,.019),"brass",.008)
		_cyl(rack,Vector3(0,0,z),.049,.014,"gunmetal")
	for y in [-.034,.034]:
		_cyl(rack,Vector3(-.029,y,.003),.005,.21,"steel")
	var concertina=G.group(rack,Vector3(0,0,-.092))
	_cyl(concertina,Vector3(0,0,.087),.030,.174,"polymer_soft")
	for j in 8:
		_ring(concertina,Vector3(0,0,.011+.021*j),.024,.043,"wood" if j%2 else "polymer_soft")
	_cyl(concertina,Vector3(0,0,.18),.043,.015,"brass")
	_cyl(rack,Vector3(0,0,.105),.023,.018,"hot")
	return concertina

static func _bow_frame(p):
	# Open trigger loop and a narrow raised rail with inlaid side leaves.
	_part(p,Vector3(0,-.132,.135),Vector3(.069,.236,.076),"wood",.03,Vector3(-.41,0,0))
	_part(p,Vector3(0,-.235,.182),Vector3(.08,.028,.079),"brass",.01,Vector3(-.41,0,0))
	_part(p,Vector3(0,-.105,.029),Vector3(.016,.068,.012),"copper",.005,Vector3(-.35,0,0))
	Form.hose(p,[Vector3(0,-.055,-.035),Vector3(0,-.14,-.016),Vector3(0,-.163,.01),Vector3(0,-.17,.133)],.009,mats.brass,2)
	_part(p,Vector3(0,.02,.02),Vector3(.115,.184,.367),"gunmetal_dark",.038)
	for s in [-1,1]:
		var fin=G.group(p,Vector3(.061*s,.022,.03))
		fin.rotation.y=-PI*.5
		Form.foil(fin,[[-.187,0,0,.046,.02],[-.115,.012,0,.077,.034],[.049,.013,0,.067,.037],[.153,-.008,0,.036,.026],[.19,-.02,0,.006,.003]],mats.gunmetal,2)
		for i in 3:
			_part(p,Vector3(.096*s,.061-.019*i,.015-i*.017),Vector3(.005,.009,.126-i*.02),"ion" if i==1 else "cream",.003,Vector3(.22,0,0))
		_cyl(p,Vector3(.089*s,.014,-.089),.03,.024,"brass",Vector3(0,0,PI*.5))
		_cyl(p,Vector3(.103*s,.014,-.089),.019,.009,"ion",Vector3(0,0,PI*.5))
		_part(p,Vector3(.045*s,.107,.028),Vector3(.016,.016,.29),"brass",.006)

static func _pump_frame(p):
	# A cast iron pump casing with a loop handle and ribbed hand pad.
	_cyl(p,Vector3(0,.013,.025),.11,.34,"gunmetal")
	for z in [-.116,.105,.185]:_ring(p,Vector3(0,.013,z),.101,.117,"brass")
	for j in 5:_ring(p,Vector3(0,.013,-.056+j*.026),.106,.113,"gunmetal_dark")
	Form.hose(p,[Vector3(0,-.075,-.033),Vector3(0,-.205,-.028),Vector3(0,-.255,-.006),Vector3(0,-.279,.04),Vector3(0,-.279,.144),Vector3(0,-.248,.186),Vector3(0,-.194,.207),Vector3(0,-.047,.171)],.025,mats.copper,2)
	_part(p,Vector3(0,-.172,.195),Vector3(.086,.177,.084),"polymer_soft",.036,Vector3(-.18,0,0))
	_part(p,Vector3(0,-.131,.102),Vector3(.024,.058,.025),"brass",.008)
	for i in 5:_cyl(p,Vector3(0,-.117-i*.026,.184+i*.005),.046,.01,"wood",Vector3(-.18,0,0))

static func _arc_bow(root,z):
	var shuttle=G.group(root,Vector3(0,.028,-.315))
	var cables=[]
	for s in [-1,1]:
		_part(root,Vector3(.039*s,.022,-.443),Vector3(.034,.067,.488),"gunmetal",.014)
		_part(root,Vector3(.045*s,.059,-.437),Vector3(.017,.012,.439),"cream",.005)
		_part(root,Vector3(.058*s,.017,-.437),Vector3(.005,.012,.41),"ion",.002)
		_cyl(root,Vector3(.038*s,-.026,-.435),.014,.436,"copper")
		for i in 7:_ring(root,Vector3(.038*s,-.026,-.26-.018*i),.014,.021,"brass")
		# Swept recurve limbs are mirrored about the bore. Their tips stay clear of the optic.
		var wing=G.group(root,Vector3(0,.03,-.60))
		wing.scale.x=s
		Form.foil(wing,[[.024,0,0,.038,.055],[.14,.028,-.035,.049,.07],[.235,.058,-.005,.04,.059],[.333,.101,.11,.027,.045],[.415,.122,.174,.018,.038],[.467,.107,.163,.004,.006]],mats.gunmetal,2)
		Form.foil(wing,[[.054,.036,.01,.012,.023],[.155,.075,-.017,.014,.048],[.24,.096,.01,.009,.042],[.334,.127,.105,.008,.038],[.434,.139,.172,.003,.015]],mats.cream,2)
		Form.hose(wing,[Vector3(.035,0,.056),Vector3(.14,.025,.042),Vector3(.224,.054,.064),Vector3(.314,.092,.144),Vector3(.413,.12,.218)],.009,mats.brass,2)
		Form.hose(wing,[Vector3(.042,-.03,.012),Vector3(.146,-.01,-.016),Vector3(.223,.018,-.007),Vector3(.336,.073,.108),Vector3(.41,.102,.174)],.006,mats.ion,2)
		for x in [.103,.42]:
			var hub=Vector3(x,.026,-.018) if x<.2 else Vector3(x,.127,.165)
			for ring in [[.046,.063,"gunmetal_dark"],[.038,.077,"brass"],[.028,.082,"bore"],[.015,.088,"ion"]]:
				_cyl(wing,hub,ring[0],ring[1],ring[2],Vector3.ZERO)
		var end=Vector3(.424*s,.163,-.403)
		cables.append([_cyl(root,Vector3.ZERO,.003,1.,"ion",Vector3.ZERO,8),end])
	_cyl(shuttle,Vector3.ZERO,.059,.071,"brass")
	_ring(shuttle,Vector3.ZERO,.057,.065,"ion")
	_oval(root,Vector3(0,.033,-.402),Vector3(.073,.083,.15),"potato").name="ChamberBow"
	_cyl(root,Vector3(0,.028,z+.031),.079,.062,"gunmetal_dark")
	_crown(root,0.,.028,z,.076)
	var action={"shuttle":shuttle,"cables":cables}
	animate_action(action,0.,0.,0.,0.)
	return action

static func _salvage_pump(root,z):
	var tub=G.group(root,Vector3(0,-.012,-.35))
	tub.rotation.x=PI*.5
	Form.lathe(tub,[[-.22,.069],[-.194,.09],[-.162,.093],[-.13,.137],[-.074,.171],[.045,.177],[.105,.156],[.141,.119],[.169,.069]],mats.gunmetal,2)
	for band in [[-.186,.091],[-.117,.149],[.083,.168],[.14,.123]]:
		_ring(tub,Vector3.UP*band[0],band[1]-.008,band[1]+.009,"copper",Vector3.ZERO)
	# Port side turbine behind a domed inspection window.
	var wheel=G.group(root,Vector3(-.18,-.016,-.364))
	wheel.rotation.y=-PI*.5
	for rim in [[0.,.141,.08,"brass"],[.041,.123,.02,"gunmetal_dark"],[.053,.098,.01,"bore"]]:
		_cyl(wheel,Vector3.BACK*rim[0],rim[1],rim[2],rim[3])
	var rotor=G.group(wheel,Vector3.BACK*.063)
	for j in 8:
		var fin=G.group(rotor)
		fin.rotation.z=j*PI*.25
		Form.foil(fin,[[.014,0,0,.003,.004],[.048,.007,0,.018,.008],[.076,.022,0,.018,.007],[.09,.033,0,.004,.002]],mats.copper if j%2 else mats.hot,2)
		_cyl(wheel,Vector3(sin(j*PI*.25)*.112,cos(j*PI*.25)*.112,.054),.008,.009,"steel",Vector3(PI*.5,0,0),6)
	_cyl(rotor,Vector3.ZERO,.027,.022,"brass")
	_oval(wheel,Vector3.BACK*.054,Vector3(.21,.21,.068),"glass")
	_ring(wheel,Vector3.BACK*.062,.095,.105,"brass")
	for s in [-1,1]:
		var path=[Vector3(.086*s,-.024,.082),Vector3(.137*s,-.065,.038),Vector3(.159*s,-.144,-.048),Vector3(.169*s,-.175,-.155),Vector3(.156*s,-.163,-.255),Vector3(.118*s,-.088,-.304)]
		Form.hose(root,path,.023,mats.polymer,2)
		for i in range(1,5):
			var clip=_cyl(root,path[i],.028,.019,"copper",Vector3.ZERO)
			clip.quaternion=Quaternion(Vector3.UP,(path[i+1]-path[i-1]).normalized())
		_cyl(root,Vector3(.078*s,.121,-.342),.026,.216,"brass")
		_cyl(root,Vector3(.078*s,.121,-.34),.029,.139,"polymer_soft")
	_cyl(root,Vector3(0,.028,z+.048),.081,.101,"gunmetal_dark")
	_crown(root,0.,.028,z,.084)
	_oval(root,Vector3(.15,0,-.345),Vector3(.113,.178,.165),"potato").name="ChamberPump"
	return {"impeller":rotor}

static func animate_action(action,dt,kick,pressure,loading):
	if action.has("shuttle"):
		var block=action.shuttle
		block.position.z=-.315-.324*clampf(kick*1.6+loading*.22,0.,1.)+.06*pressure
		for pair in action.cables:
			var delta=pair[1]-block.position
			pair[0].position=block.position+delta*.5
			pair[0].basis=Basis(Quaternion(Vector3.UP,delta.normalized()))*Basis.from_scale(Vector3(.003,delta.length(),.003))
	elif action.has("impeller"):
		var speed=action.get("speed",1.6)
		var target=1.6+21.*kick+pressure*6.+loading*9.
		action.speed=lerpf(speed,target,1.-exp(-dt*(22. if target>speed else 3.7)))
		action.impeller.rotation.z+=dt*action.speed
