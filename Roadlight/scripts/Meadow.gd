extends Node3D
## Visual layer only. Share the road profile while keeping the depot clear.
const UP = Vector3.UP
const END = -GameState.DISTANCE
const WATER = -2.6
const HALF_ROAD = 6.50
var rng=RandomNumberGenerator.new()
var sun=DirectionalLight3D.new()
var sky=ShaderMaterial.new()
var env=Environment.new()
var bats={}
var meshes={}
var mats=[]
var mist=ShaderMaterial.new()
var weather_time=0.
var journey_active=false
var vehicle_z=0.

static func height(x,z):
	return natural(x,z)+GameState.elevation(z)*(1.-smoothstep(8.,21.,absf(x)))

static func natural(x,z):
	var d=absf(x)
	if d<8.:return -.045
	if x<0:
		var shore=18.+3.*sin(.072*z)+1.6*sin(.18*z)
		return -.045 - 4.*smoothstep(9.,shore+6.,d)+.33*smoothstep(9.,16.,d)*sin(.35*z+.72*d)
	var verge=10.+16.*(1.-smoothstep(14.,37.,GameState.yard_distance(z)))
	var rise=smoothstep(verge,verge+35.,d)
	return -.045+rise*(6.+3.6*sin(x*.13+z*.067)+2.1*sin(z*.18)+1.4*cos(x*.41))

func r(a,b):
	return rng.randf_range(a,b)
func pick(arr):
	return arr[rng.randi()%arr.size()]
func add_batch(k,p,size,c,b=Basis.IDENTITY):
	if not bats.has(k): bats[k]=[]
	bats[k].append([Transform3D(b*Basis.from_scale(size),p),Color(c)])
func ball(p,size,c,k="ball"):
	add_batch(k,p,size,c,Basis(UP,r(-PI,PI)))
func pole(a,b,rad,c):
	var v=b-a
	add_batch("stick",(a+b)*.5,Vector3(rad,v.length(),rad),c,Basis(Quaternion(UP,v.normalized())))
func flush():
	for k in bats:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes[k]
		mm.instance_count=bats[k].size()
		var node=MultiMeshInstance3D.new()
		node.multimesh=mm
		if k.begins_with("grass") or k=="petal":node.cast_shadow=0
		if k.begins_with("grass"):
			node.visibility_range_end=62
			node.visibility_range_end_margin=3
		for i in mm.instance_count:
			var a=bats[k][i]
			mm.set_instance_transform(i,a[0])
			mm.set_instance_color(i,a[1])
		add_child(node)
	bats.clear()
func sheet():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var x=r(-.38,.38)
		var z=r(-.38,.38)
		var s=Vector3(r(.028,.079),0,r(-.075,.075))
		var p=Vector3(x,0,z)
		var tip=p+Vector3(.27,r(.55,1.24),.09)
		var mid=p.lerp(tip,.55)-Vector3(.09,0,.035)
		var points=[p-s,p+s,mid-s*.61,mid+s*.61,tip]
		for index in [0,1,2,2,1,3,2,3,4]:
			st.set_uv(Vector2(index%2,[0.,0.,.55,.55,1.][index]))
			st.add_vertex(points[index])
	st.generate_normals()
	var mesh=st.commit()
	mesh.surface_set_material(0,mats[1])
	return mesh

func ground():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		var last=[]
		for j in range(-650,155):
			var z=float(j)
			var row=[]
			for i in range(88 if side>0 else 22):
				var x=(HALF_ROAD+i)*side
				var y=height(x,z)
				var col=Color("99c856").lerp(Color("458d51"),clamp(.42+.29*cos(x*.32+z*.11)+.18*sin(.48*z-x*.35),0.,1.))
				col=Color("d4ba80").lerp(col,smoothstep(0.,1.8,i)*smoothstep(WATER,WATER+1.2,y))
				row.append([Vector3(x,y,z),col])
			if last:
				for i in row.size()-1:
					var a=i if side>0 else i+1
					var b=i+1 if side>0 else i
					for q in [last[a],last[b],row[a],row[a],last[b],row[b]]:
						st.set_color(q[1])
						st.add_vertex(q[0])
			last=row
	st.generate_normals()
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	node.material_override=mats[0]
	add_child(node)
	var lake=MeshInstance3D.new()
	lake.mesh=PlaneMesh.new()
	lake.mesh.size=Vector2(450,1060)
	lake.position=Vector3(-226,WATER,-270)
	lake.material_override=mats[3]
	add_child(lake)

