extends RefCounted
## Lakeside 3D vegetation: structurally detailed procedural cold-climate conifers
## (trunk + root flare + branches + twigs + layered needle-spray cards + cones)
## and hand-painted planter/shrub foliage using generated alpha atlases.

const FIR_TEX="res://assets/textures/vegetation/slender_spray_atlas.png"
const GARDEN_TEX="res://assets/textures/vegetation/garden_foliage_atlas.png"
const DECI_LEAF_TEX="res://assets/textures/vegetation/orchard_sprays.png"
const FIR_LOD_TEX="res://assets/textures/vegetation/conifer_lod_atlas.png"
const DECI_LOD_TEX="res://assets/textures/vegetation/deciduous_lod_atlas.png"
const DECI_BARK={"birch":"res://assets/textures/vegetation/bark_birch.png","aspen":"res://assets/textures/vegetation/bark_aspen.png","linden":"res://assets/textures/vegetation/bark_linden.png","rowan":"res://assets/textures/vegetation/bark_rowan.png"}
const UP=Vector3.UP
const DECI_LOD_START:=58.0
const DECI_LOD_END:=82.0
const FIR_LOD_START:=42.0
const FIR_LOD_END:=60.0
# Shadow-only canopy proxies carry tree shadows past the near 3D mesh cutoff (86m/64m) out to the
# sun's 220m directional shadow range without drawing full foliage.
const DECI_SHADOW_START:=78.0
const FIR_SHADOW_START:=56.0
const TREE_SHADOW_END:=220.0

static var _fir_cache={}
static var _deci_cache={}
static var _lod_materials={}
static var _tree_lod_cache={}
static var _deci_bark_mats={}
static var _deci_leaf_mats={}
static var _shrub_cache={}
static var _bark_mat:ShaderMaterial
static var _needle_mat:ShaderMaterial
static var _garden_mat:ShaderMaterial
static var _body_mat:ShaderMaterial
static var _soil_mat:StandardMaterial3D

static func _bark_material()->ShaderMaterial:
	if _bark_mat==null:
		_bark_mat=ShaderMaterial.new()
		_bark_mat.shader=preload("res://shaders/fir_bark.gdshader")
		_bark_mat.set_shader_parameter("bark_diff",load(DECI_BARK.rowan))
		_bark_mat.set_shader_parameter("bark_nor",load(DECI_BARK.rowan.replace(".png","_nor.png")))
		_bark_mat.set_shader_parameter("bark_tint",Color(0.84,0.78,0.73))
		_bark_mat.set_shader_parameter("tree_height",6.4)
	return _bark_mat

static func _needle_material()->ShaderMaterial:
	if _needle_mat==null:
		_needle_mat=ShaderMaterial.new()
		_needle_mat.shader=preload("res://shaders/fir_needle.gdshader")
		_needle_mat.set_shader_parameter("needle_tex",load(FIR_TEX))
		_needle_mat.set_shader_parameter("tree_height",6.4)
		_needle_mat.set_shader_parameter("lod_fade_start",FIR_LOD_START)
		_needle_mat.set_shader_parameter("lod_fade_end",FIR_LOD_END)
	return _needle_mat

static func _garden_material()->ShaderMaterial:
	if _garden_mat==null:
		_garden_mat=ShaderMaterial.new()
		_garden_mat.shader=preload("res://shaders/planter_foliage.gdshader")
		_garden_mat.set_shader_parameter("foliage_tex",load(GARDEN_TEX))
		_garden_mat.set_shader_parameter("plant_height",1.35)
	return _garden_mat

static func _body_material()->ShaderMaterial:
	if _body_mat==null:
		_body_mat=ShaderMaterial.new()
		_body_mat.shader=preload("res://shaders/planter_body.gdshader")
	return _body_mat

static func _soil_material()->StandardMaterial3D:
	if _soil_mat==null:
		_soil_mat=StandardMaterial3D.new()
		_soil_mat.albedo_color=Color(0.36,0.285,0.215)
		_soil_mat.roughness=0.95
		_soil_mat.metallic=0.0
		_soil_mat.metallic_specular=0.16
	return _soil_mat

static var _pebble_mat:StandardMaterial3D
static func _pebble_material()->StandardMaterial3D:
	if _pebble_mat==null:
		_pebble_mat=StandardMaterial3D.new()
		_pebble_mat.albedo_color=Color(0.56,0.53,0.47)
		_pebble_mat.roughness=0.90
		_pebble_mat.metallic=0.0
		_pebble_mat.metallic_specular=0.22
	return _pebble_mat

# ---------------- low level mesh helpers ----------------
static func _add_tube(v:Array,n:Array,c:Array,u:Array,idx:Array,pts:Array,radii:Array,sides:int,col:Color,uv_scale:float=0.55,lobe:float=0.0)->void:
	var rings=pts.size()
	if rings<2:return
	var base=v.size()
	var stride=sides+1
	var ref=Vector3.RIGHT
	var frames=[]
	for i in rings:
		var a:Vector3=pts[maxi(i-1,0)]
		var b:Vector3=pts[mini(i+1,rings-1)]
		var t=(b-a).normalized()
		ref=ref-t*ref.dot(t)
		if ref.length()<0.01:ref=t.cross(Vector3.FORWARD)
		ref=ref.normalized()
		frames.append([ref,t.cross(ref).normalized()])
	var vd=0.0
	for i in rings:
		if i>0:vd+=pts[i].distance_to(pts[i-1])
		var fn:Vector3=frames[i][0]
		var bn:Vector3=frames[i][1]
		var r:float=float(radii[i])
		for j in stride:
			var ang=TAU*float(j)/float(sides)
			var d=fn*cos(ang)+bn*sin(ang)
			var rr=r
			var normal=d
			if lobe>0.0:
				var phi=ang*5.0+0.6+vd*0.81
				var strength=lobe*(0.13+0.87*exp(-vd*2.4))
				rr*=1.0+strength*cos(phi)+0.026*sin(3.0*ang-vd)
				normal+=(-fn*sin(ang)+bn*cos(ang))*strength*3.1*sin(phi)
			var lo=maxi(0,i-1);var hi=mini(rings-1,i+1)
			var tangent:Vector3=pts[hi]-pts[lo]
			normal+=tangent*((radii[lo]-radii[hi])/maxf(0.0001,tangent.length_squared()))
			v.append(pts[i]+d*rr)
			n.append(normal.normalized())
			c.append(col)
			u.append(Vector2(float(j)/float(sides),vd*uv_scale))
	for i in rings-1:
		for j in sides:
			var a=base+i*stride+j
			var b=a+stride
			idx.append(a);idx.append(b);idx.append(a+1)
			idx.append(a+1);idx.append(b);idx.append(b+1)

static func _add_lathe(v:Array,n:Array,c:Array,u:Array,idx:Array,profile:Array,segs:int,col:Color,center:Vector3=Vector3.ZERO,basis:Basis=Basis.IDENTITY,uv_finish:float=0.0)->void:
	var base=v.size()
	var rings=profile.size()
	for j in rings:
		var dy=float(profile[j][0]);var r=float(profile[j][1])
		var j0=maxi(j-1,0);var j1=mini(j+1,rings-1)
		var dr=float(profile[j1][1])-float(profile[j0][1])
		var ddy=float(profile[j1][0])-float(profile[j0][0])
		var nr=ddy;var ny=-dr
		var nl=sqrt(nr*nr+ny*ny)
		if nl<1e-5:nr=1.0;ny=0.0;nl=1.0
		nr/=nl;ny/=nl
		for i in segs+1:
			var a=TAU*float(i)/float(segs)
			var lp=Vector3(cos(a)*r,dy,sin(a)*r)
			var ln=Vector3(cos(a)*nr,ny,sin(a)*nr)
			v.append(center+basis*lp)
			n.append(basis*ln)
			c.append(col)
			u.append(Vector2(uv_finish,float(j)/float(maxi(rings-1,1))))
	for j in rings-1:
		for i in segs:
			var a=base+j*(segs+1)+i;var b=a+1;var d=a+segs+1;var e=d+1
			idx.append(a);idx.append(d);idx.append(b)
			idx.append(b);idx.append(d);idx.append(e)

static func _add_cone(v:Array,n:Array,c:Array,u:Array,idx:Array,center:Vector3,axis:Vector3,length:float,radius:float,col:Color)->void:
	# elongated hanging spruce cone built from a small lathe along its own axis
	var ay=axis.normalized()
	var ref=Vector3.RIGHT if absf(ay.dot(Vector3.RIGHT))<0.85 else Vector3.FORWARD
	var ax=ay.cross(ref).normalized()
	var az=ax.cross(ay).normalized()
	var basis=Basis(ax,ay,az)
	var prof=[[-length*0.50,0.0],[-length*0.42,radius*0.55],[-length*0.22,radius*0.95],[0.0,radius],[length*0.24,radius*0.80],[length*0.42,radius*0.45],[length*0.50,0.0]]
	_add_lathe(v,n,c,u,idx,prof,6,col,center,basis)

static func _add_card(v:Array,n:Array,c:Array,u:Array,idx:Array,base:Vector3,axis_x:Vector3,axis_y:Vector3,w:float,h:float,cell_col:int,cell_row:int,atlas_cols:int,atlas_rows:int,col:Color,normal_hint:Vector3,flip_v:bool=false)->void:
	var ax=axis_x.normalized()*w*0.5
	var ay=axis_y.normalized()*h
	var p0=base-ax
	var p1=base+ax
	var p2=base+ax+ay
	var p3=base-ax+ay
	var face_n=axis_x.normalized().cross(axis_y.normalized())
	if face_n.length()<0.01:face_n=Vector3.UP
	face_n=face_n.normalized()
	var nh=normal_hint.normalized()
	var nn=(nh+face_n*0.16).normalized()
	var u0=float(cell_col)/float(atlas_cols);var u1=float(cell_col+1)/float(atlas_cols)
	var v0=float(cell_row)/float(atlas_rows);var v1=float(cell_row+1)/float(atlas_rows)
	var o=v.size()
	v.append(p0);v.append(p1);v.append(p2);v.append(p3)
	for k in 4:n.append(nn)
	for k in 4:c.append(col)
	if flip_v:
		u.append(Vector2(u0,v0));u.append(Vector2(u1,v0));u.append(Vector2(u1,v1));u.append(Vector2(u0,v1))
	else:
		u.append(Vector2(u0,v1));u.append(Vector2(u1,v1));u.append(Vector2(u1,v0));u.append(Vector2(u0,v0))
	idx.append(o);idx.append(o+1);idx.append(o+2)
	idx.append(o);idx.append(o+2);idx.append(o+3)

