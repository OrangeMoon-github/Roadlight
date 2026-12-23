extends Node3D
const G = preload("res://scripts/Geo.gd")
var END = -GameState.DISTANCE
var rotors = []
var meadow=preload("res://scripts/Meadow.gd").new()
var yard
var post
var sand
var last_road=[]

func _ready():
	add_child(meadow)
	build_road()
	# Staggered wheel tracks on the flat approach to the first hill.
	test_hump(Vector3(1.41,0,-11.))
	test_hump(Vector3(-1.41,0,-15.))
	for side in [-1,1]:
		for i in range(-4,50):
			var z=-12.*i
			var y=GameState.elevation(z)
			if side<0 or GameState.yard_distance(z)>18.:
				G.box(self,Vector3(5.95*side,y+.43,z),Vector3(.14,.9,.17),"f6e2bc")
				G.box(self,Vector3(5.95*side,y+.71,z),Vector3(.15,.18,.18),"ac4332")
			if side<0 and i%2==0:
				pole(Vector3(-8.5,GameState.elevation(z-6),z-6))
		for i in 6:
			turbine(Vector3(side*(31+12*(i%3)),-4,64 if i==0 else 26-109*i))
	for i in GameState.STOPS:
		END=-GameState.DISTANCE*(i+1)
		build_yard()
		post.text="SCRAP   /   %02d"%(i+1)
		for d in [45,105,153]:
			var z=-i*GameState.DISTANCE-d
			var p=Vector3(6.7,GameState.elevation(z),z)
			G.box(self,p+Vector3(0,1.4,0),Vector3(.14,2.8,.16),"683f37")
			G.box(self,p+Vector3(0,2.35,0),Vector3(2.8,1.35,.11),"fff9d6")
			G.box(self,p+Vector3(0,2.35,.057),Vector3(2.7,1.25,.02),"146367")
			G.sign_text(self,p+Vector3(0,2.35,.073),"DEPOT\n%d m  ↗"%(180-d),"fff5d9",.39)
	for z in [GameState.START_Z+3,GameState.END_Z-3]:
		for x in range(-5,6):
			G.box(self,Vector3(x,.45,z),Vector3(1.,.9,.42),"ef8c44" if x%2 else "fff3c8")
	# Rail meshes block the inspection and grab rays, without changing suspension.
	var rails=StaticBody3D.new()
	rails.collision_layer=G.RAIL_LAYER
	add_child(rails)
	for side in [-1,1]:
		for d in range(-12,556,3):
			if side>0 and (GameState.yard_distance(-d)<16 or d<12):continue
			var h=GameState.elevation(-d)
			var rail=G.box(self,Vector3(side*5.77,h+.47,-d),Vector3(.15,.14,3.02),"d6d3bd")
			rail.rotation.x=atan((GameState.elevation(-d-1.5)-GameState.elevation(-d+1.5))/3.)
			rail.material_override=G.finish("c3c7ba","alloy")
			G.collider(rails,rail.position,rail.scale).rotation.x=rail.rotation.x
			G.box(self,Vector3(side*5.77,h+.22,-d),Vector3(.1,.5,.08),"526575")
			if d%9==0:
				G.box(self,rail.position-Vector3.RIGHT*.08*side,Vector3(.025,.085,.2),"ffac43").rotation.x=rail.rotation.x

func build_road():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs=[-6.52,-5.5,-5.,-4.86,-.17,-.09,.09,.17,4.86,5.,5.5,6.52]
	var colors=["c6ae77","656b71","f4e3bd","656b71","f4af4d","656b71","f4af4d","656b71","f4e3bd","656b71","c6ae77"]
	var faces=PackedVector3Array()
	for i in range(-1260,240):
		var z=i*.5
		var y=GameState.elevation(z)
		var h=GameState.elevation(z+.5)
		for j in colors.size():
			var a=Vector3(xs[j],y,z)
			var b=Vector3(xs[j+1],y,z)
			var c=Vector3(xs[j],h,z+.5)
			var d=Vector3(xs[j+1],h,z+.5)
			st.set_color(Color(colors[j]))
			for v in [a,b,c,c,b,d]:st.add_vertex(v)
		for v in [Vector3(-22,y,z),Vector3(34,y,z),Vector3(-22,h,z+.5),Vector3(-22,h,z+.5),Vector3(34,y,z),Vector3(34,h,z+.5)]:
			faces.append(v)
	st.generate_normals()
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/road.gdshader")
	mat.set_shader_parameter("grain",G.grain())
	node.material_override=mat
	add_child(node)
	var ground=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	var surface=ConcavePolygonShape3D.new()
	surface.set_faces(faces)
	shape.shape=surface
	ground.add_child(shape)
	add_child(ground)

func pole(p):
	G.cyl(self,p+Vector3(0,4,0),.139,8.1,"794741")
	G.box(self,p+Vector3(0,7.56,0),Vector3(3,.18,.2),"683d3a")
	for x in [-1.22,1.22]:
		G.cyl(self,p+Vector3(x,7.78,0),.107,.32,"374752")
		for i in range(4):
			var wire=G.box(self,p+Vector3(x,7.93-[.33,.78,.78,.33][i],i*6+3),Vector3(.042,.042,6.055),"403641")
			wire.rotation.x=[.11,.04,-.04,-.11][i]

