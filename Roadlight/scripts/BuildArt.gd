extends Node3D
## Procedural shell/extension renderer. Builds adaptive panels with real
## openings, shared palette, continuous trim and real collision bodies.
const G=preload("res://scripts/Geo.gd")
const DB=preload("res://scripts/Installables.gd")
const Mount=preload("res://scripts/Mount.gd")
const RoundedWindow=preload("res://scripts/RoundedWindow.gd")
const RoundedDoorFrame=preload("res://scripts/RoundedDoorFrame.gd")

var bld
var style={}
var bodies=[]
var probe:ReflectionProbe
var probe_timer:=2.
var probe_flip:=false
var doors=[]
const CHROME="e8ebec"
const KIT="res://assets/models/vehicle/"

func _ready():
	pass

func _kit(parent:Node3D,file:String,pos:Vector3,rot_y:=0.,scale_x:=1.) -> Node3D:
	# Optional detail model from the vehicle kit. Missing files are skipped.
	var path=KIT+file+".glb"
	if !ResourceLoader.exists(path):return null
	var packed=load(path)
	if !(packed is PackedScene):return null
	var inst:Node3D=packed.instantiate()
	parent.add_child(inst)
	inst.position=pos
	inst.rotation.y=rot_y
	inst.scale=Vector3(scale_x,1.,1.)
	return inst

func generate(owner_build): # called by RVBuild.rebuild()
	bld=owner_build
	style=bld.style()
	probe=null
	for c in get_children():c.queue_free()
	bodies.clear()
	doors.clear()
	if bld.has_main():_build_cabin()
	_build_structures()
	_build_extensions()

func set_door_open(uid:String, open:bool) -> bool:
	# Retarget an already built hinged door; its spring animation keeps running.
	for d in doors:
		if str(d.uid)==uid:
			d.target=-1.42 if open else 0.
			return true
	return false

func _step_doors(dt:float):
	if doors.is_empty():return
	var step_dt=clampf(dt,0.,.05)
	for d in doors:
		var pivot:Node3D=d.pivot
		if !is_instance_valid(pivot):continue
		var target=float(d.target)
		var angle=float(d.angle)
		var vel=float(d.vel)
		if absf(angle-target)>.0006 or absf(vel)>.003:
			var opening=target<angle
			# Opening is lightly under-damped so the leaf swings past and settles;
			# closing is more damped and gives a small cushion rebound at the frame.
			var zeta=0.68 if opening else 0.88
			var k=float(d.get("stiffness",84.))
			var c=2.0*zeta*sqrt(k)
			var steps=clampi(ceili(step_dt/.012),1,5)
			var h=step_dt/float(maxi(steps,1))
			for i in steps:
				var acc=(target-angle)*k - vel*c
				vel+=acc*h
				angle+=vel*h
				if target<angle:
					if angle<-1.56:
						angle=-1.56
						if vel<0.:vel=-vel*.22
				else:
					if angle>0.0:
						angle=0.0
						if vel>0.:vel=-vel*.14
			if absf(angle-target)<.0007 and absf(vel)<.015:
				angle=target;vel=0.
			d.angle=angle;d.vel=vel
			pivot.rotation.y=angle
			var e:Dictionary=d.get("e",{})
			if !e.is_empty():
				e["_door_angle"]=angle
				e["_door_vel"]=vel
		else:
			d.angle=target;d.vel=0.
			if absf(pivot.rotation.y-target)>.0001:pivot.rotation.y=target

func animate(dt):
	_step_doors(dt)
	# A parked probe only refreshes when it is moved, so nudge it now and then
	# to pick up new furniture, lamps and doors.
	if probe==null or !is_instance_valid(probe):return
	probe_timer-=dt
	if probe_timer>0.:return
	probe_timer=2.
	probe_flip=!probe_flip
	probe.position.y+=.001 if probe_flip else -.001

# ---------------------------------------------------------------------------
# Low level helpers
# ---------------------------------------------------------------------------
func _add_panel(parent:Node3D,pos:Vector3,size:Vector3,color:String,mode:String,radius:=.015,collision:=true,meta={}):
	var node=G.part(parent,pos,size,color,mode,radius)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if meta.has("face"):
		node.set_meta("cut_face",str(meta.face))
		if meta.has("host"):node.set_meta("cut_host",str(meta.host))
	if collision:
		var body=StaticBody3D.new()
		parent.add_child(body)
		body.position=pos
		body.collision_layer=2
		body.collision_mask=0
		for key in meta:body.set_meta(key,meta[key])
		var shape=CollisionShape3D.new()
		var box=BoxShape3D.new()
		box.size=size
		shape.shape=box
		body.add_child(shape)
		bodies.append(body)
	return node

func _add_body(parent:Node3D,pos:Vector3,size:Vector3,meta={}):
	var body=StaticBody3D.new()
	parent.add_child(body)
	body.position=pos
	body.collision_layer=2
	body.collision_mask=0
	for key in meta:body.set_meta(key,meta[key])
	var shape=CollisionShape3D.new()
	var box=BoxShape3D.new()
	box.size=size
	shape.shape=box
	body.add_child(shape)
	bodies.append(body)
	return body

var _auto_glass_mat:ShaderMaterial
func _glass_mat(_color:String):
	if !_auto_glass_mat:
		_auto_glass_mat=ShaderMaterial.new()
		_auto_glass_mat.shader=preload("res://shaders/auto_glass.gdshader")
	return _auto_glass_mat

func _trim_strip(parent:Node3D,pos:Vector3,size:Vector3,color:String):
	return G.part(parent,pos,size,color,"enamel",.01)

func _cut(full:Rect2,holes:Array) -> Array:
	var hs=[]
	for h in holes:hs.append(h)
	return Mount.subtract(full,hs)

# Two-tone seam: turquoise below, body colour above, chrome moulding on it.
func _belt_y(b:AABB) -> float:
	return clampf(1.3585,b.position.y+.30,b.end.y-.30)

func _split_belt(rc:Rect2,belt:float) -> Array:
	if rc.position.y<belt-.001 and rc.end.y>belt+.001:
		return [Rect2(rc.position.x,rc.position.y,rc.size.x,belt-rc.position.y),Rect2(rc.position.x,belt,rc.size.x,rc.end.y-belt)]
	return [rc]