static func _add_box(v:Array,n:Array,c:Array,u:Array,idx:Array,center:Vector3,size:Vector3,basis:Basis,col:Color,finish:float)->void:
	var hx=size.x*0.5;var hy=size.y*0.5;var hz=size.z*0.5
	var faces=[
		[Vector3(1,0,0),Vector3(hx,0,0),Vector3(0,0,-hz),Vector3(0,hy,0)],
		[Vector3(-1,0,0),Vector3(-hx,0,0),Vector3(0,0,hz),Vector3(0,hy,0)],
		[Vector3(0,1,0),Vector3(0,hy,0),Vector3(hx,0,0),Vector3(0,0,-hz)],
		[Vector3(0,-1,0),Vector3(0,-hy,0),Vector3(hx,0,0),Vector3(0,0,hz)],
		[Vector3(0,0,1),Vector3(0,0,hz),Vector3(hx,0,0),Vector3(0,hy,0)],
		[Vector3(0,0,-1),Vector3(0,0,-hz),Vector3(-hx,0,0),Vector3(0,hy,0)],
	]
	for f in faces:
		var nrm:Vector3=f[0];var fc:Vector3=f[1];var fa:Vector3=f[2];var fb:Vector3=f[3]
		var o=v.size()
		for corner in [fc-fa-fb,fc+fa-fb,fc+fa+fb,fc-fa+fb]:
			v.append(center+basis*corner)
			n.append((basis*nrm).normalized())
			c.append(col)
			u.append(Vector2(finish,0.0))
		idx.append(o);idx.append(o+1);idx.append(o+2)
		idx.append(o);idx.append(o+2);idx.append(o+3)

static func _commit_surface(mesh:ArrayMesh,v:Array,n:Array,c:Array,u:Array,idx:Array,mat:Material,has_color:bool=true)->void:
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array(v)
	arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array(n)
	arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array(u)
	if has_color:arrays[Mesh.ARRAY_COLOR]=PackedColorArray(c)
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(idx)
	var si=mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(si,mat)

static func _wood_mesh(v:Array,n:Array,c:Array,u:Array,idx:Array,mat:Material)->ArrayMesh:
	# A UV-aligned tangent frame keeps normal map grooves following each limb.
	var mesh=ArrayMesh.new()
	_commit_surface(mesh,v,n,c,u,idx,mat,true)
	var wood=SurfaceTool.new()
	wood.create_from(mesh,0)
	wood.generate_tangents()
	wood.set_material(mat)
	return wood.commit()

static func _polyline_point(pts:Array,f:float)->Vector3:
	var x=clampf(f,0.0,1.0)*float(pts.size()-1)
	var i=mini(int(floor(x)),pts.size()-2)
	return pts[i].lerp(pts[i+1],x-float(i))

static func _polyline_tangent(pts:Array,f:float)->Vector3:
	var x=clampf(f,0.0,1.0)*float(pts.size()-1)
	var i=mini(int(floor(x)),pts.size()-2)
	var a:Vector3=pts[i];var b:Vector3=pts[i+1]
	return (b-a).normalized()

# ---------------- 3D conifer generation ----------------
static func _fir_config(variant:int)->Dictionary:
	match variant:
		0:return {"species":"weeping","h":6.6,"r":0.95,"count":62,"start":0.10,"droop":0.44,"twig_droop":0.58,"twigs":4,"cells":[0,0,3,2],"blue":0.10,"cone":0.30,"lean":0.09}
		1:return {"species":"cypress","h":6.0,"r":0.58,"count":80,"start":0.07,"droop":0.04,"twig_droop":0.0,"twigs":3,"cells":[1,1,3,1],"blue":0.16,"cone":0.0,"lean":0.035}
		2:return {"species":"silver","h":6.9,"r":0.82,"count":60,"start":0.12,"droop":0.26,"twig_droop":0.26,"twigs":4,"cells":[2,2,3,0],"blue":0.50,"cone":0.26,"lean":0.08}
		3:return {"species":"hemlock","h":6.4,"r":0.90,"count":64,"start":0.10,"droop":0.50,"twig_droop":0.64,"twigs":4,"cells":[0,3,2,0],"blue":0.06,"cone":0.18,"lean":0.13}
		4:return {"species":"juniper","h":5.8,"r":0.52,"count":74,"start":0.06,"droop":0.03,"twig_droop":0.0,"twigs":3,"cells":[1,1,3,1],"blue":0.22,"cone":0.0,"lean":0.05}
		_:return {"species":"pine","h":6.2,"r":0.96,"count":38,"start":0.40,"droop":0.15,"twig_droop":0.18,"twigs":3,"cells":[0,2,3,0],"blue":0.08,"cone":0.16,"lean":0.28}

static func _trunk_center(y:float,H:float,sv:float,lean:float=0.0,amp:float=0.075)->Vector3:
	var f=clampf(y/H,0.0,1.0)
	var lx=lean*cos(sv*1.7+0.6);var lz=lean*sin(sv*1.7+0.6)
	var x=sin(y*0.48+sv)*amp*pow(f,1.55)+sin(y*1.03+sv*1.9)*amp*0.30*f*f+lx*pow(f,1.5)
	var z=cos(y*0.41+sv*0.7)*amp*0.75*pow(f,1.6)+lz*pow(f,1.7)
	return Vector3(x,y,z)

static func _trunk_radius(y:float,H:float,rb:float)->float:
	var f=clampf(y/H,0.0,1.0)
	return lerpf(rb,pow(rb,0.72)*0.14,pow(f,0.90))

static func _get_fir(variant:int)->Dictionary:
	if _fir_cache.has(variant):return _fir_cache[variant]
	var entry=_build_fir(variant)
	_fir_cache[variant]=entry
	return entry

