extends RefCounted
## Rounded-corner window assembly matching the cab windows:
## dark alloy frame, chrome outer bezel, recessed transparent auto-glass.
const G=preload("res://scripts/Geo.gd")
const CHROME="e8ebec"

static func _add_tri(st:SurfaceTool,p0:Vector3,p1:Vector3,p2:Vector3,n0:Vector3,n1:Vector3,n2:Vector3):
	var cr=(p1-p0).cross(p2-p0)
	if cr.dot(n0+n1+n2)>0.:
		var tp=p1;p1=p2;p2=tp
		var tn=n1;n1=n2;n2=tn
	st.set_normal(n0.normalized());st.add_vertex(p0)
	st.set_normal(n1.normalized());st.add_vertex(p1)
	st.set_normal(n2.normalized());st.add_vertex(p2)

static func _quad(st:SurfaceTool,p00:Vector3,p10:Vector3,p01:Vector3,p11:Vector3,
		n00:Vector3,n10:Vector3,n01:Vector3,n11:Vector3):
	_add_tri(st,p00,p10,p01,n00,n10,n01)
	_add_tri(st,p10,p11,p01,n10,n11,n01)

static func _profile(hw:float,hh:float,rad:float,segs:int=5) -> Array:
	# Rounded rectangle outline in local XY. Returns [{p:Vector2,n:Vector2},...] CCW.
	var r=minf(rad,minf(hw,hh)-.001)
	var out=[]
	var corners=[
		[hw-r,-hh+r,-PI*.5],
		[hw-r,hh-r,0.],
		[-hw+r,hh-r,PI*.5],
		[-hw+r,-hh+r,PI]
	]
	for c in corners:
		var cx:float=c[0];var cy:float=c[1];var a0:float=c[2]
		for i in range(segs+1):
			var a=a0+(PI*.5)*(float(i)/float(segs))
			out.append({"p":Vector2(cx+cos(a)*r,cy+sin(a)*r),"n":Vector2(cos(a),sin(a))})
	return out

static func _ring_mesh(outer:Array,inner:Array,z_front:float,z_back:float) -> ArrayMesh:
	# Extruded rounded frame ring (front, back, outer wall, inner wall).
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=outer.size()
	var fz=Vector3(0.,0.,1.)
	var bz=Vector3(0.,0.,-1.)
	for i in n:
		var j=(i+1)%n
		var o0:Vector2=outer[i].p;var o1:Vector2=outer[j].p
		var i0:Vector2=inner[i].p;var i1:Vector2=inner[j].p
		var on0:Vector3=Vector3(outer[i].n.x,outer[i].n.y,0.)
		var on1:Vector3=Vector3(outer[j].n.x,outer[j].n.y,0.)
		var in0:Vector3=Vector3(inner[i].n.x,inner[i].n.y,0.)
		var in1:Vector3=Vector3(inner[j].n.x,inner[j].n.y,0.)
		# front ring face (+Z)
		_quad(st,Vector3(o0.x,o0.y,z_front),Vector3(o1.x,o1.y,z_front),
			Vector3(i0.x,i0.y,z_front),Vector3(i1.x,i1.y,z_front),fz,fz,fz,fz)
		# back ring face (-Z)
		_quad(st,Vector3(o0.x,o0.y,z_back),Vector3(o1.x,o1.y,z_back),
			Vector3(i0.x,i0.y,z_back),Vector3(i1.x,i1.y,z_back),bz,bz,bz,bz)
		# outer wall
		_quad(st,Vector3(o0.x,o0.y,z_back),Vector3(o1.x,o1.y,z_back),
			Vector3(o0.x,o0.y,z_front),Vector3(o1.x,o1.y,z_front),on0,on1,on0,on1)
		# inner wall
		_quad(st,Vector3(i0.x,i0.y,z_front),Vector3(i1.x,i1.y,z_front),
			Vector3(i0.x,i0.y,z_back),Vector3(i1.x,i1.y,z_back),-in0,-in1,-in0,-in1)
	return st.commit()