func _wall_belt(parent:Node3D,center:Vector3,size:Vector3,axis:String,signum:int):
	var y=_belt_y(bld.main_box())
	if axis=="x":
		var x=center.x+signum*(size.x*.5+.005)
		G.part(parent,Vector3(x,y,center.z),Vector3(.014,.034,size.z),CHROME,"chrome",.006)
	else:
		var z=center.z+signum*(size.z*.5+.005)
		G.part(parent,Vector3(center.x,y,z),Vector3(size.x,.034,.014),CHROME,"chrome",.006)

# ---------------------------------------------------------------------------
# Main cabin shell (panels cut by openings/portals, with frame & trim)
# ---------------------------------------------------------------------------
func _build_cabin():
	var b=bld.main_box()
	var c=b.get_center()
	var h=b.size*.5
	var body=style.get("body","f3ead6")
	var trim=style.get("trim","33817d")
	var accent=style.get("accent","ffb64f")
	var floor_col=style.get("floor","b78052")
	var frame_col=style.get("frame","274450")
	var root=G.group(self)

	# Floor slab (not cut by openings)
	_add_panel(root,Vector3(c.x,b.position.y+bld.FLOOR_T*.5,c.z),Vector3(b.size.x,bld.FLOOR_T,b.size.z),floor_col,"planks",.012,true,{"host":"cabin","face":"y-"})
	# Interior floor trim strips for visual continuity
	for s in [-1,1]:
		_trim_strip(root,Vector3(c.x+s*(h.x-.07),b.position.y+bld.FLOOR_T+.006,c.z),Vector3(.02,.008,b.size.z-.12),accent)
	# Box-projected probe for the cabin interior, so the floor and everything
	# else in here reflect the room and its windows instead of the open sky.
	# The box stops inside the walls, so the exterior keeps the sky reflection.
	var ib=bld.inner_box()
	var lo=Vector3(ib.position.x-.03,ib.position.y-.03,b.position.z-.07)
	var hi=Vector3(ib.end.x+.03,ib.end.y+.03,ib.end.z+.03)
	probe=ReflectionProbe.new()
	probe.name="CabinProbe"
	root.add_child(probe)
	probe.position=(lo+hi)*.5
	probe.size=hi-lo
	probe.box_projection=true
	probe.blend_distance=0.
	probe.max_distance=7.5
	probe.update_mode=ReflectionProbe.UPDATE_ONCE
	probe.enable_shadows=true
	probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask=1
	probe.intensity=1.25

	# Roof: holes from openings on face y+
	var roof_full=Rect2(-h.x,-h.z,b.size.x,b.size.z)
	var roof_holes=[]
	for row in bld.host_openings("cabin","y+"):
		var r=row.rect
		var info=bld.face_info("cabin","y+")
		var p=info.origin+info.u_axis*r.position.x+info.v_axis*r.position.y
		# rect center
		var pc=info.origin+info.u_axis*r.get_center().x+info.v_axis*r.get_center().y
		roof_holes.append(Rect2(pc.x-c.x-r.size.x*.5,pc.z-c.z-r.size.y*.5,r.size.x,r.size.y))
	for rc in _cut(roof_full,roof_holes):
		var center=Vector3(c.x+rc.get_center().x,b.end.y-bld.ROOF_T*.5,c.z+rc.get_center().y)
		_add_panel(root,center,Vector3(rc.size.x,bld.ROOF_T,rc.size.y),body,"enamel",.012,true,{"host":"cabin","face":"y+"})
	# Side walls x+ / x- and the rear wall are sandwiched between the
	# full-width floor and roof slabs; the rear wall is full width and the
	# side walls stop at its inner face, so no two outer faces are coplanar.
	var wall_h=b.size.y-bld.FLOOR_T-bld.ROOF_T
	var wall_cy=b.position.y+bld.FLOOR_T+wall_h*.5
	var seam=_belt_y(b)-wall_cy
	for sx in [-1,1]:
		var face="x+" if sx>0 else "x-"
		var full=Rect2(-h.z,-wall_h*.5,b.size.z-bld.WALL,wall_h)
		var holes=[]
		for row in bld.host_openings("cabin",face):
			var r=row.rect
			var info=bld.face_info("cabin",face)
			var pc=info.origin+info.u_axis*r.get_center().x+info.v_axis*r.get_center().y
			holes.append(Rect2(pc.z-c.z-r.size.x*.5,pc.y-wall_cy-r.size.y*.5,r.size.x,r.size.y))
		for rc in _cut(full,holes):
			if rc.size.x<.012 or rc.size.y<.012:continue
			for part in _split_belt(rc,seam):
				if part.size.x<.012 or part.size.y<.012:continue
				var center=Vector3(c.x+sx*(h.x-bld.WALL*.5),wall_cy+part.get_center().y,c.z+part.get_center().x)
				var size=Vector3(bld.WALL,part.size.y,part.size.x)
				var lower=part.end.y<=seam+.0005
				_add_panel(root,center,size,trim if lower else body,"enamel",.012,true,{"host":"cabin","face":face})
				if lower and absf(part.end.y-seam)<.001:
					_wall_belt(root,center,size,"x",sx)
	# Rear wall only: the front (z-) is automatically open into the cab.
	for sz in [1]:
		var face="z+"
		var full=Rect2(-h.x,-wall_h*.5,b.size.x,wall_h)
		var holes=[]
		for row in bld.host_openings("cabin",face):
			var r=row.rect
			var info=bld.face_info("cabin",face)
			var pc=info.origin+info.u_axis*r.get_center().x+info.v_axis*r.get_center().y
			holes.append(Rect2(pc.x-c.x-r.size.x*.5,pc.y-wall_cy-r.size.y*.5,r.size.x,r.size.y))
		for rc in _cut(full,holes):
			if rc.size.x<.012 or rc.size.y<.012:continue
			for part in _split_belt(rc,seam):
				if part.size.x<.012 or part.size.y<.012:continue
				var center=Vector3(c.x+part.get_center().x,wall_cy+part.get_center().y,c.z+sz*(h.z-bld.WALL*.5))
				var size=Vector3(part.size.x,part.size.y,bld.WALL)
				var lower=part.end.y<=seam+.0005
				_add_panel(root,center,size,trim if lower else body,"enamel",.012,true,{"host":"cabin","face":face})
				if lower and absf(part.end.y-seam)<.001:
					_wall_belt(root,center,size,"z",sz)
	# Chrome edge trim over the slab seams: roof edge, rear corners, rocker.
	var seam_y=b.end.y-bld.ROOF_T
	var sill_y=b.position.y+bld.FLOOR_T
	for sx in [-1,1]:
		G.part(root,Vector3(sx*(h.x+.005),seam_y,c.z),Vector3(.014,.026,b.size.z),CHROME,"chrome",.006)
		G.part(root,Vector3(sx*(h.x+.005),sill_y,c.z),Vector3(.014,.05,b.size.z),CHROME,"chrome",.006)
		G.part(root,Vector3(sx*(h.x-.012),wall_cy,b.end.z-.012),Vector3(.04,wall_h,.04),CHROME,"chrome",.008)
		G.part(root,Vector3(sx*(h.x+.005),_belt_y(b),b.end.z-bld.WALL*.5),Vector3(.014,.034,bld.WALL),CHROME,"chrome",.006)
	G.part(root,Vector3(c.x,seam_y,b.end.z+.005),Vector3(b.size.x-.064,.026,.014),CHROME,"chrome",.006)
	G.part(root,Vector3(c.x,sill_y,b.end.z+.005),Vector3(b.size.x-.064,.05,.014),CHROME,"chrome",.006)
	# Detail kit: roof-edge marker lamps, tail fins with jet-pod lamps, bumper.
	for sx in [-1,1]:
		for i in 4:
			_kit(root,"marker_light",Vector3(sx*h.x,b.end.y-.028,lerpf(b.position.z+.55,b.end.z-.55,float(i)/3.)),PI*.5*sx)
		_kit(root,"tail_fin",Vector3(sx*(h.x-.085),b.position.y+.35,b.end.z))
	for x in [-.6,0.,.6]:
		_kit(root,"marker_light",Vector3(x,b.end.y-.028,b.end.z))
	_kit(root,"rear_bumper",Vector3(0.,b.position.y-.016,b.end.z),0.,b.size.x/3.0)
	# Smooth exterior transition collar from the fixed cab rear profile to this
	# cabin template's outer rectangle. It closes the seam for every size.
	_build_front_collar(root,b)
	_build_interior_seam(root,b)
	# interior floor edge / threshold trim along front & rear
	_trim_strip(root,Vector3(c.x,b.position.y+bld.FLOOR_T+.006,b.position.z+bld.WALL+.06),Vector3(b.size.x-.2,.008,.04),trim)
	_trim_strip(root,Vector3(c.x,b.position.y+bld.FLOOR_T+.006,b.end.z-bld.WALL-.06),Vector3(b.size.x-.2,.008,.04),trim)
	# ceiling inner color panel (thin, cut by roof holes too)
	for rc in _cut(Rect2(-h.x+bld.WALL,-h.z+bld.WALL,b.size.x-bld.WALL*2,b.size.z-bld.WALL*2),roof_holes):
		if rc.size.x<.02 or rc.size.y<.02:continue
		var ceil_inner=G.box(root,Vector3(c.x+rc.get_center().x,b.end.y-bld.ROOF_T-.012,c.z+rc.get_center().y),Vector3(rc.size.x,.016,rc.size.y),style.get("inner","f1e6cf"))
		ceil_inner.set_meta("cut_host","cabin")
		ceil_inner.set_meta("cut_face","y+")

