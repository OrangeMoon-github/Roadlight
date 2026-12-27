extends Node3D
## Visual layer only. Share the road profile while keeping the depot clear.
const UP = Vector3.UP
const G = preload("res://scripts/Geo.gd")
const T = preload("res://scripts/Trees.gd")
const PolyTrees = preload("res://scripts/PolyTrees.gd")
const END = -GameState.DISTANCE
const WATER = -2.6
const HALF_ROAD = 8.60
var rng=RandomNumberGenerator.new()
var sun=DirectionalLight3D.new()
var sky=ShaderMaterial.new()
var env=Environment.new()
var bats={}
var tree_bats={}
var tree_sets=[]
var meshes={}
var mats=[]
var mist=ShaderMaterial.new()
var weather_time=0.
var journey_active=false
var vehicle_z=0.
const CLOUD_SCALE := .00009
const CLOUD_COVER := .37
const CLOUD_BASE := 900.
const CLOUD_THICK := 450.
const CLOUD_WIND := Vector2(11.,-7.)
const CLOUD_SHADOW := .72
var cloud_tex:Texture2D
var cloud_vol:Texture3D
var cloud_mats=[]
var sun_dir=Vector3.UP

static func height(x,z):
	return natural(x,z)+GameState.elevation(z)*(1.-smoothstep(8.,21.,absf(x)))

static func patch(x,z):
	# Low-frequency mask: where it is high the verge thins out to bare earth.
	return sin(x*.55+z*.31+sin(z*.23)*1.7)*sin(z*.47-x*.38+sin(x*.19)*1.9)

static func natural(x,z):
	# New Zealand South Island: wide glacial lake and pebble shore to the west,
	# rolling tussock hills rising toward alpine foothills to the east.
	var d=absf(x)
	if d<8.6:return -.045
	if x<0:
		var shore=16.5+3.2*sin(.063*z)+1.7*sin(.19*z)+1.1*sin(.041*z+.8)
		var drop=-.045-4.6*smoothstep(8.6,shore+5.5,d)
		var ripple=.26*smoothstep(8.6,15.,d)*sin(.35*z+.72*d)
		var shelf=.35*smoothstep(shore-2.,shore+8.,d)*sin(.52*z+.4*d)
		return drop+ripple+shelf
	var verge=11.5+14.*(1.-smoothstep(14.,37.,GameState.yard_distance(z)))
	var d0=maxf(0.,d-verge)
	var rise=smoothstep(0.,28.,d0)
	var h=rise*(8.2+4.5*sin(x*.105+z*.056)+2.6*sin(z*.135)+2.2*cos(x*.31))
	h+=smoothstep(30.,74.,d0)*(19.+8.5*sin(x*.058+z*.041)+4.*sin(z*.17+x*.12)+2.5*sin(x*.24+z*.09))
	return -.045+h

func r(a,b):
	return rng.randf_range(a,b)
func pick(arr):
	return arr[rng.randi()%arr.size()]
func add_batch(k,p,size,c,b=Basis.IDENTITY):
	if not bats.has(k): bats[k]=[]
	bats[k].append([Transform3D(b*Basis.from_scale(size),p),Color(c)])
func ball(p,size,c,k="ball"):
	add_batch(k,p,size,c,Basis(UP,r(-PI,PI)))
func pole(a,b,rad,c,k="stick"):
	var v=b-a
	add_batch(k,(a+b)*.5,Vector3(rad,v.length(),rad),c,Basis(Quaternion(UP,v.normalized())))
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
		for i in mm.instance_count:
			var a=bats[k][i]
			mm.set_instance_transform(i,a[0])
			mm.set_instance_color(i,a[1])
		add_child(node)
	bats.clear()
