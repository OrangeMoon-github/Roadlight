extends RefCounted
const PolyTrees=preload("res://scripts/PolyTrees.gd")
## Lakeside art-style pilot (Overwatch-like stylized PBR): sidewalks/curbs, plaza,
## RV lot, cafe terrace, market stall, community garden, repair yard, trees & props.
## Keep all geometry anchored to the existing town blueprint; visual only except new small buildings.
const G=preload("res://scripts/Geo.gd")
const PaintedGround=preload("res://scripts/PaintedGround.gd")
const TownArch=preload("res://scripts/TownArch.gd")
const TownLife=preload("res://scripts/TownLife.gd")
const PaintedBuilding=preload("res://scripts/PaintedBuilding.gd")
static var _mats={}

static func mat(col:String,rough:=0.84,metal:=0.0,double_sided:=false)->StandardMaterial3D:
	var k=col+"|%.2f|%.2f|%s"%[rough,metal,str(double_sided)]
	if !_mats.has(k):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(col)
		m.roughness=rough
		m.metallic=metal
		if double_sided:m.cull_mode=BaseMaterial3D.CULL_DISABLED
		_mats[k]=m
	return _mats[k]

static func box(parent:Node3D,pos:Vector3,size:Vector3,col:String,rough:=0.84,rot:=Vector3.ZERO,metal:=0.0)->MeshInstance3D:
	var m:MeshInstance3D=G.box(parent,pos,size,col)
	m.material_override=mat(col,rough,metal)
	m.rotation=rot
	return m

static func cyl(parent:Node3D,pos:Vector3,r:float,h:float,col:String,rough:=0.84,top:=1.0,sides:=16,metal:=0.0)->MeshInstance3D:
	var m:MeshInstance3D=G.cyl(parent,pos,r,h,col,top,sides)
	m.material_override=mat(col,rough,metal)
	return m

static func oval(parent:Node3D,pos:Vector3,size:Vector3,col:String,rough:=0.9)->MeshInstance3D:
	var m:MeshInstance3D=G.oval(parent,pos,size,col)
	m.material_override=mat(col,rough)
	return m

static func P(t:Dictionary,lx:float,ly:float,y:=0.0)->Vector3:
	return Vector3(lx-150.0,float(t.y)+y,float(t.main_z)-(ly-125.0))

static func W(t:Dictionary,x:float,z:float,y:=0.0)->Vector3:
	return Vector3(x,float(t.y)+y,z)

static func _grp(parent:Node3D,t:Dictionary,x:float,z:float,y:=0.0)->Node3D:
	return G.group(parent,W(t,x,z,y))

static func _flat(parent:Node3D,t:Dictionary,x0:float,z0:float,x1:float,z1:float,top:float,col:String,rough:=0.9)->void:
	var w=absf(x1-x0);var d=absf(z1-z0)
	box(parent,W(t,(x0+x1)*.5,(z0+z1)*.5,top-0.01),Vector3(w,0.02,d),col,rough)

static func _flat_tex(parent:Node3D,t:Dictionary,x0:float,z0:float,x1:float,z1:float,top:float,key:String,map:Node3D)->void:
	# hand-painted paved surface (world-space tiled material)
	var w=absf(x1-x0);var d=absf(z1-z0)
	var m=box(parent,W(t,(x0+x1)*.5,(z0+z1)*.5,top-0.01),Vector3(w,0.02,d),"ffffff",0.9)
	m.material_override=PaintedGround.material(key,map)

static func _label(parent:Node3D,pos:Vector3,text:String,color:String,px:float,yaw:float,outline:=5)->Label3D:
	var l:Label3D=G.sign_text(parent,pos,text,color,px,yaw)
	l.outline_size=outline
	l.outline_modulate=Color("1c2825")
	l.double_sided=false
	return l

static func _catmull(p0:Vector2,p1:Vector2,p2:Vector2,p3:Vector2,t:float)->Vector2:
	var t2=t*t;var t3=t2*t
	return 0.5*((2.0*p1)+(-p0+p2)*t+(2.0*p0-5.0*p1+4.0*p2-p3)*t2+(-p0+3.0*p1-3.0*p2+p3)*t3)

static func _main_samples()->Array:
	var raw=[Vector2(0,112.5),Vector2(0,87.5),Vector2(1,27.5),Vector2(0,-32.5),Vector2(1,-92.5),Vector2(0,-167.5),Vector2(0,-187.5)]
	var ctrl=[raw[0]*2.0-raw[1]]+raw+[raw[-1]*2.0-raw[-2]]
	var pts=[]
	for i in range(1,ctrl.size()-2):
		for k in 18:
			pts.append(_catmull(ctrl[i-1],ctrl[i],ctrl[i+1],ctrl[i+2],float(k)/18.0))
	pts.append(raw[-1])
	var out=[];var total=0.0
	for i in pts.size():
		var p:Vector2=pts[i];var prev:Vector2=pts[maxi(i-1,0)];var nxt:Vector2=pts[mini(i+1,pts.size()-1)]
		var tan=nxt-prev
		if tan.length()<.001:tan=Vector2(0,-1)
		tan=tan.normalized()
		if i>0:total+=p.distance_to(pts[i-1])
		out.append({"p":p,"side":Vector2(-tan.y,tan.x),"dist":total})
	return out

static func _street_x_at_z(z:float)->float:
	var raw=[Vector2(0,112.5),Vector2(0,87.5),Vector2(1,27.5),Vector2(0,-32.5),Vector2(1,-92.5),Vector2(0,-167.5)]
	for i in range(raw.size()-1):
		var a:Vector2=raw[i];var b:Vector2=raw[i+1]
		if z<=a.y and z>=b.y:
			var f=clampf((a.y-z)/maxf(a.y-b.y,.001),0.0,1.0)
			return lerpf(a.x,b.x,f)
	return 0.0

const GAPS_EAST=[[-105.0,-96.0],[14.0,32.0]]
const GAPS_WEST=[[-66.0,-59.0]]

static func _in_gaps(z:float,gaps:Array)->bool:
	for g in gaps:
		if z>=float(g[0]) and z<=float(g[1]):return true
	return false

static func _strip(parent:Node3D,t:Dictionary,samples:Array,sign:float,o0:float,o1:float,y:float,col:String,rough:float,gaps:Array,face_low:float=-1.0,tex_key:String="",map:Node3D=null)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any=false
	for i in range(samples.size()-1):
		var a:Dictionary=samples[i];var b:Dictionary=samples[i+1]
		var midz=(a.p.y+b.p.y)*.5
		if _in_gaps(midz,gaps):continue
		var a0:Vector2=a.p+a.side*sign*o0;var a1:Vector2=a.p+a.side*sign*o1
		var b0:Vector2=b.p+b.side*sign*o0;var b1:Vector2=b.p+b.side*sign*o1
		var yy=float(t.y)+y
		var va0=Vector3(a0.x,yy,a0.y);var va1=Vector3(a1.x,yy,a1.y);var vb0=Vector3(b0.x,yy,b0.y);var vb1=Vector3(b1.x,yy,b1.y)
		for v in [va0,va1,vb0, va1,vb1,vb0]:
			st.set_normal(Vector3.UP);st.add_vertex(v)
		if face_low>=0.0:
			var la=Vector3(a0.x,float(t.y)+face_low,a0.y);var lb=Vector3(b0.x,float(t.y)+face_low,b0.y)
			var n=Vector3(-float(a.side.x)*sign,0.0,-float(a.side.y)*sign)
			for v in [la,va0,lb, va0,vb0,lb]:
				st.set_normal(n);st.add_vertex(v)
		any=true
	if !any:return
	var mi:=MeshInstance3D.new();mi.mesh=st.commit()
	if tex_key!="":mi.material_override=PaintedGround.material(tex_key,map)
	else:mi.material_override=mat(col,rough,0.0,face_low>=0.0)
	mi.cast_shadow=0;parent.add_child(mi)

static func _streets(map:Node3D,t:Dictionary)->void:
	var s=_main_samples()
	for sign in [1.0,-1.0]:
		var gaps=GAPS_EAST if sign>0.0 else GAPS_WEST
		_strip(map,t,s,sign,4.82,7.45,0.095,"d7cdb9",0.9,gaps,-1.0,"sidewalk",map)
		_strip(map,t,s,sign,7.18,7.45,0.099,"b7a88e",0.9,gaps,-1.0,"sidewalk_edge",map)
		_strip(map,t,s,sign,4.50,4.82,0.150,"f0e6d2",0.86,gaps,0.02)
	# driveway apron into the RV lot
	_flat_tex(map,t,4.50,14.0,7.46,32.0,0.034,"stone_cool",map)
	# crosswalks
	for cz in [40.0,-54.0,-112.0]:
		var cx=_street_x_at_z(cz)
		for i in range(-2,3):
			box(map,W(t,cx+float(i)*1.48,cz,0.042),Vector3(0.72,0.006,2.6),"efe7d3",0.72)
	# drains / manholes
	for item in [[-4.0,24.0],[4.2,-30.0],[-4.3,-88.0],[4.1,-120.0]]:
		cyl(map,W(t,float(item[0]),float(item[1]),0.038),0.36,0.012,"596566",0.5,1.0,16,0.5)