func _build_interior_seam(root:Node3D,b:AABB):
	# Interior portal frame bridging cab and cabin interior surfaces: hides
	# wall/ceiling/floor steps and any daylight gap at the junction.
	var ib=bld.inner_box()
	var inner=str(style.get("inner","f1e6cf"))
	var trim=str(style.get("trim","33817d"))
	var z=b.position.z+.055
	var floor_y=ib.position.y
	var ceil_y=ib.end.y
	var hw=b.size.x*.5-bld.WALL
	var jw=.08
	for sx in [-1,1]:
		var x=sx*(hw-jw*.5+.012)
		G.part(root,Vector3(x,(floor_y+ceil_y)*.5,z),Vector3(jw,ceil_y-floor_y+.02,.17),inner,"enamel",.022)
	var span=hw*2.-jw*2.+.024
	G.part(root,Vector3(0,ceil_y-.036,z),Vector3(span,.072,.17),inner,"enamel",.022)
	G.part(root,Vector3(0,floor_y+.019,z),Vector3(span,.038,.18),trim,"enamel",.014)

func _ring_profile(half_w:float,y0:float,y1:float,rad:float,segs:int=6,belt:=INF) -> Dictionary:
	var r=minf(rad,minf(half_w,(y1-y0)*.5)-.001)
	var pts=[]
	var norms=[]
	var corners=[
		[half_w-r,y0+r,-PI*.5],
		[half_w-r,y1-r,0.],
		[-half_w+r,y1-r,PI*.5],
		[-half_w+r,y0+r,PI]
	]
	for ci in 4:
		var cx=corners[ci][0];var cy=corners[ci][1];var a0=corners[ci][2]
		for i in range(segs+1):
			var a=a0+(PI*.5)*(float(i)/float(segs))
			var n=Vector2(cos(a),sin(a))
			pts.append(Vector2(cx+cos(a)*r,cy+sin(a)*r))
			norms.append(n)
		# One extra vertex per flank at the two-tone seam keeps both profiles the
		# same length and lets the collar split cleanly there.
		if belt>y0+r and belt<y1-r:
			if ci==0:
				pts.append(Vector2(half_w,belt));norms.append(Vector2(1.,0.))
			elif ci==2:
				pts.append(Vector2(-half_w,belt));norms.append(Vector2(-1.,0.))
	return {"pts":pts,"norms":norms}

