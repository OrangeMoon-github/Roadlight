extends Node
## Local visual effects only. Never apply forces or replicate wave events.
const LIMIT=20
const TRAIL_LIMIT=12
const LIFETIME=2.15
const RANGE_SQ=85.*85.
const TIRE=preload("res://scripts/TireItem.gd")
const CELL=80.
var map
var world
var shore:Image
var planes=[]
var channels={}
var bodies={}
var tracks={}
var waves=[]
var clock=0.
var active_last=false

func setup(terrain):
	name="WaterRipples"
	map=terrain
	world=map.get_parent()
	shore=map.shore_tex.get_image()
	if shore==null or shore.is_empty():
		shore=Image.new()
		shore.load_png_from_buffer(FileAccess.get_file_as_bytes(map.DATA+map.meta.shore_file))
	if shore.is_compressed():shore.decompress()
	process_physics_priority=10
	# MapNZ is constructed before the car, players and movable props.
	get_tree().node_added.connect(_watch)
	get_tree().node_removed.connect(_forget)

func _watch(n:Node):
	if (n is RigidBody3D or n is CharacterBody3D) and world.is_ancestor_of(n):
		bodies[n]=null

func _forget(n:Node):
	if n is PhysicsBody3D or n is Node3D and tracks.has(n):
		bodies.erase(n)
		tracks.erase(n)

func plane(mat:ShaderMaterial,level:float,options:Dictionary):
	planes.append({"mat":mat,"base":level,"y":level,"channel":options.sdf_channel,
		"mode":options.mode,"amp":options.tide_amp,"phase":options.tide_phase,"speed":options.tide_speed})

# Use the exact rendered river triangles, including variable width and gradient.
func river(mat:ShaderMaterial,verts:PackedVector3Array,idx:PackedInt32Array):
	for i in range(0,idx.size(),3):
		var a=verts[idx[i]]
		var b=verts[idx[i+1]]
		var c=verts[idx[i+2]]
		var p=Vector2(a.x,a.z)
		var q=Vector2(b.x,b.z)
		var r=Vector2(c.x,c.z)
		var lo=Vector2i((p.min(q).min(r)/CELL).floor())
		var hi=Vector2i((p.max(q).max(r)/CELL).floor())
		var tri=[p,q,r,Plane(a,b,c),mat]
		if absf(tri[3].normal.y)<.001:continue
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var key=Vector2i(x,z)
				if !channels.has(key):channels[key]=[]
				channels[key].append(tri)

func _tides():
	for lake in planes:
		var t=clock*lake.speed
		var lift=lake.amp*(.72*sin(t+lake.phase)+.28*sin(.53*t+1.7*lake.phase+1.3))
		lake.y=lake.base+lift
		lake.mat.set_shader_parameter(&"tide_offset",lift)

# The gameplay mask is coarse. Sample the same bank texture and height as the shader.
func surface(p:Vector2)->Dictionary:
	var uv=(p-Vector2(map.min_x,map.min_z))/Vector2(map.width_m,map.height_m)
	if uv.x<0 or uv.y<0 or uv.x>1 or uv.y>1:return {}
	var bed=map.height_at(p.x,p.y)
	var last=shore.get_size()-Vector2i.ONE
	var px=(uv*Vector2(shore.get_size())-Vector2(.5,.5)).clamp(Vector2.ZERO,Vector2(last))
	var a=Vector2i(px)
	var b=(a+Vector2i.ONE).min(last)
	var mask=shore.get_pixel(a.x,a.y).lerp(shore.get_pixel(b.x,a.y),px.x-a.x).lerp(
		shore.get_pixel(a.x,b.y).lerp(shore.get_pixel(b.x,b.y),px.x-a.x),px.y-a.y)
	var best={}
	var high=bed+.008
	for lake in planes:
		if lake.y<=high:continue
		if lake.mode==0 and mask[lake.channel-1]<.416:continue
		if lake.mode==2 and p.distance_to(map.tarn_center)>map.tarn_plane_radius:continue
		best=lake
		high=lake.y
	if mask.a>.416:
		for tri in channels.get(Vector2i((p/CELL).floor()),[]):
			if !Geometry2D.point_is_inside_triangle(p,tri[0],tri[1],tri[2]):continue
			var pl:Plane=tri[3]
			var h=(pl.d-pl.normal.x*p.x-pl.normal.z*p.y)/pl.normal.y
			if h>high:
				high=h
				best={"mat":tri[4],"y":h}
	return best

func _pulse(mat:ShaderMaterial,p:Vector2,power:float,dir:=Vector2.ZERO,speed:=0.0,width:=0.0):
	if waves.size()>=LIMIT:
		# Retire the faintest old front first, keeping fresh wakes over old splashes.
		var weakest=INF
		var victim=0
		for i in waves.size():
			var value=waves[i].power*(LIFETIME-waves[i].age)
			if value<weakest:
				weakest=value
				victim=i
		waves.remove_at(victim)
	waves.append({"mat":mat,"p":p,"age":0.,"power":clampf(power,.16,1.),"dir":dir,"speed":maxf(0.,speed),"width":maxf(0.,width)})