# ---------------- building facades ----------------
static func _awning(g:Node3D,front:float,w:float,d:float,center_z:float,width:float,y:float,accent:String,trim:String)->void:
	var n=8 if width>4.4 else 6
	var sw=width/float(n)
	for i in n:
		var z=center_z-width*.5+sw*(float(i)+.5)
		var col=accent if i%2==0 else trim
		var m:=box(g,Vector3(front*(w*.5+0.72),y,z),Vector3(1.46,0.075,sw+0.015),col,0.72,Vector3(0,0,-front*0.24))
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# scalloped front valance
		box(g,Vector3(front*(w*.5+1.40),y-0.25,z),Vector3(0.055,0.22,sw*.94),col,0.74)
	box(g,Vector3(front*(w*.5+0.72),y+0.03,center_z),Vector3(1.5,0.11,width+0.12),trim,0.72,Vector3(0,0,-front*0.24))

static func _dress_building(map:Node3D,t:Dictionary,b:Dictionary,trim:String,accent:String,kind:String)->void:
	var lx0=float(b.x0);var ly0=float(b.y0);var lx1=float(b.x1);var ly1=float(b.y1)
	var cx=(lx0+lx1)*.5;var cy=(ly0+ly1)*.5
	var c=P(t,cx,cy,0.0)
	var g=G.group(map,c)
	var w=absf(lx1-lx0);var d=absf(ly1-ly0);var h=float(b.get("h",4.0))
	var front=1.0 if cx<150.0 else -1.0
	# crisp roofline fascia all around
	box(g,Vector3(0,h+0.06,d*.5+0.60),Vector3(w+1.20,0.20,0.16),trim,0.82)
	box(g,Vector3(0,h+0.06,-d*.5-0.60),Vector3(w+1.20,0.20,0.16),trim,0.82)
	box(g,Vector3(w*.5+0.60,h+0.06,0),Vector3(0.16,0.20,d+1.20),trim,0.82)
	box(g,Vector3(-w*.5-0.60,h+0.06,0),Vector3(0.16,0.20,d+1.20),trim,0.82)
	# corner pilasters + painted belt band on street wall
	for sz in [-1.0,1.0]:
		box(g,Vector3(front*(w*.5+0.10),h*.5,sz*(d*.5-0.18)),Vector3(0.32,h,0.34),trim,0.84)
	box(g,Vector3(front*(w*.5+0.065),2.72,0),Vector3(0.10,0.42,d-0.9),accent,0.8)
	box(g,Vector3(front*(w*.5+0.075),2.96,0),Vector3(0.09,0.10,d-0.8),trim,0.82)
	# street-facing window frames, shutters, flower boxes
	var floors=maxi(1,int(round(h/3.2)))
	var nz=maxi(2,int(d/3.2))
	for fl in floors:
		var wy=1.55+float(fl)*2.9
		if wy>h-0.7:continue
		for i in nz:
			var pz=lerpf(-d*.5+1.0,d*.5-1.0,(float(i)+.5)/float(nz))
			var wx=front*(w*.5+0.11)
			var fx=front*(w*.5+0.125)
			# chunky painted frame
			box(g,Vector3(fx,wy+0.64,pz),Vector3(0.12,0.14,1.28),trim,0.8)
			box(g,Vector3(fx,wy-0.60,pz),Vector3(0.16,0.12,1.34),trim,0.8)
			box(g,Vector3(fx,wy,pz-0.58),Vector3(0.12,1.34,0.13),trim,0.8)
			box(g,Vector3(fx,wy,pz+0.58),Vector3(0.12,1.34,0.13),trim,0.8)
			# painted shutters either side
			for s in [-1.0,1.0]:
				box(g,Vector3(front*(w*.5+0.085),wy,pz+s*0.82),Vector3(0.08,1.20,0.34),accent,0.8)
			# flower boxes on ground floor every other window
			if fl==0 and i%2==0:
				box(g,Vector3(front*(w*.5+0.28),wy-0.83,pz),Vector3(0.34,0.28,1.18),"9a6d45",0.86)
				box(g,Vector3(front*(w*.5+0.28),wy-0.68,pz),Vector3(0.28,0.10,1.06),"5f8e4c",0.9)
				for k in 4:
					var fz=pz+lerpf(-0.42,0.42,float(k)/3.0)
					oval(g,Vector3(front*(w*.5+0.35),wy-0.54,fz),Vector3(0.22,0.20,0.22),"f1b64f" if (k+i)%2==0 else "e66d57",0.85)
	# door frame + chunky stripes awning
	var door_z=-d*.18
	box(g,Vector3(front*(w*.5+0.105),2.12,door_z),Vector3(0.14,0.16,1.55),trim,0.8)
	box(g,Vector3(front*(w*.5+0.105),1.0,door_z-0.62),Vector3(0.14,2.0,0.16),trim,0.8)
	box(g,Vector3(front*(w*.5+0.105),1.0,door_z+0.62),Vector3(0.14,2.0,0.16),trim,0.8)
	if kind!="garage" and kind!="boathouse":
		var aw_w=clampf(d*.46,3.6,6.6)
		_awning(g,front,w,d,door_z,aw_w,2.86,accent,trim)
	elif kind=="boathouse":
		_awning(g,front,w,d,door_z,4.2,2.55,"3f9a98","f0e2c8")
	# roof appurtenances per kind
	if kind=="garage":
		for z in [-d*.28,d*.26]:
			cyl(g,Vector3(w*.12,h+1.15,z),0.55,1.55,"7d8b88",0.5,1.0,12,0.35)
			cyl(g,Vector3(w*.12,h+1.98,z),0.68,0.18,"e5893a",0.6,1.0,12)
		box(g,Vector3(-w*.18,h+0.72,d*.22),Vector3(2.8,1.2,2.0),"3f7b76",0.6)
		box(g,Vector3(-w*.18,h+1.37,d*.22),Vector3(3.0,0.14,2.2),"efe4cc",0.8)
	elif kind=="inn":
		# timber porch canopy + chimney + hanging sign
		var px=front*(w*.5+1.25)
		for pz in [-d*.5+0.9,0.0,d*.5-0.9]:
			box(g,Vector3(px,1.5,pz),Vector3(0.22,3.0,0.22),"8b5d3b",0.86)
		box(g,Vector3(px,3.02,0),Vector3(0.26,0.24,d-1.4),"8b5d3b",0.86)
		box(g,Vector3(front*(w*.5+0.68),3.16,0),Vector3(1.55,0.16,d-0.8),"d87652",0.76,Vector3(0,0,-front*0.18))
		for pz in [-d*.30,d*.30]:
			box(g,Vector3(px,3.36,pz),Vector3(0.55,0.6,0.55),"8a5a3d",0.85)
			oval(g,Vector3(px,3.86,pz),Vector3(0.68,0.26,0.68),"f2e3c6",0.85)
		box(g,Vector3(w*.25,h+1.45,d*.24),Vector3(1.15,1.7,1.15),"ad6d4f",0.88)
		box(g,Vector3(w*.25,h+2.38,d*.24),Vector3(1.35,0.20,1.35),"f0e4ce",0.82)
		# hanging tavern sign under porch beam
		var hs=G.group(g,Vector3(front*(w*.5+2.35),2.45,door_z+1.9))
		box(hs,Vector3(0,0,0),Vector3(0.12,0.95,1.55),"2f7f7c",0.72)
		box(hs,Vector3(0,0.02,0),Vector3(0.14,0.76,1.36),"f2e4c8",0.8)
		_label(hs,Vector3(front*0.085,-0.02,0),"旅社 · INN","1e4d4b",0.26,PI*0.5*front)
		box(g,Vector3(front*(w*.5+2.35),2.98,door_z+1.9),Vector3(0.08,0.5,0.08),"4c4a42",0.5)
	elif kind=="supply":
		box(g,Vector3(front*(w*.5+0.14),3.55,-d*.16),Vector3(0.12,0.95,4.4),"efe5d0",0.82)
		_label(g,Vector3(front*(w*.5+0.22),3.55,-d*.16),"补给站 · SUPPLY","1f5654",0.48,PI*0.5*front)
		cyl(g,Vector3(-w*.22,h+0.95,d*.2),0.52,1.35,"e7dcc5",0.7,1.0,12)
		oval(g,Vector3(-w*.22,h+1.68,d*.2),Vector3(1.14,0.42,1.14),"3f8d89",0.65)
	elif kind=="cafe":
		for z in [-d*.28,d*.24]:
			cyl(g,Vector3(w*.18,h+0.82,z),0.30,1.1,"8b9792",0.5,1.0,10,0.3)
			cyl(g,Vector3(w*.18,h+1.42,z),0.42,0.14,"e5893a",0.6,1.0,10)
		box(g,Vector3(front*(w*.5+0.14),3.35,0),Vector3(0.12,0.86,5.2),"efe5d1",0.82)
		_label(g,Vector3(front*(w*.5+0.22),3.35,0),"湖畔咖啡 · CAFE","8f3e2e",0.46,PI*0.5*front)
	elif kind=="clinic":
		box(g,Vector3(front*(w*.5+0.13),3.35,-d*.12),Vector3(0.12,0.9,3.8),"efe8d8",0.82)
		_label(g,Vector3(front*(w*.5+0.21),3.35,-d*.12),"诊所 · CLINIC","266c68",0.48,PI*0.5*front)
		# teal cross emblem
		box(g,Vector3(front*(w*.5+0.20),3.42,1.75),Vector3(0.10,0.62,0.20),"2f9a94",0.7)
		box(g,Vector3(front*(w*.5+0.20),3.42,1.75),Vector3(0.10,0.20,0.62),"2f9a94",0.7)
	elif kind=="boathouse":
		for z in [-d*.2,d*.25]:
			cyl(g,Vector3(0,h+0.72,z),0.38,0.74,"c9a36f",0.8,1.0,12)
		box(g,Vector3(front*(w*.5+0.16),2.95,d*.12),Vector3(0.12,0.72,4.8),"efe4cf",0.82)
		_label(g,Vector3(front*(w*.5+0.24),2.95,d*.12),"湖湾码头 · BOATHOUSE","1f5250",0.44,PI*0.5*front)