static func _build_fir(variant:int)->Dictionary:
	var cfg=_fir_config(variant)
	var species=str(cfg.get("species","weeping"))
	var H=float(cfg.h);var R=float(cfg.r)
	var rng=RandomNumberGenerator.new();rng.seed=11700+variant*173
	var sv=float(variant)*1.9+0.7
	var lean=float(cfg.get("lean",0.08))
	var amp:float=0.075*(H/6.4)
	if species=="weeping" or species=="hemlock":amp*=1.15
	elif species=="pine":amp*=1.35
	elif species=="cypress" or species=="juniper":amp*=0.55
	var bv=[];var bn=[];var bc=[];var bu=[];var bi=[]
	var nv=[];var nn=[];var nc=[];var nu=[];var ni=[]
	var white=Color(1,1,1,1)
	var rb=0.112*(H/6.4)
	if species=="cypress":rb=0.074*(H/6.0)
	elif species=="juniper":rb=0.068*(H/5.8)
	elif species=="pine":rb=0.116*(H/6.2)
	rb*=1.30
	var tpts=[];var trads=[]
	var t_ys=[-.11,0.0,.08,.17,0.34,0.78,1.38,2.08,2.86,3.66,4.46,5.25,5.95,H*0.984]
	for y in t_ys:
		if y>H*0.984:continue
		tpts.append(_trunk_center(y,H,sv,lean,amp))
		var rr=_trunk_radius(y,H,rb)
		rr*=1.+.54*exp(-7.*maxf(y,0.))
		trads.append(maxf(rr,0.016))
	_add_tube(bv,bn,bc,bu,bi,tpts,trads,16,white,0.59,0.15)
	_buttresses(bv,bn,bc,bu,bi,tpts[0],rb,sv)
	# ---- graceful spiralled branches (not rigid whorls) ----
	var count=int(cfg.count)
	var cells:Array=cfg.cells
	var cone_left=int(round(float(cfg.get("cone",0.0))*20.0)) if float(cfg.get("cone",0.0))>0.0 else 0
	var pine_like=(species=="pine")
	var cypress_like=(species=="cypress" or species=="juniper")
	for idx in count:
		var t=float(idx)/float(maxi(count-1,1))
		var yfrac=lerpf(float(cfg.start),0.968,pow(t,0.92))+rng.randf_range(-0.009,0.009)
		yfrac=clampf(yfrac,0.05,0.978)
		var y0=yfrac*H
		var ctr=_trunk_center(y0,H,sv,lean,amp)
		var trr=_trunk_radius(y0,H,rb)
		if rng.randf()<0.040 and t>0.07 and t<0.93:
			continue
		var ang=float(idx)*2.39996+float(variant)*0.8+rng.randf_range(-0.22,0.22)
		var dir=Vector3(cos(ang),0,sin(ang))
		var side=Vector3(-dir.z,0,dir.x)
		var L=0.0
		if cypress_like:
			L=R*(0.32*pow(1.0-t,0.55)+0.68*sin(pow(t,0.72)*PI))*rng.randf_range(0.86,1.14)
		elif pine_like:
			L=R*(0.42+0.58*sin(t*PI*0.92))*rng.randf_range(0.55,1.15)*(1.0-0.28*t)
		else:
			L=R*(0.78*pow(1.0-t,0.72)+0.16*sin(pow(t,0.70)*PI))*rng.randf_range(0.82,1.16)
		L*=1.10 if cypress_like else 1.25
		if L<0.13:continue
		var p0=ctr+dir*(trr*0.55)
		var nseg=5
		var pts=[];var rads=[]
		var droop=float(cfg.droop)*lerpf(1.15,0.55,t)
		var curl=rng.randf_range(-0.09,0.09)*L
		var up_bias=lerpf(0.90,0.50,t) if cypress_like else 0.0
		for k in range(nseg+1):
			var f=float(k)/float(nseg)
			var horiz=L*f
			var yoff=0.0
			if cypress_like:
				yoff=L*up_bias*f-L*0.055*pow(f,2.0)
				horiz=L*f*(0.80+0.20*f)
			else:
				var drop=-L*droop*pow(f,1.55)
				if species=="silver":
					drop+=L*0.13*pow(f,3.0)
				elif species=="weeping" or species=="hemlock":
					drop+=L*0.045*pow(f,4.0)
				elif pine_like:
					drop+=L*0.10*pow(f,2.5)
				yoff=drop
			pts.append(p0+dir*horiz+Vector3(0,yoff,0)+side*(curl*sin(f*PI)))
			rads.append(lerpf(0.026,0.0042,pow(f,0.80))*(H/6.4)*lerpf(1.0,0.70,t))
		_add_tube(bv,bn,bc,bu,bi,pts,rads,5,white,0.65,0.0)
		# ---- secondary drooping / feathery branchlets ----
		var ntw=int(cfg.twigs)
		var tw_pos=[0.22,0.43,0.64,0.85] if ntw>=4 else ([0.28,0.54,0.80] if ntw==3 else [0.36,0.70])
		for twi in ntw:
			var ft=float(tw_pos[twi])+rng.randf_range(-0.05,0.05)
			var bp=_polyline_point(pts,ft)
			var btan=_polyline_tangent(pts,ft)
			var sgn=1.0 if (twi%2==0) else -1.0
			var tdir=Vector3.ZERO
			if cypress_like:
				tdir=btan.rotated(UP,sgn*rng.randf_range(0.28,0.52)).normalized()
				tdir=(tdir+Vector3(0,0.20,0)).normalized()
			else:
				tdir=btan.rotated(UP,sgn*rng.randf_range(0.55,0.95)).normalized()
				tdir=(tdir+Vector3(0,-rng.randf_range(float(cfg.twig_droop)*0.55,float(cfg.twig_droop)),0)).normalized()
			var tl=maxf(L*rng.randf_range(0.28,0.46),0.21)
			var tp=[];var trad=[]
			for k in range(4):
				var f=float(k)/3.0
				var pos=bp+tdir*tl*f
				if cypress_like:
					pos.y+=tl*0.07*f
				else:
					pos.y-=tl*f*f*float(cfg.twig_droop)*0.42
				tp.append(pos)
				trad.append(maxf(lerpf(0.0062,0.0016,f)*(H/6.4),0.0014))
			_add_tube(bv,bn,bc,bu,bi,tp,trad,3,white,0.9,0.0)
			# needle sprays along the branchlet (lacy, drooping)
			for ci in 3:
				var ff=0.30+0.29*float(ci)+rng.randf_range(-0.04,0.04)
				var bp2=_polyline_point(tp,ff)
				var tan2=_polyline_tangent(tp,ff)
				for roll_i in [-1.0,1.0]:
					var roll=float(roll_i)*rng.randf_range(0.42,0.82)+rng.randf_range(-0.14,0.14)
					var lat=tan2.cross(UP)
					if lat.length()<0.05:lat=tan2.cross(Vector3.RIGHT)
					lat=lat.normalized()
					var ax=lat.rotated(tan2,roll).normalized()
					var ay=((tan2+Vector3(0,0.06,0)) if cypress_like else (tan2+Vector3(0,-0.10,0))).normalized()
					var clen=clampf(tl*rng.randf_range(0.72,1.04),0.24,0.58) if not cypress_like else clampf(tl*rng.randf_range(0.82,1.06),0.28,0.66)
					var cw=clen*rng.randf_range(0.94,1.22)
					var cell=int(cells[rng.randi_range(0,cells.size()-1)])
					var ao=lerpf(0.64,1.0,clampf(ff*0.55+t*0.45,0.0,1.0))
					var blue=float(cfg.get("blue",0.0))
					var col=Color(ao*lerpf(0.84,0.98,blue),ao*lerpf(0.94,0.995,blue),ao*lerpf(0.89,1.0,blue),1.0)
					if rng.randf()<0.30:col=Color(col.r*1.04,col.g*0.99,col.b*0.92,1.0)
					var nh=Vector3(bp2.x*1.35,(bp2.y-H*0.40)*0.78+H*0.28,bp2.z*1.35)
					if nh.length()<0.05:nh=UP
					_add_card(nv,nn,nc,nu,ni,bp2,ax,ay,cw,clen,cell%2,cell/2,2,2,col,nh)
		# ---- main branch needle sprays ----
		var card_pos=[]
		if cypress_like:
			card_pos=[0.20,0.42,0.64,0.84,0.97] if L>0.48 else [0.32,0.62,0.92]
		elif L>0.58:
			card_pos=[0.20,0.42,0.64,0.84,0.97]
		elif L>0.36:
			card_pos=[0.30,0.60,0.92]
		else:
			card_pos=[0.52,0.94]
		for fpos in card_pos:
			var bp=_polyline_point(pts,fpos)
			var btan=_polyline_tangent(pts,fpos)
			var rolls=[-1.0,1.0]
			if not cypress_like and L>0.44 and (absf(fpos-0.42)<0.04 or absf(fpos-0.64)<0.04 or absf(fpos-0.84)<0.04):
				rolls.append(0.16)
			elif cypress_like and (absf(fpos-0.42)<0.04 or absf(fpos-0.64)<0.04):
				rolls.append(0.12)
			for roll_i in rolls:
				var roll=float(roll_i)*rng.randf_range(0.52,0.90)+rng.randf_range(-0.15,0.15)
				var lat=btan.cross(UP)
				if lat.length()<0.05:lat=btan.cross(Vector3.RIGHT)
				lat=lat.normalized()
				var ax=lat.rotated(btan,roll).normalized()
				var ay=(btan+Vector3(0,0.05,0)).normalized() if cypress_like else (btan+Vector3(0,-0.09,0)).normalized()
				var clen=0.0
				if cypress_like:
					clen=clampf(L*rng.randf_range(0.78,1.06),0.36,0.82)
				else:
					clen=clampf(L*rng.randf_range(0.46,0.72),0.30,0.78)
				var cw=clen*rng.randf_range(0.94,1.22)
				var cell=int(cells[rng.randi_range(0,cells.size()-1)])
				var ao=lerpf(0.66,1.0,clampf(fpos*0.62+t*0.42,0.0,1.0))
				var blue=float(cfg.get("blue",0.0))
				var col=Color(ao*lerpf(0.84,0.98,blue),ao*lerpf(0.94,0.995,blue),ao*lerpf(0.89,1.0,blue),1.0)
				if rng.randf()<0.30:col=Color(col.r*1.04,col.g*0.99,col.b*0.93,1.0)
				var nh=Vector3(bp.x*1.25,(bp.y-H*0.38)*0.80+H*0.30,bp.z*1.25)
				if nh.length()<0.05:nh=UP
				_add_card(nv,nn,nc,nu,ni,bp,ax,ay,cw,clen,cell%2,cell/2,2,2,col,nh)
		# inner filler spray near branch base (denser core, dark)
		if (!pine_like or t>0.22) and L>0.30:
			var fbp=_polyline_point(pts,0.14)
			var fbt=_polyline_tangent(pts,0.14)
			var flat=fbt.cross(UP)
			if flat.length()<0.05:flat=fbt.cross(Vector3.RIGHT)
			flat=flat.normalized()
			var fax=flat.rotated(fbt,rng.randf_range(-0.55,0.55)).normalized()
			var fay=((fbt+Vector3(0,0.12,0)) if cypress_like else (fbt+Vector3(0,-0.18,0))).normalized()
			var fclen=clampf(L*rng.randf_range(0.42,0.60),0.22,0.52)
			var fcell=int(cells[absi(int(rng.randi_range(0,cells.size()-1)))])
			var fao=lerpf(0.54,0.72,t)
			var fcol=Color(fao*0.90,fao*1.0,fao*0.95,1.0)
			var fnh=Vector3(fbp.x*1.2,(fbp.y-H*0.4)*0.8+H*0.28,fbp.z*1.2)
			if fnh.length()<0.05:fnh=UP
			_add_card(nv,nn,nc,nu,ni,fbp,fax,fay,fclen*0.82,fclen,fcell%2,fcell/2,2,2,fcol,fnh)
		# a few small hanging cones on spruce / fir / hemlock / pine
		if cone_left>0 and L>0.42 and t>0.18 and t<0.82 and rng.randf()<0.24:
			cone_left-=1
			var cf=rng.randf_range(0.45,0.80)
			var cp=_polyline_point(pts,cf)+Vector3(0,-0.05,0)
			var caxis=(Vector3(0,-1,0)+Vector3(rng.randf_range(-0.18,0.18),0,rng.randf_range(-0.18,0.18))).normalized()
			_add_cone(bv,bn,bc,bu,bi,cp,caxis,rng.randf_range(0.085,0.115),rng.randf_range(0.030,0.040),Color(0.80,0.58,0.44,1.0))
	# ---- elegant slender whip leader ----
	var top_n=22 if not cypress_like else 22
	var tip_cells=[3,2,0,3] if not cypress_like else [3,1,3,3]
	for i in top_n:
		var f=float(i)/float(maxi(top_n-1,1))
		var yy=H*lerpf(0.80,0.992,f)
		var ang=float(i)*2.39996+rng.randf_range(-0.3,0.3)+float(variant)*0.9
		var dir=Vector3(cos(ang),0,sin(ang))
		var bp=_trunk_center(yy,H,sv,lean,amp)+dir*0.022
		var lean_card=rng.randf_range(0.10,0.30) if not cypress_like else rng.randf_range(0.06,0.20)
		var ay=(dir*lean_card+UP).normalized()
		var ax=Vector3(-dir.z,0,dir.x)
		ax=ax.rotated(ay,rng.randf_range(-0.6,0.6)).normalized()
		var clen=lerpf(0.50,0.32,f)*rng.randf_range(0.90,1.16)
		var cw=clen*rng.randf_range(0.68,0.86)
		var cell=int(tip_cells[rng.randi_range(0,tip_cells.size()-1)])
		var col=Color(0.86+0.12*f,0.94+0.06*f,0.90+0.08*f,1.0)
		var nh=Vector3(bp.x*1.2,H*0.44+0.4,bp.z*1.2)
		_add_card(nv,nn,nc,nu,ni,bp,ax,ay,cw,clen,cell%2,cell/2,2,2,col,nh)
	# ---- small tree pit soil mound ----
	var pv=[];var pn=[];var pu=[];var pi=[]
	var pr=rng.randf_range(0.30,0.36)*(H/6.4)
	var pbase=pv.size()
	pv.append(Vector3(0,0.038,0));pn.append(Vector3(0,1,0));pu.append(Vector2(0.5,0.5))
	var seg=18
	for i in seg+1:
		var a=TAU*float(i)/float(seg)
		pv.append(Vector3(cos(a)*pr,0.014,sin(a)*pr));pn.append(Vector3(0,1,0));pu.append(Vector2(0.5+0.5*cos(a),0.5+0.5*sin(a)))
	for i in seg:
		pi.append(pbase);pi.append(pbase+1+i);pi.append(pbase+2+i)
	var mesh=_wood_mesh(bv,bn,bc,bu,bi,_bark_material())
	_commit_surface(mesh,nv,nn,nc,nu,ni,_needle_material(),true)
	_commit_surface(mesh,pv,pn,[],pu,pi,_soil_material(),false)
	return {"mesh":mesh,"height":H}

