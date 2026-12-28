extends RefCounted
const PolyTrees=preload("res://scripts/PolyTrees.gd")
const Veg=preload("res://scripts/VegetationArt.gd")
## Town enrichment helpers with the rounded cartoon metal-trim language:
## raised plazas/sidewalks with metal rim tubes & rounded steps, tidy painted lawns,
## rounded fences (picket / ranch / split-rail / iron / stone / hedge) and rounded props.
const G=preload("res://scripts/Geo.gd")
const PG=preload("res://scripts/PaintedGround.gd")
const PB=preload("res://scripts/PaintedBuilding.gd")
const TA=preload("res://scripts/TownArch.gd")

static func _in_lakeside(pos:Vector3)->bool:
	# Lakeside town area (Tussock/Southfield are >3km away)
	return pos.x>-250.0 and pos.x<250.0 and pos.z>-300.0 and pos.z<300.0

static func _m(col:String)->Material:return G.paint(col)
static func _flat(col:String,rough:=0.58,metal:=0.0)->StandardMaterial3D:
	return TA._flatmat(col,rough,metal,false)
static func _wood(col:String)->StandardMaterial3D:return PB.planks(col,0.46)
static func _steel(col:="b58a52")->StandardMaterial3D:return PB.metal(col,0.55,0.78)

static func _box(parent:Node3D,pos:Vector3,size:Vector3,col:String,rot:=Vector3.ZERO)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=size;mi.mesh=bm
	mi.material_override=G.paint(col);mi.position=pos;mi.rotation=rot;parent.add_child(mi);return mi

static func _mats(parent:Node3D,pos:Vector3,size:Vector3,mat:Material,rot:=Vector3.ZERO)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=size;mi.mesh=bm
	mi.material_override=mat;mi.position=pos;mi.rotation=rot;parent.add_child(mi);return mi

static func _oval(parent:Node3D,pos:Vector3,size:Vector3,col:String)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=0.5;sm.height=1.0;sm.radial_segments=12;sm.rings=6
	mi.mesh=sm;mi.material_override=G.paint(col);mi.position=pos;mi.scale=size;parent.add_child(mi);return mi

static func _line_mats(parent:Node3D,t:Dictionary,a:Vector3,b:Vector3,y:float,height:float,thick:float,mat:Material)->MeshInstance3D:
	var mid=(a+b)*0.5
	var dv=b-a;var ln=Vector2(dv.x,dv.z).length()
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(thick,height,maxf(ln,0.05));mi.mesh=bm
	mi.material_override=mat;mi.position=Vector3(mid.x,float(t.y)+y+height*0.5,mid.z);mi.rotation.y=atan2(dv.x,dv.z)
	parent.add_child(mi);return mi

