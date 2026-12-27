extends RefCounted
## Rounded-top door frame matching the hinged door leaf silhouette, with a
## thin chrome/nickel edge wrap around the outer perimeter.
const G=preload("res://scripts/Geo.gd")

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

static func _profile(hw:float,hh:float,rad:float,segs:int=6) -> Array:
	# Rounded top corners, square bottom corners; CCW outline with normals.
	var r=clampf(rad,.005,minf(hw,hh)-.001)
	var out=[]
	out.append({"p":Vector2(hw,-hh),"n":Vector2(1.,-1.).normalized()})
	var cr=Vector2(hw-r,hh-r)
	for i in range(segs+1):
		var a=PI*.5*float(i)/float(segs)
		out.append({"p":Vector2(cr.x+cos(a)*r,cr.y+sin(a)*r),"n":Vector2(cos(a),sin(a))})
	var cl=Vector2(-hw+r,hh-r)
	for i in range(segs+1):
		var a2=PI*.5+PI*.5*float(i)/float(segs)
		out.append({"p":Vector2(cl.x+cos(a2)*r,cl.y+sin(a2)*r),"n":Vector2(cos(a2),sin(a2))})
	out.append({"p":Vector2(-hw,-hh),"n":Vector2(-1.,-1.).normalized()})
	return out

static func _ring_mesh(outer:Array,inner:Array,z_front:float,z_back:float) -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=outer.size()
	var fz=Vector3(0.,0.,1.)
	var bz=Vector3(0.,0.,-1.)
	for i in n:
		var j=(i+1)%n
		var o0:Vector2=outer[i].p;var o1:Vector2=outer[j].p
		var i0:Vector2=inner[i].p;var i1:Vector2=inner[j].p
		var on0=Vector3(outer[i].n.x,outer[i].n.y,0.)
		var on1=Vector3(outer[j].n.x,outer[j].n.y,0.)
		var in0=Vector3(inner[i].n.x,inner[i].n.y,0.)
		var in1=Vector3(inner[j].n.x,inner[j].n.y,0.)
		_quad(st,Vector3(o0.x,o0.y,z_front),Vector3(o1.x,o1.y,z_front),
			Vector3(i0.x,i0.y,z_front),Vector3(i1.x,i1.y,z_front),fz,fz,fz,fz)
		_quad(st,Vector3(o0.x,o0.y,z_back),Vector3(o1.x,o1.y,z_back),
			Vector3(i0.x,i0.y,z_back),Vector3(i1.x,i1.y,z_back),bz,bz,bz,bz)
		_quad(st,Vector3(o0.x,o0.y,z_back),Vector3(o1.x,o1.y,z_back),
			Vector3(o0.x,o0.y,z_front),Vector3(o1.x,o1.y,z_front),on0,on1,on0,on1)
		_quad(st,Vector3(i0.x,i0.y,z_front),Vector3(i1.x,i1.y,z_front),
			Vector3(i0.x,i0.y,z_back),Vector3(i1.x,i1.y,z_back),-in0,-in1,-in0,-in1)
	return st.commit()

static func _expand(prof:Array,band:float) -> Array:
	var out=[]
	for row in prof:
		out.append({"p":row.p+row.n*band,"n":row.n})
	return out

static func build(w:float,h:float,thick:float,frame_color:String,trim_color:String) -> Node3D:
	var root=Node3D.new()
	root.name="DoorFrameRounded"
	var bar=.065
	var ext=bar*.92
	var wi=w*.5-.004
	var hi=h*.5-.004
	var r_in=clampf(minf(w,h)*.045,.032,.05)
	var wo=wi+ext
	var ho=hi+ext
	var r_out=r_in+ext
	var outer=_profile(wo,ho,r_out,6)
	var inner=_profile(wi,hi,r_in,6)
	var z_front=thick*.5+.018
	var z_back=-thick*.5-.034
	# Main dark alloy frame.
	var frame=MeshInstance3D.new()
	frame.name="DoorFrameBody"
	frame.mesh=_ring_mesh(outer,inner,z_front,z_back)
	frame.material_override=G.finish(frame_color,"alloy")
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(frame)
	# Thin metal edge wrap: proud front lip + outer side band hugging the frame.
	var band=.013
	var wrapped=_expand(outer,band)
	var trim=MeshInstance3D.new()
	trim.name="DoorFrameMetalTrim"
	trim.mesh=_ring_mesh(wrapped,outer,z_front+.006,z_front-.042)
	trim.material_override=G.finish(trim_color,"chrome")
	trim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trim)
	# Fine inner metal lip on the front face around the door opening.
	var lip_in=_profile(wi+.002,hi+.002,r_in+.002,6)
	var lip_out=_profile(wi+.011,hi+.011,r_in+.010,6)
	var lip=MeshInstance3D.new()
	lip.name="DoorFrameInnerLip"
	lip.mesh=_ring_mesh(lip_out,lip_in,z_front+.002,z_front+.007)
	lip.material_override=G.finish(trim_color,"chrome")
	lip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lip)
	return root