static func conifer(map:Node3D,pos:Vector3,target_height:float,variant:int=0)->MeshInstance3D:
	var var_i=posmod(variant,6)
	var entry=_get_fir(var_i)
	var sc=maxf(target_height/float(entry.height),0.15)
	var yaw=fposmod(pos.x*1.73+pos.z*0.91,TAU)
	var mi=MeshInstance3D.new()
	mi.name="Fir3D"
	mi.mesh=entry.mesh
	mi.transform=Transform3D(Basis(UP,yaw)*Basis.from_scale(Vector3(sc,sc,sc)),pos)
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.layers=1
	_attach_tree_lod(map,mi,var_i,true)
	return mi

static func pine(map:Node3D,pos:Vector3,target_height:float,variant:int=0)->MeshInstance3D:
	return conifer(map,pos,target_height,4+(posmod(variant,2)))

# ---------------- deciduous street trees ----------------
static func _deci_bark_material(species:String)->ShaderMaterial:
	if _deci_bark_mats.has(species):return _deci_bark_mats[species]
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/deciduous_bark.gdshader")
	var tex_path=str(DECI_BARK.get(species,"res://assets/textures/vegetation/bark_linden.png"))
	m.set_shader_parameter("bark_tex",load(tex_path))
	m.set_shader_parameter("bark_nor",load(tex_path.replace(".png","_nor.png")))
	m.set_shader_parameter("tree_height",6.4)
	var rough:=0.84;var nscale:=1.35;var moss:=0.45;var tint:=Color(1.0,0.99,0.96)
	match species:
		"birch":
			rough=0.68;nscale=1.45;moss=0.22;tint=Color(1.0,0.99,0.96)
		"aspen":
			rough=0.73;nscale=1.30;moss=0.30;tint=Color(0.99,1.0,0.97)
		"linden":
			rough=0.88;nscale=1.75;moss=0.55;tint=Color(1.0,0.96,0.92)
		"rowan":
			rough=0.85;nscale=1.55;moss=0.48;tint=Color(1.0,0.96,0.92)
	m.set_shader_parameter("bark_roughness",rough)
	m.set_shader_parameter("normal_scale",nscale*.26)
	m.set_shader_parameter("base_moss",moss)
	m.set_shader_parameter("bark_tint",tint)
	_deci_bark_mats[species]=m
	return m

static func _deci_leaf_material(species:String)->ShaderMaterial:
	if _deci_leaf_mats.has(species):return _deci_leaf_mats[species]
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/deciduous_leaf.gdshader")
	m.set_shader_parameter("leaf_tex",load(DECI_LEAF_TEX))
	m.set_shader_parameter("tree_height",6.4)
	m.set_shader_parameter("lod_fade_start",DECI_LOD_START)
	m.set_shader_parameter("lod_fade_end",DECI_LOD_END)
	var fl:=1.0
	var bt:=Color(0.86,1.0,0.72)
	var lt:=Color(1.0,1.0,0.96)
	match species:
		"birch":
			fl=1.45;lt=Color(0.90,0.94,0.85);bt=Color(0.84,0.98,0.66)
		"aspen":
			fl=1.85;lt=Color(0.88,0.93,0.86);bt=Color(0.80,0.96,0.72)
		"linden":
			fl=1.0;lt=Color(0.90,0.94,0.83);bt=Color(0.88,0.98,0.66)
		"rowan":
			fl=1.1;lt=Color(0.89,0.94,0.85);bt=Color(0.86,0.96,0.70)
	m.set_shader_parameter("flutter",fl)
	m.set_shader_parameter("leaf_tint",lt)
	m.set_shader_parameter("backlight_tint",bt)
	_deci_leaf_mats[species]=m
	return m

static func _deci_config(variant:int)->Dictionary:
	var base=int(posmod(variant,4))
	var cfg={}
	match base:
		0:cfg={"species":"birch","h":6.8,"r":1.22,"n":18,"leaf_size":0.80,"lean":0.16}
		1:cfg={"species":"aspen","h":6.4,"r":1.02,"n":16,"leaf_size":0.69,"lean":0.09}
		2:cfg={"species":"linden","h":6.4,"r":1.40,"n":15,"leaf_size":0.96,"lean":0.11}
		_:cfg={"species":"rowan","h":5.9,"r":1.10,"n":15,"leaf_size":0.84,"lean":0.14}
	if variant>=4:
		# second silhouette seed per species: modestly stronger lean / crook
		cfg["lean"]=float(cfg.lean)*1.22+0.03
		cfg["n"]=int(cfg.n)+1
	return cfg

static func _trunk_at(y:float,pts:Array,ys:Array)->Vector3:
	var n=pts.size()
	if n==0:return Vector3(0,y,0)
	if y<=float(ys[0]):
		return pts[0]+Vector3(0,y-float(ys[0]),0)
	if y>=float(ys[n-1]):
		var dy=maxf(float(ys[n-1])-float(ys[n-2]),0.001)
		var d=(pts[n-1]-pts[n-2])/dy
		return pts[n-1]+d*(y-float(ys[n-1]))
	for i in range(n-1):
		if y<=float(ys[i+1]):
			var f=(y-float(ys[i]))/maxf(float(ys[i+1])-float(ys[i]),0.001)
			return pts[i].lerp(pts[i+1],f)
	return pts[n-1]

static func _add_tree_planter(v:Array,n:Array,c:Array,u:Array,idx:Array,R:float,seed_:int)->void:
	# Small cylindrical street-tree planter: painted teal slats with brass/gold metal edging
	# (metal top rim, bottom band, riveted hoop) and raised soil + pebbles. One planter_body surface.
	var rng=RandomNumberGenerator.new();rng.seed=seed_
	var wood=Color(0.145,0.392,0.384)      # matched to Lakeside teal slat planters (#256462)
	var metal=Color(0.80,0.65,0.38)        # warm brass/gold trim
	var metal_d=Color(0.60,0.47,0.26)
	var hb=0.24                             # body height (local mesh units)
	# dark inner liner so slat gaps never show through
	_add_lathe(v,n,c,u,idx,[[0.03,R*0.92],[hb-0.035,R*0.92]],18,Color(0.10,0.09,0.08),Vector3.ZERO,Basis.IDENTITY,0.0)
	# vertical painted slats around the small cylinder
	var nsl=14
	var slat_w=2.0*R*sin(PI/float(nsl))*0.90
	var slat_h=hb-0.045
	for i in nsl:
		var ang=TAU*float(i)/float(nsl)
		var out=Vector3(cos(ang),0,sin(ang))
		var tan=Vector3(-sin(ang),0,cos(ang))
		var center=out*(R*0.955)+Vector3(0,0.032+slat_h*0.5,0)
		var basis=Basis(tan,UP,out)
		var var_i=1.0+0.055*sin(float(i)*2.17+float(seed_)*0.37)
		var col=Color(clampf(wood.r*var_i,0,1),clampf(wood.g*var_i,0,1),clampf(wood.b*var_i,0,1),1.0)
		_add_box(v,n,c,u,idx,center,Vector3(slat_w,slat_h,0.046),basis,col,0.0)
	# brass bottom band
	_add_lathe(v,n,c,u,idx,[[0.0,R+0.010],[0.032,R+0.020],[0.052,R+0.010],[0.060,R-0.004]],18,metal_d,Vector3.ZERO,Basis.IDENTITY,1.0)
	# prominent moulded brass top rim ("metal edging")
	var rim_prof=[[hb-0.060,R+0.004],[hb-0.024,R+0.046],[hb+0.020,R+0.060],[hb+0.055,R+0.048],[hb+0.068,R+0.020],[hb+0.050,R-0.006],[hb-0.060,R-0.012]]
	_add_lathe(v,n,c,u,idx,rim_prof,20,metal,Vector3.ZERO,Basis.IDENTITY,1.0)
	# brass hoop band + rivets around the slats
	var hy=hb*0.46
	var hr=R+0.034
	var hoop_prof=[[hy-0.027,hr-0.010],[hy-0.019,hr+0.006],[hy+0.019,hr+0.006],[hy+0.027,hr-0.010]]
	_add_lathe(v,n,c,u,idx,hoop_prof,20,metal,Vector3.ZERO,Basis.IDENTITY,1.0)
	for ri in 14:
		var ra=TAU*float(ri)/14.0+0.12
		var rout=Vector3(cos(ra),0,sin(ra))
		var rtan=Vector3(-sin(ra),0,cos(ra))
		var rpos=rout*(hr+0.008)+Vector3(0,hy,0)
		_add_box(v,n,c,u,idx,rpos,Vector3(0.022,0.030,0.020),Basis(rtan,UP,rout),metal.lightened(0.14),1.0)
	# raised soil surface inside
	var soil=Color(0.30,0.235,0.175)
	var sy=hb-0.028
	_add_lathe(v,n,c,u,idx,[[sy-0.060,R*0.88],[sy-0.020,R*0.66],[sy+0.004,R*0.30],[sy+0.010,0.05]],18,soil,Vector3.ZERO,Basis.IDENTITY,0.0)
	# a few small pebbles on the soil around the trunk
	for k in 7:
		var pa=rng.randf_range(0.0,TAU)
		var prr=R*rng.randf_range(0.28,0.60)
		var rxs=R*rng.randf_range(0.095,0.16)
		var phh=rng.randf_range(0.020,0.034)
		var basis=Basis(Vector3.UP,rng.randf_range(0.0,TAU))*Basis(Vector3.FORWARD,rng.randf_range(-0.28,0.28))
		var prof=[[-phh*0.5,0.0],[-phh*0.2,rxs*0.72],[phh*0.25,rxs],[phh*0.5,rxs*0.55],[phh*0.62,0.0]]
		var stone=Color(0.50,0.46,0.40).lerp(Color(0.40,0.37,0.32),rng.randf_range(0.0,1.0))
		_add_lathe(v,n,c,u,idx,prof,6,stone,Vector3(cos(pa)*prr,sy+0.010+phh*0.20,sin(pa)*prr),basis,0.0)