func tussock(n:int,rows:int,wide:float)->ArrayMesh:
	# A tussock of thin blades, each a tapered strip leaning away from the centre
	# and drooping at the tip. Every LOD draws the first n blades of the same
	# layout, so a tuft keeps its shape when its section swaps detail level.
	# UV.y is the height along the blade, UV.x a per-blade random phase.
	var gen=RandomNumberGenerator.new()
	gen.seed=1207
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ts=[0.,.36,.7] if rows==3 else ([0.,.5] if rows==2 else [0.])
	for i in 16:
		var ang=i*2.39996+gen.randf_range(-.3,.3)
		var away=Vector3(cos(ang),0,sin(ang))
		var rad=gen.randf_range(0.,1.)*gen.randf_range(.5,1.)*.3
		var h=gen.randf_range(.6,1.)*(1.-rad*1.3)*(gen.randf_range(.42,.6) if i<5 else 1.)
		var lean=gen.randf_range(.18,.5)*h*(.4+rad*3.)
		var yaw=gen.randf_range(-1.1,1.1)
		var face=Vector3(cos(ang+yaw),0,sin(ang+yaw))
		var side=Vector3(-face.z,0,face.x)
		var hw=gen.randf_range(.016,.023)*wide*(1.5 if i<5 else 1.)
		var phase=gen.randf_range(0.,1.)
		if i>=n:continue
		var nrm=(face*.5+UP).normalized()
		var base=away*rad
		for t in ts:
			var c=base+UP*h*t+away*lean*t*t
			var w=hw*(1.-.82*t)
			for sgn in [-1.,1.]:
				st.set_normal(nrm)
				st.set_uv(Vector2(phase,t))
				st.add_vertex(c+side*w*sgn)
		st.set_normal(nrm)
		st.set_uv(Vector2(phase,1.))
		st.add_vertex(base+UP*h+away*lean)
		var o=i*(rows*2+1)
		for k in rows-1:
			var a=o+k*2
			for q in [a,a+1,a+2,a+1,a+3,a+2]:
				st.add_index(q)
		var e=o+(rows-1)*2
		for q in [e,e+1,e+2]:
			st.add_index(q)
	var mesh=st.commit()
	mesh.surface_set_material(0,mats[1])
	return mesh

func flower()->ArrayMesh:
	# Five pointed petals around a raised centre: reads as a flower head from
	# the road and costs 16 vertices.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(UP)
	st.set_color(Color(1.,.86,.45))
	st.add_vertex(Vector3(0,.2,0))
	for i in 5:
		var a=i*TAU/5.
		for v in [Vector3(cos(a-.34),.04,sin(a-.34))*.34,Vector3(cos(a+.34),.04,sin(a+.34))*.34,Vector3(cos(a),.1,sin(a))*.5]:
			st.set_normal(UP)
			st.set_color(Color(1,1,1))
			st.add_vertex(v)
	for i in 5:
		var o=1+i*3
		for q in [0,o,o+2,0,o+2,o+1]:
			st.add_index(q)
	var mesh=st.commit()
	mesh.surface_set_material(0,mats[4])
	return mesh

func ponga_frond()->ArrayMesh:
	var gen=RandomNumberGenerator.new();gen.seed=4207
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in 9:
		var a=f*TAU/9.+gen.randf_range(-.18,.18)
		var dir=Vector3(cos(a),0.,sin(a))
		var side=Vector3(-dir.z,0.,dir.x)
		var length=gen.randf_range(1.15,1.65)
		var segs=5
		var prev_l=Vector3.ZERO;var prev_r=Vector3.ZERO
		for i in range(1,segs+1):
			var t=float(i)/float(segs)
			var c=dir*(length*t)+UP*(sin(t*PI*.58)*.62-t*t*.66)
			var hw=sin(t*PI)*.19*(1.-.18*t)
			var l=c-side*hw;var r=c+side*hw
			if i==1:
				prev_l=dir*.04+UP*.04;prev_r=dir*.04+UP*.04
			var n=(UP*.72+dir*.28).normalized()
			for v in [prev_l,prev_r,l,l,prev_r,r]:
				st.set_normal(n);st.add_vertex(v)
			prev_l=l;prev_r=r
	return st.commit()

func cabbage_top()->ArrayMesh:
	var gen=RandomNumberGenerator.new();gen.seed=9901
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26:
		var a=i*TAU/26.+gen.randf_range(-.2,.2)
		var dir=Vector3(cos(a),0.,sin(a))
		var side=Vector3(-dir.z,0.,dir.x)
		var tilt=gen.randf_range(.25,1.05)
		var length=gen.randf_range(.85,1.45)
		var tip=dir*(sin(tilt)*length)+UP*(cos(tilt)*length*.92)
		var mid=tip*.48+dir*.09
		var w=.065+gen.randf_range(-.015,.015)
		var n=(UP*.4+dir*.6).normalized()
		var bl=side*w
		for v in [Vector3(0,.02,0),bl,mid,Vector3(0,.02,0),mid,-bl,mid,tip,bl*.25,mid,-bl*.25,tip]:
			st.set_normal(n);st.add_vertex(v)
	return st.commit()