static func _buildings(map:Node3D,t:Dictionary)->void:
	var specs=[
		[{"x0":195,"y0":196,"x1":242,"y1":232,"h":5.2},  "f2e5cc","e5893a","garage"],
		[{"x0":108,"y0":170,"x1":141,"y1":197,"h":4.4},  "f3ead7","e5893a","supply"],
		[{"x0":190,"y0":102,"x1":218,"y1":124,"h":3.8},  "fff1dc","2f8f8a","cafe"],
		[{"x0":108,"y0":88,"x1":140,"y1":110,"h":3.8},   "f8f1df","e5893a","clinic"],
		[{"x0":82,"y0":138,"x1":108,"y1":162,"h":3.5},   "efe3cb","3f9a98","boathouse"],
	]
	for sp in specs:
		_dress_building(map,t,sp[0],str(sp[1]),str(sp[2]),str(sp[3]))

# ---------------- stylized trees / bushes / flowers ----------------
static func _tree(parent:Node3D,pos:Vector3,s:=1.0,palette:=0)->void:
	# Poly Haven cold-climate conifer billboard (replaces old round procedural tree)
	var key=["fir_tall_b","fir_tall_c"][palette%2]
	parent.add_child(PolyTrees.billboard_node(key,pos,5.4*s,Color(0.92,0.98,0.96)))

static func _pine(parent:Node3D,pos:Vector3,s:=1.0)->void:
	parent.add_child(PolyTrees.billboard_node("pine_small_b",pos,4.9*s,Color(0.88,0.96,0.94)))

static func _bush(parent:Node3D,pos:Vector3,s:=1.0,flowers:="")->void:
	oval(parent,pos+Vector3(-0.42*s,0.42*s,0.06*s),Vector3(1.15*s,0.88*s,1.05*s),"4f8f4c",0.93)
	oval(parent,pos+Vector3(0.35*s,0.48*s,-0.08*s),Vector3(1.25*s,0.98*s,1.1*s),"64a858",0.92)
	oval(parent,pos+Vector3(0.02*s,0.66*s,0.22*s),Vector3(0.92*s,0.78*s,0.88*s),"86be66",0.9)
	if flowers!="":
		for k in 5:
			var a=float(k)*1.256+0.4
			oval(parent,pos+Vector3(cos(a)*0.48*s,0.86*s,sin(a)*0.42*s),Vector3(0.22*s,0.20*s,0.22*s),flowers,0.82)

static func _flower_clump(parent:Node3D,pos:Vector3,col:String,s:=1.0)->void:
	for k in 4:
		var a=float(k)*1.57+0.3
		box(parent,pos+Vector3(cos(a)*0.22*s,0.16*s,sin(a)*0.22*s),Vector3(0.06*s,0.32*s,0.06*s),"4f8a4a",0.9)
		oval(parent,pos+Vector3(cos(a)*0.22*s,0.38*s,sin(a)*0.22*s),Vector3(0.26*s,0.22*s,0.26*s),col,0.8)

static func _planter(map:Node3D,pos:Vector3,yaw:=0.0,w:=2.4,col:="a8794f")->void:
	TownLife.planter(map,pos,yaw,w,col)

static func _bench(map:Node3D,pos:Vector3,yaw:=0.0,col:="b88254")->void:
	TownLife.bench(map,pos,yaw,col)

static func _crate(parent:Node3D,pos:Vector3,sz:Vector3,col:="b48758")->void:
	box(parent,pos+Vector3(0,sz.y*.5,0),sz,col,0.9)
	box(parent,pos+Vector3(0,sz.y*.82,0),Vector3(sz.x+0.06,0.08,sz.z+0.06),"8a603c",0.9)
	box(parent,pos+Vector3(0,sz.y*.22,0),Vector3(sz.x+0.06,0.07,sz.z+0.06),"8a603c",0.9)

static func _barrel(parent:Node3D,pos:Vector3,col:="3f8f8a",h:=1.05)->void:
	cyl(parent,pos+Vector3(0,h*.5,0),0.36,h,col,0.62,1.0,14,0.15)
	for y in [0.24,0.78]:
		cyl(parent,pos+Vector3(0,h*y,0),0.385,0.075,"d9d2c1",0.5,1.0,14,0.35)

static func _tire_stack(parent:Node3D,pos:Vector3,count:=3)->void:
	for i in count:
		var m:=MeshInstance3D.new()
		var tm:=TorusMesh.new();tm.inner_radius=0.22;tm.outer_radius=0.56;tm.rings=14;tm.ring_segments=8
		m.mesh=tm;m.material_override=mat("323a3c",0.86);m.position=pos+Vector3(0.03*float(i%2),0.19+float(i)*0.28,0.02*float(i%2));m.rotation.y=float(i)*0.7
		parent.add_child(m)

static func _fence_run(map:Node3D,a:Vector3,b:Vector3,col:="efe4cf",post_gap:=2.6,h:=0.95)->void:
	var dv=b-a;var ln=Vector2(dv.x,dv.z).length();if ln<0.3:return
	var by=a.y;var wm=TownArch._flatmat(col,0.55,0.0,false);var wm2=TownArch._flatmat("e8dcc4",0.55,0.0,false)
	var npost=maxi(2,int(ceil(ln/maxf(post_gap,1.2)))+1)
	for i in npost:
		var p=a.lerp(b,float(i)/float(npost-1))
		TownArch._mcyl(map,Vector3(p.x,by+h*0.55,p.z),0.085,h*1.06,wm,Vector3.ZERO,10)
		TownArch._ball(map,Vector3(p.x,by+h*1.12,p.z),0.12,wm2)
	TownArch._tube(map,Vector3(a.x,by+h*0.35,a.z),Vector3(b.x,by+h*0.35,b.z),0.04,wm,8)
	TownArch._tube(map,Vector3(a.x,by+h*0.84,a.z),Vector3(b.x,by+h*0.84,b.z),0.04,wm,8)
	var np=maxi(3,int(round(ln/0.46)))
	for i in np:
		var p=a.lerp(b,(float(i)+0.5)/float(np))
		TownArch._mcyl(map,Vector3(p.x,by+h*0.58,p.z),0.042,h*0.78,wm,Vector3.ZERO,8)
		TownArch._ball(map,Vector3(p.x,by+h*0.96,p.z),0.055,wm2)

static func _big_tree_planter(map:Node3D,pos:Vector3)->void:
	# rounded stone drum planter with metal rim + mulch + big tree
	var st:=PaintedBuilding.stone("cfc3ae",0.55)
	TownArch._mcyl(map,pos+Vector3(0,0.30,0),1.55,0.60,st,Vector3.ZERO,24)
	TownArch._torus(map,pos+Vector3(0,0.62,0),Vector3.UP,1.55,0.10,PaintedBuilding.metal("b58a52",0.55,0.78))
	TownArch._mcyl(map,pos+Vector3(0,0.63,0),1.42,0.08,G.paint("5d4634"),Vector3.ZERO,24)
	for k in 5:
		var a=float(k)*TAU/5.0+0.4
		TownArch._ball(map,pos+Vector3(cos(a)*1.12,0.82,sin(a)*1.12),0.30,G.paint("639f50"))
	_tree(map,pos,1.0,0)

static func _lamp_post(map:Node3D,pos:Vector3,yaw:=0.0)->void:
	TownLife.lamp_post(map,pos,yaw)

static func _plaza(map:Node3D,t:Dictionary)->void:
	var x0=7.45;var x1=38.0;var z0=-66.5;var z1=-48.5
	# raised terracotta platform (visibly above the grass, stone skirt + steps)
	TownLife.raised_pad_world(map,t,x0,z0,x1,z1,0.16,"terracotta",{"border_col":"e9dfcb","edge_col":"b19f8a","steps":[{"side":"-x","at":0.0,"w":4.4},{"side":"+z","at":0.0,"w":3.4}],"collider":true})
	_flat_tex(map,t,x0+1.6,z0+1.6,x1-1.6,z1-1.6,0.168,"stone",map)
	# graphic checker tiles (hand-painted terracotta insets on the cream stone field)
	var tx0=x0+2.2;var tx1=x1-2.2;var tz0=z0+2.2;var tz1=z1-2.2
	var cols=7;var rows=4
	for ix in cols:
		for iz in rows:
			if (ix+iz)%2==1:continue
			var px=lerpf(tx0,tx1,(float(ix)+.5)/float(cols));var pz=lerpf(tz0,tz1,(float(iz)+.5)/float(rows))
			var tw=(tx1-tx0)/float(cols);var td=(tz1-tz0)/float(rows)
			_flat_tex(map,t,px-tw*.42,pz-td*.42,px+tw*.42,pz+td*.42,0.176,"terracotta_warm" if (ix+iz)%4==0 else "terracotta",map)
	# edge planters + benches + lamp posts
	for pz in [-63.0,-52.0]:
		_planter(map,W(t,9.2,pz,0.0),PI*0.5,2.2,"a8794f")
	_bench(map,W(t,16.0,-50.0,0.0),PI)
	_bench(map,W(t,29.0,-64.8,0.0),0.0)
	for lp in [[8.6,-49.0],[36.8,-49.0],[8.6,-66.0],[36.8,-66.0]]:
		_lamp_post(map,W(t,float(lp[0]),float(lp[1]),0.0),0.0 if lp[0]<20.0 else PI)
	_big_tree_planter(map,W(t,22.7,-57.5,0.0))
	# notice board by the street corner
	var nb:Node3D=G.group(map,W(t,8.7,-47.0,0.0));nb.rotation.y=PI*0.5
	for sx in [-1.1,1.1]:box(nb,Vector3(sx,1.1,0),Vector3(0.14,2.2,0.14),"7a5a3d",0.86)
	box(nb,Vector3(0,1.85,0),Vector3(2.7,1.45,0.14),"f2e6cf",0.82)
	box(nb,Vector3(0,1.85,-0.02),Vector3(2.42,1.18,0.12),"3d7f7c",0.78)
	box(nb,Vector3(0,2.66,0),Vector3(3.0,0.15,0.7),"e5893a",0.75,Vector3(0.12,0,0))
	_label(nb,Vector3(0,1.86,0.10),"湖湾镇公告栏","f7efd9",0.34,0.0,4)