static func _get_deciduous(variant:int,with_planter:bool=true)->Dictionary:
	var key=variant*2+(1 if with_planter else 0)
	if _deci_cache.has(key):return _deci_cache[key]
	var entry=_build_deciduous(variant,with_planter)
	_deci_cache[key]=entry
	return entry

# Roots start inside the flared collar. Long roots split before tapering
# below ground, with a different rise and run for every buttress.
static func _buttresses(v:Array,n:Array,c:Array,u:Array,idx:Array,foot:Vector3,r:float,phase:float)->void:
	for i in 6:
		var a=TAU*i/6.+phase+.19*sin(i*3.7)
		var d=Vector3(cos(a),0,sin(a))
		var side=d.cross(UP)
		var reach=r*(3.66+1.22*sin(i*4.2+phase))
		var turn=side*r*cos(i*2.5+phase)
		var pts=[];var widths=[]
		for j in 8:
			var t=j/7.
			var height=r*2.63*pow(1.-t,3.)-.112*t
			var offset=r*.48+(reach-r*.48)*(.26*t+.74*t*t)
			pts.append(foot+d*offset+turn*t*t+UP*height)
			widths.append(r*[.26,.39,.49,.48,.39,.31,.19,.024][j])
		_add_tube(v,n,c,u,idx,pts,widths,8,Color(.8,.86,.74),.94,.073)
		if i%2==1:
			var q=pts[4]
			var axis=(d*.66+side*.67)*reach*.52
			_add_tube(v,n,c,u,idx,[q,q+axis*.51+UP*.011,q+axis-UP*.105],[r*.24,r*.18,.012],6,Color(.75,.82,.76),1.26)

# The trunk runs through the first fork, then yields to a second leader.
# Species control the lean, point of division and distribution of mass.
static func _spine(kind:int,H:float,sv:float,sweep:Vector3,t:float,lean:float)->Vector3:
	var side=sweep.cross(UP)
	var lower=smoothstep(0.,.29,t)
	var upper=smoothstep(.28,.79,t)
	var elbow=[.24,.12,.34,.35][kind]
	var sway=elbow*(lower-2.04*upper+.87*smoothstep(.65,1.,t))
	var twist=sin(sv*.89)*.24*lower+.12*sin(11.*t+sv)*upper+.089*sin(t*17.)*smoothstep(0.,.12,t)
	return UP*H*t+sweep*(sway+t*lean)+side*twist

# A strip follows a single branch. Its outer leaves have their own silhouette
# and never fold back across the centre of a card. UVs have a mip-safe gutter.
# Normals are leaf-cluster spherical normals (ellipsoid gradient around the
# crown/lobe centre) with a small amount of per-frond detail so each cluster
# shades as one soft rounded volume instead of a stack of flat cards.
static func _frond(v:Array,n:Array,c:Array,u:Array,idx:Array,root:Vector3,axis:Vector3,
		span:Vector3,bow:Vector3,cell:int,normal:Vector3,tone:Color,
		sphere_center:Vector3,sphere_r:Vector3)->void:
	var b=v.size()
	for j in 3:
		var t=j*.5
		var pivot=root+axis*t+bow*(1. if j==1 else 0.)
		for s in [-1.,1.]:
			var p:Vector3=pivot+span*s
			v.append(p)
			var detail=(normal+span.normalized()*s*.24+axis.normalized()*(t-.5)*.44).normalized()
			var sph:=Vector3((p.x-sphere_center.x)/maxf(sphere_r.x,.04),
				(p.y-sphere_center.y)/maxf(sphere_r.y,.04),
				(p.z-sphere_center.z)/maxf(sphere_r.z,.04))
			if sph.length_squared()<1e-5:sph=detail
			else:sph=sph.normalized()
			n.append((sph*.88+detail*.12+UP*.04).normalized())
			c.append(tone.lerp(Color(.98,1.,.73),.28*t))
			u.append(Vector2((cell%4+.5+.486*s)*.25,(floorf(cell*.25)+.986-.972*t)/3.))
	idx.append_array([b,b+2,b+1,b+1,b+2,b+3,b+2,b+4,b+3,b+3,b+4,b+5])

static func _crown(v:Array,n:Array,c:Array,u:Array,idx:Array,center:Vector3,r:Vector3,
		kind:int,phase:float,count:int,tone:Color,outer:Vector3)->void:
	# First close the dark centre, then lay open sprays along the growth
	# direction. A common normal field carries the light across overlapping fans.
	var core=ceili(count*.49)
	for i in count:
		var inner=i<core
		var rank=i if inner else i-core
		var y=1.-2.*(rank+.5)/(core if inner else count-core)
		var a=phase+2.399963*i
		var lateral=Vector3(cos(a),0,sin(a))
		var ray=lateral*sqrt(1.-y*y)+UP*y
		var facing=(ray*.72+outer*.70+UP*.48).normalized()
		var tint=tone.lerp(Color(.29,.61,.82),.65*(1.-smoothstep(-1.,.6,y)))
		var width=lateral.cross(UP)
		if inner:
			var along=width.cross(ray).normalized().rotated(ray,.52*sin(a*2.7))
			var w=1.26+.12*cos(a*3.)
			var axis=along*r*w
			var span=along.cross(ray)*r*w*.53
			_frond(v,n,c,u,idx,center+ray*r*.46-axis*.5,axis,span,ray*r*.124,kind,facing,tint,center,r)
		else:
			var lean=[-.38,.42,.11,-.12][kind]+.18*sin(a*3.)
			var axis=(ray+outer*.15+UP*lean+width*.22*sin(2.7*a)).normalized()
			var span=width.rotated(ray,1.48*cos(a*1.7))
			var size=r.x*(.74+.098*sin(phase+4.2*i))
			var start=center+ray*r*.36
			_frond(v,n,c,u,idx,start,axis*size,span*size*.53,UP*size*.064,kind+4,facing,tint,center,r)
			if i%2==0:
				var tip=(axis+span*.53).normalized()
				_frond(v,n,c,u,idx,start+axis*size*.46,tip*size*.51,span.rotated(axis,1.38)*size*.23,
					UP*size*.03,8+kind%3,facing,tint.lerp(Color.WHITE,.19),center,r)

static func _soften_normals(verts:Array,normals:Array,colors:Array,H:float,R:float):
	# Keep most of each leaf cluster's spherical normal (soft volumetric lobes),
	# with only a light whole-tree radial/up bias so neighbouring lobes still
	# share one canopy light direction. Also bake sky-exposure darkening.
	for i in verts.size():
		var p=verts[i]
		var radial=Vector3(p.x/R,(p.y-H*.62)/(H*.27),p.z/R)
		var exposure=smoothstep(.42,1.62,radial.length())
		var global_dir:=radial.normalized() if radial.length_squared()>1e-5 else UP
		normals[i]=(normals[i]*.84+global_dir*.16+UP*.05).normalized()
		colors[i]=colors[i].lerp(Color(.18,.52,.73),.46*(1.-exposure))