func _build_front_collar(root:Node3D,b:AABB):
	var belt=_belt_y(b)
	var cab=_ring_profile(1.55,.45,3.0,.22,6,belt)
	var car=_ring_profile(b.size.x*.5,b.position.y,b.end.y,.012,6,belt)
	var n=min(cab.pts.size(),car.pts.size())
	var z_cab=b.position.z
	# Legacy CabShell geometry is open across its final 10cm (z -1.23..-1.13);
	# cover that strip with the exact cab profile before tapering to the cabin.
	var z_solid=z_cab-.10
	var z_end=z_cab+bld.FRONT_COLLAR
	var z_over=z_end+.04
	var rings=[]
	var c_pts=[]
	for i in n:
		var cn:Vector2=cab.norms[i]
		c_pts.append(cab.pts[i]+cn*.0015)
	rings.append({"z":z_solid,"pts":c_pts,"norms":cab.norms.duplicate()})
	rings.append({"z":z_cab,"pts":c_pts.duplicate(),"norms":cab.norms.duplicate()})
	var steps=12
	for si in range(1,steps+1):
		var t=float(si)/float(steps)
		var e=smoothstep(0.,1.,t)
		var rp=[];var rn=[]
		for i in n:
			var na:Vector2=cab.norms[i];var nb:Vector2=car.norms[i]
			rp.append(c_pts[i].lerp(car.pts[i],e))
			rn.append(na.lerp(nb,e).normalized())
		rings.append({"z":lerpf(z_cab,z_end,t),"pts":rp,"norms":rn})
	# Continue a few cm inside the cabin walls, hidden, so the outer surface
	# meets the cabin wall planes tangentially with no shadow ridge.
	var e_pts=[];var e_n=[]
	for i in n:
		var nm2:Vector2=car.norms[i]
		e_pts.append(car.pts[i]-nm2*.02);e_n.append(nm2)
	rings.append({"z":z_over,"pts":e_pts,"norms":e_n})
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_low=SurfaceTool.new()
	st_low.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_hi:=0
	var n_low:=0
	for ri in rings.size()-1:
		var r0:Dictionary=rings[ri];var r1:Dictionary=rings[ri+1]
		for i in n:
			var j=(i+1)%n
			var n0a:Vector2=r0.norms[i];var n0b:Vector2=r0.norms[j]
			var n1a:Vector2=r1.norms[i];var n1b:Vector2=r1.norms[j]
			var p00=Vector3(r0.pts[i].x,r0.pts[i].y,r0.z)
			var p10=Vector3(r0.pts[j].x,r0.pts[j].y,r0.z)
			var p01=Vector3(r1.pts[i].x,r1.pts[i].y,r1.z)
			var p11=Vector3(r1.pts[j].x,r1.pts[j].y,r1.z)
			var n00=Vector3(n0a.x,n0a.y,0.)
			var n10=Vector3(n0b.x,n0b.y,0.)
			var n01=Vector3(n1a.x,n1a.y,0.)
			var n11=Vector3(n1b.x,n1b.y,0.)
			var low=r0.pts[i].y<=belt+.001 and r0.pts[j].y<=belt+.001 and r1.pts[i].y<=belt+.001 and r1.pts[j].y<=belt+.001
			var target:SurfaceTool=st_low if low else st
			if low:n_low+=1
			else:n_hi+=1
			for tri in [[[p00,n00],[p01,n01],[p10,n10]],[[p10,n10],[p01,n01],[p11,n11]]]:
				for vn in tri:
					target.set_normal(vn[1])
					target.add_vertex(vn[0])
	var mi=MeshInstance3D.new()
	mi.name="FrontCollar"
	if n_hi>0:
		mi.mesh=st.commit()
		mi.material_override=G.finish(style.get("body","f3ead6"),"enamel")
		root.add_child(mi)
	var lo=MeshInstance3D.new()
	lo.name="FrontCollarLower"
	if n_low>0:
		lo.mesh=st_low.commit()
		lo.material_override=G.finish(style.get("trim","33817d"),"enamel")
		root.add_child(lo)
	_build_collar_belt(root,b,1.55,b.size.x*.5)

func _collar_half(z:float,z_cab:float,z_end:float,cab_half:float,car_half:float) -> float:
	if z<=z_cab:return cab_half
	if z>=z_end:return car_half
	var e=smoothstep(0.,1.,(z-z_cab)/(z_end-z_cab))
	return lerpf(cab_half,car_half,e)

func _build_collar_belt(root:Node3D,b:AABB,cab_half:float,car_half:float):
	var yb=_belt_y(b)
	var z_cab=b.position.z
	var z_end=z_cab+bld.FRONT_COLLAR
	var z0=z_cab-.125
	var z1=z_end
	var hh=.017
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs=14
	for sx in [-1.,1.]:
		var nm=Vector3(sx,0.,0.)
		for i in segs:
			var za=lerpf(z0,z1,float(i)/float(segs))
			var zb=lerpf(z0,z1,float(i+1)/float(segs))
			var xa=sx*(_collar_half(za,z_cab,z_end,cab_half,car_half)+.012)
			var xb=sx*(_collar_half(zb,z_cab,z_end,cab_half,car_half)+.012)
			var p00=Vector3(xa,yb+hh,za);var p01=Vector3(xb,yb+hh,zb)
			var p10=Vector3(xa,yb-hh,za);var p11=Vector3(xb,yb-hh,zb)
			for tri in [[p00,p01,p10],[p01,p11,p10],[p00,p10,p01],[p01,p10,p11]]:
				for v in tri:
					st.set_normal(nm)
					st.add_vertex(v)
	var mi=MeshInstance3D.new()
	mi.name="FrontCollarBelt"
	mi.mesh=st.commit()
	mi.material_override=G.finish(CHROME,"chrome")
	root.add_child(mi)