func _sample(id:Node,center:Vector3,half:float,size:float,kind:String,dt:float):
	var p=Vector2(center.x,center.z)
	var bottom=center.y-half
	var top=center.y+half
	var s=surface(p)
	var prior=tracks.get(id)
	var mat=s.get("mat")
	var y=s.get("y",-INF)
	var wet=bottom<=y and top>=y
	var now={"pos":center,"bottom":bottom,"top":top,"wet":wet,"mat":mat,"since":0.,"travel":0.,"side":1.,
		"wake_dir":Vector2.ZERO,"wake_strength":0.,"wake_speed":0.,"wake_width":0.,"wake_age":99.,"wake_len":0.}
	if prior!=null:
		now.wake_dir=prior.get("wake_dir",Vector2.ZERO)
		now.wake_strength=float(prior.get("wake_strength",0.))
		now.wake_speed=float(prior.get("wake_speed",0.))
		now.wake_width=float(prior.get("wake_width",0.))
		now.wake_age=float(prior.get("wake_age",99.))
		now.wake_len=float(prior.get("wake_len",0.))
	tracks[id]=now
	if prior==null:return
	var delta=center-prior.pos
	# Ignore respawns, load restores and sudden changes of parent.
	if delta.length_squared()>16.:return
	var slide=Vector2(delta.x,delta.z)
	var speed=slide.length()/dt
	var same=mat!=null and prior.mat==mat
	var down=prior.bottom-bottom
	var impact=absf(down)/dt
	var crossing=same and ((prior.bottom>y and top<y) or (prior.top<y and bottom>y))
	if same and prior.wet and bottom<y+.025 and top>y-.025:
		now.wet=true
	if crossing or (now.wet and !(prior.wet and same)):
		if delta.length_squared()<.000001 and absf(down)<.001:return
		var source=p
		if same and absf(down)>.001:
			var start=prior.bottom if down>0. else prior.top
			var end=bottom if down>0. else top
			if absf(start-end)>.001:source=p-slide*(1.-clampf((start-y)/(start-end),0.,1.))
		_pulse(mat,source,.24+size*.24+minf(impact,12.)*.052+minf(speed,8.)*.025)
		return
	if !now.wet:
		if prior.wet and delta.length_squared()>.000004 and (mat==null or bottom>y):
			_pulse(prior.mat,p-slide,.19+size*.1+minf(impact,6.)*.03)
		now.wake_strength=0.
		now.wake_len=0.
		return
	now.since=prior.since+dt
	now.travel=prior.travel
	now.side=prior.side
	# Continuous V wake that is laid down by travel distance and scales with actual speed:
	# starts tiny from rest (no sudden full cone), grows as the body moves, and smoothly
	# weakens / shortens after it slows down or stops.
	var move_speed=slide.length()/maxf(dt,.0001)
	if move_speed>.14 and slide.length_squared()>0.0000005:
		var nd=slide/slide.length()
		var prev_dir:Vector2=now.wake_dir
		if prev_dir.length_squared()>.05 and prev_dir.dot(nd)>.12:
			nd=prev_dir.lerp(nd,clampf(dt*4.5,0.,1.)).normalized()
		now.wake_dir=nd
		var sf=clampf((move_speed-.14)/3.2,0.,1.)
		sf=sf*sf*(3.-2.*sf)
		var target_power=sf*(0.42+minf(size,1.3)*0.80)*clampf(0.62+move_speed*0.11,0.62,1.05)
		now.wake_strength=lerpf(float(now.wake_strength),clampf(target_power,0.,.95),1.-exp(-dt*4.2))
		now.wake_speed=lerpf(float(now.wake_speed),move_speed,1.-exp(-dt*4.0))
		now.wake_width=lerpf(float(now.wake_width),size,1.-exp(-dt*4.0))
		now.wake_len=minf(5.6,float(now.wake_len)+slide.length())
		now.wake_age=0.
	else:
		now.wake_age=float(now.wake_age)+dt
		now.wake_strength=float(now.wake_strength)*exp(-dt*3.2)
		now.wake_speed=float(now.wake_speed)*exp(-dt*3.0)
		now.wake_len=maxf(0.,float(now.wake_len)-dt*(0.5+0.18*float(now.wake_speed)))
		if now.wake_age>1.25 or now.wake_strength<.012:now.wake_strength=0.
	if speed<.105 and impact<.24:return
	now.travel+=slide.length()+.52*absf(down)
	# Feet also leave a subtle circular step ripple; other bodies rely on the continuous V wake.
	if kind=="foot":
		if now.travel>=.82 and now.since>=.14:
			_pulse(mat,p,.10+size*.05+minf(move_speed,5.)*.012)
			now.since=0.
			now.travel=0.
	else:
		now.since=0.
		now.travel=0.