static func _build_deciduous(variant:int,with_planter:bool=true)->Dictionary:
	var cfg=_deci_config(variant)
	var species=str(cfg.species)
	var H=float(cfg.h);var R=float(cfg.r)
	var rng=RandomNumberGenerator.new();rng.seed=15700+variant*191
	var sv=float(variant)*1.9+0.7
	var lean=float(cfg.lean)
	var bv=[];var bn=[];var bc=[];var bu=[];var bi=[]
	var nv=[];var nn=[];var nc=[];var nu=[];var ni=[]
	var white=Color.WHITE
	var kind=posmod(variant,4)
	var rb:float=[.173,.154,.285,.217][kind]*(1.06 if variant>=4 else 1.)
	var tpts=[];var trads=[];var t_ys=[]
	var sweep=Vector3(cos(sv),0,sin(sv))
	var division:float=[.241,.345,.204,.22][kind]+(.028 if variant>=4 else 0.)
	for f in [-.037,0.,.012,.027,.048,.075,.11,.149,.186,.22,.25,.28,.312,.35,.395,.44,.49,.546,.61,.68,.75,.82,.88,.93]:
		var t=maxf(0.,f)
		var p=_spine(kind,H,sv,sweep,t,lean)+UP*H*minf(f,0.)
		tpts.append(p)
		t_ys.append(p.y)
		var toe=(.43 if with_planter else .91)*exp(-21.*t)
		var neck=.085*exp(-pow((t-division)*19.,2))
		var taper=pow(1.-t,1.08)*(1.-.16*smoothstep(division,division+.12,t))
		trads.append(rb*(taper+toe+neck))
	_add_tube(bv,bn,bc,bu,bi,tpts,trads,20,white,.45,.224 if not with_planter else .09)
	if not with_planter:
		_buttresses(bv,bn,bc,bu,bi,Vector3.ZERO,rb,sv)
	var count=int(cfg.n)-4
	for i in count:
		var f=float(i)/(count-1)
		var a=i*2.399963+sv+rng.randf_range(-.24,.24)
		var d=Vector3(cos(a),0,sin(a))
		var side=Vector3(-d.z,0,d.x)
		var y=H*lerpf(division,.852,pow(f,.87))+rng.randf_range(-.068,.068)
		var p=_trunk_at(y,tpts,t_ys)
		var profile=sin(PI*(.235+.73*f))
		var spread:float=[1.03,.82,1.04,1.18][kind]
		var reach=R*spread*(.11+.89*pow(profile,.65))*rng.randf_range(.87,1.12)
		if kind==3:reach*=1.1-.31*f
		var lift=lerpf(.97,.38,f)*rng.randf_range(.76,1.22)
		if i<3:lift+=H*maxf(0.,.338-division)*(.99-.29*i)
		if kind==1:lift+=.25*(1.-f)
		if i==0:lift+=.32
		var pts=[];var rads=[]
		var radius=rb*lerpf(.47,.103,f)*[1.31,1.14,1.08,1.][mini(i,3)]
		var curl=side*reach*rng.randf_range(-.32,.32)
		var start=p-UP*radius*.85
		var b=start+UP*lift*.57+d*reach*.16+curl*.31
		var end_axis=p+d*reach+UP*lift
		var e=end_axis-UP*lift*.54-d*reach*.27+curl
		for k in 9:
			var t=k*.125
			var pos=start.bezier_interpolate(b,e,end_axis,t)
			pos+=side*reach*.037*sin(TAU*t)*sin(PI*t)
			pts.append(pos)
			rads.append(radius*(.062+.93*pow(1.-t,1.14)+.26*exp(-9.*t)))
		_add_tube(bv,bn,bc,bu,bi,pts,rads,9 if i<4 else 6,Color(.88,.88,.91),.78,.055)
		# Three uneven secondary forks share a dominant lobe. Smaller shoulders
		# leave skylights between the lowest boughs instead of filling the trunk.
		for j in 3:
			var t=[.94,.67,.52][j]
			var pivot=_polyline_point(pts,t)
			var lateral=[.0,.52,-.5][j]*rng.randf_range(.74,1.18)
			var end=pivot+side*lateral+d*.14+UP*rng.randf_range(.14,.49)
			var knee=pivot.lerp(end,.43)+UP*.047+d*.042
			_add_tube(bv,bn,bc,bu,bi,[pivot,knee,end],[radius*.38,radius*.21,.004],5,white,.88)
			var rad=float(cfg.leaf_size)*[1.04,.77,.65][j]*rng.randf_range(.82,1.1)
			if i<2:rad*=.82
			var crown_r=Vector3(rad,rad*[1.03,1.27,.98,.92][kind],rad)
			var tint=Color(.39,.68,.86).lerp(Color(1.,1.,.74),clampf(f*.76+.16+rng.randf_range(-.09,.08),0,1))
			_crown(nv,nn,nc,nu,ni,end,crown_r,kind,a+j*1.4,[23,15,11][j],tint,d)
			if j==0:
				# Tie adjacent crowns together, avoiding exposed flat spots between lobes.
				_crown(nv,nn,nc,nu,ni,end.lerp(pivot,.55)-d*rad*.35+UP*rad*.52,crown_r*.75,kind,a+.67,10,tint,d)
			if kind==3 and j==0:
				_frond(nv,nn,nc,nu,ni,end+d*rad*.61,(d*.17-UP*.32),side*.16,d*.032,11,d,white,end+d*rad*.3,crown_r)
	_soften_normals(nv,nn,nc,H,R)
	var mesh=_wood_mesh(bv,bn,bc,bu,bi,_deci_bark_material(species))
	_commit_surface(mesh,nv,nn,nc,nu,ni,_deci_leaf_material(species),true)
	# sidewalk street trees get the small metal-edged cylindrical planter; wild/outdoor trees do not
	if with_planter:
		var pv=[];var pn=[];var pc=[];var pu=[];var pi=[]
		_add_tree_planter(pv,pn,pc,pu,pi,0.54*(H/6.4),13700+variant*53+int(H*10.0))
		_commit_surface(mesh,pv,pn,pc,pu,pi,_body_material(),true)
	return {"mesh":mesh,"height":mesh.get_aabb().end.y}

static func _tree_lod_material(path:String)->ShaderMaterial:
	if not _lod_materials.has(path):
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://shaders/deciduous_tree_lod.gdshader")
		mat.set_shader_parameter("lod_tex",load(path))
		var fir_lod:bool=(path==FIR_LOD_TEX)
		mat.set_shader_parameter("lod_fade_start",FIR_LOD_START if fir_lod else DECI_LOD_START)
		mat.set_shader_parameter("lod_fade_end",FIR_LOD_END if fir_lod else DECI_LOD_END)
		_lod_materials[path]=mat
	return _lod_materials[path]

static func _get_deci_lod_mesh(variant:int)->ArrayMesh:
	return _tree_lod_mesh(variant,false)

static func _tree_lod_mesh(variant:int,fir:bool)->ArrayMesh:
	var key=variant+8 if fir else variant
	if _tree_lod_cache.has(key):return _tree_lod_cache[key]
	var cols=3 if fir else 4
	var rows=2
	var col=variant%cols;var row=int(variant/cols)
	var u0=float(col)/float(cols);var u1=float(col+1)/float(cols)
	var v0=float(row)/float(rows);var v1=float(row+1)/float(rows)
	# Same orthographic frame used to render the LOD atlas (local tree units, 2:3 cell)
	const FH=9.6
	const FW=FH*512.0/768.0
	const Y0=-0.8
	const Y1=Y0+FH
	var v=[];var n=[];var u=[];var idx=[]
	# Single quad; the LOD shader turns it into a Y-billboard facing the camera. No crossed-plane
	# double overdraw or angular "wing" silhouette, and half the vertex/fragment cost.
	v.append(Vector3(-FW*0.5,Y0,0.0));n.append(Vector3(0,1,0));u.append(Vector2(u0,v1))
	v.append(Vector3(FW*0.5,Y0,0.0));n.append(Vector3(0,1,0));u.append(Vector2(u1,v1))
	v.append(Vector3(FW*0.5,Y1,0.0));n.append(Vector3(0,1,0));u.append(Vector2(u1,v0))
	v.append(Vector3(-FW*0.5,Y1,0.0));n.append(Vector3(0,1,0));u.append(Vector2(u0,v0))
	idx.append_array([0,1,2,0,2,3])
	var mesh=ArrayMesh.new()
	_commit_surface(mesh,v,n,[],u,idx,_tree_lod_material(FIR_LOD_TEX if fir else DECI_LOD_TEX),false)
	_tree_lod_cache[key]=mesh
	return mesh

static func deciduous(map:Node3D,pos:Vector3,target_height:float,variant:int=0,with_planter:bool=false)->MeshInstance3D:
	var var_i=posmod(variant,8)
	var entry=_get_deciduous(var_i,with_planter)
	var sc=maxf(target_height/float(entry.height),0.15)
	var yaw=fposmod(pos.x*1.73+pos.z*0.91,TAU)
	var mi=MeshInstance3D.new()
	mi.name="Deciduous3D"
	mi.mesh=entry.mesh
	mi.transform=Transform3D(Basis(UP,yaw)*Basis.from_scale(Vector3(sc,sc,sc)),pos)
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.layers=1
	_attach_tree_lod(map,mi,var_i,false)
	return mi

static func _add_tree_shadow_proxy(map:Node3D,mi:MeshInstance3D,variant:int,fir:bool)->void:
	var entry=_get_fir(variant) if fir else _get_deciduous(variant,false)
	var aabb:=(entry.mesh as Mesh).get_aabb()
	var proxy:=MeshInstance3D.new()
	proxy.name="FirShadowProxy" if fir else "DeciduousShadowProxy"
	var local_xf:Transform3D
	if fir:
		var cone:=CylinderMesh.new()
		cone.top_radius=.035;cone.bottom_radius=.5;cone.height=1.0;cone.radial_segments=8;cone.rings=1
		proxy.mesh=cone
		var w:=maxf(aabb.size.x,aabb.size.z)*0.78
		var hh:=aabb.size.y*0.80
		var cy:=aabb.position.y+aabb.size.y*0.48
		local_xf=Transform3D(Basis.from_scale(Vector3(w,hh,w)),Vector3((aabb.position.x+aabb.end.x)*.5,cy,(aabb.position.z+aabb.end.z)*.5))
	else:
		var sph:=SphereMesh.new()
		sph.radius=.5;sph.height=1.0;sph.radial_segments=10;sph.rings=5
		proxy.mesh=sph
		var w:=maxf(aabb.size.x,aabb.size.z)*0.80
		var hh:=aabb.size.y*0.56
		var cy:=aabb.position.y+aabb.size.y*0.68
		local_xf=Transform3D(Basis.from_scale(Vector3(w,hh,w)),Vector3((aabb.position.x+aabb.end.x)*.5,cy,(aabb.position.z+aabb.end.z)*.5))
	proxy.transform=mi.transform*local_xf
	proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	proxy.layers=1
	proxy.visibility_range_begin=FIR_SHADOW_START if fir else DECI_SHADOW_START
	proxy.visibility_range_begin_margin=0.0
	proxy.visibility_range_end=TREE_SHADOW_END
	proxy.visibility_range_end_margin=0.0
	proxy.extra_cull_margin=2.0
	map.add_child(proxy)