static func _rv_parking(map:Node3D,t:Dictionary)->void:
	var x0=7.45;var x1=38.5;var z0=12.5;var z1=36.5
	_flat_tex(map,t,x0,z0,x1,z1,0.050,"stone_cool",map)
	# border strips
	_flat_tex(map,t,x0,z0,x1,z0+0.35,0.055,"stone_cool_dark",map)
	_flat_tex(map,t,x0,z1-0.35,x1,z1,0.055,"stone_cool_dark",map)
	# crisp white bay lines + concrete wheel stops
	var lines=[11.0,16.5,22.0,27.5,33.0]
	for lx in lines:
		box(map,W(t,lx,(z0+z1)*.5-0.3,0.059),Vector3(0.13,0.006,18.4),"f1ead8",0.74)
	var centers=[13.75,19.25,24.75,30.25]
	for cx in centers:
		box(map,W(t,cx,z1-2.4,0.12),Vector3(1.85,0.16,0.26),"e9dfca",0.88)
		box(map,W(t,cx,z1-2.4,0.06),Vector3(1.95,0.10,0.36),"c9bda4",0.9)
	# signage, bins, planting along the outer edge
	var sg:Node3D=G.group(map,W(t,35.4,31.2,0.0));sg.rotation.y=-PI*0.5
	for sx in [-1.2,1.2]:box(sg,Vector3(sx,1.25,0),Vector3(0.14,2.5,0.14),"7a5a3d",0.86)
	box(sg,Vector3(0,2.15,0),Vector3(3.0,1.25,0.16),"f3ead6",0.82)
	box(sg,Vector3(0,2.15,0.03),Vector3(2.72,0.98,0.14),"2f807d",0.78)
	_label(sg,Vector3(0,2.16,0.14),"房车停车 · RV PARK","f7f0dc",0.34,0.0,4)
	for pz in [13.6,35.2]:
		_planter(map,W(t,37.8,pz,0.0),PI*0.5,2.4,"8f6847")
	# bench + bin + info totem
	_bench(map,W(t,9.3,34.4,0.0),-PI*0.5)
	cyl(map,W(t,9.0,31.6,0.0),0.28,0.72,"3f7b76",0.6,1.0,12)
	cyl(map,W(t,9.0,32.0,0.0),0.32,0.08,"e5893a",0.6,1.0,12)
	# painted bay numbers on the ground
	var bays=[13.75,19.25,24.75,30.25]
	for i in bays.size():
		var l:Label3D=G.sign_text(map,W(t,float(bays[i]),33.2,0.071),"0%d"%(i+1),"eef0df",0.62,0.0)
		l.rotation.x=-PI*0.5
		l.outline_size=0
		l.modulate=Color("3d6261")
	# water/dump station pillar on the outer edge
	var ds:Node3D=G.group(map,W(t,37.2,17.0,0.0));ds.rotation.y=-PI*0.5
	box(ds,Vector3(0,0.85,0),Vector3(0.7,1.7,0.7),"3f8a86",0.6)
	box(ds,Vector3(0,1.35,0.37),Vector3(0.46,0.42,0.06),"f5ecd6",0.72)
	_label(ds,Vector3(0,1.36,0.43),"加水 · 排污","2d5553",0.26,0.0,2)
	box(ds,Vector3(0,1.78,0),Vector3(0.94,0.14,0.94),"e5893a",0.7)
	cyl(ds,Vector3(0.72,0.42,0),0.09,0.84,"3a4f50",0.5,0.8,8,0.3)
	# a parked vintage camper in the far bay (leaves bays 1-3 open for the player)
	_camper(map,W(t,30.25,24.2,0.0),"f2e6cc","3f8f8a","e5893a")
	# planner strips + flower clumps along the back border
	for bx in [10.0,35.2]:
		_planter(map,W(t,bx,36.0,0.0),0.0,2.2,"8f6847")

static func _cafe_terrace(map:Node3D,t:Dictionary)->void:
	var x0=8.6;var x1=36.8;var z0=-37.2;var z1=-22.0
	TownLife.raised_pad_world(map,t,x0,z0,x1,z1,0.135,"terracotta",{"border_col":"e9dfcb","edge_col":"b19f8a","steps":[{"side":"-x","at":0.0,"w":3.8}],"collider":true})
	_flat_tex(map,t,x0+0.9,z0+0.9,x1-0.9,z1-0.9,0.143,"stone",map)
	# graphic checker inset
	var cols=6;var rows=3
	for ix in cols:
		for iz in rows:
			if (ix+iz)%2==1:continue
			var px=lerpf(x0+1.5,x1-1.5,(float(ix)+.5)/float(cols));var pz=lerpf(z0+1.5,z1-1.5,(float(iz)+.5)/float(rows))
			var tw=(x1-x0-3.0)/float(cols);var td=(z1-z0-3.0)/float(rows)
			_flat_tex(map,t,px-tw*.40,pz-td*.40,px+tw*.40,pz+td*.40,0.149,"terracotta_warm",map)
	# 6 cafe sets with striped umbrellas
	var sets=[[14.2,-26.0,"2f8f8a"],[21.8,-29.5,"e5893a"],[29.7,-25.8,"2f8f8a"],[14.5,-34.0,"e5893a"],[25.2,-34.6,"2f8f8a"],[32.6,-32.4,"e5893a"]]
	for it in sets:
		var p=W(t,float(it[0]),float(it[1]),0.0);var col=str(it[2])
		cyl(map,p+Vector3(0,0.74,0),0.74,0.09,"f4ead7",0.7)
		cyl(map,p+Vector3(0,0.38,0),0.08,0.72,"3f4c4b",0.55,0.8,10,0.3)
		cyl(map,p+Vector3(0,0.05,0),0.40,0.07,"3f4c4b",0.55,1.0,14,0.3)
		for s in [-1.0,1.0]:
			var ch=W(t,float(it[0])+s*0.82,float(it[1])+s*0.34,0.0)
			box(map,ch+Vector3(0,0.45,0),Vector3(0.48,0.08,0.46),"f4ead7" if s>0.0 else col,0.78)
			box(map,ch+Vector3(s*0.21,0.78,0),Vector3(0.09,0.66,0.46),col if s>0.0 else "f4ead7",0.78)
			for cx in [-0.17,0.17]:
				box(map,ch+Vector3(cx,0.22,0),Vector3(0.06,0.45,0.36),"445351",0.6,Vector3.ZERO,0.2)
		for s in [-1.0,1.0]:
			cyl(map,p+Vector3(0,1.62,0),0.055,2.95,"f2e7cf",0.82,0.8,8)
			cyl(map,p+Vector3(0,3.16,0),2.05,0.58,col,0.82,0.09,12)
			cyl(map,p+Vector3(0,3.49,0),0.12,0.16,"f7efdd",0.75,1.0,8)
	# edge planters + lamp posts + menu boards
	for pz in [-35.6,-30.0,-24.4]:
		_planter(map,W(t,9.05,pz,0.0),PI*0.5,2.2,"8f6847")
	for lp in [[9.2,-22.7],[36.2,-22.7],[9.2,-36.6],[36.2,-36.6]]:
		_lamp_post(map,W(t,float(lp[0]),float(lp[1]),0.0),0.0 if float(lp[0])<20.0 else PI)
	# serving cart near the cafe side
	var cart:Node3D=G.group(map,W(t,35.8,-28.8,0.0))
	box(cart,Vector3(0,0.82,0),Vector3(2.4,0.85,1.1),"f2e5cb",0.84)
	box(cart,Vector3(0,1.27,0),Vector3(2.55,0.10,1.25),"a8794f",0.86)
	box(cart,Vector3(0,0.50,0),Vector3(2.1,0.28,0.92),"3f8a86",0.78)
	for wx in [-0.86,0.86]:
		var wm:MeshInstance3D=G.cyl(cart,Vector3(wx,0.34,0.48),0.34,0.14,"343d3f",1.0,14);wm.rotation.x=PI*0.5
	cyl(cart,Vector3(-0.6,1.58,0),0.25,0.50,"e5893a",0.6,1.0,12)
	cyl(cart,Vector3(0.0,1.56,0),0.22,0.44,"3f8a86",0.6,1.0,12)
	cyl(cart,Vector3(0.58,1.54,0),0.20,0.38,"f1e6ce",0.6,1.0,12)
	# menu boards
	for mbpos in [[10.3,-20.6,0.3],[33.6,-38.5,-0.2]]:
		var mb:Node3D=G.group(map,W(t,float(mbpos[0]),float(mbpos[1]),0.0));mb.rotation.y=float(mbpos[2])
		box(mb,Vector3(0,0.62,0),Vector3(1.0,1.08,0.14),"2b4e4d",0.82,Vector3(-0.14,0,0))
		box(mb,Vector3(0,0.68,0.075),Vector3(0.82,0.82,0.05),"2f3b3a",0.86,Vector3(-0.14,0,0))
		_label(mb,Vector3(0,0.70,0.12),"今日推荐\n咖啡 · 果茶","f4e7c8",0.22,-0.14,2)
		box(mb,Vector3(0,0.06,0.28),Vector3(0.9,0.08,0.5),"8a5e3c",0.86)