func _build_structures():
	var st=bld.style()
	for s in bld.structures:
		var d=bld.structure_def(s.def)
		var axis=d.get("axis","y")
		var body=st.get("body","f3ead6")
		var color=st.get("floor","b78052") if d.get("piece","")=="floor" else body
		var mode="oak" if d.get("piece","")=="floor" else "enamel"
		var trim=st.get("trim","33817d")
		var accent=st.get("accent","ffb64f")
		var pos=s.pos
		var size=s.size
		var holes=[]
		# Canonical 2D rect per slab axis
		var hu=0.;var hv=0.
		if axis=="x":
			hu=size.z*.5;hv=size.y*.5
		elif axis=="z":
			hu=size.x*.5;hv=size.y*.5
		else:
			hu=size.x*.5;hv=size.z*.5
		var full=Rect2(-hu,-hv,hu*2.,hv*2.)
		for row in bld.extensions:
			if row.host!=s.uid:continue
			var row_def=bld.ext_def(row)
			var rect=Rect2()
			if row_def.get("type","")=="opening":
				rect=Rect2(row.u-row.w*.5,row.v-row.h*.5,row.w,row.h)
			elif row_def.get("type","")=="attachment" and row.has("portal") and row.portal.size.x>.001:
				rect=row.portal
			else:continue
			var info=bld.face_info(s.uid,row.face)
			var pc=info.origin+info.u_axis*rect.get_center().x+info.v_axis*rect.get_center().y
			var center3=pc-info.normal*_face_thickness(s.uid,row.face)*.5
			if axis=="x":
				holes.append(Rect2(center3.z-pos.z-rect.size.x*.5,center3.y-pos.y-rect.size.y*.5,rect.size.x,rect.size.y))
			elif axis=="z":
				holes.append(Rect2(center3.x-pos.x-rect.size.x*.5,center3.y-pos.y-rect.size.y*.5,rect.size.x,rect.size.y))
			else:
				holes.append(Rect2(center3.x-pos.x-rect.size.x*.5,center3.z-pos.z-rect.size.y*.5,rect.size.x,rect.size.y))
		var root=G.group(self)
		root.name="comp_"+String(s.uid)
		for rc in _cut(full,holes):
			if rc.size.x<.012 or rc.size.y<.012:continue
			var center=Vector3.ZERO
			var box=Vector3.ZERO
			if axis=="x":
				center=pos+Vector3(0,rc.get_center().y,rc.get_center().x)
				box=Vector3(size.x,rc.size.y,rc.size.x)
			elif axis=="z":
				center=pos+Vector3(rc.get_center().x,rc.get_center().y,0)
				box=Vector3(rc.size.x,rc.size.y,size.z)
			else:
				center=pos+Vector3(rc.get_center().x,0,rc.get_center().y)
				box=Vector3(rc.size.x,size.y,rc.size.y)
			_add_panel(root,center,box,color,mode,.015,true,{"host":s.uid,"face":"struct"})
			# Adaptive edge trim: thin rails along the slab's long edges.
			if axis=="x":
				for sz in [-1,1]:
					_trim_strip(root,Vector3(center.x+sz*(size.x*.5+.004),center.y,center.z),Vector3(.01,rc.size.y*.92,.022),trim)
			elif axis=="z":
				for sx in [-1,1]:
					_trim_strip(root,Vector3(center.x,center.y,center.z+sx*(size.z*.5+.004)),Vector3(rc.size.x*.94,.018,.01),trim)
			else:
				if d.get("piece","")=="roof":
					for sx in [-1,1]:
						_trim_strip(root,Vector3(center.x+sx*(rc.size.x*.5-.03),center.y+size.y*.5+.006,center.z),Vector3(.05,.012,rc.size.y-.04),trim)
				else:
					for sz in [-1,1]:
						_trim_strip(root,Vector3(center.x,center.y+size.y*.5+.006,center.z+sz*(rc.size.y*.5-.025)),Vector3(rc.size.x-.06,.012,.03),accent)

func _face_thickness(host:String,face:String) -> float:
	if host=="cabin":
		if absf(bld.face_normal(face).y)>.5:return bld.ROOF_T
		return bld.WALL
	var s=bld.get_structure(host)
	if s.is_empty():return bld.WALL
	var d=bld.structure_def(s.def)
	if d.get("axis","")=="x":return s.size.x
	if d.get("axis","")=="z":return s.size.z
	return s.size.y

func _surface_thickness(host:String,face:String) -> float:
	if host=="cabin":
		if absf(bld.face_normal(face).y)>.5:return bld.ROOF_T
		return bld.WALL
	var s=bld.get_structure(host)
	if s.is_empty():
		var e=bld.get_extension(host)
		if !e.is_empty():return .12
		return .08
	var d=bld.structure_def(s.def)
	if d.get("axis","")=="x":return s.size.x
	if d.get("axis","")=="z":return s.size.z
	return s.size.y

# ---------------------------------------------------------------------------
# Openings and attachments
# ---------------------------------------------------------------------------
func _build_extensions():
	for e in bld.extensions:
		var d=bld.ext_def(e)
		var kind=d.get("type","")
		if kind=="opening":_build_opening(e,d)
		elif kind=="attachment":_build_attachment(e,d)

static func _tri3(st:SurfaceTool,p0:Vector3,p1:Vector3,p2:Vector3,n0:Vector3,n1:Vector3,n2:Vector3):
	var cr=(p1-p0).cross(p2-p0)
	if cr.dot(n0+n1+n2)>0.:
		var tp=p1;p1=p2;p2=tp
		var tn=n1;n1=n2;n2=tn
	st.set_normal(n0.normalized());st.add_vertex(p0)
	st.set_normal(n1.normalized());st.add_vertex(p1)
	st.set_normal(n2.normalized());st.add_vertex(p2)

static func _quad3(st:SurfaceTool,p00:Vector3,p10:Vector3,p01:Vector3,p11:Vector3,
		n00:Vector3,n10:Vector3,n01:Vector3,n11:Vector3):
	_tri3(st,p00,p10,p01,n00,n10,n01)
	_tri3(st,p10,p11,p01,n10,n11,n01)