static func _attach_tree_lod(map:Node3D,mi:MeshInstance3D,variant:int,fir:bool)->void:
	var fade_start:=FIR_LOD_START if fir else DECI_LOD_START
	var fade_end:=FIR_LOD_END if fir else DECI_LOD_END
	# Overlapping ranges around the shader crossfade window: both meshes stay alive while the
	# complementary dither masks hand pixels from the 3D tree to the billboard LOD.
	mi.visibility_range_end=fade_end+4.0
	mi.visibility_range_end_margin=0.0
	mi.extra_cull_margin=1.5
	map.add_child(mi)
	_add_tree_shadow_proxy(map,mi,variant,fir)
	var lod=MeshInstance3D.new()
	lod.name="FirFarLOD" if fir else "DeciduousFarLOD"
	lod.mesh=_tree_lod_mesh(variant,fir)
	lod.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lod.layers=1
	lod.visibility_range_begin=maxf(fade_start-4.0,0.0)
	lod.visibility_range_begin_margin=0.0
	lod.visibility_range_end=460.0
	lod.visibility_range_end_margin=20.0
	lod.extra_cull_margin=2.0
	mi.add_child(lod)

# ---------------- shrubs / flower clumps ----------------
static func _flower_cell_from_col(flower:String)->int:
	if flower=="":return -1
	var s=flower.to_lower()
	if s.contains("66b") or s.contains("f07") or s.contains("e66") or s.contains("coral"):return 4
	if s.contains("f0b") or s.contains("f4c") or s.contains("gold") or s.contains("ffb"):return 6
	if s.contains("a38") or s.contains("lav"):return 5
	return 3

# Opaque folded leaves and petals share the sprig surface. Alpha zero in the
# vertex colour selects solid paint in planter_foliage, without extra draws.
static func _blade(v:Array,n:Array,c:Array,u:Array,idx:Array,start:Vector3,axis:Vector3,
		wing:Vector3,rise:float,ink:Color)->void:
	var b=v.size()
	var bloom=rise<0.0
	var lower=start+axis*0.34+UP*rise*0.38
	var ridge=start+axis*0.53+UP*rise
	var upper=start+axis*0.73+UP*rise*0.33
	var tilt=wing.normalized()*0.55
	var base_width=wing*(0.61 if bloom else 1.0)
	var tip_width=wing*(1.0 if bloom else 0.72)
	for p in [start,lower-base_width,upper-tip_width,start+axis,upper+tip_width,lower+base_width,ridge]:
		v.append(p)
		u.append(Vector2.ZERO)
	var left=(UP-tilt).normalized()
	var right=(UP+tilt).normalized()
	n.append_array([UP,left,left,UP,right,right,UP])
	var edge=ink.lerp(Color(1.0,0.89,0.50),0.14 if bloom else 0.047)
	for shade in [ink*0.32,ink*0.56,ink*0.76,edge,ink*0.92,ink*0.69,ink]:
		c.append(Color(shade,0.0))
	for j in 6:
		idx.append_array([b+6,b+j,b+(j+1)%6])

# Each species has its own inflorescence: rays, a cupped poppy, lavender
# whorls and open buttercups. The stems follow the centre of each flower.
static func _bloom(v:Array,n:Array,c:Array,u:Array,idx:Array,p:Vector3,d:Vector3,r:float,cell:int)->void:
	var ink:Color=[Color(.97,.92,.76),Color(.97,.078,.042),Color(.32,.17,.74),Color(.98,.49,.015)][cell-3]
	if cell==5:
		for j in 9:
			var ray=d.rotated(UP,j*2.4)
			var s=r*(.72-.044*j)
			var knot=p+UP*j*r*.32
			_blade(v,n,c,u,idx,knot,(ray+UP*.82)*s,ray.cross(UP)*s*.71,-s*.23,ink.lerp(Color(.89,.69,1.),j*.088))
		return
	var petals=8 if cell==3 else 5
	for k in petals:
		var ray=d.rotated(UP,k*TAU/petals)
		var lift=.19+.39*ray.dot(d)+(.46 if cell==4 else 0.)
		var width=.32 if cell==3 else (.79 if cell==4 else .55)
		_blade(v,n,c,u,idx,p,(ray+UP*lift)*r,ray.cross(UP)*r*width,-r*.17,ink)
	var heart=Color(.08,.02,.045,0) if cell==4 else Color(1.,.36,.012,0)
	_add_lathe(v,n,c,u,idx,[[.0,.31*r],[.24*r,.26*r],[.32*r,.0]],6,heart,p)

static func _garden_tips(v:Array,n:Array,c:Array,u:Array,idx:Array,origin:Vector3,
		radius:float,h:float,cell:int,phase:float,count:int=6)->void:
	for j in count:
		var a=phase+2.40*j
		var d=Vector3(cos(a),0,sin(a))
		var base=origin+d*radius*.39
		var tip=origin+d*radius*(.35+.67*j/count)+UP*h*(1.-.25*j/count+.11*sin(phase+3.5*j))
		var bend=base.lerp(tip,.52)-d*radius*.16
		_add_tube(v,n,c,u,idx,[base,bend,tip],[.018*h,.012*h,.006*h],3,Color(.048,.13,.034,0))
		for k in 4:
			var lateral=d.rotated(UP,k*2.4)
			var length=radius*(.76-.088*k)
			var bud=base.lerp(bend,.41+.33*k) if k<2 else bend.lerp(tip,.1+.28*(k-2))
			var axis=(lateral+UP*(.24*k+.07))*length
			_blade(v,n,c,u,idx,bud,axis,lateral.cross(UP)*length*.225,length*.21,
				Color(.017,.102,.058).lerp(Color(.19,.36,.037),.23*k))
		if cell>=3:
			_bloom(v,n,c,u,idx,tip,d,minf(.068,h*.142)*(.94+.15*cos(phase+j)),cell)

static func _get_shrub_mesh(variant:int,flower_cell:int)->ArrayMesh:
	var key="b%d_%d"%[variant,flower_cell]
	if _shrub_cache.has(key):return _shrub_cache[key]
	var v=[];var n=[];var c=[];var u=[];var idx=[]
	var mesh=ArrayMesh.new()
	var phase=variant*2.13
	# An offset leader and a broken skirt of smaller, lower lobes.
	for j in 7:
		var a=j*2.4+phase
		var d=Vector3(cos(a),0,sin(a))
		var center=d*(.08+.083*j)+UP*(.61-.052*j+.063*cos(a*3.))
		var r=.43-.024*j
		_crown(v,n,c,u,idx,center,Vector3(r,r*.89,r),variant%3,a,15,Color(.65,.84,.87),d)
	_commit_surface(mesh,v,n,c,u,idx,_deci_leaf_material("linden"),true)
	v=[];n=[];c=[];u=[];idx=[]
	for j in 12:
		var a=j*2.4+phase
		var d=Vector3(cos(a),0,sin(a))
		var base=d*.19-UP*.022
		var tip=d*(.17+.055*j)+UP*(.99-.04*j+.102*cos(a*3.))
		var knee=base.lerp(tip,.6)-d*.08
		_add_tube(v,n,c,u,idx,[base,knee,tip],[.023,.012,.003],4,Color(.062,.054,.014,0))
		for k in 6:
			var ray=d.rotated(UP,k*2.4)
			var s=.208-.014*k
			var bud=knee.lerp(tip,.17*k)
			_blade(v,n,c,u,idx,bud,(ray+UP*(.23*k-.3))*s,ray.cross(UP)*s*.34,.044,Color(.021,.093,.05).lerp(Color(.25,.43,.047),k*.165))
		if flower_cell>=3:
			_bloom(v,n,c,u,idx,tip,d,.052,flower_cell)
			if flower_cell!=5:
				for side in [-1.,1.]:
					var satellite=tip+d.cross(UP)*side*.066-UP*.04
					_add_tube(v,n,c,u,idx,[tip-UP*.004,satellite],[.003,.002],3,Color(.048,.13,.034,0))
					_bloom(v,n,c,u,idx,satellite,d,.032,flower_cell)
	_commit_surface(mesh,v,n,c,u,idx,_garden_material(),true)
	_shrub_cache[key]=mesh
	return mesh

static func wildflowers(cell:int,compact:bool=false)->ArrayMesh:
	var key="flower%d_%d"%[cell,int(compact)]
	if _shrub_cache.has(key):return _shrub_cache[key]
	var v=[];var n=[];var c=[];var u=[];var idx=[]
	_garden_tips(v,n,c,u,idx,Vector3.ZERO,.27,.51,cell,cell*1.33,3 if compact else 7)
	var mesh=ArrayMesh.new()
	_commit_surface(mesh,v,n,c,u,idx,_garden_material(),true)
	_shrub_cache[key]=mesh
	return mesh

static func shrub(map:Node3D,pos:Vector3,s:float=1.0,flower:="")->MeshInstance3D:
	var fc=_flower_cell_from_col(flower)
	var variant=posmod(int(absf(pos.x*7.0+pos.z*13.0)),3)
	var mesh=_get_shrub_mesh(variant,fc)
	var mi=MeshInstance3D.new()
	mi.name="Shrub3D"
	mi.mesh=mesh
	var yaw=fposmod(pos.x*1.1+pos.z*0.7,TAU)
	mi.transform=Transform3D(Basis(UP,yaw)*Basis.from_scale(Vector3(s,s,s)),pos)
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.layers=1
	mi.visibility_range_end=150.0
	mi.extra_cull_margin=0.8
	map.add_child(mi)
	return mi

static func flower_clump(map:Node3D,pos:Vector3,col:String="f0b64d",s:float=1.0)->MeshInstance3D:
	var fc=_flower_cell_from_col(col)
	if fc<0:fc=6
	var rng=RandomNumberGenerator.new();rng.seed=770+fc*13+int(absf(pos.x*3.0+pos.z*5.0))
	var mesh=wildflowers(fc)
	var mi=MeshInstance3D.new()
	mi.name="FlowerClump3D"
	mi.mesh=mesh
	mi.transform=Transform3D(Basis(UP,rng.randf()*TAU)*Basis.from_scale(Vector3(s,s,s)),pos)
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers=1
	mi.visibility_range_end=100.0
	map.add_child(mi)
	return mi

# ---------------- detailed planter ----------------
static func _color_from_hex(h:String)->Color:
	if h=="" or h.length()<6:return Color("8f6847")
	return Color(h.substr(0,6))