static func _market(map:Node3D,t:Dictionary)->void:
	var cx=18.5;var cz=48.5
	_flat(map,t,11.8,42.4,25.2,55.2,0.058,"b08a5f",0.9)
	# stall posts / frame
	var px=[13.6,23.4];var pz=[44.6,52.4]
	for x in px:
		for z in pz:
			box(map,W(t,x,z,0.0)+Vector3(0,1.55,0),Vector3(0.20,3.1,0.20),"8b5d3b",0.86)
	# striped canopy, front (+Z) lower
	for i in 10:
		var x=lerpf(12.4,24.6,(float(i)+.5)/10.0)
		var col="e5893a" if i%2==0 else "f5ecd6"
		box(map,W(t,x,cz-0.35,0.0)+Vector3(0,3.12,0),Vector3(1.24,0.075,7.2),col,0.76,Vector3(0.15,0,0))
		box(map,W(t,x,51.55,0.0)+Vector3(0,2.55,0),Vector3(1.20,0.30,0.06),col if i%2==0 else "2f8f8a",0.78)
	# counter + shelves + crates + produce
	box(map,W(t,cx,cz-0.6,0.0)+Vector3(0,0.5,0),Vector3(8.2,1.0,1.0),"f0e4cc",0.84)
	box(map,W(t,cx,cz-0.6,0.0)+Vector3(0,1.04,0),Vector3(8.5,0.12,1.22),"b48758",0.86)
	box(map,W(t,cx,cz-2.2,0.0)+Vector3(0,1.05,0),Vector3(8.0,2.1,0.5),"9b6d45",0.88)
	for i in 5:
		box(map,W(t,cx-3.0+float(i)*1.5,cz-2.2,0.0)+Vector3(0,1.55,0),Vector3(1.05,0.55,0.52),"efb85a" if i%2==0 else "3f8a86",0.82)
		box(map,W(t,cx-3.0+float(i)*1.5,cz-2.2,0.0)+Vector3(0,0.92,0),Vector3(1.05,0.42,0.52),"c8694f" if i%2==0 else "e6d5a8",0.82)
	# produce crates on the ground/front (bright colour spots)
	var crates=[[12.8,46.4,"e98a3e","b8703f"],[12.8,49.2,"7fb85b","b8703f"],[12.8,52.0,"e2544a","b8703f"],[23.0,46.2,"f0c04a","8f6847"]]
	for cr in crates:
		var cp=W(t,float(cr[0]),float(cr[1]),0.0)
		_crate(map,cp,Vector3(1.2,0.62,1.05),str(cr[3]))
		for k in 6:
			var ox=-0.36+float(k%3)*0.36;var oz=-0.22+float(k/3)*0.44
			oval(map,cp+Vector3(ox,0.72,oz),Vector3(0.36,0.32,0.36),str(cr[2]),0.76)
	# sign board facing the approach (south)
	var sg:Node3D=G.group(map,W(t,cx,51.75,0.0))
	box(sg,Vector3(0,3.62,0),Vector3(7.4,1.05,0.14),"f4ead4",0.82)
	box(sg,Vector3(0,3.62,0.03),Vector3(7.05,0.80,0.12),"2f7f7c",0.78)
	_label(sg,Vector3(0,3.64,0.14),"湖湾鲜市 · LAKESIDE MARKET","f8f0dc",0.40,0.0,4)
	# hanging lanterns
	for x in [13.6,23.4]:
		oval(map,W(t,x,51.7,0.0)+Vector3(0,2.55,0),Vector3(0.36,0.42,0.36),"ffe5a6",0.4)
	_planter(map,W(t,11.4,54.0,0.0),0.0,2.4,"8f6847")
	_bench(map,W(t,24.8,54.2,0.0),PI)

static func _garden(map:Node3D,t:Dictionary)->void:
	var x0=-31.0;var x1=-11.0;var z0=3.0;var z1=38.0
	TownLife.lawn_patch(map,t,x0+0.5,z0+0.5,x1-0.5,z1-0.5,0.03,false)
	# low ranch fence with a gate on the street side
	_fence_run(map,W(t,x0,z0),W(t,x1,z0),"efe4cf")
	_fence_run(map,W(t,x0,z1),W(t,x1,z1),"efe4cf")
	_fence_run(map,W(t,x0,z0),W(t,x0,z1),"efe4cf")
	_fence_run(map,W(t,x1,z0),W(t,x1,17.0),"efe4cf")
	_fence_run(map,W(t,x1,22.0),W(t,x1,z1),"efe4cf")
	for gz in [17.0,22.0]:
		box(map,W(t,x1,gz,0.0)+Vector3(0,0.85,0),Vector3(0.34,1.7,0.34),"8b5d3b",0.86)
		box(map,W(t,x1,gz,0.0)+Vector3(0,1.78,0),Vector3(0.46,0.16,0.46),"e5893a",0.78)
	# gate sign facing the street (+X)
	var gs:Node3D=G.group(map,W(t,x1-0.15,19.5,0.0));gs.rotation.y=PI*0.5
	box(gs,Vector3(0,2.25,0),Vector3(4.2,1.05,0.14),"f4ead4",0.82)
	box(gs,Vector3(0,2.25,0.045),Vector3(3.92,0.80,0.12),"3f8a5f",0.78)
	_label(gs,Vector3(0,2.26,0.13),"社区菜园 · GARDEN","f7f0dc",0.40,0.0)
	# raised veggie beds (2 columns x 3 rows) + crops
	var crop_sets=[["7fb85b","5d9b4d","9ccb68"],["e58a3a","6aa64e","f0c04a"],["d9534a","5f9f52","86bd63"]]
	for row in 3:
		for col in 2:
			var bx=-25.3+float(col)*8.1
			var bz=8.5+float(row)*7.8
			var cp=W(t,bx,bz,0.0)
			box(map,cp+Vector3(0,0.22,0),Vector3(4.6,0.44,1.95),"9a6d45",0.88)
			box(map,cp+Vector3(0,0.40,0),Vector3(4.32,0.10,1.68),"8a5e3c",0.86)
			box(map,cp+Vector3(0,0.45,0),Vector3(4.08,0.08,1.46),"5d4634",0.95)
			var cc:Array=crop_sets[(row+col)%3]
			for k in 5:
				var px=bx-1.6+float(k)*0.8
				oval(map,W(t,px,bz,0.0)+Vector3(0,0.62,0.0),Vector3(0.54,0.44,0.54),str(cc[k%3]),0.88)
	# tall sunflowers along the back fence
	for k in 4:
		var p=W(t,-29.2,9.0+float(k)*7.4,0.0)
		cyl(map,p+Vector3(0,0.95,0),0.05,1.9,"4f8a4a",0.9,0.8,7)
		oval(map,p+Vector3(0,1.98,0),Vector3(0.50,0.48,0.16),"f4c543",0.78)
		oval(map,p+Vector3(0,1.98,0.08),Vector3(0.25,0.24,0.12),"6b4a2c",0.82)
	# small timber tool shed near the south fence
	_small_building(map,t,-26.0,33.6,4.6,3.4,2.35,"e7d7b8","d87652","f6ecd8","3f8f8a",1.0,"工具棚","SHED",0.22)
	_crate(map,W(t,-22.6,35.0,0.0),Vector3(1.0,0.8,0.9),"b48758")
	_planter(map,W(t,-13.2,8.2,0.0),0.0,2.0,"8f6847")
	_bench(map,W(t,-13.0,31.5,0.0),-PI*0.5)

static func _small_building(map:Node3D,t:Dictionary,cx:float,cz:float,w:float,d:float,h:float,wall:String,roof:String,trim:String,accent:String,front:float,title:String,sub:String,sign_px:=0.32)->void:
	var kind="shed" if h<2.8 else "workshop"
	TownArch.build_world(map,t,cx,cz,w,d,{"kind":kind,"h":h,"wall":wall,"roof":roof,"trim":trim,"accent":accent,"front":front,"sign":title+" · "+sub,"sign_px":sign_px,"roof_style":"gable","plinth":0.30 if kind=="shed" else 0.42,"bays":0},false)

static func _cone(parent:Node3D,pos:Vector3)->void:
	cyl(parent,pos+Vector3(0,0.04,0),0.28,0.08,"e5893a",0.8,1.0,10)
	cyl(parent,pos+Vector3(0,0.36,0),0.20,0.60,"e67936",0.82,0.15,10)
	cyl(parent,pos+Vector3(0,0.36,0),0.205,0.12,"f4eedf",0.78,0.55,10)