func _body(n:Node3D,eye:Vector3,dt:float):
	if n.global_position.distance_squared_to(eye)>RANGE_SQ or !n.is_visible_in_tree():
		tracks.erase(n)
		if "wheels" in n:
			for unit in n.wheels.values():tracks.erase(unit)
		return
	if n is CharacterBody3D:
		if "wheels" in n:
			for slot in n.wheels:
				var unit=n.wheels[slot]
				if n.wheel_installed.get(slot,true):
					_sample(unit,unit.hub.global_position,TIRE.RADIUS,TIRE.WIDTH,"tire",dt)
				else:tracks.erase(unit)
		elif "inside" in n and n.inside:
			tracks.erase(n)
		else:
			_sample(n,n.global_position+Vector3.UP*.86,.86,.29,"foot",dt)
		return
	var hit=bodies[n]
	if !is_instance_valid(hit):
		for child in n.get_children():
			if child is CollisionShape3D:
				hit=child
				bodies[n]=hit
				break
	if !is_instance_valid(hit) or hit.disabled or hit.shape==null:
		tracks.erase(n)
		return
	var shape=hit.shape
	var half=.15
	var size=.2
	if shape is BoxShape3D:
		var basis=hit.global_basis
		var extent=Basis(basis.x.abs(),basis.y.abs(),basis.z.abs()) * (shape.size*.5)
		half=extent.y
		size=maxf(extent.x,extent.z)
	elif shape is CylinderShape3D or shape is CapsuleShape3D:
		var axis=absf(hit.global_basis.y.normalized().y)
		size=shape.radius
		if shape is CylinderShape3D:
			half=axis*shape.height*.5+sqrt(maxf(0.,1.-axis*axis))*size
		else:half=axis*(shape.height*.5-size)+size
	elif shape is SphereShape3D:
		size=shape.radius
		half=size
	_sample(n,hit.global_position,half,minf(size,1.4),"object",dt)

func _publish():
	var any_active=!waves.is_empty()
	if !any_active:
		for tid in tracks:
			if float(tracks[tid].get("wake_strength",0.))>.018 and float(tracks[tid].get("wake_len",0.))>.10 and float(tracks[tid].get("wake_age",99.))<1.25:
				any_active=true
				break
	if !any_active and !active_last:return
	active_last=any_active
	for mat in map.water_mats:
		var packed=PackedVector4Array()
		var packed_vel=PackedVector4Array()
		var lo=Vector2.INF
		var hi=-Vector2.INF
		for w in waves:
			if w.mat!=mat:continue
			var p:Vector2=w.p
			lo=lo.min(p)
			hi=hi.max(p)
			packed.append(Vector4(p.x,p.y,w.age,w.power))
			var dir:Vector2=w.dir
			packed_vel.append(Vector4(dir.x,dir.y,w.speed,w.width))
		mat.set_shader_parameter(&"wake_count",packed.size())
		if !packed.is_empty():
			packed.resize(LIMIT)
			packed_vel.resize(LIMIT)
			mat.set_shader_parameter(&"wake_bounds",Vector4(lo.x-12.,lo.y-12.,hi.x+12.,hi.y+12.))
			mat.set_shader_parameter(&"wake_data",packed)
			mat.set_shader_parameter(&"wake_vel",packed_vel)
		var td=PackedVector4Array()
		var tv=PackedVector4Array()
		var tl=PackedFloat32Array()
		var tlo=Vector2.INF
		var thi=-Vector2.INF
		for tid in tracks:
			var tr=tracks[tid]
			if tr.get("mat")!=mat:continue
			var st=float(tr.get("wake_strength",0.))
			var wd:Vector2=tr.get("wake_dir",Vector2.ZERO)
			var wl=float(tr.get("wake_len",0.))
			if st<=.018 or wl<.10 or wd.length_squared()<.2 or float(tr.get("wake_age",99.))>=1.25:continue
			var cp:Vector3=tr.pos
			var p2=Vector2(cp.x,cp.z)
			tlo=tlo.min(p2)
			thi=thi.max(p2)
			td.append(Vector4(p2.x,p2.y,wd.x,wd.y))
			tv.append(Vector4(float(tr.get("wake_speed",0.)),st,float(tr.get("wake_width",0.)),float(tr.get("wake_age",0.))))
			tl.append(wl)
		mat.set_shader_parameter(&"trail_count",td.size())
		if td.is_empty():continue
		td.resize(TRAIL_LIMIT)
		tv.resize(TRAIL_LIMIT)
		tl.resize(TRAIL_LIMIT)
		mat.set_shader_parameter(&"trail_bounds",Vector4(tlo.x-11.,tlo.y-11.,thi.x+11.,thi.y+11.))
		mat.set_shader_parameter(&"trail_data",td)
		mat.set_shader_parameter(&"trail_vel",tv)
		mat.set_shader_parameter(&"trail_len",tl)

func _physics_process(dt):
	if "paused" in world and world.paused and !NetworkManager.online:return
	clock+=dt
	_tides()
	var cam=get_viewport().get_camera_3d()
	if cam==null or ("active" in world and !world.active):
		waves.clear()
		tracks.clear()
	else:
		for i in range(waves.size()-1,-1,-1):
			waves[i].age+=dt
			if waves[i].age>=LIFETIME:waves.remove_at(i)
		for body in bodies:_body(body,cam.global_position,dt)
	_publish()
