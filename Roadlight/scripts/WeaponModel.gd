extends RefCounted
## High-fidelity procedural first-person potato launcher builder.
## Minimalist China-Lake-inspired silhouette, project glass barrels, satin gunmetal/polymer chassis,
## polished steel/brass trim, and usable iron sights.
const G=preload("res://scripts/Geo.gd")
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
	tm.rings=28
	tm.ring_segments=8
	mi.mesh=tm
	mi.material_override=mats[mat]
	mi.layers=2
	mi.position=pos
	mi.rotation=rot
	return mi

## Clear project-glass tube with dark steel chamber at the breech, metallic lip rings and a visible potato.
static func _glass_tube(parent:Node3D,pos:Vector3,r:float,length:float,bore_r:float,potato:=true):
	var outer=G.cyl(parent,pos,r,length,"ffffff",1.0,32)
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
		_oval(parent,pos+Vector3(0,0,ch_front-bore_r*1.15),Vector3(bore_r*1.42,bore_r*1.04,bore_r*1.55),"potato")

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

static func build(parent:Node3D,b_id:String,bo_id:String,m_id:String)->Dictionary:
	_ensure_mats()
	var pump_node:Node3D=null
	var pump_base_z:=0.0
	var muzzle_z:=-.675
	# ================= common chassis =================
	# slim trigger guard & trigger
	_part(parent,Vector3(0,-.176,.070),Vector3(.022,.013,.125),"steel",.0055)
	_part(parent,Vector3(0,-.132,-.020),Vector3(.016,.088,.014),"steel",.006)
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
	_rear_sight(parent)
	# ================= barrel variants =================
	if b_id=="barrel_multi":
		muzzle_z=-.535
		# compact brace linking three glass tubes
		_part(parent,Vector3(0,.028,-.195),Vector3(.175,.155,.030),"gunmetal_dark",.012)
		var offs=[Vector2(0,.066),Vector2(-.058,-.026),Vector2(.058,-.026)]
		for o in offs:
			var cpos=Vector3(o.x,.028+o.y,-.35)
			_glass_tube(parent,cpos,.044,.34,.030,true)
			_cyl(parent,Vector3(o.x,.028+o.y,-.515),.049,.020,"brass",Vector3(PI*.5,0,0),24)
			_cyl(parent,Vector3(o.x,.028+o.y,-.200),.048,.016,"steel",Vector3(PI*.5,0,0),24)
		_cyl(parent,Vector3(0,.028+.066,-.42),.048,.030,"gunmetal_dark",Vector3(PI*.5,0,0),24)
		_front_sight(parent,-.455,.157)
	elif b_id=="barrel_pump":
		muzzle_z=-.805
		_glass_tube(parent,Vector3(0,.028,-.49),.066,.62,.044,true)
		_cyl(parent,Vector3(0,.028,-.790),.075,.026,"brass",Vector3(PI*.5,0,0),28)
		_cyl(parent,Vector3(0,.028,-.770),.072,.012,"steel",Vector3(PI*.5,0,0),28)
		# sliding pump sleeve: under-barrel grip + two slim collar bands (no clutter)
		pump_node=G.group(parent,Vector3(0,0,-.40))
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
		_cyl(parent,Vector3(0,.028,-.725),.072,.028,"gunmetal_dark",Vector3(PI*.5,0,0),28)
		_front_sight(parent,-.725,.128)
	else:
		muzzle_z=-.675
		_glass_tube(parent,Vector3(0,.028,-.43),.068,.48,.046,true)
		_cyl(parent,Vector3(0,.028,-.660),.077,.028,"brass",Vector3(PI*.5,0,0),28)
		_cyl(parent,Vector3(0,.028,-.640),.072,.012,"steel",Vector3(PI*.5,0,0),28)
		_cyl(parent,Vector3(0,.028,-.285),.071,.012,"chrome",Vector3(PI*.5,0,0),28)
		# minimalist slim polymer foregrip with brass end trim (skipped when a tube mag replaces it)
		if m_id!="mag_tube":
			_part(parent,Vector3(0,-.088,-.31),Vector3(.090,.062,.215),"polymer",.022)
			_part(parent,Vector3(0,-.120,-.398),Vector3(.086,.012,.024),"brass",.004)
			_part(parent,Vector3(0,-.120,-.300),Vector3(.086,.010,.014),"gunmetal_dark",.003)
		# front sight clamp near the muzzle
		_cyl(parent,Vector3(0,.028,-.595),.073,.026,"gunmetal_dark",Vector3(PI*.5,0,0),28)
		_front_sight(parent,-.595,.128)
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
	if m_id=="mag_tube":
		# slim armoured glass tube magazine under the barrel, four visible potatoes
		_part(parent,Vector3(0,-.074,-.19),Vector3(.078,.055,.080),"gunmetal_dark",.014)
		_glass_tube(parent,Vector3(0,-.128,-.35),.044,.40,.028,false)
		for i in 4:
			_oval(parent,Vector3(0,-.128,-.215-float(i)*.080),Vector3(.060,.060,.060),"potato")
		_cyl(parent,Vector3(0,-.128,-.555),.050,.026,"brass",Vector3(PI*.5,0,0),24)
		for zz in [-.235,-.430]:
			_part(parent,Vector3(0,-.088,zz),Vector3(.060,.050,.030),"steel",.008)
			_cyl(parent,Vector3(0,-.128,zz),.048,.012,"steel",Vector3(PI*.5,0,0),24)
	elif m_id=="mag_drum":
		# clean rotary drum (China-Lake cue): gunmetal body, brass rims, steel hub, 6 dark chambers
		_part(parent,Vector3(0,-.028,-.135),Vector3(.080,.060,.155),"gunmetal_dark",.012)
		_cyl(parent,Vector3(0,-.105,-.135),.100,.132,"gunmetal",Vector3(0,0,PI*.5),32)
		for sx in [-1,1]:
			_ring(parent,Vector3(.066*sx,-.105,-.135),.096,.109,"brass",Vector3(0,0,PI*.5))
			_ring(parent,Vector3(.067*sx,-.105,-.135),.062,.068,"steel",Vector3(0,0,PI*.5))
			_cyl(parent,Vector3(.072*sx,-.105,-.135),.026,.014,"steel",Vector3(0,0,PI*.5),20)
			for k in 6:
				var a:=TAU*float(k)/6.0
				_cyl(parent,Vector3(.072*sx,-.105+cos(a)*.061,-.135+sin(a)*.061),.019,.010,"bore",Vector3(0,0,PI*.5),16)
		for zz in [-.028,.028]:
			_ring(parent,Vector3(0,-.105,-.135+zz),.101,.107,"steel",Vector3(0,0,0))
	else:
		# single-shot breech loader: flush dark plate + round brass loading cap
		_part(parent,Vector3(.092,.030,-.085),Vector3(.010,.072,.105),"gunmetal_dark",.006)
		_cyl(parent,Vector3(.098,.030,-.085),.025,.010,"brass",Vector3(0,0,PI*.5),24)
		_cyl(parent,Vector3(.103,.030,-.085),.012,.008,"steel",Vector3(0,0,PI*.5),16)
		_part(parent,Vector3(.098,.078,-.085),Vector3(.008,.012,.032),"brass",.003)
	return {"muzzle_z":muzzle_z,"pump_node":pump_node,"pump_base_z":pump_base_z,"sight_y":SIGHT_Y}
