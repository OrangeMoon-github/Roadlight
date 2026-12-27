extends Node3D
const G = preload("res://scripts/Geo.gd")
var END = -GameState.DISTANCE
var rotors = []
var meadow=preload("res://scripts/Meadow.gd").new()
var yard
var post
var sand
var last_road=[]
var tracks=[]

func _ready():
	add_child(meadow)
	build_road()
	_build_tracks()
	# Staggered wheel tracks on the flat approach to the first hill.
	test_hump(Vector3(1.41,0,-11.))
	test_hump(Vector3(-1.41,0,-15.))
	for side in [-1,1]:
		for i in range(-4,50):
			var z=-12.*i
			var y=GameState.elevation(z)
			if side<0 or GameState.yard_distance(z)>18.:
				# NZ white edge marker posts with red reflector band
				G.box(self,Vector3(side*8.42,y+.42,z),Vector3(.11,.78,.13),"f2f0e6")
				G.box(self,Vector3(side*8.42,y+.69,z),Vector3(.125,.16,.145),"d8462f")
			if side<0 and i%3==0:
				pole(Vector3(-9.55,GameState.elevation(z-6),z-6))
		for i in 6:
			turbine(Vector3(side*(31+12*(i%3)),-4,64 if i==0 else 26-109*i))
	for i in GameState.STOPS:
		END=-GameState.DISTANCE*(i+1)
		build_yard()
		post.text="SCRAP   /   %02d"%(i+1)
		for d in [45,105,153]:
			var z=-i*GameState.DISTANCE-d
			var p=Vector3(9.5,GameState.elevation(z),z)
			G.box(self,p+Vector3(0,1.4,0),Vector3(.14,2.8,.16),"4a3c32")
			G.box(self,p+Vector3(0,2.35,0),Vector3(2.8,1.35,.11),"f2f1e8")
			G.box(self,p+Vector3(0,2.35,.057),Vector3(2.7,1.25,.02),"245c48")
			G.sign_text(self,p+Vector3(0,2.35,.073),"DEPOT\n%d m  ↗"%(180-d),"f8f4e8",.39)
	for z in [GameState.START_Z+3,GameState.END_Z-3]:
		for x in range(-5,6):
			G.box(self,Vector3(x,.45,z),Vector3(1.,.9,.42),"3f8a62" if x%2 else "f4f1e6")
	# Rail meshes block the inspection and grab rays, without changing suspension.
	var rails=StaticBody3D.new()
	rails.collision_layer=G.RAIL_LAYER
	add_child(rails)
	for side in [-1,1]:
		for d in range(-12,556,3):
			if side>0 and (GameState.yard_distance(-d)<16 or d<12):continue
			var h=GameState.elevation(-d)
			var rail=G.box(self,Vector3(side*8.31,h+.47,-d),Vector3(.15,.14,3.02),"d4d5cc")
			rail.rotation.x=atan((GameState.elevation(-d-1.5)-GameState.elevation(-d+1.5))/3.)
			rail.material_override=G.finish("c1c4bd","alloy")
			G.collider(rails,rail.position,rail.scale).rotation.x=rail.rotation.x
			G.box(self,Vector3(side*8.31,h+.22,-d),Vector3(.1,.5,.08),"4d5a5d")
			if d%9==0:
				G.box(self,rail.position-Vector3.RIGHT*.08*side,Vector3(.025,.085,.2),"f0e5c8").rotation.x=rail.rotation.x

func build_road():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Wide flat NZ state-highway corridor: sealed lanes + generous shoulders
	# + greywacke gravel edge so the RV can turn around freely.
	var xs=[-8.62,-8.35,-7.42,-7.18,-4.46,-4.34,-.12,.12,4.34,4.46,7.18,7.42,8.35,8.62]
	var colors=["9c9787","8b8778","2c353a","2c353a","f2efe1","2c353a","f2efe1","2c353a","f2efe1","2c353a","2c353a","8b8778","9c9787"]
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
		# Collision only under the sealed highway + gravel shoulder footprint;
		# the surrounding open terrain has its own heightfield collision.
		for j in colors.size():
			var xa:float=xs[j];var xb:float=xs[j+1]
			faces.append(Vector3(xa,y,z));faces.append(Vector3(xb,y,z));faces.append(Vector3(xa,h,z+.5))
			faces.append(Vector3(xa,h,z+.5));faces.append(Vector3(xb,y,z));faces.append(Vector3(xb,h,z+.5))
	st.generate_normals()
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/road.gdshader")
	mat.set_shader_parameter("grain",G.grain())
	meadow.cloud_receiver(mat)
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
	G.wall(self,p+Vector3.UP*4,Vector3(.25,8.1,.25))
	G.cyl(self,p+Vector3(0,4,0),.139,8.1,"5b4a3c")
	G.box(self,p+Vector3(0,7.56,0),Vector3(3,.18,.2),"4b3b30")
	for x in [-1.22,1.22]:
		G.cyl(self,p+Vector3(x,7.78,0),.107,.32,"344449")
		for i in range(4):
			var wire=G.box(self,p+Vector3(x,7.93-[.33,.78,.78,.33][i],i*6+3),Vector3(.042,.042,6.055),"403641")
			wire.rotation.x=[.11,.04,-.04,-.11][i]