func grove(x,z,s):
	var p=Vector3(x,height(x,z)-.13,z)
	var trunk="584439"
	var top=p+Vector3(.29,3.47,0)*s
	pole(p,top,.47*s,trunk)
	var tint=pick(["87b635","6ba932","539935","b6c438","65aa48"])
	for i in 6:
		var v=Vector3(cos(i*2.4)*1.55,r(-.35,.87),sin(i*2.4)*1.55)*s
		if i==0:v=UP*1.42*s
		var a=top+v
		pole(top-UP*1.57*s,a,.19*s,trunk)
		ball(a,Vector3(3.49,2.75,3.46)*s,tint,"leaf")
		for k in 9:
			var d=Vector3(r(-1.,1.),r(-.6,.89),r(-1.,1.)).normalized()
			ball(a+d*1.43*s,Vector3(1.3,1.,1.16)*r(.5,1.17)*s,tint,"leaf")
func distant():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 3:
		var prev=[]
		for i in range(481):
			var a=i*TAU/480
			var ray=Vector3(sin(a),0,cos(a)*2.0)
			var ring=[]
			var radius=(205+j*63)*(1.+.09*sin(a*9))
			var h=18+j*25+10*sin(a*12+j*5)+6*sin(a*31+j)+2*sin(a*97)+1.4*sin(a*133)
			var base=Vector3(0,0,-270)
			for k in 13:
				var t=k/12.
				var y=lerp(-11.,h,t)
				var v=base+ray*(radius+(t-.5)*66+6*sin(a*17+j)+4*cos(a*43+t*3))+UP*y
				var c=Color("346373").lerp(Color("6887a6"),(j+t)*.3)
				if y>69+6*sin(a*33):c=Color("def4ff")
				ring.append([v,c])
			if prev:
				for k in 12:
					for u in [prev[k],ring[k],prev[k+1],prev[k+1],ring[k],ring[k+1]]:
						st.set_color(u[1])
						st.add_vertex(u[0])
			prev=ring
	st.generate_normals()
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	node.material_override=mats[4]
	node.cast_shadow=0
	add_child(node)
	for i in 70:
		var x=pick([-1,1])*r(82,122)
		var z=r(-650,93)
		var h=r(13,38)
		var w=r(15,41)
		add_batch("tower",Vector3(x,-8,z),Vector3(w,h,w),"517780")
		ball(Vector3(x,h*.5-8,z),Vector3(w*.65,h*.095,w*.67),"588358")

func dressing():
	# Clear the entrance, rear door, depot apron, turbine bases and road signs.
	for i in 137:
		var z=r(-597.,66.)
		if GameState.yard_distance(z)<21. or abs(z)<12.:continue
		grove(r(13.,51.),z,r(.71,1.91))
	for z in [-218.,-196.,-152.,-111.,-76.,-43.,-22.,14.,49.]:
		grove(r(-12.,-9.6),z,r(.82,1.28))
	for p in [Vector3(12,1.5,4),Vector3(20,1.21,-7),Vector3(12,1.42,END-16),Vector3(10,1.35,END+16),Vector3(26,1.7,END-7),Vector3(28,1.4,END+4)]:
		grove(p.x,p.z,p.y)
	for i in 900:
		var z=r(-597.,47.)
		var x=pick([-1,1])*r(8.,21.)
		if x>0 and GameState.yard_distance(z)<15:continue
		var size=r(.17,1.38)
		ball(Vector3(x,height(x,z),z),Vector3(1.4,.76,1.)*size,pick(["748073","8c907b","5c6c67"]))
	# Each section has its own visibility range to cull grass behind the driver.
	for j in range(-600,50,10):
		var key="grass"+str(j)
		meshes[key]=meshes.grass
		for i in 1530:
			var z=r(j,j+10)
			var x=pick([1,-1])*r(6.63,21.5)
			if x>0 and GameState.yard_distance(z)<14.7:continue
			var y=height(x,z)
			if y<WATER+.38:continue
			var p=Vector3(x,y-.02,z)
			var s=r(.23,.62)*smoothstep(6.58,7.85,abs(x))
			add_batch(key,p,Vector3(.81,s,.81),pick(["8ac849","7ebb44","a6cd44","66ad45"]))
			if i%19==0 and s>.24:
				var col=pick(["fffddd","ffbf15","fffbef","ec6534"])
				for a in 4:
					ball(p+Vector3(r(-.25,.25),s*r(.92,1.33),r(-.21,.21)),Vector3(.11,.082,.12),col,"petal")

