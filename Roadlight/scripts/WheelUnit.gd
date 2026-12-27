extends Node3D
const G=preload("res://scripts/Geo.gd")
const Tire=preload("res://scripts/TireItem.gd")
const R=Tire.RADIUS
const STATIONS={"LF":"左前轮","RF":"右前轮","LB":"左后轮","RB":"右后轮"}
const DROOP=.27
const BUMP=.163
const GRAVITY=15.
const STOCK_PRELOAD=334./2640. # New default installed cabin + furniture + factory extensions.
const MASS=.135 # wheel mass relative to a quarter of the sprung mass
const TOP=1.225
const BOTTOM=1.038
var tire=Tire.new()
var slot:String
var mount:Vector3
var arm:float
var hub:Node3D
var wheel:Node3D
var collider:CollisionShape3D
var coil:Node3D
var piston:Node3D
var lower:Node3D
var link:MeshInstance3D
var neutral_basis:Basis
var ground=-INF
var ground_speed=0.
var contact=false
var travel=0.
var height=INF
var vertical_speed=0.
var roll=0.
var omega=0.
var steer=0.
var load_force=0.
var peak_impact=0.
var wear_cooldown=0.

func setup(car,model,key):
	slot=key
	name="Suspension_"+slot
	car.add_child(self)
	mount=car.to_local(model.global_position)
	mount.y=0
	arm=mount.z-1.25
	position=mount
	hub=G.group(self,Vector3.UP*R)
	wheel=model
	neutral_basis=car.global_basis.inverse()*model.global_basis
	wheel.reparent(hub,false)
	wheel.position=Vector3.ZERO
	collider=CollisionShape3D.new()
	collider.name="Tire_"+slot
	collider.set_meta("wheel_slot",slot)
	var hit=CylinderShape3D.new()
	hit.height=Tire.WIDTH
	hit.radius=R
	collider.shape=hit
	car.add_child(collider)
	build_strut()
	reset()

func reset():
	tire=Tire.new()
	height=INF
	travel=0.
	vertical_speed=0.
	steer=0.
	roll=0.
	omega=0.
	contact=false
	peak_impact=0.
	wear_cooldown=0.
	pose()

func build_strut():
	# The bottom spring seat moves with the carrier, not with tire rotation.
	var side=signf(mount.x)
	var x=side*.081
	var upper=G.group(self,Vector3(x,TOP,0))
	G.cyl(upper,Vector3(0,.006,0),.098,.023,"29343a",1.,32)
	piston=G.cyl(upper,Vector3(0,-.085,0),.019,.17,"bdc7cc")
	piston.material_override=G.finish("cfdee1","steel")
	lower=G.group(self,Vector3(x,BOTTOM,0))
	G.cyl(lower,Vector3.ZERO,.087,.019,"354857",1.,32)
	G.cyl(lower,Vector3(0,.019,0),.036,.037,"327974")
	# Inboard upright and trailing arm connect spring seat to wheel hub.
	G.part(lower,Vector3(-.157*side,-.012,0),Vector3(.342,.027,.068),"536572","steel",.009)
	G.part(lower,Vector3(-.306*side,-.267,0),Vector3(.055,.528,.071),"3a4950","steel")
	G.cyl(lower,Vector3(-.224*side,-.518,0),.068,.188,"465156").rotation.z=PI*.5
	link=G.box(self,Vector3.ZERO,Vector3.ONE,"344552")
	link.material_override=G.finish("485967","steel")
	# A continuous tube, one draw call. Fixed end caps remain unscaled.
	var path=Curve3D.new()
	path.bake_interval=.008
	for i in 97:
		var t=i/96.
		var a=t*TAU*4.5
		path.add_point(Vector3(.059*cos(a),-t*(TOP-BOTTOM),.059*sin(a)))
	coil=G.group(upper)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 97:
		var a=i/96.*TAU*4.5
		var radial=Vector3(cos(a),0,sin(a))
		for j in 8:
			var b=j*TAU/8.
			var normal=radial*cos(b)+Vector3.UP*sin(b)
			st.set_normal(normal)
			st.add_vertex(path.get_point_position(i)+normal*.009)
			if i>0:
				var u=(i-1)*8+j
				var v=(i-1)*8+(j+1)%8
				for k in [u,u+8,v,v,u+8,v+8]:st.add_index(k)
	var mesh=G.shape(coil,st.commit(),Vector3.ZERO,Vector3.ONE,"ed9436")
	mesh.material_override=G.finish("ffa53b","enamel")