func turbine(p):
	# White NZ wind-farm turbine with a red blade tip.
	G.cyl(self,p+Vector3(0,13,0),.6,26,"eef0ea",.48)
	var n=G.group(self,p+Vector3(0,26,.7))
	rotors.append(n)
	n.rotation.z=p.x
	G.oval(n,Vector3.ZERO,Vector3.ONE*1.68,"d9ddd7")
	for i in range(3):
		var arm=G.group(n)
		arm.rotation.z=TAU*i/3
		G.cyl(arm,Vector3(0,5.6,0),.62,10.8,"f4f5f1",.13,5)
		G.part(arm,Vector3(0,10.65,0),Vector3(.2,1.05,.22),"d8462f","enamel",.05)

func _process(d):
	set_road()
	for r in rotors:
		r.rotation.z+=d*.3

func build_yard():
	yard=G.group(self,Vector3(0,0,END))
	# Greywacke apron + rural NZ recycling yard: corrugated iron, timber, dark green.
	G.box(yard,Vector3(15,-.069,0),Vector3(19,.12,29),"929486")
	for z in [-11,11]:
		G.box(yard,Vector3(15,.32,z),Vector3(17,.72,.45),"6d5a48")
		G.wall(yard,Vector3(15,.32,z),Vector3(17,.72,.45))
		for i in range(12):
			G.box(yard,Vector3(7.18+i*1.36,.34,z),Vector3(.42,.68,.47),"cdbf9e" if i%2 else "b6a888").rotation.z=-.34
	for x in [11.5,19.5]:
		for z in [-6,6]:
			G.box(yard,Vector3(x,2.3,z),Vector3(.28,4.6,.31),"365850")
			G.box(yard,Vector3(x,.52,z),Vector3(.66,1.04,.66),"d7c9a8")
			G.wall(yard,Vector3(x,2.3,z),Vector3(.65,4.6,.65))
	G.wall(yard,Vector3(15.5,4.7,0),Vector3(10,.42,14))
	G.box(yard,Vector3(15.5,4.7,0),Vector3(10,.42,14),"2f5550")
	G.box(yard,Vector3(15.5,4.97,0),Vector3(10.1,.13,14.1),"d9c99f")
	G.box(yard,Vector3(15.5,5.08,0),Vector3(10.1,.09,14.1),"a74432")
	G.box(yard,Vector3(21.5,1.8,0),Vector3(3,3.6,14),"9a5a45")
	G.wall(yard,Vector3(21.5,1.8,0),Vector3(3,3.6,14))
	for z in [-3.3,3.3]:
		G.box(yard,Vector3(19.93,1.38,z),Vector3(.2,2.76,5.68),"35544f")
		for i in range(8):
			G.box(yard,Vector3(19.813,.2+i*.32,z),Vector3(.05,.265,5.52),"6d8f83")
	for i in [-1,1]:
		G.box(yard,Vector3(10.51,5.78,i*1.8),Vector3(.18,1.7,.14),"57483b")
	G.box(yard,Vector3(10.51,6.07,0),Vector3(.31,1.64,6.6),"2e5d4d")
	post=G.sign_text(yard,Vector3(10.34,6.07,0),"RECYCLE   /   01","f3eddc",.76,-PI/2)

# ---------------------------------------------------------------------------
# Open-map road network: winding back-country gravel loops off the highway
# ---------------------------------------------------------------------------
func _catmull(p0:Vector2,p1:Vector2,p2:Vector2,p3:Vector2,t:float) -> Vector2:
	var t2=t*t;var t3=t2*t
	return .5*((2.*p1)+(-p0+p2)*t+(2.*p0-5.*p1+4.*p2-p3)*t2+(-p0+3.*p1-3.*p2+p3)*t3)

func _add_track_tri(st:SurfaceTool,faces:PackedVector3Array,a:Vector3,b:Vector3,c:Vector3,ua:Vector2,ub:Vector2,uc:Vector2):
	var cr=(b-a).cross(c-a)
	if cr.y>0.:
		var tp=b;b=c;c=tp
		var tu=ub;ub=uc;uc=tu
		cr=-cr
	if cr.length()<.0000001:return
	var n=(-cr).normalized()
	st.set_normal(n);st.set_uv(ua);st.add_vertex(a)
	st.set_normal(n);st.set_uv(ub);st.add_vertex(b)
	st.set_normal(n);st.set_uv(uc);st.add_vertex(c)
	faces.append(a);faces.append(b);faces.append(c)