func _ready():
	rng.seed=271
	for k in 5:
		var m=ShaderMaterial.new()
		m.shader=preload("res://shaders/meadow.gdshader")
		m.set_shader_parameter("kind",k)
		mats.append(m)
	for k in ["ball","leaf","petal","stick","tower"]:
		var m
		if k in ["ball","leaf","petal"]:
			m=SphereMesh.new()
			m.height=1.
			m.radial_segments=8 if k!="petal" else 4
			m.rings=5 if k!="petal" else 1
		else:
			m=CylinderMesh.new()
			m.height=1.
			m.radial_segments=12
			if k=="tower":m.top_radius=.305
		m.material=mats[2 if k=="leaf" else 4]
		meshes[k]=m
	meshes.grass=sheet()
	ground()
	distant()
	dressing()
	flush()
	var we=WorldEnvironment.new()
	we.environment=env
	add_child(we)
	sky.shader=preload("res://shaders/sky.gdshader")
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky
	env.sky.radiance_size=Sky.RADIANCE_SIZE_64
	env.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution=0
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled=true
	env.fog_sky_affect=.11
	env.fog_sun_scatter=.31
	env.fog_height=1.5
	env.fog_height_density=.045
	# Shadowed, anisotropic near-field scattering; cheap aerial perspective beyond.
	env.volumetric_fog_enabled=true
	env.volumetric_fog_length=58.
	env.volumetric_fog_detail_spread=1.7
	env.volumetric_fog_anisotropy=.68
	env.volumetric_fog_albedo=Color("f3f7ff")
	env.volumetric_fog_ambient_inject=.23
	env.volumetric_fog_sky_affect=.13
	env.volumetric_fog_temporal_reprojection_enabled=true
	env.volumetric_fog_temporal_reprojection_amount=.84
	var banks=FogVolume.new()
	banks.size=Vector3(260.,16.,820.)
	banks.position=Vector3(0,2.,-270.)
	mist.shader=preload("res://shaders/mist.gdshader")
	banks.material=mist
	add_child(banks)
	env.adjustment_enabled=true
	env.adjustment_contrast=1.055
	env.adjustment_saturation=1.10
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_white=5.
	env.glow_enabled=true
	env.glow_intensity=.55
	env.glow_hdr_threshold=1.16
	env.ssao_enabled=true
	env.ssao_radius=.68
	env.ssao_intensity=1.6
	add_child(sun)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=84.
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_split_1=.085
	sun.directional_shadow_split_2=.24
	sun.directional_shadow_split_3=.52
	sun.light_angular_distance=.65
	sun.shadow_blur=1.25

	light(8.7,0.)

func _process(dt):
	# Derive the sunlight from the vehicle position on both peers.
	if not journey_active:
		light(9.4,dt)
		return
	var hours=clampf(vehicle_z/END,0.,3.)
	light(8.7+3.8*hours,dt)

func light(hour,dt):
	weather_time+=dt
	var t=(hour-6.)*PI/12.
	var h=sin(t)
	var f=smoothstep(-.17,.33,h)
	var warm=1.-smoothstep(.12,.87,h)
	var twilight=1.-smoothstep(.05,.52,absf(h))
	var amber=warm*f
	var haze=.55+.62*warm+.18*twilight
	var dir=Vector3(cos(t),maxf(.11,absf(h)*.78),-.49).normalized()
	sun.look_at(-dir)
	sun.light_energy=.16+2.15*f
	sun.light_color=Color("92b6ff").lerp(Color("fff0cb").lerp(Color("ff9a54"),warm),f)
	sun.light_volumetric_fog_energy=1.35+.70*amber
	env.ambient_light_color=Color("788ccc").lerp(Color("a1caff"),f).lerp(Color("899cdd"),twilight*.45)
	env.ambient_light_energy=.28+.34*f
	env.fog_light_color=Color("29375c").lerp(Color("a3cbdc"),f).lerp(Color("f5a982"),twilight*.76)
	env.fog_density=.0042+.0026*haze
	env.volumetric_fog_density=.0062+.006*haze
	mist.set_shader_parameter("strength",haze)
	mist.set_shader_parameter("drift",weather_time*.43)
	sky.set_shader_parameter("sun_tint",sun.light_color)
	sky.set_shader_parameter("zenith",Color("111934").lerp(Color("237ec1"),f))
	sky.set_shader_parameter("horizon",env.fog_light_color)
	sky.set_shader_parameter("cloud",env.fog_light_color.lerp(sun.light_color,f*.94))
	sky.set_shader_parameter("shade",env.fog_light_color.lerp(env.ambient_light_color,.56).darkened(.13))
	sky.set_shader_parameter("sun",dir if h>0 else -dir)
	sky.set_shader_parameter("drift",weather_time*.013)