func pose():
	hub.position.y=R+travel
	hub.rotation.y=steer
	wheel.basis=Basis(Vector3.RIGHT,roll)*neutral_basis
	collider.position=mount+hub.position
	collider.basis=hub.basis*Basis(Vector3.BACK,PI*.5)
	lower.position.y=BOTTOM+travel
	var length=TOP-lower.position.y
	coil.scale.y=length/(TOP-BOTTOM)
	piston.scale.y=length
	piston.position.y=-length*.5
	var inner=Vector3(-signf(mount.x)*.74,.486,0)
	var outer=Vector3(-signf(mount.x)*.225,hub.position.y,0)
	link.position=(inner+outer)*.5
	link.quaternion=Quaternion(Vector3.RIGHT,(outer-inner).normalized())
	link.scale=Vector3(inner.distance_to(outer),.07,.093)

func sample(space,car,motion,dt):
	var center=car.to_global(mount+Vector3.UP*R)
	if !is_finite(height) or absf(height-center.y-travel)>.65:
		height=center.y+travel
		vertical_speed=car.heave
		contact=false
	ground=-INF
	ground_speed=0.
	peak_impact=0.
	wear_cooldown=maxf(0.,wear_cooldown-dt)
	# Support the tire by its arc, including the leading edge of short ramps.
	var direction=Vector3.FORWARD.rotated(Vector3.UP,car.rotation.y+steer)
	for along in [-.21,0.,.21]:
		var p=center+direction*along
		var q=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.44,p-Vector3.UP*1.31,1)
		var hit=space.intersect_ray(q)
		if !hit or hit.normal.y<.55:continue
		var floor_y=hit.position.y+sqrt(R*R-along*along)
		if floor_y>ground:
			ground=floor_y
			ground_speed=-motion.dot(hit.normal)/hit.normal.y

# Solve wheel inertia separately from the chassis. The road can push the wheel
# up, never pull it down. The chassis receives only the spring/damper reaction.
func integrate(h,rest,body_v):
	var compression=height-rest
	var relative=vertical_speed-body_v
	var spring=GRAVITY*(1.+STOCK_PRELOAD)+122.*compression+10.6*relative
	spring+=maxf(0.,compression-.111)*730.
	spring-=maxf(0.,-compression-.225)*610.
	spring=clampf(spring,-32.,235.)
	var penetration=ground-height
	load_force=0.
	if penetration>-.0136:
		load_force=maxf(0.,GRAVITY*(1.+MASS)+1260.*penetration+13.*(ground_speed-vertical_speed))
	var touching=load_force>.05
	if touching and !contact:peak_impact=maxf(peak_impact,ground_speed-vertical_speed)
	contact=touching
	vertical_speed+=h*((load_force-spring)/MASS-GRAVITY)
	height+=h*vertical_speed
	if height<ground-.031:
		height=ground-.031
		vertical_speed=maxf(vertical_speed,ground_speed)
	if height<rest-DROOP:
		height=rest-DROOP
		vertical_speed=maxf(vertical_speed,body_v)
	return spring

func finish(car,dt):
	var neutral=car.to_global(mount+Vector3.UP*R)
	var up=car.global_basis.y.y
	travel=clampf((height-neutral.y)/up,-DROOP,BUMP)
	if contact:
		omega=-car.speed/R
	else:
		omega=move_toward(omega,0.,dt*.85)
	roll=wrapf(roll+omega*dt,-PI,PI)
	if peak_impact>7. and wear_cooldown<=0.:
		tire.hp=maxi(0,tire.hp-ceili((peak_impact-7.)*1.5))
		wear_cooldown=.65
	pose()

func inspect():
	var state="接地" if contact else "离地"
	var stroke="压缩" if travel>.0049 else "伸展" if travel<-.0049 else "平衡"
	return {"title":tire.title,"slot":slot,"position":STATIONS[slot],"hp":tire.hp,
		"grade":Tire.QUALITY[tire.grade],"state":state,"stroke":stroke,"cm":roundi(absf(travel)*100.)}

func snapshot():
	return [travel,roll,steer,contact,tire.pack()]

func sync(data):
	travel=data[0]
	roll=data[1]
	steer=data[2]
	contact=data[3]
	tire.restore(data[4])
	pose()