# ---------------- raised pavement ----------------
static func raised_pad_world(map:Node3D,t:Dictionary,x0:float,z0:float,x1:float,z1:float,top:float,key:String,opts:Dictionary={})->void:
	var wx0=minf(x0,x1);var wx1=maxf(x0,x1);var wz0=minf(z0,z1);var wz1=maxf(z0,z1)
	var w=wx1-wx0;var d=wz1-wz0;var cx=(wx0+wx1)*0.5;var cz=(wz0+wz1)*0.5;var by=float(t.y)
	var border_col=str(opts.get("border_col","e7dfcd"))
	var edge_col=str(opts.get("edge_col","b3a793"))
	var use_metal=bool(opts.get("metal_rim",true and not key.begins_with("sidewalk")))
	# stone skirt below painted top
	_mats(map,Vector3(cx,by+(top-0.03-0.11)*0.5,cz),Vector3(w-0.04,top+0.08,d-0.04),PB.stone(edge_col,0.48))
	# painted paving slab
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(w,0.06,d);mi.mesh=bm
	mi.material_override=PG.material(key,map);mi.position=Vector3(cx,by+top-0.03,cz);map.add_child(mi)
	# rounded coping: metal roll tubes with ball corners on plazas; soft stone strips on sidewalks
	if use_metal:
		var mt=PB.metal(str(opts.get("rim_metal","b58a52")),0.55,0.8)
		var tr=0.075
		TA._tube(map,Vector3(wx0,by+top+0.01,wz0+0.10),Vector3(wx1,by+top+0.01,wz0+0.10),tr,mt)
		TA._tube(map,Vector3(wx0,by+top+0.01,wz1-0.10),Vector3(wx1,by+top+0.01,wz1-0.10),tr,mt)
		TA._tube(map,Vector3(wx0+0.10,by+top+0.01,wz0),Vector3(wx0+0.10,by+top+0.01,wz1),tr,mt)
		TA._tube(map,Vector3(wx1-0.10,by+top+0.01,wz0),Vector3(wx1-0.10,by+top+0.01,wz1),tr,mt)
		for sx in [-1.0,1.0]:
			for sz in [-1.0,1.0]:
				TA._ball(map,Vector3(cx+sx*(w*.5-0.10),by+top+0.02,cz+sz*(d*.5-0.10)),0.12,mt)
	else:
		var bw=0.18
		for sz in [-1.0,1.0]:_box(map,Vector3(cx,by+top+0.004,cz+sz*(d*.5-bw*.5)),Vector3(w,bw*0.55,bw),border_col)
		for sx in [-1.0,1.0]:_box(map,Vector3(cx+sx*(w*.5-bw*.5),by+top+0.004,cz),Vector3(bw,bw*0.55,maxf(d-2.0*bw,0.1)),border_col)
	# rounded steps with metal edge tubes
	for st in opts.get("steps",[]):
		var side=str(st.get("side","-x"));var at=float(st.get("at",0.0));var sw=float(st.get("w",2.2));var nstep=int(st.get("n",2))
		for k in range(1,nstep+1):
			var sh=top*float(nstep-k+1)/float(nstep+1)
			var out=0.42*float(k)-0.21
			var pos:Vector3;var size:Vector3;var tube_a:Vector3;var tube_b:Vector3
			if side=="-x":
				pos=Vector3(wx0-out,by+sh*.5,cz+at);size=Vector3(0.42,sh,sw)
				tube_a=Vector3(wx0-out-0.21,by+sh,cz+at-sw*.5);tube_b=Vector3(wx0-out-0.21,by+sh,cz+at+sw*.5)
			elif side=="+x":
				pos=Vector3(wx1+out,by+sh*.5,cz+at);size=Vector3(0.42,sh,sw)
				tube_a=Vector3(wx1+out+0.21,by+sh,cz+at-sw*.5);tube_b=Vector3(wx1+out+0.21,by+sh,cz+at+sw*.5)
			elif side=="-z":
				pos=Vector3(cx+at,by+sh*.5,wz0-out);size=Vector3(sw,sh,0.42)
				tube_a=Vector3(cx+at-sw*.5,by+sh,wz0-out-0.21);tube_b=Vector3(cx+at+sw*.5,by+sh,wz0-out-0.21)
			else:
				pos=Vector3(cx+at,by+sh*.5,wz1+out);size=Vector3(sw,sh,0.42)
				tube_a=Vector3(cx+at-sw*.5,by+sh,wz0+0.0+ (wz1-wz0)+out+0.21);tube_b=Vector3(cx+at+sw*.5,by+sh,wz1+out+0.21)
			_mats(map,pos,size,PB.stone(str(opts.get("step_col","cbbfa9")),0.5))
			var nose_mat=PB.metal(str(opts.get("rim_metal","b58a52")),0.55,0.8) if use_metal else PB.stone("d2c6b0",0.48)
			TA._tube(map,tube_a,tube_b,0.045,nose_mat)
	if bool(opts.get("collider",true)):
		var body:=StaticBody3D.new();body.collision_layer=32;body.collision_mask=0;body.name="RaisedPad";map.add_child(body)
		var cs:=CollisionShape3D.new();var bs:=BoxShape3D.new();bs.size=Vector3(w,top+0.04,d);cs.shape=bs;body.add_child(cs)
		cs.position=Vector3(cx,by+(top+0.04)*0.5-0.01,cz)

static func raised_pad_plan(map:Node3D,t:Dictionary,lx0:float,ly0:float,lx1:float,ly1:float,top:float,key:String,opts:Dictionary={})->void:
	var ax=0.0 if str(t.id)=="lakeside" else float(t.main_x)
	var a=Vector3(ax+(lx0-150.0),0,float(t.main_z)-(ly0-125.0))
	var b=Vector3(ax+(lx1-150.0),0,float(t.main_z)-(ly1-125.0))
	raised_pad_world(map,t,a.x,a.z,b.x,b.z,top,key,opts)