func flax_mesh()->ArrayMesh:
	var gen=RandomNumberGenerator.new();gen.seed=5513
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var a=gen.randf_range(-PI,PI)
		var dir=Vector3(cos(a),0.,sin(a))
		var side=Vector3(-dir.z,0.,dir.x)
		var length=gen.randf_range(.8,1.35)
		var lean=gen.randf_range(.15,.55)
		var base=dir*gen.randf_range(.02,.16)
		var n=(UP*.65+dir*.35).normalized()
		var prev_l=base;var prev_r=base
		for k in range(1,5):
			var t=float(k)/4.
			var c=base+dir*(lean*length*t*t)+UP*(length*t*(1.-.16*lean))
			var hw=.05*(1.-.88*t)
			var l=c-side*hw;var r=c+side*hw
			for v in [prev_l,prev_r,l,l,prev_r,r]:
				st.set_normal(n);st.add_vertex(v)
			prev_l=l;prev_r=r
	return st.commit()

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
				# Masks, not colour: r = tall-grass corridor, g = bare earth, b = sand.
				var in_verge=1. if (i>1 and i<27 and y>WATER+.4) else 0.
				var bare=smoothstep(.62,.88,patch(x,z))*in_verge
				var sandy=0.
				if side<0:sandy=(1.-smoothstep(WATER+.15,WATER+2.1,y))*smoothstep(1.,3.,float(i))
				row.append([Vector3(x,y,z),Color(in_verge,bare,sandy)])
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
	lake.cast_shadow=0
	add_child(lake)

func grove(x,z,s):
	tree(rng.randi()%2,x,z,s,pick(["3f7b36","4a8c3d","356b32","5b9a44","2f5f31"]),"4a4035")

func cypress(x,z,s):
	tree(2,x,z,s,pick(["355f3b","2f5735","406a42"]),"40382f")

func ponga(x,z,s,y_override:=-9999.):
	var y=height(x,z) if y_override<-999. else y_override
	var trunk_h=1.45*s
	add_batch("ponga_trunk",Vector3(x,y+trunk_h*.5,z),Vector3(.16*s,trunk_h,.16*s),"574838",Basis.IDENTITY)
	add_batch("ponga",Vector3(x,y+trunk_h,z),Vector3(1.85*s,1.25*s,1.85*s),pick(["3d7d3c","4a8d45","579b4d","326c35"]),Basis(UP,r(-PI,PI)))

func cabbage(x,z,s,y_override:=-9999.):
	var y=height(x,z) if y_override<-999. else y_override
	var trunk_h=2.35*s
	add_batch("cabbage_trunk",Vector3(x,y+trunk_h*.5,z),Vector3(.17*s,trunk_h,.17*s),"7a6955",Basis.IDENTITY)
	add_batch("cabbage_top",Vector3(x,y+trunk_h*.92,z),Vector3(1.9*s,1.45*s,1.9*s),pick(["5d8c45","6b9a4f","4f7d3e","739f52"]),Basis(UP,r(-PI,PI)))

func flax(x,z,s,y_override:=-9999.):
	var y=height(x,z) if y_override<-999. else y_override
	add_batch("flax",Vector3(x,y,z),Vector3(1.35*s,1.05*s,1.35*s),pick(["3f6c39","4a7b3f","558747","365f34"]),Basis(UP,r(-PI,PI)))

func tree(variant:int,x,z,s,leaf_col,bark_col):
	var sec=int(floor(z/25.))
	if not tree_bats.has(sec):tree_bats[sec]={}
	if not tree_bats[sec].has(variant):tree_bats[sec][variant]=[]
	tree_bats[sec][variant].append([Transform3D(Basis(UP,r(-PI,PI))*Basis.from_scale(Vector3(s,s,s)),Vector3(x,height(x,z)-.06,z)),Color(leaf_col).srgb_to_linear(),Color(bark_col).srgb_to_linear()])