func _build_track(points:Array,width:float,label:String):
	var n=points.size()
	if n<2:return
	var centers=[]
	for i in n-1:
		var p0:Vector2=points[maxi(i-1,0)]
		var p1:Vector2=points[i]
		var p2:Vector2=points[i+1]
		var p3:Vector2=points[mini(i+2,n-1)]
		for j in range(9):
			var t=float(j)/9.
			centers.append(_catmull(p0,p1,p2,p3,t))
	centers.append(points[n-1])
	# drop duplicate near-identical samples
	var cs=[]
	for c in centers:
		if cs.is_empty() or cs.back().distance_to(c)>.06:cs.append(c)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces=PackedVector3Array()
	var dist=0.
	var prev_left=Vector3.ZERO;var prev_mid=Vector3.ZERO;var prev_right=Vector3.ZERO
	var prev_v=Vector2.ZERO
	var verts=[]
	for i in cs.size():
		var c:Vector2=cs[i]
		var prev:Vector2=cs[maxi(i-1,0)]
		var nxt:Vector2=cs[mini(i+1,cs.size()-1)]
		var dir=nxt-prev
		if dir.length()<.001:dir=Vector2(0.,-1.)
		dir=dir.normalized()
		var side=Vector2(-dir.y,dir.x)
		var l=c+side*(width*.5)
		var r=c-side*(width*.5)
		var row=[]
		for k in [l,c,r]:
			var y=meadow.height(k.x,k.y)+.075
			row.append(Vector3(k.x,y,k.y))
		verts.append({"v":row,"u":dist})
		if i>0:
			dist+=c.distance_to(cs[i-1])
	var track_mat=ShaderMaterial.new()
	track_mat.shader=preload("res://shaders/track.gdshader")
	track_mat.set_shader_parameter("grain",G.grain())
	for i in verts.size()-1:
		var a:Dictionary=verts[i];var b:Dictionary=verts[i+1]
		var av:Array=a.v;var bv:Array=b.v
		var d0=float(a.u);var d1=float(b.u)
		_add_track_tri(st,faces,av[0],bv[0],av[1],Vector2(0.,d0*.16),Vector2(0.,d1*.16),Vector2(.5,d0*.16))
		_add_track_tri(st,faces,av[1],bv[0],bv[1],Vector2(.5,d0*.16),Vector2(0.,d1*.16),Vector2(.5,d1*.16))
		_add_track_tri(st,faces,av[1],bv[1],av[2],Vector2(.5,d0*.16),Vector2(.5,d1*.16),Vector2(1.,d0*.16))
		_add_track_tri(st,faces,av[2],bv[1],bv[2],Vector2(1.,d0*.16),Vector2(.5,d1*.16),Vector2(1.,d1*.16))
	var mesh_node=MeshInstance3D.new()
	mesh_node.name="Track_"+label
	mesh_node.mesh=st.commit()
	mesh_node.material_override=track_mat
	mesh_node.cast_shadow=0
	add_child(mesh_node)
	var body=StaticBody3D.new()
	body.name="TrackHit_"+label
	body.collision_layer=1
	body.collision_mask=0
	add_child(body)
	var csn=CollisionShape3D.new()
	var shape=ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	csn.shape=shape
	body.add_child(csn)
	tracks.append({"name":label,"centers":cs,"width":width})

func _track_sign(x:float,z:float,title:String):
	var y=meadow.height(x,z)
	G.box(self,Vector3(x,y+1.25,z),Vector3(.14,2.5,.14),"4b3d32")
	G.box(self,Vector3(x,y+2.38,z),Vector3(2.4,1.05,.09),"efeee3")
	G.box(self,Vector3(x,y+2.38,z+.056),Vector3(2.28,.93,.022),"2b5d4b")
	G.sign_text(self,Vector3(x,y+2.38,z+.072),title,"f8f3e4",.31)

func _hut(x:float,z:float,title:String,roof_col:String):
	var y=meadow.height(x,z)
	var w=4.4;var h=2.5;var d=3.4
	G.box(self,Vector3(x,y+.12,z),Vector3(w+.5,.24,d+.5),"8d8c80")
	G.wall(self,Vector3(x,y+.12,z),Vector3(w+.5,.24,d+.5))
	for sx in [-1,1]:
		G.wall(self,Vector3(x+sx*w*.5,y+.24+h*.5,z),Vector3(.14,h,d))
		G.box(self,Vector3(x+sx*w*.5,y+.24+h*.5,z),Vector3(.14,h,d),"8a7259")
	G.wall(self,Vector3(x,y+.24+h*.5,z-d*.5),Vector3(w,.14,h))
	G.wall(self,Vector3(x,y+.24+h*.5,z+d*.5),Vector3(w,.14,h))
	G.box(self,Vector3(x,y+.24+h*.5,z-d*.5),Vector3(w,.14,h),"7b6450")
	G.box(self,Vector3(x,y+.24+h*.5,z+d*.5),Vector3(w,.14,h),"8a7259")
	G.box(self,Vector3(x,y+h+1.2,z),Vector3(w+1.1,.18,d+1.1),roof_col)
	G.box(self,Vector3(x,y+h+1.35,z),Vector3(w+.8,.16,d+.8),roof_col)
	G.sign_text(self,Vector3(x,y+2.3,z+d*.5+.08),title,"f5f0df",.32)