static func sidewalk_strip_plan(map:Node3D,t:Dictionary,lx0:float,ly0:float,lx1:float,ly1:float,top:=0.09)->void:
	raised_pad_plan(map,t,lx0,ly0,lx1,ly1,top,"sidewalk",{"collider":false,"border_col":"e3d9c5","edge_col":"b3a793","metal_rim":false})

# ---------------- lawns ----------------
static func lawn_patch(map:Node3D,t:Dictionary,x0:float,z0:float,x1:float,z1:float,top:=0.035,border:=true)->void:
	var wx0=minf(x0,x1);var wx1=maxf(x0,x1);var wz0=minf(z0,z1);var wz1=maxf(z0,z1)
	var w=wx1-wx0;var d=wz1-wz0;var cx=(wx0+wx1)*0.5;var cz=(wz0+wz1)*0.5;var by=float(t.y)
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(w,0.05,d);mi.mesh=bm
	mi.material_override=PG.material("lawn",map);mi.position=Vector3(cx,by+top-0.025,cz);map.add_child(mi)
	if border:
		var bm2=PB.stone("c7b9a0",0.5);var r=0.075
		TA._tube(map,Vector3(wx0,by+top+0.015,wz0),Vector3(wx1,by+top+0.015,wz0),r,bm2)
		TA._tube(map,Vector3(wx0,by+top+0.015,wz1),Vector3(wx1,by+top+0.015,wz1),r,bm2)
		TA._tube(map,Vector3(wx0,by+top+0.015,wz0),Vector3(wx0,by+top+0.015,wz1),r,bm2)
		TA._tube(map,Vector3(wx1,by+top+0.015,wz0),Vector3(wx1,by+top+0.015,wz1),r,bm2)

static func lawn_patch_plan(map:Node3D,t:Dictionary,lx0:float,ly0:float,lx1:float,ly1:float,top:=0.035,border:=true)->void:
	var ax=0.0 if str(t.id)=="lakeside" else float(t.main_x)
	var a=Vector3(ax+(lx0-150.0),0,float(t.main_z)-(ly0-125.0))
	var b=Vector3(ax+(lx1-150.0),0,float(t.main_z)-(ly1-125.0))
	lawn_patch(map,t,a.x,a.z,b.x,b.z,top,border)

# ---------------- rounded fences ----------------
static func _world_tube(map:Node3D,a:Vector3,b:Vector3,r:float,mat:Material)->void:
	TA._tube(map,a,b,r,mat,9)