func flush_trees():
	# Poly Haven cold-climate conifer billboards (same sprite set as the wild forest).
	var variant_keys=["fir_tall_b","fir_tall_a","pine_small_b"]
	var tints=[Color(0.92,0.98,0.96),Color(0.84,0.93,0.92),Color(0.98,0.97,0.90),Color(0.88,0.96,0.93)]
	var quad=PolyTrees.quad()
	for sec in tree_bats:
		for variant in tree_bats[sec]:
			var list=tree_bats[sec][variant]
			if list.is_empty():continue
			var key=variant_keys[variant%variant_keys.size()]
			var asp=PolyTrees.aspect(key)
			var mm=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=quad
			mm.instance_count=list.size()
			for i in list.size():
				var tr:Transform3D=list[i][0]
				var s=tr.basis.get_scale().x
				var h=s*(6.7 if variant!=2 else 5.8)
				var w=h*asp
				mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(w,h,1.0)),Vector3(tr.origin.x,tr.origin.y,tr.origin.z)))
				mm.set_instance_color(i,tints[(sec+i)%tints.size()])
			var node=MultiMeshInstance3D.new()
			node.name="PolyTownTree%d_%d" % [variant, sec]
			node.multimesh=mm
			node.material_override=PolyTrees.material(key)
			node.layers=G.TREE_LAYER
			node.cast_shadow=1
			add_child(node)
	tree_bats.clear()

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
			var h=26+j*37+13*sin(a*12+j*5)+8*sin(a*31+j)+4*sin(a*63+j*2)+2.4*sin(a*113)+1.6*sin(a*197)
			var base=Vector3(0,0,-270)
			for k in 13:
				var t=k/12.
				var y=lerp(-11.,h,t)
				var v=base+ray*(radius+(t-.5)*66+6*sin(a*17+j)+4*cos(a*43+t*3))+UP*y
				var c=Color("2d515b").lerp(Color("6f92a4"),(j+t)*.28)
				if y>52.+8.*sin(a*29+j*2.3):c=Color("eef8ff").lerp(Color("c9e2ef"),.25*sin(a*53))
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

func build_terrain_collision():
	# One seamless heightfield collision for the open map block (road, hills,
	# paddocks and lake shore) matching the visual ground height.
	var faces=PackedVector3Array()
	var xs=[];var zs=[]
	var x0=-31.0
	while x0<=95.0:
		xs.append(x0);x0+=2.0
	var z0=-620.0
	while z0<=100.0:
		zs.append(z0);z0+=2.0
	var hs=[]
	for iz in zs.size():
		var row=[]
		for ix in xs.size():row.append(height(xs[ix],zs[iz]))
		hs.append(row)
	for iz in zs.size()-1:
		for ix in xs.size()-1:
			var y00:float=hs[iz][ix];var y10:float=hs[iz][ix+1]
			var y01:float=hs[iz+1][ix];var y11:float=hs[iz+1][ix+1]
			if maxf(maxf(y00,y10),maxf(y01,y11))<WATER-1.1:continue
			var a=Vector3(xs[ix],y00,zs[iz]);var b=Vector3(xs[ix+1],y10,zs[iz])
			var c=Vector3(xs[ix],y01,zs[iz+1]);var d=Vector3(xs[ix+1],y11,zs[iz+1])
			# Godot concave front faces use clockwise winding (normal = -cross);
			# this gives an upward-facing drivable collision surface.
			faces.append(a);faces.append(b);faces.append(c)
			faces.append(c);faces.append(b);faces.append(d)
	var body=StaticBody3D.new()
	body.name="TerrainCollision"
	body.collision_layer=1
	body.collision_mask=0
	add_child(body)
	var cs=CollisionShape3D.new()
	var shape=ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape=shape
	body.add_child(cs)

func southern_alps():
	# Dramatic snow-capped Southern Alps rising across the lake.
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zs=[];var xs=[]
	for iz in 74:zs.append(lerpf(-760.,190.,float(iz)/73.))
	for ix in 17:xs.append(lerpf(-72.,-255.,float(ix)/16.))
	var grid=[]
	for iz in zs.size():
		var z:float=zs[iz]
		var row=[]
		var peak=58.+38.*sin(z*.014+.7)+24.*sin(z*.037+2.1)+13.*sin(z*.083+1.4)+7.*sin(z*.19+.2)
		for ix in xs.size():
			var x:float=xs[ix]
			var u=float(ix)/16.
			var shape=pow(sin(PI*clampf(u,0.,1.)),.72)
			var rough=4.5*sin(x*.11+z*.17+u*7.)+3.*sin(z*.27+u*13.)+1.8*sin(x*.31+z*.43)
			var y=-3.4+maxf(0.,peak*shape+rough*shape)
			row.append(Vector3(x,y,z))
		grid.append(row)
	for iz in grid.size()-1:
		for ix in xs.size()-1:
			var a:Vector3=grid[iz][ix];var b:Vector3=grid[iz+1][ix]
			var c:Vector3=grid[iz][ix+1];var d:Vector3=grid[iz+1][ix+1]
			for v in [a,b,c,c,b,d]:
				var snow=56.+7.*sin(v.z*.19+v.x*.08)
				var col=Color("314b4c")
				if v.y<24.:col=Color("3c5a4b").lerp(Color("466452"),clampf(v.y/24.,0.,1.))
				elif v.y<58.:col=Color("4c6469").lerp(Color("748a95"),clampf((v.y-24.)/34.,0.,1.))
				if v.y>snow:col=Color("edf7ff")
				st.set_color(col);st.add_vertex(v)
	st.generate_normals()
	var node=MeshInstance3D.new()
	node.name="SouthernAlps"
	node.mesh=st.commit()
	node.material_override=mats[4]
	node.cast_shadow=0
	add_child(node)