static func _plate_mesh(prof:Array,z_front:float,z_back:float) -> ArrayMesh:
	# Thin rounded glass plate with front/back faces and rim.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=prof.size()
	var fz=Vector3(0.,0.,1.)
	var bz=Vector3(0.,0.,-1.)
	for i in n:
		var j=(i+1)%n
		var p0:Vector2=prof[i].p;var p1:Vector2=prof[j].p
		var n0:Vector3=Vector3(prof[i].n.x,prof[i].n.y,0.)
		var n1:Vector3=Vector3(prof[j].n.x,prof[j].n.y,0.)
		# fan from center for front/back
		_add_tri(st,Vector3(0.,0.,z_front),Vector3(p0.x,p0.y,z_front),Vector3(p1.x,p1.y,z_front),fz,fz,fz)
		_add_tri(st,Vector3(0.,0.,z_back),Vector3(p0.x,p0.y,z_back),Vector3(p1.x,p1.y,z_back),bz,bz,bz)
		# rim
		_quad(st,Vector3(p0.x,p0.y,z_back),Vector3(p1.x,p1.y,z_back),
			Vector3(p0.x,p0.y,z_front),Vector3(p1.x,p1.y,z_front),n0,n1,n0,n1)
	return st.commit()

static func _bezel_mesh(prof:Array,band:float,z0:float,z1:float) -> ArrayMesh:
	# Chrome outer edging ring: slightly expanded outline around the frame.
	var outer=[]
	var inner=[]
	for row in prof:
		var n:Vector2=row.n
		outer.append({"p":row.p+n*band,"n":n})
		inner.append({"p":row.p+Vector2.ZERO,"n":n})
	return _ring_mesh(outer,inner,z1,z0)

static func build(w:float,h:float,thick:float,frame_color:String,glass_mat:Material) -> Node3D:
	var root=Node3D.new()
	root.name="WindowRounded"
	# Frame extends slightly past the hole so the wall cut edge is covered.
	var bar=minf(.052,minf(w,h)*.22)
	var outer_hw=w*.5+bar
	var outer_hh=h*.5+bar
	var r_out=clampf(minf(w,h)*.18,.055,.155)
	var inner_hw=maxf(w*.5-.024,.06)
	var inner_hh=maxf(h*.5-.024,.06)
	var r_in=maxf(r_out-bar*.72,.024)
	var outer=_profile(outer_hw,outer_hh,r_out,5)
	var inner=_profile(inner_hw,inner_hh,r_in,5)
	var z_front=thick*.5+.018
	var z_back=-thick*.5-.055
	var frame=MeshInstance3D.new()
	frame.name="WindowFrame"
	frame.mesh=_ring_mesh(outer,inner,z_front,z_back)
	frame.material_override=G.finish(frame_color,"alloy")
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(frame)
	# Chrome outer bezel on the front face and a thin inner lip around the glass.
	var bezel=MeshInstance3D.new()
	bezel.name="WindowChromeBezel"
	bezel.mesh=_bezel_mesh(outer,.017,z_front+.002,z_front+.008)
	bezel.material_override=G.finish(CHROME,"chrome")
	bezel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bezel)
	var lip_inner=_profile(inner_hw+.003,inner_hh+.003,r_in+.002,5)
	var lip_outer=_profile(inner_hw+.016,inner_hh+.016,r_in+.012,5)
	var lip=MeshInstance3D.new()
	lip.name="WindowChromeLip"
	lip.mesh=_ring_mesh(lip_outer,lip_inner,z_front+.001,z_front+.006)
	lip.material_override=G.finish(CHROME,"chrome")
	lip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lip)
	# Recessed glass matching the cab auto-glass material.
	var glass=MeshInstance3D.new()
	glass.name="WindowGlass"
	var gp=_profile(inner_hw+.001,inner_hh+.001,r_in+.001,5)
	var gz=z_front-.054
	glass.mesh=_plate_mesh(gp,gz+.004,gz-.004)
	glass.material_override=glass_mat
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)
	return root

# ---------------------------------------------------------------------------
# Elliptical / circular variant (same frame, chrome trim and auto-glass)
# ---------------------------------------------------------------------------
static func _ellipse_profile(rx:float,ry:float,segs:int=48) -> Array:
	var out=[]
	for i in segs:
		var a=TAU*float(i)/float(segs)
		var ct=cos(a);var sn=sin(a)
		var n=Vector2(ct/maxf(rx,.001),sn/maxf(ry,.001)).normalized()
		out.append({"p":Vector2(ct*rx,sn*ry),"n":n})
	return out

static func _expand_profile(prof:Array,off:float) -> Array:
	var out=[]
	for row in prof:
		out.append({"p":row.p+row.n*off,"n":row.n})
	return out