func _hole_panel_mesh(size:Vector3,hole_c:Vector2,rx:float,ry:float,segs:int=44) -> ArrayMesh:
	var hw=size.x*.5;var hh=size.y*.5
	var zf=size.z*.5;var zb=-zf
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer=[];var inner=[];var onorm=[];var inorm=[]
	for k in segs:
		var th=TAU*float(k)/float(segs)
		var ct=cos(th);var sn=sin(th)
		inner.append(Vector2(hole_c.x+ct*rx,hole_c.y+sn*ry))
		var dir=Vector2(ct*rx,sn*ry)
		if dir.length()<.00001:dir=Vector2(1.,0.)
		dir=dir.normalized()
		var t=INF
		if absf(dir.x)>.00001:
			var tx=((hw-hole_c.x)/dir.x) if dir.x>0. else ((-hw-hole_c.x)/dir.x)
			if tx>0.:t=minf(t,tx)
		if absf(dir.y)>.00001:
			var ty=((hh-hole_c.y)/dir.y) if dir.y>0. else ((-hh-hole_c.y)/dir.y)
			if ty>0.:t=minf(t,ty)
		if t==INF:t=0.
		var op=Vector2(clampf(hole_c.x+dir.x*t,-hw,hw),clampf(hole_c.y+dir.y*t,-hh,hh))
		outer.append(op)
		var on=Vector2.ZERO
		if absf(absf(op.x)-hw)<.001:on.x=signf(op.x)
		if absf(absf(op.y)-hh)<.001:on.y=signf(op.y)
		if on.length()<.5:on=Vector2(op.x-hole_c.x,op.y-hole_c.y).normalized()
		onorm.append(on.normalized())
		var gn=Vector2(ct/maxf(rx,.001),sn/maxf(ry,.001)).normalized()
		inorm.append(-gn)
	var fz=Vector3(0.,0.,1.);var bz=Vector3(0.,0.,-1.)
	for k in segs:
		var j=(k+1)%segs
		var o0:Vector2=outer[k];var o1:Vector2=outer[j]
		var i0:Vector2=inner[k];var i1:Vector2=inner[j]
		var on0=Vector3(onorm[k].x,onorm[k].y,0.);var on1=Vector3(onorm[j].x,onorm[j].y,0.)
		var in0=Vector3(inorm[k].x,inorm[k].y,0.);var in1=Vector3(inorm[j].x,inorm[j].y,0.)
		# front and back ring faces
		_quad3(st,Vector3(o0.x,o0.y,zf),Vector3(o1.x,o1.y,zf),Vector3(i0.x,i0.y,zf),Vector3(i1.x,i1.y,zf),fz,fz,fz,fz)
		_quad3(st,Vector3(o0.x,o0.y,zb),Vector3(o1.x,o1.y,zb),Vector3(i0.x,i0.y,zb),Vector3(i1.x,i1.y,zb),bz,bz,bz,bz)
		# outer rim
		_quad3(st,Vector3(o0.x,o0.y,zb),Vector3(o1.x,o1.y,zb),Vector3(o0.x,o0.y,zf),Vector3(o1.x,o1.y,zf),on0,on1,on0,on1)
		# porthole inner wall
		_quad3(st,Vector3(i0.x,i0.y,zf),Vector3(i1.x,i1.y,zf),Vector3(i0.x,i0.y,zb),Vector3(i1.x,i1.y,zb),in0,in1,in0,in1)
	return st.commit()

func _add_cut_panel(leaf:Node3D,node_name:String,size:Vector3,center:Vector3,hole_c:Vector2,rx:float,ry:float,fallback_col:String,mode:String):
	var old=leaf.find_child(node_name,true,false)
	var mat:Material=null
	if old is MeshInstance3D and old.mesh and old.mesh.get_surface_count()>0:
		mat=old.mesh.surface_get_material(0)
	if mat==null:mat=G.finish(fallback_col,mode)
	if old:old.visible=false
	var mi=MeshInstance3D.new()
	mi.name="Cut_"+node_name
	mi.mesh=_hole_panel_mesh(size,hole_c,rx,ry)
	mi.position=center
	mi.material_override=mat
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	leaf.add_child(mi)
	return mi

func _prepare_door_leaf(inst:Node3D,d:Dictionary):
	# Fix door glass material first.
	var list=[inst]
	for c in inst.find_children("*","MeshInstance3D",true,false):list.append(c)
	for node in list:
		if !(node is MeshInstance3D):continue
		var mi:MeshInstance3D=node
		var mesh:Mesh=mi.mesh
		if mesh==null:continue
		var total=mesh.get_surface_count()
		var glass_count=0
		for i in total:
			var mat=mesh.surface_get_material(i)
			var nm=str(mat.resource_name).to_lower() if mat else ""
			if nm.find("glass")>=0 or nm.find("pane")>=0 or nm.find("window")>=0:
				mi.set_surface_override_material(i,_glass_mat(style.get("glass","428e9f")))
				glass_count+=1
		if total>0 and glass_count==total:
			mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The GLB panels are solid behind the porthole, so rebuild those panels with
	# a real cut-out matching the chrome ring / glass, letting auto-glass show
	# the cabin through the leaf from both sides.
	if d.id=="door_side":
		# Front upper ivory slab: x 0..0.908, y -0.38..1.004, z ±0.026.
		var front_size=Vector3(.908,1.384,.052)
		var front_center=Vector3(.454,.312,0.)
		_add_cut_panel(inst,"rslab_001",front_size,front_center,Vector2(0.,.38-.312),.155,.155,"e3dac0","enamel")
		# Back panel: x 0.024..0.884, y -0.95..0.95, z -0.038..-0.022.
		var back_size=Vector3(.860,1.900,.016)
		var back_center=Vector3(.454,0.,-.030)
		_add_cut_panel(inst,"rslab_003",back_size,back_center,Vector2(0.,.38),.155,.155,"e3dac0","enamel")
	elif d.id=="door_armored":
		# Front armor slab: x 0..0.938, y -1.014..1.014, z ±0.026.
		var front_size2=Vector3(.938,2.028,.052)
		var front_center2=Vector3(.469,0.,0.)
		_add_cut_panel(inst,"rslab",front_size2,front_center2,Vector2(0.,.48),.153,.083,"63716e","steel")
		# Back armor panel: x 0.039..0.899, y -0.95..0.95, z -0.041..-0.023.
		var back_size2=Vector3(.860,1.900,.018)
		var back_center2=Vector3(.469,0.,-.032)
		_add_cut_panel(inst,"rslab_002",back_size2,back_center2,Vector2(0.,.48),.153,.083,"3b5050","steel")