func dressing():
	# New Zealand bush, ponga tree ferns, cabbage trees, flax, lake boulders and sheep.
	for i in 132:
		var z=r(-597.,66.)
		if GameState.yard_distance(z)<21. or abs(z)<12.:continue
		var x=pick([-1,1])*r(12.,48.)
		if x>0 and GameState.yard_distance(z)<19.:continue
		grove(x,z,r(.68,1.72))
	for z in [-218.,-196.,-152.,-111.,-76.,-43.,-22.,14.,49.]:
		grove(r(-12.,-9.6),z,r(.82,1.28))
	# wilding pines on the tussock slopes
	for i in 22:
		var z=r(-590.,60.)
		if GameState.yard_distance(z)<22. or abs(z)<14.:continue
		cypress(r(12.,36.),z,r(.8,1.35))
	# iconic ponga tree ferns clustered along the lake edge and bush gullies
	for i in 190:
		var z=r(-598.,62.)
		if abs(z)<11. or GameState.yard_distance(z)<14.5:continue
		var x=pick([-1,1])*r(9.4,36.)
		if x>0 and GameState.yard_distance(z)<16.:continue
		if height(x,z)<WATER+.35:continue
		ponga(x,z,r(.75,1.4))
	# cabbage trees on the tussock/verge
	for i in 78:
		var z=r(-592.,58.)
		if abs(z)<12. or GameState.yard_distance(z)<15.:continue
		var x=pick([-1,1])*r(9.6,42.)
		if x>0 and GameState.yard_distance(z)<16.:continue
		if height(x,z)<WATER+.3:continue
		cabbage(x,z,r(.78,1.32))
	# flax clumps close to the road and lake
	for i in 260:
		var z=r(-600.,62.)
		if abs(z)<11. or GameState.yard_distance(z)<13.8:continue
		var x=pick([-1,1])*r(8.9,17.5)
		if x>0 and GameState.yard_distance(z)<14.6:continue
		if height(x,z)<WATER+.25:continue
		flax(x,z,r(.65,1.25))
	# greywacke boulders along the pebble shore
	for i in 150:
		var z=r(-625.,92.)
		var x=-r(9.3,22.5)
		var y=height(x,z)
		if y>WATER+2.6 or y<WATER-1.4:continue
		var sz=r(.22,.85)
		add_batch("ball",Vector3(x,y+sz*.18,z),Vector3(sz*1.35,sz*.72,sz),pick(["77796f","8d8d80","9a998c","60645d"]),Basis(UP,r(-PI,PI)))
	# low bush and scrub on the hills
	for i in 760:
		var z=r(-597.,47.)
		var x=pick([-1,1])*r(9.2,30.)
		if x>0 and GameState.yard_distance(z)<15:continue
		var y=height(x,z)
		if y<WATER+.35:continue
		var size=r(.17,1.25)
		ball(Vector3(x,y,z),Vector3(1.4,.72,1.)*size,pick(["4e6844","627a4d","737b57","445c3f","87845f"]))
	# small lake islands / rock stacks with ponga
	for island in [Vector2(-34.,-94.),Vector2(-43.,-252.),Vector2(-35.,-416.),Vector2(-50.,-545.)]:
		add_batch("ball",Vector3(island.x,WATER+.12,island.y),Vector3(10.5,2.2,7.5),pick(["4b5d3f","565f43","5e6446"]),Basis(UP,island.x*.13))
		for j in 4:
			ponga(island.x+r(-2.8,2.8),island.y+r(-2.,2.),r(.75,1.15),WATER+1.25)
	# sheep dotted across the tussock paddocks
	for i in 46:
		var z=r(-582.,52.)
		if GameState.yard_distance(z)<20.:continue
		var x=r(14.,45.)
		var y=height(x,z)
		if y<.2:continue
		var s=r(.75,1.12)
		var rot=Basis(UP,r(-PI,PI))
		var wool=pick(["ece9dc","f4f2e8","ddd9c9"])
		add_batch("ball",Vector3(x,y+.55*s,z),Vector3(.66*s,.50*s,.92*s),wool,rot)
		var hp=Vector3(x,y+.47*s,z)+rot*Vector3(0,0,.52*s)
		add_batch("ball",hp,Vector3(.24*s,.22*s,.28*s),"38332e",rot)
	for j in range(-600,50,10):
		grass_section(j)
		flowers(j)


