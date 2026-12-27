extends RefCounted
## Semicircular rear wheel arch / wheel box for the chassis base component.
## Local vehicle coordinates: X right, Y up, Z rearward. Wheel center at
## (±1.41, 0.52, 4.56), tire radius 0.52, width 0.33.
const RI=.545
const RO=.735
const ARC_SEG=18
const BEVEL=.028
const CY=.52
const CZ=4.56

static func _add_tri(st:SurfaceTool,p0:Vector3,p1:Vector3,p2:Vector3,n0:Vector3,n1:Vector3,n2:Vector3):
	# Godot front faces use clockwise winding: make cross(p1-p0,p2-p0) oppose the normal.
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

static func _around(side:int,theta:float,r:float,x:float) -> Vector3:
	return Vector3(x,CY+sin(theta)*r,CZ+cos(theta)*r)

static func build(side:int) -> Dictionary:
	var x_in=side*1.105
	var x_out=side*1.645
	var stations=[
		{"x":x_in,"ro":RO-BEVEL,"ri":RI+BEVEL*.45},
		{"x":x_in+side*BEVEL,"ro":RO,"ri":RI},
		{"x":x_out-side*BEVEL,"ro":RO,"ri":RI},
		{"x":x_out,"ro":RO-BEVEL,"ri":RI+BEVEL*.45}
	]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Outer and inner curved surfaces of the semicircular arch.
	for si in stations.size()-1:
		var a:Dictionary=stations[si]
		var b:Dictionary=stations[si+1]
		for i in ARC_SEG:
			var t0=float(i)/float(ARC_SEG)*PI
			var t1=float(i+1)/float(ARC_SEG)*PI
			var n0=Vector3(0.,sin(t0),cos(t0))
			var n1=Vector3(0.,sin(t1),cos(t1))
			# outer skin
			var oa0=_around(side,t0,a.ro,a.x);var ob0=_around(side,t0,b.ro,b.x)
			var oa1=_around(side,t1,a.ro,a.x);var ob1=_around(side,t1,b.ro,b.x)
			_quad(st,oa0,ob0,oa1,ob1,n0,n0,n1,n1)
			# inner skin
			var ia0=_around(side,t0,a.ri,a.x);var ib0=_around(side,t0,b.ri,b.x)
			var ia1=_around(side,t1,a.ri,a.x);var ib1=_around(side,t1,b.ri,b.x)
			_quad(st,ia0,ib0,ia1,ib1,-n0,-n0,-n1,-n1)
		# bottom flat ends of the half-annulus at theta 0 and PI
		var down=Vector3(0.,-1.,0.)
		for theta in [0.,PI]:
			var in0=_around(side,theta,a.ri,a.x);var out0=_around(side,theta,a.ro,a.x)
			var in1=_around(side,theta,b.ri,b.x);var out1=_around(side,theta,b.ro,b.x)
			_quad(st,in0,out0,in1,out1,down,down,down,down)
	# Outer lip end cap (half-annulus band around top of tire, leaving the wheel visible).
	var out_st:Dictionary=stations[stations.size()-1]
	var nx_out=Vector3(side,0.,0.)
	for i in ARC_SEG:
		var t0=float(i)/float(ARC_SEG)*PI
		var t1=float(i+1)/float(ARC_SEG)*PI
		var o0=_around(side,t0,out_st.ro,x_out);var o1=_around(side,t1,out_st.ro,x_out)
		var i0=_around(side,t0,out_st.ri,x_out);var i1=_around(side,t1,out_st.ri,x_out)
		_quad(st,i0,o0,i1,o1,nx_out,nx_out,nx_out,nx_out)
	# Interior wheel box cap: solid semicircular face hiding the tire from inside.
	var in_st:Dictionary=stations[0]
	var nx_in=Vector3(-side,0.,0.)
	var center=Vector3(x_in,CY,CZ)
	for i in ARC_SEG:
		var t0=float(i)/float(ARC_SEG)*PI
		var t1=float(i+1)/float(ARC_SEG)*PI
		var p0=_around(side,t0,in_st.ro,x_in);var p1=_around(side,t1,in_st.ro,x_in)
		_add_tri(st,center,p0,p1,nx_in,nx_in,nx_in)
	var body=st.commit()
	# Interior trim arc around the wheel-box cap (slightly proud toward the cabin).
	var st2=SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim_x=side*(1.105-.014)
	var r0=in_st.ro-.115
	var r1=in_st.ro-.035
	for i in ARC_SEG:
		var t0=float(i)/float(ARC_SEG)*PI
		var t1=float(i+1)/float(ARC_SEG)*PI
		var a0=_around(side,t0,r0,trim_x);var a1=_around(side,t1,r0,trim_x)
		var b0=_around(side,t0,r1,trim_x);var b1=_around(side,t1,r1,trim_x)
		_quad(st2,a0,b0,a1,b1,nx_in,nx_in,nx_in,nx_in)
	var trim=st2.commit()
	return {"body":body,"trim":trim}