static func build_ellipse(w:float,h:float,thick:float,frame_color:String,glass_mat:Material) -> Node3D:
	var root=Node3D.new()
	root.name="WindowRounded"
	var bar=minf(.052,minf(w,h)*.22)
	var outer_hw=w*.5+bar
	var outer_hh=h*.5+bar
	var inner_hw=maxf(w*.5-.024,.05)
	var inner_hh=maxf(h*.5-.024,.05)
	var outer=_ellipse_profile(outer_hw,outer_hh,48)
	var inner=_ellipse_profile(inner_hw,inner_hh,48)
	var z_front=thick*.5+.018
	var z_back=-thick*.5-.055
	var frame=MeshInstance3D.new()
	frame.name="WindowFrame"
	frame.mesh=_ring_mesh(outer,inner,z_front,z_back)
	frame.material_override=G.finish(frame_color,"alloy")
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(frame)
	var bezel=MeshInstance3D.new()
	bezel.name="WindowChromeBezel"
	bezel.mesh=_bezel_mesh(outer,.017,z_front+.002,z_front+.008)
	bezel.material_override=G.finish(CHROME,"chrome")
	bezel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bezel)
	var lip_inner=_ellipse_profile(inner_hw+.003,inner_hh+.003,48)
	var lip_outer=_ellipse_profile(inner_hw+.016,inner_hh+.016,48)
	var lip=MeshInstance3D.new()
	lip.name="WindowChromeLip"
	lip.mesh=_ring_mesh(lip_outer,lip_inner,z_front+.001,z_front+.006)
	lip.material_override=G.finish(CHROME,"chrome")
	lip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lip)
	var glass=MeshInstance3D.new()
	glass.name="WindowGlass"
	var gp=_ellipse_profile(inner_hw+.001,inner_hh+.001,48)
	var gz=z_front-.054
	glass.mesh=_plate_mesh(gp,gz+.004,gz-.004)
	glass.material_override=glass_mat
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)
	return root

# ---------------------------------------------------------------------------
# Wall plug for circular/elliptical windows: fills the rectangular wall cut
# around the elliptical opening, optionally split at the two-tone belt line.
# ---------------------------------------------------------------------------
static func _tri_oriented(p0:Vector3,p1:Vector3,p2:Vector3,n0:Vector3,n1:Vector3,n2:Vector3) -> Dictionary:
	var cr=(p1-p0).cross(p2-p0)
	if cr.dot(n0+n1+n2)>0.:
		return {"p":[p0,p2,p1],"n":[n0,n2,n1]}
	return {"p":[p0,p1,p2],"n":[n0,n1,n2]}

static func _collect_quad(tris:Array,p00:Vector3,p10:Vector3,p01:Vector3,p11:Vector3,
		n00:Vector3,n10:Vector3,n01:Vector3,n11:Vector3):
	tris.append(_tri_oriented(p00,p10,p01,n00,n10,n01))
	tris.append(_tri_oriented(p10,p11,p01,n10,n11,n01))