func grass_section(j:int):
	# One 10 m section of verge in three detail levels: thin blades up close,
	# fewer and wider ones further out. Each level is its own visibility range.
	var xf:Array[Transform3D]=[]
	var tint:Array[Color]=[]
	for side in [-1,1]:
		for ix in 50:
			for iz in 34:
				var x=side*(8.66+(ix+r(.15,.85))*.32)
				var z=j+(iz+r(.15,.85))*.32
				if x>0 and GameState.yard_distance(z)<14.7:continue
				if patch(x,z)>.9:continue
				var y=height(x,z)
				if y<WATER+.38:continue
				var s=r(.4,.82)*smoothstep(8.6,9.9,absf(x))
				xf.append(Transform3D(Basis(UP,r(-PI,PI))*Basis.from_scale(Vector3(1.1,s,1.1)),Vector3(x,y-.02,z)))
				var dry=patch(x,z)>.15 or rng.randf()<.22
				var pal=["cdb678","d8c287","ba9f63","a89258"] if dry else ["9c8a52","a89458","b39a5c","8c7e4c","a08b50"]
				tint.append(Color(pick(pal)))
	for lod in 3:
		var keep=2 if lod==2 else 1
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes["grass%d"%lod]
		mm.instance_count=int(ceil(xf.size()/float(keep)))
		var k=0
		for i in xf.size():
			if i%keep!=0:continue
			mm.set_instance_transform(k,xf[i])
			mm.set_instance_color(k,tint[i])
			k+=1
		var node=MultiMeshInstance3D.new()
		node.name="Grass%d_%d"%[lod,j]
		node.multimesh=mm
		node.cast_shadow=0
		node.visibility_range_begin=[0.,15.,36.][lod]
		node.visibility_range_end=[16.,37.,67.][lod]
		node.visibility_range_end_margin=1.
		add_child(node)

func flowers(j:int):
	# Wildflowers grow in drifts: white umbels in flat-topped clusters, yellow
	# cups and a few pink heads on their own.
	var xf:Array[Transform3D]=[]
	var tint:Array[Color]=[]
	for i in 420:
		var z=r(j,j+10)
		var x=pick([1,-1])*r(8.85,22.)
		if x>0 and GameState.yard_distance(z)<15.:continue
		if sin(x*.19+z*.23+1.3*sin(z*.11))*sin(z*.17-x*.13)<.2:continue
		var y=height(x,z)
		if y<WATER+.5:continue
		var kind=rng.randi()%10
		var col=Color("fbf7e6") if kind<5 else (Color("f2c230") if kind<8 else Color("d97bb0"))
		var size=r(.07,.1) if kind<5 else (r(.032,.045) if kind<8 else r(.04,.055))
		var top=r(.36,.62)
		for k in (3 if kind<5 else 1):
			var p=Vector3(x+r(-.24,.24),y+top+r(-.06,.06),z+r(-.24,.24))
			xf.append(Transform3D(Basis(UP,r(-PI,PI))*Basis(Vector3.RIGHT,r(-.5,.5))*Basis.from_scale(Vector3(size,size,size)),p))
			tint.append(col.lerp(Color.WHITE,r(0.,.25)))
	# Russell lupins: purple/pink/white flower spikes drifting along the lake side.
	var lupin_cols=["8e4bc4","b65fc9","d976b8","f0d9ef","6d3fa6"]
	for i in 230:
		var z=r(j,j+10.)
		var x=-r(9.15,15.5)
		if GameState.yard_distance(z)<15.:continue
		if sin(x*.31+z*.27+1.4*sin(z*.12))*sin(z*.19-x*.2)<.05:continue
		var y=height(x,z)
		if y<WATER+.35:continue
		var col=Color(pick(lupin_cols)).lerp(Color.WHITE,r(0.,.16))
		var hgt=r(.55,1.05)
		var heads=rng.randi_range(5,9)
		for k in heads:
			var t=float(k)/float(maxi(1,heads-1))
			var sz=lerp(.085,.026,t)+.006*sin(k*2.1)
			var p=Vector3(x+r(-.06,.06),y+hgt*(.35+.65*t)+r(-.025,.025),z+r(-.06,.06))
			xf.append(Transform3D(Basis(UP,r(-PI,PI))*Basis(Vector3.RIGHT,r(-.35,.35))*Basis.from_scale(Vector3(sz,sz*1.35,sz)),p))
			tint.append(col.lerp(Color.WHITE,t*.24))
	if xf.is_empty():return
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=meshes["petal"]
	mm.instance_count=xf.size()
	for i in xf.size():
		mm.set_instance_transform(i,xf[i])
		mm.set_instance_color(i,tint[i])
	var node=MultiMeshInstance3D.new()
	node.name="Flowers_%d"%j
	node.multimesh=mm
	node.cast_shadow=0
	node.visibility_range_end=67.
	node.visibility_range_end_margin=1.
	add_child(node)