func _jetty(x:float,z:float):
	var deck_y=meadow.WATER+.32
	var x0=x;var x1=x-11.
	G.box(self,Vector3((x0+x1)*.5,deck_y,z),Vector3(absf(x1-x0),.14,1.9),"8f7a5c")
	G.wall(self,Vector3((x0+x1)*.5,deck_y,z),Vector3(absf(x1-x0),.14,1.9))
	for i in 9:
		G.box(self,Vector3((x0+x1)*.5,deck_y+.075,z),(Vector3(absf(x1-x0)*.94,.025,.16)),"9f8a68")
	for px in [x0-1.2,x0-4.8,x0-8.2]:
		for sz in [-1,1]:
			G.cyl(self,Vector3(px,deck_y-.45,z+sz*.78),.09,1.8,"594a3b")
	_track_sign(x0+1.7,z+2.8,"LAKE JETTY")

func _build_tracks():
	# Tussock Ridge Loop: leaves the highway around z=-38 and climbs east over
	# the tussock hills before rejoining near z=-230.
	_build_track([
		Vector2(8.40,-38.),Vector2(15.,-48.),Vector2(25.,-64.),Vector2(32.,-88.),
		Vector2(34.,-118.),Vector2(29.,-146.),Vector2(36.,-176.),Vector2(42.,-204.),
		Vector2(36.,-232.),Vector2(26.,-250.),Vector2(17.,-244.),Vector2(10.,-236.),
		Vector2(8.40,-230.)
	],5.2,"ridge_loop")
	# High Country Track: second loop through the alpine foothills to the south.
	_build_track([
		Vector2(8.40,-292.),Vector2(16.,-302.),Vector2(26.,-318.),Vector2(34.,-340.),
		Vector2(42.,-366.),Vector2(45.,-396.),Vector2(40.,-426.),Vector2(33.,-452.),
		Vector2(36.,-480.),Vector2(30.,-504.),Vector2(20.,-518.),Vector2(10.,-526.),
		Vector2(8.40,-530.)
	],4.8,"high_country")
	# Lake Lookout lane: quiet lakeside loop branching west off the highway.
	_build_track([
		Vector2(-8.40,-108.),Vector2(-10.2,-118.),Vector2(-11.4,-132.),Vector2(-11.6,-146.),
		Vector2(-11.2,-160.),Vector2(-10.0,-170.),Vector2(-8.40,-178.)
	],4.4,"lake_lookout")
	_track_sign(10.6,-33.,"RIDGE LOOP")
	_track_sign(10.6,-288.,"HIGH COUNTRY")
	_track_sign(-10.4,-102.,"LAKE LOOKOUT")
	_hut(48.5,-207.,"RIDGE HUT","3d6656")
	_hut(50.5,-401.,"HIGH COUNTRY","4f5148")
	_jetty(-16.0,-146.)
	G.sign_text(self,Vector3(48.5,meadow.height(48.5,-207.)+.55,-204.7),"RIDGE HUT","f5f0df",.26)

func set_road():
	var key=[GameState.seed_id,GameState.scenic]
	if last_road==key:
		return
	last_road=key
	if sand:
		sand.queue_free()
	sand=G.group(self)
	for point in GameState.sand_patches():
		# Braided-river greywacke shingle wash crossing the highway after rain.
		var n=G.group(sand,Vector3(point.x,GameState.elevation(point.y),point.y))
		n.rotation.x=atan(GameState.elevation(point.y-.5)-GameState.elevation(point.y+.5))
		G.oval(n,Vector3.ZERO,Vector3(5.4,.045,7.8),"8e8c80")
		for i in 5:
			G.oval(n,Vector3(.7*sin(i*1.7),.012,-3.0+i*1.5),Vector3(3.9,.035,1.55),"9f9b8c" if i%2 else "77766d")
		for i in 8:
			var rx=2.3*sin(i*2.1);var rz=2.9*cos(i*1.4)
			G.oval(n,Vector3(rx,.036,rz),Vector3(.34,.05,.28),"64665f")
		# shallow cold meltwater film
		G.oval(n,Vector3(0,.025,.25),Vector3(2.4,.03,1.4),"53696b")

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