static func _plug_tris(size:Vector3,rx:float,ry:float,segs:int=48) -> Array:
	var hw=size.x*.5;var hh=size.y*.5
	var zf=size.z*.5;var zb=-zf
	var outer=[];var inner=[];var onorm=[];var inorm=[]
	for k in segs:
		var th=TAU*float(k)/float(segs)
		var ct=cos(th);var sn=sin(th)
		inner.append(Vector2(ct*rx,sn*ry))
		var dir=Vector2(ct*rx,sn*ry)
		if dir.length()<.00001:dir=Vector2(1.,0.)
		dir=dir.normalized()
		var t=INF
		if absf(dir.x)>.00001:
			var tx=((hw)/dir.x) if dir.x>0. else ((-hw)/dir.x)
			if tx>0.:t=minf(t,tx)
		if absf(dir.y)>.00001:
			var ty=((hh)/dir.y) if dir.y>0. else ((-hh)/dir.y)
			if ty>0.:t=minf(t,ty)
		if t==INF:t=0.
		var op=Vector2(clampf(dir.x*t,-hw,hw),clampf(dir.y*t,-hh,hh))
		outer.append(op)
		var on=Vector2.ZERO
		if absf(absf(op.x)-hw)<.001:on.x=signf(op.x)
		if absf(absf(op.y)-hh)<.001:on.y=signf(op.y)
		if on.length()<.5:on=Vector2(op.x,op.y).normalized()
		onorm.append(on.normalized())
		inorm.append(-Vector2(ct/maxf(rx,.001),sn/maxf(ry,.001)).normalized())
	var tris=[]
	var fz=Vector3(0.,0.,1.);var bz=Vector3(0.,0.,-1.)
	for k in segs:
		var j=(k+1)%segs
		var o0:Vector2=outer[k];var o1:Vector2=outer[j]
		var i0:Vector2=inner[k];var i1:Vector2=inner[j]
		var on0=Vector3(onorm[k].x,onorm[k].y,0.);var on1=Vector3(onorm[j].x,onorm[j].y,0.)
		var in0=Vector3(inorm[k].x,inorm[k].y,0.);var in1=Vector3(inorm[j].x,inorm[j].y,0.)
		_collect_quad(tris,Vector3(o0.x,o0.y,zf),Vector3(o1.x,o1.y,zf),Vector3(i0.x,i0.y,zf),Vector3(i1.x,i1.y,zf),fz,fz,fz,fz)
		_collect_quad(tris,Vector3(o0.x,o0.y,zb),Vector3(o1.x,o1.y,zb),Vector3(i0.x,i0.y,zb),Vector3(i1.x,i1.y,zb),bz,bz,bz,bz)
		_collect_quad(tris,Vector3(o0.x,o0.y,zb),Vector3(o1.x,o1.y,zb),Vector3(o0.x,o0.y,zf),Vector3(o1.x,o1.y,zf),on0,on1,on0,on1)
		_collect_quad(tris,Vector3(i0.x,i0.y,zf),Vector3(i1.x,i1.y,zf),Vector3(i0.x,i0.y,zb),Vector3(i1.x,i1.y,zb),in0,in1,in0,in1)
	return tris

static func _clip_tri(t:Dictionary,split:float,keep_below:bool) -> Array:
	var pts=t.p;var nrm=t.n
	var out_p=[];var out_n=[]
	for i in 3:
		var a_p:Vector3=pts[i];var b_p:Vector3=pts[(i+1)%3]
		var a_n:Vector3=nrm[i];var b_n:Vector3=nrm[(i+1)%3]
		var ai=(a_p.y<=split+.00001) if keep_below else (a_p.y>=split-.00001)
		var bi=(b_p.y<=split+.00001) if keep_below else (b_p.y>=split-.00001)
		if ai:
			out_p.append(a_p);out_n.append(a_n)
		if ai!=bi:
			var den=b_p.y-a_p.y
			var tt=0. if absf(den)<.000001 else clampf((split-a_p.y)/den,0.,1.)
			out_p.append(a_p.lerp(b_p,tt));out_n.append(a_n.lerp(b_n,tt))
	var tris=[]
	if out_p.size()<3:return tris
	for i in range(1,out_p.size()-1):
		var p0:Vector3=out_p[0];var p1:Vector3=out_p[i];var p2:Vector3=out_p[i+1]
		var cr=(p1-p0).cross(p2-p0)
		if cr.length()<.00000001:continue
		var n0:Vector3=out_n[0];var n1:Vector3=out_n[i];var n2:Vector3=out_n[i+1]
		if cr.dot(n0+n1+n2)>0.:
			var tp=p1;p1=p2;p2=tp
			var tn=n1;n1=n2;n2=tn
		tris.append({"p":[p0,p1,p2],"n":[n0,n1,n2]})
	return tris

static func _mesh_from_tris(tris:Array) -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		for i in 3:
			st.set_normal(t.n[i].normalized())
			st.add_vertex(t.p[i])
	return st.commit()

static func wall_plug_meshes(size:Vector3,rx:float,ry:float,y_split:float) -> Dictionary:
	var tris=_plug_tris(size,rx,ry,48)
	var hh=size.y*.5
	var has_split=y_split>-hh+.0005 and y_split<hh-.0005
	var low=[];var high=[]
	if !has_split:
		if y_split<=-hh+.0005:high=tris
		else:low=tris
	else:
		for t in tris:
			low.append_array(_clip_tri(t,y_split,true))
			high.append_array(_clip_tri(t,y_split,false))
	return {
		"low":_mesh_from_tris(low) if low.size()>0 else null,
		"high":_mesh_from_tris(high) if high.size()>0 else null
	}