static func fence(map:Node3D,t:Dictionary,a:Vector3,b:Vector3,kind:="picket")->void:
	var dv=b-a;var ln=Vector2(dv.x,dv.z).length()
	if ln<0.25:return
	var dir=Vector3(dv.x,0,dv.z).normalized();var by=float(t.y)
	match kind:
		"stone":
			var sm=PB.stone("b9ad99",0.5);var cap=PB.stone("d6cab5",0.48)
			var npost=maxi(2,int(ceil(ln/4.5))+1)
			_mats(map,Vector3((a.x+b.x)*.5,by+0.34,(a.z+b.z)*.5),Vector3(0.42,0.64,ln),sm)
			# half-round roll cap
			var dirv=Vector3(dir.x,0,dir.z)
			TA._tube(map,Vector3(a.x,by+0.70,a.z),Vector3(b.x,by+0.70,b.z),0.24,cap,12)
			for i in npost:
				var p=a.lerp(b,float(i)/float(npost-1))
				TA._mcyl(map,Vector3(p.x,by+0.52,p.z),0.34,1.08,sm,Vector3.ZERO,14)
				TA._mcyl(map,Vector3(p.x,by+1.08,p.z),0.38,0.10,PB.metal("b58a52",0.55,0.75),Vector3.ZERO,14)
		"picket":
			var wm=_flat("f2e9d6",0.55,0.0);var wm2=_flat("e8dcc4",0.55,0.0)
			var npost=maxi(2,int(ceil(ln/2.2))+1)
			for i in npost:
				var p=a.lerp(b,float(i)/float(npost-1))
				TA._mcyl(map,Vector3(p.x,by+0.58,p.z),0.085,1.16,wm,Vector3.ZERO,10)
				TA._ball(map,Vector3(p.x,by+1.21,p.z),0.12,wm2)
			TA._tube(map,Vector3(a.x,by+0.34,a.z),Vector3(b.x,by+0.34,b.z),0.04,wm,8)
			TA._tube(map,Vector3(a.x,by+0.84,a.z),Vector3(b.x,by+0.84,b.z),0.04,wm,8)
			var np=maxi(3,int(round(ln/0.46)))
			for i in np:
				var p=a.lerp(b,(float(i)+0.5)/float(np))
				TA._mcyl(map,Vector3(p.x,by+0.58,p.z),0.042,0.78,wm,Vector3.ZERO,8)
				TA._ball(map,Vector3(p.x,by+0.97,p.z),0.055,wm2)
		"ranch","split_rail":
			var wcol="8b5d3b" if kind=="ranch" else "7a5a3d"
			var wmat=_wood("a47a52");var pm=_wood(wcol)
			var npost=maxi(2,int(ceil(ln/(2.5 if kind=="ranch" else 2.9)))+1)
			for i in npost:
				var p=a.lerp(b,float(i)/float(npost-1))
				TA._mcyl(map,Vector3(p.x,by+0.53,p.z),0.095,1.06,pm,Vector3.ZERO,10)
				TA._ball(map,Vector3(p.x,by+1.08,p.z),0.12,pm)
			TA._tube(map,Vector3(a.x,by+0.40,a.z),Vector3(b.x,by+0.40,b.z),0.06 if kind=="ranch" else 0.055,wmat,8)
			TA._tube(map,Vector3(a.x,by+0.82,a.z),Vector3(b.x,by+0.82,b.z),0.06 if kind=="ranch" else 0.055,wmat,8)
			if kind=="split_rail":
				for i in npost-1:
					var p0=a.lerp(b,float(i)/float(npost-1));var p1=a.lerp(b,float(i+1)/float(npost-1))
					TA._tube(map,Vector3(p0.x,by+0.34,p0.z),Vector3(p1.x,by+0.90,p1.z),0.045,wmat,8)
		"iron":
			var im=PB.metal("3b4c4e",0.6,0.78);var brass=PB.metal("c9a45a",0.6,0.85)
			var npost=maxi(2,int(ceil(ln/2.4))+1)
			for i in npost:
				var p=a.lerp(b,float(i)/float(npost-1))
				TA._mcyl(map,Vector3(p.x,by+0.52,p.z),0.065,1.04,im,Vector3.ZERO,10)
				TA._ball(map,Vector3(p.x,by+1.08,p.z),0.11,brass)
			TA._tube(map,Vector3(a.x,by+0.90,a.z),Vector3(b.x,by+0.90,b.z),0.045,im,8)
			TA._tube(map,Vector3(a.x,by+0.26,a.z),Vector3(b.x,by+0.26,b.z),0.035,im,8)
			var nb=maxi(4,int(round(ln/0.42)))
			for i in nb:
				var p=a.lerp(b,(float(i)+0.5)/float(nb))
				TA._mcyl(map,Vector3(p.x,by+0.57,p.z),0.023,0.66,im,Vector3.ZERO,7)
		"hedge":
			var gm=_flat("4d8441",0.76,0.0);var gm2=_flat("6aa258",0.70,0.0)
			var nseg=maxi(1,int(ceil(ln/2.2)))
			for i in nseg:
				var p0=a.lerp(b,float(i)/float(nseg));var p1=a.lerp(b,float(i+1)/float(nseg))
				var mid=(p0+p1)*.5;var segln=p0.distance_to(p1)+0.26
				var t0=Vector3(mid.x,by+0.42,mid.z)-dir*segln*.5;var t1=Vector3(mid.x,by+0.42,mid.z)+dir*segln*.5
				TA._tube(map,t0,t1,0.40,gm,11)
				TA._tube(map,Vector3(t0.x,by+0.70,t0.z),Vector3(t1.x,by+0.70,t1.z),0.22,gm2,10)
				TA._ball(map,t0+Vector3(0,0.02,0),0.39,gm)
				TA._ball(map,t1+Vector3(0,0.02,0),0.39,gm)
		_:
			fence(map,t,a,b,"picket")