func cloud_texture():
	# Seamless fbm tile. One lookup spans about 11 km of sky, so cloud masses and
	# their shadows stay large.
	var noise=FastNoiseLite.new()
	noise.seed=9137
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency=.021
	noise.fractal_octaves=5
	var img=noise.get_seamless_image(256,256)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func cloud_volume():
	# 3D billow tile for the cumulus deck. The shader stretches it vertically,
	# so the puffs come out wider than tall.
	var noise=FastNoiseLite.new()
	noise.seed=9137
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency=.105
	noise.fractal_octaves=2
	var imgs=noise.get_seamless_image_3d(96,96,96)
	var tex=ImageTexture3D.new()
	tex.create(imgs[0].get_format(),96,96,96,false,imgs)
	return tex

func cloud_receiver(mat):
	mat.set_shader_parameter("cloud_noise",cloud_tex)
	mat.set_shader_parameter("cloud_wind",CLOUD_WIND)
	cloud_mats.append(mat)

func lake_bed():
	# Heightmap of the lake bed under the near shore (x -32..-4, z -800..260), so
	# the water shader can shade depth, foam and the shore line without reading
	# the depth buffer.
	var img=Image.create_empty(64,1024,false,Image.FORMAT_RH)
	for j in 1024:
		var z=-800.+1060.*(j+.5)/1024.
		for i in 64:
			img.set_pixel(i,j,Color(natural(-32.+28.*(i+.5)/64.,z),0.,0.,1.))
	return ImageTexture.create_from_image(img)