func _build_opening(e:Dictionary,d:Dictionary):
	var info=bld.face_info(e.host,e.face)
	if info.is_empty():return
	var thick=_face_thickness(e.host,e.face)
	var center=info.origin+info.u_axis*e.u+info.v_axis*e.v
	var frame_col=style.get("frame","274450")
	var body=style.get("body","f3ead6")
	var trim=style.get("trim","33817d")
	var accent=style.get("accent","ffb64f")
	var group=Node3D.new()
	group.name="comp_"+String(e.uid)
	add_child(group)
	group.transform=Transform3D(info.basis,center-info.normal*(thick*.5))
	group.set_meta("cut_host",e.host)
	group.set_meta("cut_face",e.face)
	var w=e.w
	var h=e.h
	var bar=.065
	var depth=thick+.035
	var opening:String=d.get("opening","")
	if opening=="window" or opening=="hatch":
		# Same visual language as the cab windows: rounded dark alloy frame,
		# chrome bezel/lip trim and recessed transparent auto-glass.
		if str(d.get("shape","rect"))=="ellipse":
			var ell=RoundedWindow.build_ellipse(w,h,thick,frame_col,_glass_mat(style.get("glass","428e9f")))
			group.add_child(ell)
			# The wall was cut with a rectangular hole; plug the corners around
			# the elliptical opening with wall-coloured pieces (split at belt).
			var fbar=minf(.052,minf(w,h)*.22)
			# Tuck the plug's opening inside the opaque frame ring so its inner
			# wall never overlaps the frame's inner wall (avoids z-fighting).
			var irx=maxf(w*.5-.024,.05)+fbar*.55
			var iry=maxf(h*.5-.024,.05)+fbar*.55
			var split_y=INF
			var low_col=body
			var high_col=body
			if e.host=="cabin" and bld.has_main():
				split_y=_belt_y(bld.main_box())-center.y
				low_col=str(style.get("trim","33817d"))
				high_col=body
			var plug=RoundedWindow.wall_plug_meshes(Vector3(w,h,thick),irx,iry,split_y)
			var pl=plug.get("low",null)
			if pl!=null:
				var mlo=MeshInstance3D.new()
				mlo.name="RoundWindowWallLow"
				mlo.mesh=pl
				mlo.material_override=G.finish(low_col,"enamel")
				group.add_child(mlo)
			var ph=plug.get("high",null)
			if ph!=null:
				var mhi=MeshInstance3D.new()
				mhi.name="RoundWindowWallHigh"
				mhi.mesh=ph
				mhi.material_override=G.finish(high_col,"enamel")
				group.add_child(mhi)
		else:
			var rounded=RoundedWindow.build(w,h,thick,frame_col,_glass_mat(style.get("glass","428e9f")))
			group.add_child(rounded)
		_add_body(group,Vector3.ZERO,Vector3(w-.04,h-.04,.05),{"host":e.uid,"face":"opening"})
		return
	if opening=="rollup":
		# Rectangular shutter frame.
		_add_panel(group,Vector3(0,h*.5+bar*.42,0),Vector3(w+bar*2.,bar,depth),frame_col,"enamel",.012,false)
		_add_panel(group,Vector3(0,-h*.5-bar*.42,0),Vector3(w+bar*2.,bar,depth),frame_col,"enamel",.012,false)
		_add_panel(group,Vector3(-w*.5-bar*.42,0,0),Vector3(bar,h+bar*1.9,depth),frame_col,"enamel",.012,false)
		_add_panel(group,Vector3(w*.5+bar*.42,0,0),Vector3(bar,h+bar*1.9,depth),frame_col,"enamel",.012,false)
		# slats or rolled shutter
		if !e.open:
			for j in 16:
				var yy=-h*.5+(j+.5)*h/16.
				_add_panel(group,Vector3(0,yy,0),Vector3(w-.02,h/16.-.008,.045),"9aaeb5" if e.hp>0 else "6a7070","steel",.008,false)
			_add_body(group,Vector3(0,0,0),Vector3(w-.02,h-.02,.06),{"host":e.uid,"face":"opening"})
		else:
			_trim_strip(group,Vector3(0,h*.5-.06,0),Vector3(w-.02,.10,.07),"9aaeb5")
		return
	if opening=="door":
		# Rounded-top frame matching the leaf silhouette, with thin chrome wrap.
		var dfl=RoundedDoorFrame.build(w,h,thick,frame_col,CHROME)
		group.add_child(dfl)
		# Hinged door leaf: pivot at local -X edge so rotation swings outward.
		var pivot=Node3D.new()
		group.add_child(pivot)
		pivot.position=Vector3(-w*.5,0,0)
		var target_angle=-1.42 if e.open else 0.
		var init_angle=float(e.get("_door_angle",target_angle))
		var init_vel=float(e.get("_door_vel",0.))
		if !e.has("_door_angle"):
			init_angle=target_angle
			init_vel=0.
		pivot.rotation.y=init_angle
		doors.append({
			"uid":String(e.uid),"pivot":pivot,"target":target_angle,
			"angle":init_angle,"vel":init_vel,"e":e,
			"stiffness":(62. if d.id=="door_armored" else 88.)
		})
		var leaf_col=d.get("color",body)
		var leaf_path=str(d.get("leaf_model",""))
		var packed=load(leaf_path) if leaf_path!="" and ResourceLoader.exists(leaf_path) else null
		if packed is PackedScene:
			# Leaf models are authored in the hinge frame: origin on the pivot,
			# +X across the opening, +Z outward.
			var leaf=packed.instantiate()
			_prepare_door_leaf(leaf,d)
			pivot.add_child(leaf)
		else:
			G.part(pivot,Vector3(w*.5,0,0),Vector3(w-.04,h-.04,.052),leaf_col,"enamel" if d.id!="door_armored" else "steel",.02)
			# inset panel + handle
			G.part(pivot,Vector3(w*.5,0,.032),Vector3(w*.62,h*.72,.014),body if d.id!="door_armored" else "526d70","enamel",.018)
			if d.id=="door_armored":
				for j in 4:G.part(pivot,Vector3(w*.5,-.16+j*.105,.045),Vector3(w*.68,.055,.02),"76918f","alloy",.006)
			G.cyl(pivot,Vector3(w-.135,.06,.055),.033,.055,accent,1.,14).rotation.x=PI*.5
			G.part(pivot,Vector3(w-.135,.06,.085),Vector3(.085,.03,.03),accent,"alloy",.01)
		_add_body(pivot,Vector3(w*.5,0,0),Vector3(w-.035,h-.035,.055),{"host":e.uid,"face":"opening"})
		# threshold plate
		_trim_strip(group,Vector3(0,-h*.5+.012,0),Vector3(w,.025,depth+.04),"b7a88c")
		return

