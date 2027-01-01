extends MeshInstance3D
## Local pneumatic discharge. The nozzle starts attached to the barrel but
## the spent air, paint beads and short flight streak stay in world space.
const JET=preload("res://shaders/marker_jet.gdshader")
var shots=[]
var film=ShaderMaterial.new()
var eye:Vector3
var right:Vector3
var up:Vector3
var front:Vector3
var drawing=false

func _init():
	mesh=ImmediateMesh.new()
	film.shader=JET
	layers=2
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level=true
	hide()

func reset():
	shots.clear()
	mesh.clear_surfaces()
	hide()

func emit(root,tip,spinner,id,tint,aim_point,ads,serial):
	var offsets=[Vector3.ZERO]
	if id==39:offsets=[Vector3(-.049,0.,0.),Vector3(.049,0.,0.)]
	if id==41:
		var phase=spinner.rotation.z+TAU*(serial%6)/6.
		offsets=[Vector3(-sin(phase)*.027,cos(phase)*.027,-.022)]
	for offset in offsets:
		var start=root.to_global(tip+offset)
		var axis=-root.global_basis.z.normalized()
		if (aim_point-start).dot(axis)<.05:continue
		if shots.size()>=8:shots.pop_front()
		shots.append({"tip":tip+offset,"start":start,"axis":axis,"end":aim_point,"t":0.,
			"seed":float(serial)*2.39996+offset.x*24.,"color":tint,
			"size":[1.,.83,.93,1.22,.75][id-37]*(.62 if ads else 1.)})

func _quad(p,x,y,color,alpha,kind,seed=0.):
	if alpha<=.003:return
	if !drawing:
		drawing=true
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,film)
	mesh.surface_set_color(Color(color,minf(1.,alpha)))
	mesh.surface_set_uv2(Vector2(kind,seed))
	for i in [0,1,2,0,2,3]:
		var u=1. if i==1 or i==2 else 0.
		var v=1. if i>=2 else 0.
		mesh.surface_set_uv(Vector2(u,v))
		mesh.surface_add_vertex(p+x*(u*2.-1.)+y*(1.-2.*v))

func _dash(a,b,width,color,alpha,kind):
	var d=b-a
	var side=d.cross(front)
	if side.length_squared()<.000001:side=up
	_quad((a+b)*.5,d*.5+right*width,side.normalized()*width,color,alpha,kind)

func _draw_jet(s):
	var t=s.t
	var r=s.size
	var tint=s.color
	var ice=tint.lerp(Color.WHITE,.64)
	# Input and automatic fire arrive on opposite sides of the viewmodel
	# update. Sample the visible bore on the first rendered frame in both cases.
	var barrel=get_parent()
	var bore=barrel.to_global(s.tip)
	if t==0.:
		s.start=bore
		s.axis=-barrel.global_basis.z.normalized()
	var p=s.start-eye
	var a=s.axis
	var seed=s.seed
	if p.dot(front)<.17:return
	if t<.095:
		var radius=(.049+1.75*t)*r
		_quad(p+a*(.074+2.*t),right*radius,up*radius*.88,ice,.49*(1.-t/.095),3,seed)
		var dist=s.start.distance_to(s.end)
		var until=minf(dist,.23+t*93.)
		var from=maxf(.03,.23+t*93.-2.27)
		if until>from:
			var flight=(s.end-s.start).normalized()
			var tip=p+flight*until
			_dash(p+flight*from,tip,.011*r,tint,.79,2)
			_quad(tip,right*.024*r,up*.024*r,tint,1.,1)
	for i in 6:
		var spin=seed+2.4*i
		var fan=right*cos(spin)+up*sin(spin)
		var age=t/(.17+.017*i)
		if age>=1.:continue
		var drift=1.-exp(-11.*t)
		var at=p+a*(.056+(.23+.035*i)*drift)+fan*(.013+.129*drift)*r+up*t*t*2.35
		var radius=r*(.035+.118*sqrt(age))
		var alpha=(1.-age)*(.22 if i%2 else .36)
		_quad(at,right*radius,up*radius,ice.lerp(Color("afb9c3"),age),alpha,0,spin+age*.4)
	if t>.18:return
	for i in 11:
		var spin=seed+i*2.4
		var speed=a*(1.9+.17*i)+(right*cos(spin)+up*sin(spin))*r*(1.12+.23*(i%6))
		var at=p+a*.026+speed*(t+.013)-up*(6.*t*t)
		var size=(.0041+.00135*(i%4))*r
		_quad(at,right*size,up*size,tint,1.-smoothstep(.052,.18,t),1)
		if i%2==0:_dash(at-speed*.019,at,size*.61,tint,.71*(1.-t/.18),1)

	var fade=1.-smoothstep(.005,.059,t)
	if fade>0.:
		var socket=bore-eye
		var nozzle=-barrel.global_basis.z.normalized()
		var core=socket+nozzle*(.032+1.68*t)
		_quad(core,right*.162*r,up*.162*r,tint,.92*fade,2)
		_dash(socket,core+nozzle*.285*r,.039*r,ice,fade,2)
		for i in 5:
			var spin=seed+i*2.4
			var fan=up*cos(spin)+right*sin(spin)
			var plume=core+fan*(.079+.043*cos(spin*3.6))*r+nozzle*.146
			_dash(core,plume,.024*r,tint,fade*.66,2)
			_quad(plume,right*.053*r,up*.041*r,ice,fade*.35,0,spin)

func step(camera,dt):
	if shots.is_empty() and !visible:return
	mesh.clear_surfaces()
	if shots.is_empty():
		hide()
		return
	eye=camera.global_position
	global_position=eye
	right=camera.global_basis.x
	up=camera.global_basis.y
	front=-camera.global_basis.z
	show()
	drawing=false
	for i in range(shots.size()-1,-1,-1):
		var s=shots[i]
		_draw_jet(s)
		s.t+=dt
		if s.t>.26:shots.remove_at(i)
	if drawing:mesh.surface_end()