func _ready():
	rng.seed=271
	cloud_tex=cloud_texture()
	cloud_vol=cloud_volume()
	for k in 5:
		var m=ShaderMaterial.new()
		if k==0:
			# The terrain has its own material: masks in COLOR, everything else procedural.
			m.shader=preload("res://shaders/ground.gdshader")
			m.set_shader_parameter("grain",G.grain())
			m.set_shader_parameter("water_y",WATER)
		elif k==3:
			# Glacial turquoise lake, opaque and shaded from the baked bed heightmap.
			m.shader=preload("res://shaders/water.gdshader")
			m.set_shader_parameter("bed_tex",lake_bed())
			m.set_shader_parameter("bed_rect",Vector4(-32.,-800.,28.,1060.))
			m.set_shader_parameter("water_y",WATER)
			m.set_shader_parameter("shallow_color",Color("2fb7ae"))
			m.set_shader_parameter("deep_color",Color("0a465c"))
			m.set_shader_parameter("sand_color",Color("a8a698"))
			m.set_shader_parameter("foam_color",Color("eef7f5"))
		else:
			m.shader=preload("res://shaders/meadow.gdshader")
			m.set_shader_parameter("kind",k)
			m.set_shader_parameter("water_y",WATER)
			m.set_shader_parameter("grass_fade",Vector2(44.,62.))
		cloud_receiver(m)
		mats.append(m)
	for k in ["ball","tower"]:
		var m
		if k=="ball":
			m=SphereMesh.new()
			m.height=1.
			m.radial_segments=8
			m.rings=5
		else:
			m=CylinderMesh.new()
			m.height=1.
			m.radial_segments=12
			m.top_radius=.305
		m.material=mats[4]
		meshes[k]=m
	for k in ["ponga_trunk","cabbage_trunk"]:
		var cm=CylinderMesh.new()
		cm.height=1.
		cm.radial_segments=7
		cm.top_radius=.34 if k=="cabbage_trunk" else .42
		cm.bottom_radius=.5
		cm.material=mats[4]
		meshes[k]=cm
	meshes["ponga"]=ponga_frond()
	meshes["cabbage_top"]=cabbage_top()
	meshes["flax"]=flax_mesh()
	for k in ["ponga","cabbage_top","flax"]:
		meshes[k].surface_set_material(0,mats[4])
	meshes["grass0"]=tussock(16,3,1.)
	meshes["grass1"]=tussock(8,2,1.7)
	meshes["grass2"]=tussock(4,1,3.2)
	meshes["petal"]=flower()
	ground()
	build_terrain_collision()
	distant()
	southern_alps()
	dressing()
	flush_trees()
	flush()
	var we=WorldEnvironment.new()
	we.environment=env
	add_child(we)
	sky.shader=preload("res://shaders/sky.gdshader")
	sky.set_shader_parameter("cloud_noise",cloud_tex)
	sky.set_shader_parameter("cloud_volume",cloud_vol)
	sky.set_shader_parameter("cloud_layer",Vector4(CLOUD_SCALE,CLOUD_COVER,CLOUD_BASE,CLOUD_THICK))
	sky.set_shader_parameter("cloud_wind",CLOUD_WIND)
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky
	env.sky.radiance_size=Sky.RADIANCE_SIZE_512
	env.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	# Part of the ambient light now comes from the sky itself, so undersides and
	# interiors follow its direction instead of a flat fill colour.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=.38
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled=true
	env.fog_sky_affect=.11
	env.fog_sun_scatter=.34
	env.fog_aerial_perspective=.26
	env.fog_height=1.5
	env.fog_height_density=.045
	# Shadowed, anisotropic near-field scattering; cheap aerial perspective beyond.
	env.volumetric_fog_enabled=true
	env.volumetric_fog_length=72.
	env.volumetric_fog_detail_spread=1.7
	env.volumetric_fog_anisotropy=.74
	env.volumetric_fog_albedo=Color("f3f7ff")
	env.volumetric_fog_ambient_inject=.18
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
	env.adjustment_contrast=1.17
	env.adjustment_saturation=1.16
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_white=5.
	env.glow_enabled=true
	env.glow_intensity=.52
	env.glow_hdr_threshold=1.2
	env.glow_bloom=.025
	env.ssao_enabled=true
	env.ssao_radius=.68
	env.ssao_intensity=2.2
	env.ssao_power=2.
	env.ssao_light_affect=.1
	# Local bounce light, and screen-space reflections for the lake, chrome and enamel.
	env.ssil_enabled=true
	env.ssil_radius=1.6
	env.ssil_intensity=.75
	env.ssil_sharpness=.98
	env.ssil_normal_rejection=1.
	env.ssr_enabled=true
	env.ssr_max_steps=80
	env.ssr_fade_in=.12
	env.ssr_fade_out=4.
	env.ssr_depth_tolerance=.35
	add_child(sun)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=96.
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_split_1=.085
	sun.directional_shadow_split_2=.24
	sun.directional_shadow_split_3=.52
	sun.light_angular_distance=.65
	sun.shadow_blur=1.
	sun.light_specular=1.6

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
	var haze=.44+.46*warm+.17*twilight
	var dir=Vector3(cos(t),maxf(.11,absf(h)*.78),-.49).normalized()
	sun.look_at(-dir)
	sun.light_energy=.16+2.35*f
	sun.light_color=Color("97baff").lerp(Color("fff5dc").lerp(Color("ff9c59"),warm),f)
	sun.light_volumetric_fog_energy=1.4+.8*amber
	env.ambient_light_color=Color("7488c8").lerp(Color("a8ceff"),f).lerp(Color("8796d6"),twilight*.45)
	env.ambient_light_energy=.25+.14*f
	env.fog_light_color=Color("243355").lerp(Color("b8d9e4"),f).lerp(Color("f7ad86"),twilight*.72)
	env.fog_density=.0021+.0017*haze
	env.volumetric_fog_density=.0040+.0042*haze
	mist.set_shader_parameter("strength",haze*.52)
	mist.set_shader_parameter("drift",weather_time*.43)
	sky.set_shader_parameter("sun_tint",sun.light_color)
	sky.set_shader_parameter("zenith",Color("0d1732").lerp(Color("1173cb"),f))
	sky.set_shader_parameter("horizon",env.fog_light_color)
	sky.set_shader_parameter("cloud",env.fog_light_color.lerp(sun.light_color,f*.94))
	sky.set_shader_parameter("shade",env.fog_light_color.lerp(env.ambient_light_color,.56).darkened(.13))
	sky.set_shader_parameter("sun",dir if h>0 else -dir)
	sky.set_shader_parameter("drift",weather_time*.013)
	sun_dir=dir
	var shadow=Vector4(CLOUD_SCALE,CLOUD_COVER,CLOUD_BASE+CLOUD_THICK*.5,CLOUD_SHADOW*f)
	for m in cloud_mats:
		m.set_shader_parameter("cloud_sun",dir)
		m.set_shader_parameter("cloud_shadow",shadow)
		m.set_shader_parameter("cloud_time",weather_time)
	var cam=Vector3.ZERO
	var view=get_viewport()
	if view:
		var c=view.get_camera_3d()
		if c:cam=c.global_position
	sky.set_shader_parameter("cam_pos",cam)
	sky.set_shader_parameter("cloud_time",weather_time)