# ---------------- rounded props ----------------
static func flower_clump(map:Node3D,pos:Vector3,col:String="f0b64d",s:=1.0)->void:
	if _in_lakeside(pos):
		Veg.flower_clump(map,pos,col,float(s))
		return
	for i in 5:
		var a=float(i)*1.2566+pos.x*0.3
		var p=pos+Vector3(cos(a)*0.22*s,0.22*s,sin(a)*0.22*s)
		_oval(map,p,Vector3(0.30,0.26,0.30)*s,col if i%2==0 else "f5ecd6")

static func bush(map:Node3D,pos:Vector3,s:=1.0,flower:="")->void:
	if _in_lakeside(pos):
		Veg.shrub(map,pos,float(s),flower)
		return
	_oval(map,pos+Vector3(0,0.42*s,0),Vector3(0.98,0.88,0.98)*s,"4f8a45")
	_oval(map,pos+Vector3(0.28*s,0.40*s,0.16*s),Vector3(0.74,0.70,0.74)*s,"5d9846")
	_oval(map,pos+Vector3(-0.26*s,0.36*s,-0.12*s),Vector3(0.74,0.66,0.74)*s,"63a14d")
	if flower!="":
		for i in 4:
			var a=float(i)*1.57
			_oval(map,pos+Vector3(cos(a)*0.32*s,0.66*s,sin(a)*0.32*s),Vector3(0.22,0.20,0.22)*s,flower)

static func tree(map:Node3D,pos:Vector3,s:=1.0,palette:=0,with_planter:=false)->void:
	if _in_lakeside(pos):
		var vv=posmod(int(palette)+absi(int(floor(pos.x*1.3+pos.z*2.7))),8)
		Veg.deciduous(map,pos,5.35*float(s),vv,with_planter)
		return
	# Poly Haven cold-climate conifer billboard (other towns)
	var key=["fir_tall_c","fir_tall_b"][palette%2]
	map.add_child(PolyTrees.billboard_node(key,pos,4.4*s,Color(0.92,0.98,0.96)))

static func planter(map:Node3D,pos:Vector3,yaw:=0.0,w:=2.4,col:="9a6d45")->void:
	if _in_lakeside(pos):
		Veg.planter(map,pos,float(yaw),float(w),str(col))
		return
	# round hand-painted wooden tub (other towns)
	var g:Node3D=G.group(map,pos);g.rotation.y=yaw
	var r=clampf(w*0.32,0.50,0.85);var h=0.62
	TA._mcyl(g,Vector3(0,h*.5,0),r*0.92,h,_wood(col),Vector3.ZERO,16)
	TA._mcyl(g,Vector3(0,h-0.04,0),r*1.04,0.12,_steel("b58a52"),Vector3.ZERO,16)
	TA._torus(g,Vector3(0,h+0.035,0),Vector3.UP,r*1.04,0.045,_steel("c9a45a"))
	TA._mcyl(g,Vector3(0,h+0.02,0),r*0.82,0.05,_flat("5d4634",0.9,0.0),Vector3.ZERO,16)
	for k in 3:
		var a=float(k)*TAU/3.0+0.4
		_oval(g,Vector3(cos(a)*r*.34,h+0.22,sin(a)*r*.34),Vector3(r*.78,h*.66,r*.78),"5f9a4e" if k%2==0 else "4f8a45")
	for k in 3:
		var a=float(k)*TAU/3.0+1.25
		_oval(g,Vector3(cos(a)*r*.42,h+0.44,sin(a)*r*.42),Vector3(0.30,0.27,0.30),"f0b64d" if k%2==0 else "e66b57")

static func bench(map:Node3D,pos:Vector3,yaw:=0.0,col:="b88254")->void:
	# rounded tube bench: metal frame + curved armrests
	var g:Node3D=G.group(map,pos);g.rotation.y=yaw
	var wm=_wood("b98b5f");var mm=PB.metal("3f6d6b",0.58,0.78)
	for sx in [-0.74,0.74]:
		TA._mcyl(g,Vector3(sx,0.28,0.14),0.05,0.56,mm,Vector3.ZERO,8)
		TA._mcyl(g,Vector3(sx,0.28,-0.18),0.05,0.56,mm,Vector3.ZERO,8)
		TA._arc_tube(g,Vector3(sx,0.42,0.42),Vector3(0,0,-1),Vector3.UP,0.34,0.04,0.0,PI*0.5,mm,7,7)
		TA._mcyl(g,Vector3(sx,0.68,-0.24),0.045,0.64,mm,Vector3.ZERO,8)
	for k in 3:
		TA._tube(g,Vector3(-0.90,0.52,0.24-float(k)*0.21),Vector3(0.90,0.52,0.24-float(k)*0.21),0.075,wm,9)
	for k in 2:
		TA._tube(g,Vector3(-0.90,0.78+float(k)*0.25,-0.29),Vector3(0.90,0.78+float(k)*0.25,-0.29),0.08,wm,9)