static func _workshop_yard(map:Node3D,t:Dictionary)->void:
	TownLife.raised_pad_world(map,t,8.2,-143.0,43.5,-109.0,0.08,"stone_cool",{"collider":false,"border_col":"d8cfbd","edge_col":"a79d8b"})
	# repair shed
	_small_building(map,t,19.5,-131.0,15.0,12.0,3.7,"3f7b74","d57948","f2e6cc","e5893a",-1.0,"老陈修车","REPAIR",0.40)
	# tyre racks / stacks / drums / crates / cones
	for item in [[38.0,-131.0,4],[39.8,-135.2,3],[36.2,-127.0,3],[39.0,-139.0,2]]:
		_tire_stack(map,W(t,float(item[0]),float(item[1]),0.0),int(item[2]))
	# timber tyre rack
	var rg:Node3D=G.group(map,W(t,36.2,-118.0,0.0));rg.rotation.y=0.0
	for sx in [-1.6,1.6]:box(rg,Vector3(sx,0.9,0),Vector3(0.18,1.8,0.22),"8b5d3b",0.86)
	for sy in [0.55,1.2]:
		box(rg,Vector3(0,sy,0),Vector3(3.6,0.14,0.55),"a8794f",0.88)
		for sx in [-1.05,-0.35,0.35,1.05]:
			var tm:=MeshInstance3D.new();var tmesh:=TorusMesh.new();tmesh.inner_radius=0.20;tmesh.outer_radius=0.43;tmesh.rings=12;tmesh.ring_segments=8
			tm.mesh=tmesh;tm.material_override=mat("343d3f",0.86);tm.position=Vector3(sx,sy+0.24,0.18);tm.rotation.x=PI*0.5;rg.add_child(tm)
	for item in [[28.6,-136.6,"3f8f8a"],[29.6,-136.0,"d9534a"],[28.3,-135.3,"e5893a"],[41.2,-123.4,"efe3c8"]]:
		_barrel(map,W(t,float(item[0]),float(item[1]),0.0),str(item[2]))
	_crate(map,W(t,30.4,-127.6,0.0),Vector3(1.5,1.0,1.2),"b48758")
	_crate(map,W(t,31.9,-126.8,0.0),Vector3(1.1,0.75,1.0),"9f764f")
	_crate(map,W(t,32.1,-128.1,0.0),Vector3(1.2,1.3,1.1),"c19362")
	for cp in [[10.2,-111.0],[12.4,-116.0],[28.5,-122.5],[34.0,-141.2]]:
		_cone(map,W(t,float(cp[0]),float(cp[1]),0.0))
	# roadside sign board near the sidewalk
	var sg:Node3D=G.group(map,W(t,9.4,-112.8,0.0));sg.rotation.y=-PI*0.5
	for sx in [-1.0,1.0]:box(sg,Vector3(sx,1.05,0),Vector3(0.14,2.1,0.14),"7a5a3d",0.86)
	box(sg,Vector3(0,1.85,0),Vector3(2.6,1.05,0.15),"f4ead4",0.82)
	box(sg,Vector3(0,1.85,0.045),Vector3(2.34,0.80,0.13),"2f7f7c",0.78)
	_label(sg,Vector3(0,1.86,0.13),"修车 · TYRES","f7f0dc",0.34,0.0)
	_planter(map,W(t,40.8,-112.0,0.0),PI*0.5,2.4,"8f6847")

static func _west_park(map:Node3D,t:Dictionary)->void:
	# stone path from the sidewalk into a pocket park north of the supply store
	TownLife.lawn_patch(map,t,-58.0,-164.0,-8.0,-128.0,0.03,true)
	cyl(map,W(t,-34.0,-146.0,0.052),6.4,0.032,"cbb894",0.9,1.0,28)
	cyl(map,W(t,-34.0,-146.0,0.074),5.45,0.028,"e6d5b2",0.9,1.0,28)
	TownLife.raised_pad_world(map,t,-52.0,-148.2,-7.45,-144.6,0.105,"stone",{"collider":false,"border_col":"e7dfcd","edge_col":"b19f8a"})
	for k in 8:
		var a=float(k)*0.785+0.2
		_flower_clump(map,W(t,-34.0+cos(a)*4.7,-146.0+sin(a)*4.7,0.06),"f0b64d" if k%2==0 else "e66b57",0.9)
	_bench(map,W(t,-45.0,-146.0,0.0),-PI*0.5)
	_bench(map,W(t,-23.0,-146.0,0.0),PI*0.5)
	_lamp_post(map,W(t,-38.0,-154.0,0.0),0.0)
	_tree(map,W(t,-48.0,-158.0,0.0),1.25,1)
	_tree(map,W(t,-20.0,-162.0,0.0),1.1,0)
	_tree(map,W(t,-54.0,-134.0,0.0),1.05,1)
	_pine(map,W(t,-16.5,-134.0,0.0),0.95)
	_bush(map,W(t,-41.0,-156.0,0.0),1.0,"f0b64d")
	_bush(map,W(t,-25.0,-155.5,0.0),1.05,"e66b57")
	_bush(map,W(t,-50.5,-145.0,0.0),0.95,"")
	_planter(map,W(t,-12.2,-130.0,0.0),PI*0.5,2.6,"8f6847")

static func _boathouse_yard(map:Node3D,t:Dictionary)->void:
	TownLife.raised_pad_world(map,t,-42.6,-64.3,-36.0,-60.8,0.10,"planks",{"collider":false,"border_col":"dcc9a5","edge_col":"9c8668"})
	var sg:Node3D=G.group(map,W(t,-38.2,-57.8,0.0));sg.rotation.y=PI*0.5
	for sx in [-1.0,1.0]:box(sg,Vector3(sx,1.0,0),Vector3(0.14,2.0,0.14),"7a5a3d",0.86)
	box(sg,Vector3(0,1.75,0),Vector3(2.8,0.95,0.15),"f4ead4",0.82)
	box(sg,Vector3(0,1.75,0.045),Vector3(2.52,0.72,0.13),"2f7f7c",0.78)
	_label(sg,Vector3(0,1.76,0.13),"湖湾船屋 · BOATS","f7f0dc",0.34,0.0)
	_crate(map,W(t,-45.2,-78.6,0.0),Vector3(1.4,0.95,1.1),"b48758")
	_crate(map,W(t,-43.6,-79.0,0.0),Vector3(0.9,0.68,0.9),"9f764f")
	_barrel(map,W(t,-47.4,-47.8,0.0),"3f8f8a")
	_barrel(map,W(t,-46.0,-47.2,0.0),"d9534a")
	# hanging buoys on a post
	var bg:Node3D=G.group(map,W(t,-40.2,-72.8,0.0))
	box(bg,Vector3(0,1.25,0),Vector3(0.16,2.5,0.16),"8b5d3b",0.86)
	box(bg,Vector3(0.55,2.32,0),Vector3(1.2,0.12,0.12),"8b5d3b",0.86)
	for i in 3:
		oval(bg,Vector3(0.25+float(i)*0.34,1.95,0.0),Vector3(0.34,0.42,0.34),"e98a3e" if i%2==0 else "f2ead8",0.72)
		box(bg,Vector3(0.25+float(i)*0.34,2.28,0),Vector3(0.04,0.36,0.04),"4c4a42",0.6)
	_tree(map,W(t,-74.0,-82.0,0.0),1.15,0)
	_tree(map,W(t,-71.0,-45.0,0.0),1.0,1)
	_bush(map,W(t,-52.0,-82.0,0.0),0.95,"e66b57")
	_bush(map,W(t,-70.0,-63.0,0.0),1.05,"")
	_planter(map,W(t,-38.8,-74.8,0.0),PI*0.5,2.4,"8f6847")

static func _camper(parent:Node3D,pos:Vector3,col1:String="f2e6cc",col2:String="3f8f8a",stripe:String="e5893a")->void:
	var g:Node3D=G.group(parent,pos);g.rotation.y=PI
	# wheels
	for wx in [-0.98,0.98]:
		for wz in [-1.55,1.55]:
			var w:MeshInstance3D=cyl(g,Vector3(wx,0.44,wz),0.38,0.28,"2e3638",0.84,1.0,14)
			w.rotation.z=PI*0.5
			var hub:MeshInstance3D=cyl(g,Vector3(wx+signf(wx)*0.15,0.44,wz),0.18,0.04,"e8ddc6",0.6,1.0,12)
			hub.rotation.z=PI*0.5
	# lower body + cabin + roof
	box(g,Vector3(0,1.02,0),Vector3(2.08,1.12,4.9),col1,0.76)
	box(g,Vector3(0,0.58,0),Vector3(2.16,0.26,5.04),col2,0.72)
	box(g,Vector3(0,1.86,0.18),Vector3(1.94,1.05,3.55),col1,0.76)
	box(g,Vector3(0,2.42,0.18),Vector3(2.04,0.16,3.72),"f7f1e2",0.82)
	box(g,Vector3(0,1.42,0),Vector3(2.14,0.20,4.98),stripe,0.72)
	# windscreen + side windows
	box(g,Vector3(0,1.94,-1.68),Vector3(1.66,0.72,0.12),"2f5563",0.24,Vector3(-0.16,0,0),0.15)
	for sx in [-1.0,1.0]:
		box(g,Vector3(sx*1.005,1.93,-0.72),Vector3(0.09,0.64,1.18),"2f5563",0.24,Vector3.ZERO,0.15)
		box(g,Vector3(sx*1.005,1.93,0.72),Vector3(0.09,0.64,1.18),"2f5563",0.24,Vector3.ZERO,0.15)
		box(g,Vector3(sx*1.08,1.64,0.4),Vector3(0.07,0.10,2.2),stripe,0.72)
	# front bumper / lights / roof rack + luggage
	box(g,Vector3(0,0.62,-2.48),Vector3(1.92,0.22,0.16),"49686a",0.55,Vector3.ZERO,0.25)
	for sx in [-0.68,0.68]:
		box(g,Vector3(sx,1.06,-2.47),Vector3(0.34,0.24,0.07),"ffe8ae",0.36)
		box(g,Vector3(sx,2.67,-1.2),Vector3(0.08,0.34,0.08),"7a8680",0.5,Vector3.ZERO,0.3)
		box(g,Vector3(sx,2.67,1.3),Vector3(0.08,0.34,0.08),"7a8680",0.5,Vector3.ZERO,0.3)
	for rz in [-0.8,0.6]:
		box(g,Vector3(0,2.82,rz),Vector3(1.7,0.07,0.06),"7a8680",0.5,Vector3.ZERO,0.3)
	box(g,Vector3(0,2.96,0.2),Vector3(1.22,0.32,1.42),stripe,0.78)
	box(g,Vector3(-0.38,3.15,0.05),Vector3(0.34,0.22,0.72),col2,0.78)
	var wb:StaticBody3D=G.wall(parent,pos+Vector3(0,1.25,0),Vector3(2.2,2.5,5.0));wb.collision_layer=32