func _attachment_colliders(root:Node3D,e:Dictionary,d:Dictionary,folded:bool):
	var size=d.size
	var depth=bld.ext_effective_depth(e)
	if d.id=="platform_fold" or (d.id=="canopy_retract" and folded):
		_add_body(root,Vector3.ZERO,Vector3(size.x,size.y,depth),{"host":e.uid,"face":"outer"})
		return
	var t=bld.WALL
	for sx in [-1,1]:
		_add_body(root,Vector3(sx*(size.x*.5-t*.5),0,0),Vector3(t,size.y,depth),{"host":e.uid,"face":"side"})
	_add_body(root,Vector3(0,size.y*.5-t*.5,0),Vector3(size.x-t*2.,t,depth),{"host":e.uid,"face":"roof"})
	_add_body(root,Vector3(0,-size.y*.5+t*.5,0),Vector3(size.x-t*2.,t,depth),{"host":e.uid,"face":"floor"})
	_add_body(root,Vector3(0,0,depth*.5-t*.5),Vector3(size.x-t*2.,size.y-t*2.,t),{"host":e.uid,"face":"outer"})

func _build_attachment(e:Dictionary,d:Dictionary):
	var basis=bld.ext_basis(e)
	var center=bld.ext_center(e)
	var size=d.size
	var depth=bld.ext_effective_depth(e)
	var body=d.get("color",style.get("body","f3ead6"))
	var trim=d.get("trim",style.get("trim","33817d"))
	var accent=style.get("accent","ffb64f")
	var frame_col=style.get("frame","274450")
	var floor_col=style.get("floor","b78052")
	var root=Node3D.new()
	root.name="comp_"+String(e.uid)
	add_child(root)
	root.transform=Transform3D(basis,center)
	root.set_meta("cut_host",e.host)
	root.set_meta("cut_face",e.face)
	var folded=e.get("folded",false)
	# Optional external attachment model override (local frame centred at root,
	# extents X=size.x, Y=size.y, Z=effective depth). Colliders stay parametric.
	var override_path=str(d.get("model_folded","")) if (d.get("fold",false) and folded) else str(d.get("model",""))
	if override_path!="" and ResourceLoader.exists(override_path):
		var packed=load(override_path)
		if packed is PackedScene:
			var inst=packed.instantiate()
			root.add_child(inst)
			if inst is Node3D:
				inst.position=d.get("model_offset",Vector3.ZERO)
				inst.scale=d.get("model_scale",Vector3.ONE)
			_attachment_colliders(root,e,d,folded)
			return
	if d.id=="canopy_retract" and folded:
		# flush retracted panel
		_add_panel(root,Vector3.ZERO,Vector3(size.x,size.y,depth),body,"enamel",.018,true,{"host":e.uid,"face":"outer"})
		_trim_strip(root,Vector3(0,0,depth*.5+.006),Vector3(size.x-.08,.075,.012),trim)
		_trim_strip(root,Vector3(size.x*.33,.02,depth*.5+.02),Vector3(.05,.15,.035),accent)
		# subtle glass slot to match vehicle side style
		var g=G.box(root,Vector3(-size.x*.18,.22,depth*.5+.006),Vector3(size.x*.46,.48,.012),style.get("glass","428e9f"))
		g.material_override=_glass_mat(style.get("glass","428e9f"))
		return
	if d.id=="platform_fold":
		var w=size.x;var h=size.y;var dd=depth
		_add_panel(root,Vector3(0,0,0),Vector3(w,h,dd),body,"enamel",.018,true,{"host":e.uid,"face":"outer"})
		G.box(root,Vector3(0,h*.5+.004,0),Vector3(w-.05,.012,dd-.04),floor_col)
		for sx in [-1,1]:
			_trim_strip(root,Vector3(sx*(w*.5-.03),0,0),Vector3(.04,h+.008,dd-.03),trim)
		# support brackets when extended
		if dd>0.4:
			for sx in [-1,1]:
				G.box(root,Vector3(sx*(w*.5-.12),-h*.5-.16,0),Vector3(.05,.35,dd*.8),"9faaa4")
		return
	# Walk-in bay or expanded canopy: 5-panel shell around the portal.
	var w=size.x;var h=size.y;var dep=depth;var t=bld.WALL
	var floor_c=floor_col if d.id!="canopy_retract" else body
	# side walls
	for sx in [-1,1]:
		_add_panel(root,Vector3(sx*(w*.5-t*.5),0,0),Vector3(t,h,dep),body,"enamel",.015,true,{"host":e.uid,"face":"side"})
		for sz in [-1,1]:
			_trim_strip(root,Vector3(sx*(w*.5+.002),0,sz*(dep*.5-.04)),Vector3(.012,h*.9,.04),trim)
	# roof & floor
	_add_panel(root,Vector3(0,h*.5-t*.5,0),Vector3(w-t*2.,t,dep),body,"enamel",.015,true,{"host":e.uid,"face":"roof"})
	_add_panel(root,Vector3(0,-h*.5+t*.5,0),Vector3(w-t*2.,t,dep),floor_col,"oak" if d.id!="canopy_retract" else "enamel",.012,true,{"host":e.uid,"face":"floor"})
	# outer end wall with a window strip or accent
	_add_panel(root,Vector3(0,0,dep*.5-t*.5),Vector3(w-t*2.,h-t*2.,t),body,"enamel",.015,true,{"host":e.uid,"face":"outer"})
	# outer glass band
	var glass=G.box(root,Vector3(0,.26,dep*.5+.003),Vector3(w*.56,h*.34,.014),style.get("glass","428e9f"))
	glass.material_override=_glass_mat(style.get("glass","428e9f"))
	if d.id=="bay_side":
		# sliding shutter hint on the outer wall
		for j in 8:
			_trim_strip(root,Vector3(-w*.28+j*w*.08,0,dep*.5+.01),Vector3(.022,h*.6,.016),"76918f")
	# trim belt around outer shell + fairing trim at seam with host
	_trim_strip(root,Vector3(0,h*.5+.008,0),Vector3(w+.06,.045,.09),trim)
	_trim_strip(root,Vector3(0,-h*.5+.02,0),Vector3(w, .06, .07),trim)
	# handle / latch accent
	_trim_strip(root,Vector3(0,-h*.5+.19,dep*.5+.02),Vector3(.12,.07,.04),accent)
	# Adaptive fairing wedges where the module meets the host wall.
	for sx in [-1,1]:
		var cyl=G.cyl(root,Vector3(sx*(w*.5-.02),0,-dep*.5+.10),.06,dep*.2,trim,1.,12)
		cyl.rotation.x=PI*.5