static func _build_planter_body(R:float,H:float,wood:Color,trim:Color,metal:Color)->ArrayMesh:
	var v=[];var n=[];var c=[];var u=[];var idx=[]
	# inner dark liner so slat gaps never see through
	_add_lathe(v,n,c,u,idx,[[0.06,R*0.93],[H-0.04,R*0.93]],18,Color(0.11,0.10,0.09),Vector3.ZERO,Basis.IDENTITY,0.0)
	# vertical slats around the pot
	var nsl=16
	var slat_w=2.0*R*sin(PI/float(nsl))*0.90
	for i in nsl:
		var ang=TAU*float(i)/float(nsl)
		var out=Vector3(cos(ang),0,sin(ang))
		var tan=Vector3(-sin(ang),0,cos(ang))
		var center=out*(R*0.955)+Vector3(0,H*0.5-0.01,0)
		var basis=Basis(tan,UP,out)
		var var_i=1.0+0.055*sin(float(i)*2.17+ang)
		var col=Color(clampf(wood.r*var_i,0,1),clampf(wood.g*var_i,0,1),clampf(wood.b*var_i,0,1),1.0)
		_add_box(v,n,c,u,idx,center,Vector3(slat_w,H-0.08,0.048),basis,col,0.0)
	# bottom plinth ring
	_add_lathe(v,n,c,u,idx,[[0.0,R+0.012],[0.075,R+0.018],[0.095,R+0.005]],18,Color(trim.r*0.62,trim.g*0.62,trim.b*0.62,1),Vector3.ZERO,Basis.IDENTITY,0.0)
	# top rim (moulded wooden lip)
	var rim_prof=[[H-0.12,R+0.010],[H-0.075,R+0.058],[H-0.015,R+0.070],[H+0.030,R+0.056],[H+0.045,R+0.030],[H+0.030,R+0.004],[H-0.12,R-0.004]]
	_add_lathe(v,n,c,u,idx,rim_prof,20,trim,Vector3.ZERO,Basis.IDENTITY,0.0)
	# two metal hoops with rivets
	for bi in 2:
		var hy=H*(0.27 if bi==0 else 0.74)
		var hr=R+0.040
		var prof=[[hy-0.036,hr-0.012],[hy-0.028,hr+0.006],[hy+0.028,hr+0.006],[hy+0.036,hr-0.012]]
		_add_lathe(v,n,c,u,idx,prof,20,metal,Vector3.ZERO,Basis.IDENTITY,1.0)
		for ri in 12:
			var ra=TAU*float(ri)/12.0+bi*0.20
			var out=Vector3(cos(ra),0,sin(ra))
			var pos=out*(hr+0.010)+Vector3(0,hy+0.055,0)
			var tan=Vector3(-sin(ra),0,cos(ra))
			_add_box(v,n,c,u,idx,pos,Vector3(0.022,0.032,0.022),Basis(tan,UP,out),metal,1.0)
	# soil mound inside
	var soil=Color(0.25,0.195,0.15,1.0)
	_add_lathe(v,n,c,u,idx,[[H-0.075,R-0.055],[H-0.040,R*0.66],[H-0.022,R*0.28],[H-0.018,0.04]],18,soil,Vector3.ZERO,Basis.IDENTITY,0.0)
	var mesh=ArrayMesh.new()
	_commit_surface(mesh,v,n,c,u,idx,_body_material(),true)
	return mesh

static func _build_planter_foliage(R:float,H:float,seed_:int)->ArrayMesh:
	var rng=RandomNumberGenerator.new();rng.seed=seed_
	var v=[];var n=[];var c=[];var u=[];var idx=[]
	var top=H-0.02
	# pick a flower palette (two flower cells)
	var palettes=[[3,4],[3,5],[4,6],[3,6]]
	var pal=palettes[absi(seed_)%palettes.size()]
	# leafy shrub sprigs
	for cl in 5:
		var a=float(cl)*TAU/5.0+rng.randf_range(-0.35,0.35)
		var rad=rng.randf_range(0.12,0.46)*R
		var base=Vector3(cos(a)*rad,top-0.02,sin(a)*rad)
		for k in 2:
			var yy=a+rng.randf_range(-0.7,0.7)
			var out=Vector3(cos(yy),0,sin(yy))
			var ay=(out*rng.randf_range(0.18,0.50)+UP).normalized()
			var ax=Vector3(-out.z,0,out.x).rotated(ay,rng.randf_range(-0.75,0.75)).normalized()
			var clen=rng.randf_range(0.62,0.98)*clampf(R/0.68,0.84,1.18)
			var cw=clen*rng.randf_range(0.76,0.94)
			var ao=rng.randf_range(0.75,1.0)
			var col=Color(ao*0.86,ao*0.98,ao*0.80,1.0)
			var nh=Vector3(base.x+out.x*0.25,top+clen*0.25,base.z+out.z*0.25)
			_add_card(v,n,c,u,idx,base,ax,ay,cw,clen,0,0,2,4,col,nh)
	# ferns
	for k in 3:
		var a=float(k)*TAU/3.0+0.7+rng.randf_range(-0.4,0.4)
		var out=Vector3(cos(a),0,sin(a))
		var base=out*rng.randf_range(0.25,0.55)*R+Vector3(0,top-0.02,0)
		var ay=(out*rng.randf_range(0.40,0.72)+UP).normalized()
		var ax=Vector3(-out.z,0,out.x).rotated(ay,rng.randf_range(-0.6,0.6)).normalized()
		var clen=rng.randf_range(0.45,0.64)*clampf(R/0.68,0.85,1.12)
		_add_card(v,n,c,u,idx,base,ax,ay,clen*0.78,clen,1,3,2,4,Color(0.82,0.95,0.80,1),Vector3(base.x,top+0.5,base.z))
	# grass fans around the rim
	for k in 6:
		var a=float(k)*TAU/6.0+0.25+rng.randf_range(-0.25,0.25)
		var out=Vector3(cos(a),0,sin(a))
		var base=out*(R*rng.randf_range(0.46,0.72))+Vector3(0,top-0.04,0)
		var ay=(out*rng.randf_range(0.50,0.88)+UP).normalized()
		var ax=Vector3(-out.z,0,out.x).rotated(ay,rng.randf_range(-0.55,0.55)).normalized()
		var clen=rng.randf_range(0.48,0.74)*clampf(R/0.68,0.85,1.12)
		_add_card(v,n,c,u,idx,base,ax,ay,clen*0.72,clen,1,0,2,4,Color(0.84,0.93,0.78,1),Vector3(base.x,top+0.4,base.z))
	# flower sprigs (two palette cells)
	for k in 7:
		var a=float(k)*TAU/7.0+rng.randf_range(-0.32,0.32)
		var out=Vector3(cos(a),0,sin(a))
		var base=out*(R*rng.randf_range(0.15,0.62))+Vector3(0,top-0.01,0)
		var ay=(out*rng.randf_range(0.12,0.40)+UP).normalized()
		var ax=Vector3(-out.z,0,out.x).rotated(ay,rng.randf_range(-0.7,0.7)).normalized()
		var clen=rng.randf_range(0.38,0.56)*clampf(R/0.68,0.88,1.10)
		var fc=int(pal[k%pal.size()])
		var col=Color(rng.randf_range(0.95,1.0),rng.randf_range(0.95,1.0),rng.randf_range(0.90,1.0),1)
		_add_card(v,n,c,u,idx,base,ax,ay,clen*0.78,clen,fc%2,fc/2,2,4,col,Vector3(base.x,top+0.6,base.z))
	# trailing ivy spilling over the rim
	for k in 3:
		var a=float(k)*TAU/3.0+0.9+rng.randf_range(-0.35,0.35)
		var out=Vector3(cos(a),0,sin(a))
		var base=out*(R*0.98)+Vector3(0,top+0.01,0)
		var ay=(out*rng.randf_range(0.42,0.62)+Vector3(0,-0.78,0)).normalized()
		var ax=Vector3(-out.z,0,out.x).rotated(ay,rng.randf_range(-0.6,0.6)).normalized()
		var clen=rng.randf_range(0.42,0.58)*clampf(R/0.68,0.85,1.1)
		_add_card(v,n,c,u,idx,base,ax,ay,clen*0.62,clen,0,1,2,4,Color(0.84,0.97,0.82,1),Vector3(base.x,top+0.3,base.z),true)
	_garden_tips(v,n,c,u,idx,UP*top,R*0.79,0.60,int(pal[0]),seed_*0.03)
	var mesh=ArrayMesh.new()
	_commit_surface(mesh,v,n,c,u,idx,_garden_material(),true)
	return mesh

static func planter(map:Node3D,pos:Vector3,yaw:float,w:float,col:String)->Node3D:
	var R=clampf(w*0.335,0.54,0.88)
	var H=0.66+clampf((w-1.6)*0.06,0.0,0.12)
	var wood=_color_from_hex(col)
	var teal=(col=="256462" or col.to_lower().begins_with("1") or col.to_lower().begins_with("2"))
	var trim=wood.lightened(0.16) if not teal else Color(0.20,0.46,0.47)
	var metal=Color(0.80,0.65,0.38) if teal else Color(0.70,0.55,0.34)
	var body=_build_planter_body(R,H,wood,trim,metal)
	var seed_=int(absf(pos.x*73.0+pos.z*131.0+yaw*17.0))%9973
	var foliage=_build_planter_foliage(R,H,seed_)
	var node=Node3D.new()
	node.name="Planter3D"
	node.position=pos
	node.rotation.y=yaw
	var mb=MeshInstance3D.new()
	mb.name="PlanterBody"
	mb.mesh=body
	mb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mb.layers=1
	mb.visibility_range_end=150.0
	node.add_child(mb)
	var mf=MeshInstance3D.new()
	mf.name="PlanterFoliage"
	mf.mesh=foliage
	mf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mf.layers=1
	mf.visibility_range_end=140.0
	mf.extra_cull_margin=0.5
	node.add_child(mf)
	map.add_child(node)
	return node