static func _bunting(map:Node3D,t:Dictionary,z:float,half_w:=8.0,h:=4.7)->void:
	var x0=_street_x_at_z(z)-half_w;var x1=_street_x_at_z(z)+half_w
	for x in [x0,x1]:
		box(map,W(t,x,z,0.0)+Vector3(0,h*0.5,0),Vector3(0.14,h,0.14),"5c6c68",0.7,Vector3.ZERO,0.2)
		oval(map,W(t,x,z,0.0)+Vector3(0,h+0.08,0),Vector3(0.26,0.26,0.26),"e5893a",0.7)
	var n=13
	for i in n:
		var f=(float(i)+.5)/float(n)
		var x=lerpf(x0+0.3,x1-0.3,f)
		var sag=0.42*sin(f*PI)
		var yy=h-sag
		var col=["e5893a","f3ead6","2f8f8a"][i%3]
		box(map,W(t,x,z,0.0)+Vector3(0,yy-0.14,0),Vector3(0.28,0.34,0.03),col,0.78,Vector3(0,0,0.785*(1.0 if i%2==0 else -1.0)))
	box(map,W(t,(x0+x1)*.5,z,0.0)+Vector3(0,h-0.10,0.0),Vector3((x1-x0),0.035,0.035),"d8cfbb",0.6)

static func _street_greenery(map:Node3D,t:Dictionary)->void:
	# yard/street trees (trunks outside the sidewalk, canopies breaking the skyline)
	var trees=[[9.4,62.0,1.05,0],[10.0,-87.0,0.82,0],[10.0,-153.0,1.0,0],[10.2,-166.0,0.9,1],
		[-9.0,68.0,1.1,1],[-9.2,42.0,1.0,0],[-9.4,-28.0,1.05,1],[-9.2,-74.0,0.95,0],[-9.4,-118.0,1.0,1],[-9.2,-166.0,1.05,0],
		[84.0,31.0,1.1,0],[101.0,39.0,0.95,1],[128.0,33.0,1.05,1],[126.0,70.0,1.0,0],[66.0,58.0,1.05,1],
		[29.2,-7.0,1.0,0],[29.4,8.5,0.92,1],[30.0,-87.5,1.05,1],[29.8,-73.0,0.95,0]]
	for tr in trees:
		_tree(map,W(t,float(tr[0]),float(tr[1]),0.0),float(tr[2]),int(tr[3]))
	for pn in [[38.0,70.0,0.95],[78.0,66.0,0.9],[-38.0,72.0,1.0]]:
		_pine(map,W(t,float(pn[0]),float(pn[1]),0.0),float(pn[2]))
	# low bushes & flower accents along the verge
	var bushes=[[8.15,70.0,"f0b64d"],[8.1,-72.5,"e66b57"],[8.1,-98.0,"f0b64d"],[8.1,-149.0,""],[8.1,-170.0,"e66b57"],
		[-8.0,51.0,"e66b57"],[-8.0,-8.5,""],[  -8.0,-40.0,"f0b64d"],[-8.0,-112.5,"e66b57"],[-8.0,-124.0,"" ],[-8.0,-160.0,"f0b64d"]]
	for b in bushes:
		_bush(map,W(t,float(b[0]),float(b[1]),0.0),0.78,str(b[2]))
	for fc in [[-8.1,58.0,"f0b64d"],[-8.1,34.0,"e66b57"],[-8.1,-16.0,"f0b64d"],[-8.1,-52.0,"e66b57"],[8.2,-46.5,"f0b64d"],[-8.1,-104.0,"f0b64d"],[8.2,-146.0,"e66b57"]]:
		_flower_clump(map,W(t,float(fc[0]),float(fc[1]),0.0),str(fc[2]),1.0)
	# a couple of extra planters at the cafe/clinic corners
	_planter(map,W(t,38.4,-19.0,0.0),PI*0.5,2.2,"8f6847")
	_planter(map,W(t,8.7,-18.5,0.0),PI*0.5,2.2,"8f6847")
	_planter(map,W(t,-8.3,-3.0,0.0),PI*0.5,2.2,"8f6847")
	# bench + letterbox at the plaza/garden edge
	_bench(map,W(t,-8.6,2.2,0.0),PI*0.5)
	_bench(map,W(t,9.1,-41.2,0.0),-PI*0.5)

static func dress(map:Node3D,t:Dictionary)->void:
	_streets(map,t)
	_plaza(map,t)
	_rv_parking(map,t)
	_cafe_terrace(map,t)
	_market(map,t)
	_garden(map,t)
	_workshop_yard(map,t)
	_west_park(map,t)
	_boathouse_yard(map,t)
	_street_greenery(map,t)
	_bunting(map,t,13.0)
	_bunting(map,t,-58.0)
	_enrich_lakeside(map,t)