func turbine(p):
	G.cyl(self,p+Vector3(0,13,0),.6,26,"fcdbac",.48)
	var n=G.group(self,p+Vector3(0,26,.7))
	rotors.append(n)
	n.rotation.z=p.x
	G.oval(n,Vector3.ZERO,Vector3.ONE*1.68,"ee8850")
	for i in range(3):
		var arm=G.group(n)
		arm.rotation.z=TAU*i/3
		G.cyl(arm,Vector3(0,5.6,0),.62,10.8,"ffebc8",.13,5)

func _process(d):
	set_road()
	for r in rotors:
		r.rotation.z+=d*.3

func build_yard():
	yard=G.group(self,Vector3(0,0,END))
	G.box(yard,Vector3(15,-.069,0),Vector3(19,.12,29),"ce9977")
	for z in [-11,11]:
		G.box(yard,Vector3(15,.32,z),Vector3(17,.72,.45),"b15c42")
		G.wall(yard,Vector3(15,.32,z),Vector3(17,.72,.45))
		for i in range(12):
			G.box(yard,Vector3(7.18+i*1.36,.34,z),Vector3(.42,.68,.47),"f9ce82").rotation.z=-.34
	for x in [11.5,19.5]:
		for z in [-6,6]:
			G.box(yard,Vector3(x,2.3,z),Vector3(.28,4.6,.31),"246063")
			G.box(yard,Vector3(x,.52,z),Vector3(.66,1.04,.66),"e49c4e")
			G.wall(yard,Vector3(x,2.3,z),Vector3(.65,4.6,.65))
	G.box(yard,Vector3(15.5,4.7,0),Vector3(10,.42,14),"174a53")
	G.box(yard,Vector3(15.5,4.97,0),Vector3(10.1,.13,14.1),"ffb44c")
	G.box(yard,Vector3(15.5,5.08,0),Vector3(10.1,.09,14.1),"dd5336")
	G.box(yard,Vector3(21.5,1.8,0),Vector3(3,3.6,14),"b54c39")
	G.wall(yard,Vector3(21.5,1.8,0),Vector3(3,3.6,14))
	for z in [-3.3,3.3]:
		G.box(yard,Vector3(19.93,1.38,z),Vector3(.2,2.76,5.68),"2b5355")
		for i in range(8):
			G.box(yard,Vector3(19.813,.2+i*.32,z),Vector3(.05,.265,5.52),"50807b")
	for i in [-1,1]:
		G.box(yard,Vector3(10.51,5.78,i*1.8),Vector3(.18,1.7,.14),"523a38")
	G.box(yard,Vector3(10.51,6.07,0),Vector3(.31,1.64,6.6),"f2b453")
	post=G.sign_text(yard,Vector3(10.34,6.07,0),"SCRAP   /   01","342e37",.83,-PI/2)
	for i in range(3):
		for z in [-1,1]:
			var p=Vector3(14+i*1.22,.51,z*8.6)
			G.box(yard,p,Vector3(1.17,1.02,1.17),"97563f")
			G.wall(yard,p,Vector3(1.17,1.02,1.17))
			for k in [-.34,.34]:
				G.box(yard,p+Vector3(k,0,0),Vector3(.1,1.07,1.23),"64433a")

func set_road():
	var key=[GameState.seed_id,GameState.scenic]
	if last_road==key:
		return
	last_road=key
	if sand:
		sand.queue_free()
	sand=G.group(self)
	for point in GameState.sand_patches():
		var n=G.group(sand,Vector3(point.x,GameState.elevation(point.y),point.y))
		n.rotation.x=atan(GameState.elevation(point.y-.5)-GameState.elevation(point.y+.5))
		G.oval(n,Vector3.ZERO,Vector3(4.42,.19,7.3),"bf6a3e")
		for i in 3:
			G.oval(n,Vector3(.28*(i-1),.042,1.65*i-1.65),Vector3(3.8,.22,2.7),"e7974c")
		for i in [-1,1]:
			var cone=G.group(n,Vector3(1.9*i,0,3.61))
			G.box(cone,Vector3(0,.066,0),Vector3(.55,.132,.55),"303443")
			G.cyl(cone,Vector3(0,.415,0),.238,.71,"ec562a",.19,12)
			G.cyl(cone,Vector3(0,.464,0),.158,.132,"fff2c8",.76,12)

func test_hump(at):
	var body=StaticBody3D.new()
	add_child(body)
	body.position=at
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands=[-.84,-.67,-.56,-.41,.41,.56,.67,.84]
	var heights=[0.,1.,1.,1.,1.,1.,1.,0.]
	for i in 24:
		var a=-1.32+i*.11
		var h0=.005+.153*pow(sin(PI*i/24.),2.)
		var h1=.005+.153*pow(sin(PI*(i+1)/24.),2.)
		for j in bands.size()-1:
			var p=Vector3(bands[j],h0*heights[j],a)
			var q=Vector3(bands[j+1],h0*heights[j+1],a)
			var r=Vector3(bands[j],h1*heights[j],a+.11)
			var s=Vector3(bands[j+1],h1*heights[j+1],a+.11)
			var yellow=j in [1,5] or (j==3 and i in [3,4,19,20])
			st.set_color(Color("ffc24f" if yellow else "303944"))
			for v in [p,q,r,r,q,s]:st.add_vertex(v)
	st.generate_normals()
	var mesh=MeshInstance3D.new()
	mesh.mesh=st.commit()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.87
	mesh.material_override=mat
	body.add_child(mesh)
	var shape=CollisionShape3D.new()
	shape.shape=mesh.mesh.create_trimesh_shape()
	body.add_child(shape)