static func lamp_post(map:Node3D,pos:Vector3,yaw:=0.0)->void:
	# curved arc-arm street lamp with metal post, brass collar & glowing rounded head
	var g:Node3D=G.group(map,pos);g.rotation.y=yaw
	var mm=PB.metal("3f5456",0.58,0.78);var brass=PB.metal("b58a52",0.55,0.8)
	TA._mcyl(g,Vector3(0,0.16,0),0.24,0.32,mm,Vector3.ZERO,12)
	TA._mcyl(g,Vector3(0,2.30,0),0.075,4.3,mm,Vector3.ZERO,10)
	TA._mcyl(g,Vector3(0,4.46,0),0.13,0.14,brass,Vector3.ZERO,12)
	# curved arm arcs out to +X
	TA._arc_tube(g,Vector3(0.52,4.34,0),Vector3(1,0,0),Vector3.UP,0.52,0.06,0.0,PI,mm,10,8)
	# lamp head: rounded capsule/oval with metal cap
	_oval(g,Vector3(1.04,4.30,0),Vector3(0.42,0.24,0.30),"ffe8b8")
	TA._mcyl(g,Vector3(1.04,4.42,0),0.23,0.10,mm,Vector3.ZERO,12)
	TA._ball(g,Vector3(1.04,4.50,0),0.07,brass)
	var em:=StandardMaterial3D.new();em.albedo_color=Color("f2e5bd");em.emission_enabled=true;em.emission=Color("ffe2a0");em.emission_energy_multiplier=1.2;em.roughness=0.4
	var lm:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=0.12;sm.height=0.24;sm.radial_segments=10;sm.rings=5
	lm.mesh=sm;lm.material_override=em;lm.position=Vector3(1.04,4.28,0);g.add_child(lm)
	var ol:=OmniLight3D.new();ol.light_color=Color("ffdca4");ol.light_energy=0.85;ol.omni_range=7.5;ol.omni_attenuation=1.35;ol.shadow_enabled=false
	lm.add_child(ol)

static func barrel(map:Node3D,pos:Vector3,col:="3f8f8a",h:=1.04)->void:
	G.cyl(map,pos+Vector3(0,h*.5,0),0.32,h,col)
	for hy in [0.24,0.55,0.86]:
		TA._mcyl(map,pos+Vector3(0,h*hy,0),0.335,0.08,PB.metal("b58a52",0.55,0.7),Vector3.ZERO,12)
	TA._mcyl(map,pos+Vector3(0,h-0.02,0),0.34,0.07,PB.metal("3f6d6b",0.55,0.75),Vector3.ZERO,12)

static func crate(map:Node3D,pos:Vector3,sz:Vector3,col:="b48758")->void:
	_mats(map,pos+Vector3(0,sz.y*.5,0),sz,PB.planks(col,0.45))
	# metal strap bands
	TA._tube(map,pos+Vector3(-sz.x*.5-0.02,sz.y*.86,0),pos+Vector3(sz.x*.5+0.02,sz.y*.86,0),0.035,PB.metal("3f5456",0.6,0.75),8)
	TA._tube(map,pos+Vector3(-sz.x*.5-0.02,sz.y*.18,0),pos+Vector3(sz.x*.5+0.02,sz.y*.18,0),0.035,PB.metal("3f5456",0.6,0.75),8)

static func hay_bale(map:Node3D,pos:Vector3,s:=1.0)->void:
	TA._tube(map,pos+Vector3(0,0.42*s,-0.36*s),pos+Vector3(0,0.42*s,0.36*s),0.40*s,_flat("e0bd6c",0.75,0.0),12)
	for sx in [-0.30,0.30]:
		TA._torus(map,pos+Vector3(sx*s,0.43*s,0),Vector3(1,0,0),0.40*s,0.03,PB.metal("3f5456",0.6,0.75))