# ---------------- Lakeside enrichment: new detailed buildings, lawns, fences, pockets ----------------
static func _enrich_lakeside(map:Node3D,t:Dictionary)->void:
	# --- new hand-painted buildings filling east / west gaps ---
	TownArch.build_world(map,t,49.0,-83.0,14.0,17.0,{"kind":"cafe","roof_style":"gable","h":4.1,"wall":"f2e2c6","roof":"b85f43","trim":"f7efdd","accent":"c97858","front":-1.0,"sign":"湖湾面包房 · BAKERY","sign_px":0.34},false)
	TownArch.build_world(map,t,-46.0,18.0,12.0,15.0,{"kind":"shop","roof_style":"gable","h":3.8,"wall":"f3e6d1","roof":"3f7d78","trim":"f7efdd","accent":"3f8a5f","front":1.0,"sign":"湖湾花店 · FLORIST","sign_px":0.30},false)
	# bakery frontage + lawn & picket fence (gate at the door, world z ~ -86.4)
	TownLife.lawn_patch(map,t,40.2,-95.0,60.0,-71.0,0.035,true)
	TownLife.raised_pad_world(map,t,38.0,-88.2,41.2,-84.8,0.085,"stone",{"collider":false,"border_col":"e9dfcb","edge_col":"b19f8a"})
	TownLife.fence(map,t,W(t,40.2,-95.0,0),W(t,40.2,-88.4,0),"picket")
	TownLife.fence(map,t,W(t,40.2,-84.4,0),W(t,40.2,-71.0,0),"picket")
	TownLife.fence(map,t,W(t,40.2,-95.0,0),W(t,60.0,-95.0,0),"picket")
	TownLife.fence(map,t,W(t,40.2,-71.0,0),W(t,60.0,-71.0,0),"picket")
	TownLife.fence(map,t,W(t,60.0,-95.0,0),W(t,60.0,-71.0,0),"hedge")
	TownLife.bench(map,W(t,42.0,-74.0,0.0),-PI*0.5)
	TownLife.tree(map,W(t,57.0,-76.0,0.0),1.05,0)
	TownLife.tree(map,W(t,57.0,-90.0,0.0),0.95,1)
	TownLife.flower_clump(map,W(t,41.6,-79.0,0.0),"f0b64d",1.0)
	TownLife.flower_clump(map,W(t,41.6,-92.0,0.0),"e66b57",1.0)
	TownLife.planter(map,W(t,41.4,-86.4+2.9,0.0),PI*0.5,1.8)
	TownLife.barrel(map,W(t,41.7,-86.4-2.7,0.0),"e5893a")
	# florist frontage + flower-yard lawn & picket fence (gate near world z ~ 15)
	TownLife.lawn_patch(map,t,-53.5,8.0,-34.0,29.0,0.035,true)
	TownLife.fence(map,t,W(t,-34.0,8.0,0),W(t,-34.0,13.6,0),"picket")
	TownLife.fence(map,t,W(t,-34.0,16.4,0),W(t,-34.0,29.0,0),"picket")
	TownLife.fence(map,t,W(t,-53.5,8.0,0),W(t,-53.5,29.0,0),"picket")
	TownLife.fence(map,t,W(t,-53.5,8.0,0),W(t,-34.0,8.0,0),"hedge")
	TownLife.fence(map,t,W(t,-53.5,29.0,0),W(t,-34.0,29.0,0),"hedge")
	TownLife.raised_pad_world(map,t,-34.0,14.0,-31.0,16.0,0.08,"stone",{"collider":false,"border_col":"e9dfcb","edge_col":"b19f8a"})
	for fc in [[-38.0,11.0,"f0b64d"],[-38.0,26.0,"e66b57"],[-49.0,13.0,"f5ecd6"],[-49.0,24.0,"e66b57"],[-43.0,10.0,"f0b64d"]]:
		TownLife.flower_clump(map,W(t,float(fc[0]),float(fc[1]),0.0),str(fc[2]),1.1)
	TownLife.tree(map,W(t,-50.0,12.5,0.0),0.95,1)
	TownLife.tree(map,W(t,-50.0,25.0,0.0),0.9,0)
	TownLife.bench(map,W(t,-37.8,21.5,0.0),-PI*0.5)
	TownLife.planter(map,W(t,-39.6,18.0,0.0),0.0,1.6)
	# --- pocket lawns covering empty corners ---
	# east pocket park (south-east of RV lot)
	TownLife.lawn_patch(map,t,44.0,26.0,74.0,60.0,0.032,true)
	TownLife.fence(map,t,W(t,44.0,26.0,0),W(t,74.0,26.0,0),"split_rail")
	TownLife.fence(map,t,W(t,44.0,26.0,0),W(t,44.0,38.0,0),"split_rail")
	TownLife.fence(map,t,W(t,44.0,48.0,0),W(t,44.0,60.0,0),"split_rail")
	TownLife.fence(map,t,W(t,74.0,26.0,0),W(t,74.0,60.0,0),"split_rail")
	TownLife.fence(map,t,W(t,44.0,60.0,0),W(t,74.0,60.0,0),"split_rail")
	for tr in [[49.0,31.0,1.1,0],[68.0,32.0,0.98,1],[47.0,54.0,1.05,1],[69.0,54.0,1.15,0],[58.0,58.0,0.9,0]]:
		TownLife.tree(map,W(t,float(tr[0]),float(tr[1]),0.0),float(tr[2]),int(tr[3]))
	for b in [[55.0,33.0,PI*0.5],[55.0,53.0,-PI*0.5]]:
		TownLife.bench(map,W(t,float(b[0]),float(b[1]),0.0),float(b[2]))
	TownLife.lamp_post(map,W(t,46.0,43.0,0.0),0.0)
	TownLife.flower_clump(map,W(t,52.0,45.0,0.0),"f0b64d",1.1)
	TownLife.flower_clump(map,W(t,63.0,45.0,0.0),"e66b57",1.1)
	TownLife.planter(map,W(t,60.0,45.0,0.0),0.0,2.2)
	# west-south meadow
	TownLife.lawn_patch(map,t,-60.0,42.0,-40.0,64.0,0.032,true)
	TownLife.fence(map,t,W(t,-60.0,42.0,0),W(t,-40.0,42.0,0),"ranch")
	TownLife.fence(map,t,W(t,-60.0,64.0,0),W(t,-40.0,64.0,0),"ranch")
	TownLife.fence(map,t,W(t,-60.0,42.0,0),W(t,-60.0,64.0,0),"ranch")
	TownLife.fence(map,t,W(t,-40.0,42.0,0),W(t,-40.0,49.0,0),"ranch")
	TownLife.fence(map,t,W(t,-40.0,57.0,0),W(t,-40.0,64.0,0),"ranch")
	for tr in [[-55.0,48.0,1.05,0],[-55.0,59.0,0.95,1],[-44.0,60.0,1.0,0]]:
		TownLife.tree(map,W(t,float(tr[0]),float(tr[1]),0.0),float(tr[2]),int(tr[3]))
	TownLife.bench(map,W(t,-45.0,47.0,0.0),PI*0.5)
	TownLife.flower_clump(map,W(t,-46.0,56.0,0.0),"f0b64d",1.0)
	# north-west pocket lawn near supply / west park
	TownLife.lawn_patch(map,t,-68.0,-100.0,-48.0,-78.0,0.032,true)
	TownLife.fence(map,t,W(t,-68.0,-100.0,0),W(t,-68.0,-78.0,0),"stone")
	TownLife.fence(map,t,W(t,-68.0,-100.0,0),W(t,-48.0,-100.0,0),"iron")
	TownLife.fence(map,t,W(t,-48.0,-100.0,0),W(t,-48.0,-92.0,0),"iron")
	TownLife.fence(map,t,W(t,-48.0,-85.0,0),W(t,-48.0,-78.0,0),"iron")
	for tr in [[-63.0,-94.0,1.0,0],[-54.0,-95.0,0.95,1],[-63.0,-84.0,0.9,1]]:
		TownLife.tree(map,W(t,float(tr[0]),float(tr[1]),0.0),float(tr[2]),int(tr[3]))
	TownLife.bench(map,W(t,-58.0,-83.0,0.0),0.0)
	TownLife.flower_clump(map,W(t,-52.0,-82.0,0.0),"e66b57",1.0)
	# --- fences around existing areas (variety) ---
	# garden: stone wall on west edge, hedge on south edge, iron gate posts kept
	TownLife.fence(map,t,W(t,-31.0,3.0,0),W(t,-31.0,38.0,0),"stone")
	TownLife.fence(map,t,W(t,-31.0,38.0,0),W(t,-11.0,38.0,0),"hedge")
	TownLife.fence(map,t,W(t,-40.3,-0.5,0),W(t,-40.3,-19.0,0),"iron")
	TownLife.fence(map,t,W(t,-40.3,-23.0,0),W(t,-40.3,-26.0,0),"iron")
	# west park: stone wall north/west, split-rail south, flowers & benches
	TownLife.fence(map,t,W(t,-58.0,-158.0,0),W(t,-38.0,-160.0,0),"stone")
	TownLife.fence(map,t,W(t,-58.0,-158.0,0),W(t,-58.0,-136.0,0),"stone")
	TownLife.fence(map,t,W(t,-58.0,-134.0,0),W(t,-58.0,-131.0,0),"split_rail")
	TownLife.fence(map,t,W(t,-24.0,-131.0,0),W(t,-10.0,-131.0,0),"split_rail")
	TownLife.bench(map,W(t,-31.0,-156.5,0.0),0.0)
	TownLife.flower_clump(map,W(t,-46.0,-141.0,0.0),"f0b64d",1.0)
	TownLife.flower_clump(map,W(t,-21.0,-149.0,0.0),"e66b57",1.0)
	# cafe terrace north edge: low stone wall with planters
	TownLife.fence(map,t,W(t,10.5,-37.2,0),W(t,20.0,-37.2,0),"stone")
	TownLife.fence(map,t,W(t,25.0,-37.2,0),W(t,35.0,-37.2,0),"stone")
	TownLife.planter(map,W(t,22.5,-37.6,0.0),0.0,2.0)
	TownLife.bench(map,W(t,8.0,-42.8,0.0),-PI*0.5)
	TownLife.flower_clump(map,W(t,39.8,-45.0,0.0),"f0b64d",1.1)
	TownLife.tree(map,W(t,72.0,-62.0,0.0),1.05,1)
	TownLife.lawn_patch(map,t,41.0,-68.0,76.0,-45.0,0.032,true)
	TownLife.fence(map,t,W(t,41.0,-68.0,0),W(t,76.0,-68.0,0),"hedge")
	TownLife.fence(map,t,W(t,76.0,-68.0,0),W(t,76.0,-45.0,0),"ranch")
	TownLife.fence(map,t,W(t,41.0,-68.0,0),W(t,41.0,-63.0,0),"ranch")
	TownLife.bench(map,W(t,50.0,-52.0,0.0),PI*0.5)
	TownLife.flower_clump(map,W(t,60.0,-55.0,0.0),"e66b57",1.0)
	TownLife.tree(map,W(t,68.0,-51.0,0.0),0.95,0)
	# RV lot outer fence accents
	TownLife.fence(map,t,W(t,38.8,18.0,0),W(t,38.8,28.0,0),"picket")
	TownLife.fence(map,t,W(t,38.8,31.0,0),W(t,38.8,36.5,0),"picket")
	# workshop yard fence + corner props
	TownLife.fence(map,t,W(t,43.8,-142.0,0),W(t,43.8,-124.0,0),"split_rail")
	TownLife.fence(map,t,W(t,43.8,-120.0,0),W(t,43.8,-110.0,0),"split_rail")
	TownLife.barrel(map,W(t,43.0,-113.5,0.0),"3f8f8a")
	TownLife.barrel(map,W(t,42.2,-114.6,0.0),"e5893a")
	TownLife.planter(map,W(t,44.2,-116.0,0.0),PI*0.5,2.0)
	# plaza & market corner flowers / benches
	TownLife.flower_clump(map,W(t,6.8,-46.6,0.0),"f0b64d",1.0)
	TownLife.bench(map,W(t,39.4,-48.0,0.0),PI*0.5)
	TownLife.tree(map,W(t,36.8,-70.5,0.0),0.9,1)
	TownLife.planter(map,W(t,26.8,41.8,0.0),0.0,2.2)
	TownLife.flower_clump(map,W(t,26.5,55.8,0.0),"e66b57",1.0)
	TownLife.barrel(map,W(t,40.2,-108.0,0.0),"d9534a")

