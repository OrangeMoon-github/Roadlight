extends CharacterBody3D
const G = preload("res://scripts/Geo.gd")
const CAM = preload("res://assets/Camper.glb")
const PALETTE = {"Rubber":"222739","Trim":"274450","Belt":"429e98","Tail":"ee4933","Porcelain":"f5edda","Rim":"e39a52","Lamp":"fff4c2","Glass":"428e9f","Lens":"bddfe5","Amber":"ffa742","Nickel":"b9c7c8"}
const WheelUnit=preload("res://scripts/WheelUnit.gd")
const Tire=preload("res://scripts/TireItem.gd")
const SLOTS=["LF","RF","LB","RB"]
const MID=1.25
var wheels={}
var hinges=[]
var fittings=[]
var rig

var speed := 0.0
var driver := 0
var in_sand=false
var cockpit
var dash
var steer
var refinery=preload("res://scripts/Refinery.gd").new()
var mirrors
var cluster
var glass=ShaderMaterial.new()
var cover=ShaderMaterial.new()
var km
var shell
var cabin



func _ready():
	glass.shader=preload("res://shaders/auto_glass.gdshader")
	cover.shader=glass.shader
	cover.set_shader_parameter("lens",true)
	collision_layer = 2
	collision_mask = 0
	# Compound shell instead of one solid box. Cargo can pass through open doors.
	for row in [
		[0,.931,-3.372,2.94,.914,.46],
		[0,.55,1.25,2.374,.29,8.96],
		[0,2.93,-1.25,3.08,.17,3.94],
		[-1.03,2.93,1.3,1.02,.17,1.16],[1.03,2.93,1.3,1.02,.17,1.16],
		[0,1.78,-3.16,3.06,2.2,.17],[-1.5,2.08,-2.215,.12,1.60,1.97],
		[1.5,2.08,-2.215,.12,1.6,1.97],
		[-1.325,1.78,5.69,.45,2.2,.13],[1.325,1.78,5.69,.45,2.2,.13]]:
		G.collider(self,Vector3(row[0],row[1],row[2]),Vector3(row[3],row[4],row[5]))
	# Leave real openings for the four moving tire colliders.
	for side in [-1,1]:
		for span in [[-3.2,-2.8],[-1.32,-1.23],[3.22,3.82],[5.30,5.68]]:
			G.collider(self,Vector3(side*1.477,.87,(span[0]+span[1])*.5),Vector3(.159,.84,span[1]-span[0]))
		G.collider(self,Vector3(side*1.47,.566,.995),Vector3(.18,.25,4.45))
		G.collider(self,Vector3(side*1.5,1.435,4.46),Vector3(.12,.31,2.48))
		G.collider(self,Vector3(side*1.5,2.822,2.115),Vector3(.12,.064,6.69))
		G.collider(self,Vector3(side*1.5,2.08,5.58),Vector3(.12,1.60,.24))
		for z in [-2.06,4.56]:
			G.collider(self,Vector3(side*(1.07 if z<0 else 1.17),.873,z),Vector3(.086,.83,1.48))
			G.collider(self,Vector3(side*1.365,1.28,z),Vector3(.35,.057,1.48))
	var models={}
	shell = CAM.instantiate()
	add_child(shell)
	for n in shell.find_children("*","Node3D"):
		if n.name.begins_with("Wheel_"):
			models[String(n.name).trim_prefix("Wheel_")]=n
		if n.name in [&"SideDoor",&"TailDoor"]:
			var i=0 if n.name==&"SideDoor" else 1
			doors[i]=n
			leaf_hits[i]=G.collider(self,Vector3.ZERO,Vector3.ONE)
		if n is MeshInstance3D:
			var mat = n.mesh.surface_get_material(0)
			var key = mat.resource_name if mat else ""
			if key in PALETTE:
				var m=G.paint(PALETTE[key])
				if key in ["Porcelain","Belt","Nickel","Rim","Trim","Rubber"]:
					var mode={"Nickel":"alloy","Rim":"alloy","Rubber":"rubber","Trim":"alloy"}.get(key,"enamel")
					m=G.finish(PALETTE[key],mode)
				if key in ["Glass","Lens"]:
					m=glass if key=="Glass" else cover
					n.cast_shadow=0
				if key=="Lamp":
					m.emission_enabled=true
					m.emission=Color("fff1c1")
				if n.name.begins_with("Headlight"):
					m=m.duplicate()
					lenses.append(m)
				n.material_override=m
	dash=G.group(self,Vector3(0,0,0))
	mirrors=preload("res://scripts/Mirrors.gd").new()
	add_child(mirrors)
	add_child(refinery)
	cockpit=preload("res://scripts/Cockpit.gd").new()
	dash.add_child(cockpit)
	cockpit.build(self)
	km=cockpit.fascia
	cluster=cockpit.cluster
	steer=cockpit.wheel
	G.part(dash,Vector3(0,.694,1.25),Vector3(2.1,.022,8.72),"a47256","oak",0.004)
	for side in [-1,1]:
		for seg in [[-2.966,.287],[1.245,5.12],[5.458,.304]]:
			G.part(dash,Vector3(1.239*side,.694,seg[0]),Vector3(.378,.022,seg[1]),"a47256","oak",.004)
		G.part(dash,Vector3(1.099*side,.694,4.56),Vector3(.098,.022,1.51),"a47256","oak",.004)
	for i in range(1,10):
		G.box(dash,Vector3((i-5)*.24,.708,1.25),Vector3(.009,.003,8.72),"64473e")
	build_driver_console()
	build_front_trim()
	G.box(dash,Vector3(.01,2.83,-1.66),Vector3(.21,.033,1.38),"fff5da")

	for key in SLOTS:
		var unit=WheelUnit.new()
		unit.setup(self,models[key],key)
		wheels[key]=unit
	for i in 2:hinges.append(preload("res://scripts/DoorHinge.gd").new(self,i))
	build_controls()
	cabin=preload("res://scripts/Cabin.gd").new()
	add_child(cabin)
	reset_car()

signal impact(strength:float)
signal honked
var doors=[null,null]
var leaf_hits=[null,null]
var opening=[1.,1.]
var opened=[true,true]
var controls=[]
var beams=[]
var lenses=[]
var headlights=false
var horn_serial=0
var horn_time=0.
var heave=0.
var pitch_speed=0.
var roll_speed=0.
var contacts=0
var impact_wait=0.
const OPEN_ANGLES=[-PI*.5,deg_to_rad(-110.)]
const CLOSED_ANGLES=[PI*.5,0.]
const LABELS={"aux1":"辅助 A1","aux2":"辅助 A2","seat":"主驾驶座","lamp":"车灯","horn":"喇叭","interior":"室内顶灯","fan":"舱内风扇","side":"侧门","rear":"后门","leave":"离开驾驶位"}
const SEAT=Vector3(-.42,.72,-1.66)

func reset_car():
	if cabin:cabin.reset()
	refinery.opened=false
	transform=Transform3D.IDENTITY
	speed=0.
	driver=0
	heave=0.
	pitch_speed=0.
	roll_speed=0.
	impact_wait=0.
	steer.rotation.z=0
	opened=[true,true]
	opening=[1.,1.]
	headlights=false
	horn_time=0.
	in_sand=false
	contacts=0
	for unit in wheels.values():unit.reset()
	for hinge in hinges:hinge.reset()
	if rig:rig.reset()
	refresh_controls()

func control(key,p,radius,node=null):
	controls.append({"key":key,"p":p,"r":radius,"node":node})

func build_front_trim():
	for x in [-.55,-.282]:
		var pedal=G.group(dash,Vector3(x,.87,-2.491))
		pedal.rotation.x=-.39
		G.part(pedal,Vector3(0,.072,-.072),Vector3(.046,.286,.07),"344451","alloy")
		G.part(pedal,Vector3.ZERO,Vector3(.129,.187,.047),"a19e8e","steel")
		for i in 5:
			G.part(pedal,Vector3(0,i*.031-.062,.026),Vector3(.095,.014,.01),"152f36","rubber",.004)
	G.part(dash,Vector3(-.401,.718,-2.17),Vector3(.831,.019,1.201),"1b363d","rubber",.009)
	for i in 12:
		G.box(dash,Vector3(-.405,.729,-2.561+.057*i),Vector3(.681,.005,.018),"355054")

func build_driver_console():
	# Join the wheel housing to the dash without covering glass or curtain rails.
	var n=G.group(dash)
	n.name="DriverConsole"
	G.part(n,Vector3(-.944,.985,-2.134),Vector3(.289,.55,1.521),"44796f","enamel",.042)
	G.collider(self,Vector3(-.944,1.017,-2.134),Vector3(.289,.612,1.521))
	G.part(n,Vector3(-1.106,1.268,-1.938),Vector3(.64,.069,1.94),"dc9d60","maple",.026)
	G.part(n,Vector3(-1.365,1.335,-1.957),Vector3(.072,.103,1.71),"74492e","oak",.019)
	# Two soft leather panels with contrasting piping for the left elbow.
	G.part(n,Vector3(-.958,1.352,-1.645),Vector3(.293,.113,.769),"824432","hide",.052)
	G.part(n,Vector3(-.958,1.391,-1.645),Vector3(.29,.076,.766),"c68c5d","hide",.034)
	for side in [-1,1]:
		G.part(n,Vector3(-.958+.106*side,1.429,-1.645),Vector3(.005,.003,.665),"fad994","hide",.001)
	# Rubber cup wells, a lidded travel mug and a folded map in the side tray.
	for z in [-2.177,-2.438]:
		G.cyl(n,Vector3(-.985,1.309,z),.119,.022,"a8b8b5",1.,32)
		G.cyl(n,Vector3(-.985,1.321,z),.101,.01,"18323e",1.,32)
	G.cyl(n,Vector3(-.985,1.429,-2.177),.079,.215,"dc8e33",1.10,32)
	G.cyl(n,Vector3(-.985,1.449,-2.177),.087,.101,"235257",1.02,32)
	G.cyl(n,Vector3(-.985,1.548,-2.177),.093,.035,"20343d",1.,32)
	G.part(n,Vector3(-.954,1.57,-2.177),Vector3(.075,.018,.038),"bfc6bb","alloy",.008)
	G.part(n,Vector3(-1.218,1.317,-1.664),Vector3(.189,.033,.63),"173742","rubber")
	for i in 3:
		var page=G.group(n,Vector3(-1.216,1.343+i*.009,-1.71+i*.077))
		page.rotation.y=.04+i*.051
		G.part(page,Vector3.ZERO,Vector3(.142,.009,.288),"efd7a2","hide",.004)
		G.box(page,Vector3(.018,.006,-.036),Vector3(.077,.003,.182),"91b89a")
		G.box(page,Vector3(-.041,.006,.015),Vector3(.019,.003,.21),"be7346")

func build_controls():
	# Levers on each side of the door frames, usable from both sides.
	for i in 2:
		fittings.append(G.group(dash))
		var pos=Vector3(1.495,1.64,-1.155) if i==0 else Vector3(.928,1.61,5.705)
		for signum in [-1,1]:
			var normal=Vector3.RIGHT if i==0 else Vector3.BACK
			var pad=pos+normal*.104*signum
			G.part(fittings[i],pad,Vector3(.075,.41,.17) if i==0 else Vector3(.17,.41,.075),"203949","rubber",0.022)
			var grip=G.part(fittings[i],pad+normal*.063*signum,Vector3(.09,.24,.09),"ffb74d","enamel",0.025)
			control(["side","rear"][i],grip.position,.223,grip)
			controls.back()["fitting"]=i
	for s in [-1,1]:
		var spot=SpotLight3D.new()
		add_child(spot)
		spot.position=Vector3(1.1*s,1.093,-3.65)
		spot.rotation.x=-.105
		spot.light_color=Color("ffe4af")
		spot.light_energy=26.
		spot.light_volumetric_fog_energy=.45
		spot.shadow_enabled=true
		spot.shadow_blur=1.4
		spot.spot_range=44.
		spot.spot_angle=26.
		spot.spot_attenuation=.62
		beams.append(spot)
	G.part(fittings[0],Vector3(1.69,.375,-.51),Vector3(.43,.08,.95),"324951","steel",0.016)
	G.part(fittings[1],Vector3(0,.37,6.02),Vector3(1.49,.08,.39),"324951","steel",0.016)
	for s in [-1,1]:
		G.part(fittings[1],Vector3(.57*s,.421,5.87),Vector3(.073,.078,.43),"24333d","steel").rotation.x=.29
		G.part(fittings[1],Vector3(.67*s,.38,6.21),Vector3(.108,.031,.016),"f2ac43","alloy")
	for j in 4:G.part(fittings[1],Vector3(0,.413,5.918+j*.071),Vector3(1.26,.011,.027),"819596","rubber",.004)

func target(p):
	return aimed_control(p).get("key","")

func aimed_control(p):
	var eye=to_local(p.eye())
	var ray=global_basis.inverse()*p.aim()
	var best=1e8
	var choice={}
	for c in controls:
		if c.has("fitting") and !fittings[c.fitting].visible:continue
		if c.key in ["aux1","aux2"] and !get_parent().utility.console:continue
		if c.key=="seat" and (p.driving() or !p.inside):continue
		if c.key=="leave" and !p.driving():continue
		if !p.inside:
			if c.key not in ["side","rear"] or c.p.z< -2.:continue
			if c.key=="side" and eye.x*signf(c.p.x)<1.:continue
			if c.key=="rear" and eye.z<3.:continue
		var d=c.p-eye
		var depth=d.dot(ray)
		if depth<.03 or depth>2.32:continue
		var error=(d-ray*depth).length()/c.r
		if error<1. and error<best:
			choice=c
			best=error
	return choice

func operate(key):
	match key:
		"lamp":headlights=!headlights
		"side","rear":
			var i=0 if key=="side" else 1
			if !rig or rig.doors[i]>=0:hinges[i].command()
		"interior","fan":
			var index=2 if key=="interior" else 3
			var piece=cabin.pieces[index]
			if !piece.placed or (!piece.on and !get_parent().utility.powered(index)):return
			piece.on=!piece.on
			cabin.refresh(index)
		"horn":
			horn_serial+=1
			sound_horn()
	refresh_controls()

func sound_horn():
	horn_time=.36
	honked.emit()

func refresh_controls():
	cover.set_shader_parameter("illuminated",headlights)
	for i in 2:
		var a=hinges[i].base_angle+lerpf(CLOSED_ANGLES[i],OPEN_ANGLES[i],opening[i])
		doors[i].rotation.y=a
		leaf_hits[i].transform=hinges[i].pose(opening[i])
		beams[i].visible=headlights
	for lens in lenses:
		lens.emission_enabled=headlights
		lens.emission_energy_multiplier=4.0
	for c in controls:
		if !c.node:continue
		var on=headlights if c.key=="lamp" else horn_time>0 if c.key=="horn" else opened[0 if c.key=="side" else 1]
		c.node.rotation.z=.43 if on else -.43
	if cabin:cockpit.refresh()

func _process(dt):
	if horn_time>0:
		horn_time=maxf(0.,horn_time-dt)
		if horn_time==0.:refresh_controls()
	cluster.refresh(self)
	cockpit.refresh()

func controls_tick(dt):
	for i in 2:
		if rig and rig.doors[i]<0:
			opening[i]=0.
			opened[i]=false
		elif !rig or rig.hp[rig.doors[i]]>0:hinges[i].step(dt)
	refresh_controls()

# Stable axle keys are shared by save files, wheel meshes and network snapshots.
func tire_data():
	var result={}
	for key in SLOTS:result[key]=wheels[key].tire.pack()
	return result

func restore_tires(data):
	for key in SLOTS:
		if data.has(key):wheels[key].tire.restore(data[key])

# A future garage/inventory can reclaim the old tire. Refuse duplicate mounts.
func exchange_tire(key:String,item:Tire):
	if !multiplayer.is_server() or absf(speed)>.12 or !wheels.has(key) or !item or !Tire.valid(item.pack()):return null
	for unit in wheels.values():
		if unit.tire==item:return null
	var previous=wheels[key].tire
	wheels[key].tire=item
	return previous

func wheel_snapshot():
	var rows=[]
	for key in SLOTS:rows.append(wheels[key].snapshot())
	return rows

func sync_wheels(data):
	contacts=0
	for i in SLOTS.size():
		var unit=wheels[SLOTS[i]]
		unit.sync(data[i])
		if unit.contact:contacts+=1

func wheel_target(camera):
	var a=camera.global_position
	var q=PhysicsRayQueryParameters3D.create(a,a-camera.global_basis.z*4.5,G.INTERACT_MASK)
	var hit=get_world_3d().direct_space_state.intersect_ray(q)
	if !hit or hit.collider!=self:return null
	var node=shape_owner_get_owner(shape_find_owner(hit.shape))
	return wheels.get(node.get_meta("wheel_slot",""))

# Quarter-car model. Substep the tire contact stiffness at >= 360 Hz.
func suspend(dt):
	var motion=Vector3.FORWARD.rotated(Vector3.UP,rotation.y)*speed
	var space=get_world_3d().direct_space_state
	var center=to_global(Vector3(0,0,MID)).y
	var units=wheels.values()
	var load_ratio=rig.mass/2640. if rig else 0.
	var bias=rig.moment/2640. if rig else Vector3.ZERO
	for unit in units:
		var steer_angle=0.
		if unit.arm<0:
			var angle=steer.rotation.z*.275
			steer_angle=atan(tan(angle)/(1.+unit.mount.x*tan(angle)/6.62))
		unit.steer=move_toward(unit.steer,steer_angle,dt*1.91)
		unit.sample(space,self,motion,dt)
	var steps=maxi(1,ceili(dt*360.))
	var h=dt/steps
	var pitch=rotation.x
	var roll=rotation.z
	var airborne=contacts==0
	for step in steps:
		var accel=-WheelUnit.GRAVITY
		var torque=Vector2.ZERO
		var up=cos(pitch)*cos(roll)
		var correction=0.
		for unit in units:
			var x=unit.mount.x
			var rest=center+cos(pitch)*sin(roll)*x-sin(pitch)*unit.arm+up*Tire.RADIUS
			var body_v=heave-pitch_speed*unit.arm+roll_speed*x
			var force=unit.integrate(h,rest,body_v)
			accel+=force*.25/(1.+load_ratio)
			torque+=Vector2(-unit.arm*force/10.96,x*force*.5)*.25
			correction=maxf(correction,unit.ground-rest-up*WheelUnit.BUMP-.028)
		torque+=Vector2(bias.z*.094,-bias.x*.50)*WheelUnit.GRAVITY
		heave+=accel*h
		# A compressed bump stop transfers the remaining landing impulse.
		if correction>0.:
			center+=correction
			heave=maxf(heave,-.45)
		center+=heave*h
		pitch_speed+=(torque.x-pitch*6.8-pitch_speed*2.1)*h
		roll_speed+=(torque.y-roll*10.-roll_speed*2.7)*h
		pitch=clampf(pitch+pitch_speed*h,-.43,.43)
		roll=clampf(roll+roll_speed*h,-.25,.25)
	rotation=Vector3(pitch,rotation.y,roll)
	position.y=center+sin(pitch)*MID
	contacts=0
	var impact_speed=0.
	for unit in units:
		unit.finish(self,dt)
		if unit.contact:contacts+=1
		impact_speed=maxf(impact_speed,unit.peak_impact)
	if airborne and impact_speed>6.:shock(impact_speed*1.55)

func shock(strength):
	if impact_wait<=0 and strength>3.:
		impact_wait=.48
		impact.emit(strength)

func drive(dt:float,axes:Vector2):
	controls_tick(dt)
	impact_wait-=dt
	var cap=14.+GameState.motor*3.
	var util=get_parent().utility
	cap*=util.factor()
	if rig:cap/=1.+(rig.overhang.x+rig.overhang.y)*.065
	in_sand=false
	for patch in GameState.sand_patches():
		if absf(position.z-patch.y)<3.5 and absf(position.x-patch.x)<2.65:
			in_sand=true
			cap=minf(cap,5.5)
	# Resolve gravity along the slope under power. Idle braking holds a slope.
	var grade=sin(rotation.x) if contacts>0 else 0.
	var requested=-axes.y*(cap if axes.y<0 else 6.)-absf(axes.y)*grade*7.
	if util.factor()<=0:requested=0.
	var decel=20. if requested*speed<0 or !driver else 8.
	var previous=speed
	if requested*speed>=0 and driver:
		decel=maxf(.5,decel*maxf(.2,util.factor())-signf(requested)*grade*9.8)
	if rig and rig.mass>0:decel/=1.+rig.mass/2640.
	speed=move_toward(speed,requested,dt*decel)
	var turn=-axes.x*(.39-.15*absf(speed)/maxf(1.,cap))
	rotation.y=lerp_angle(rotation.y,turn,minf(1,dt*5))
	steer.rotation.z=-axes.x*.61
	var before=position
	position+=Vector3.FORWARD.rotated(Vector3.UP,rotation.y)*speed*dt
	var wall=4.06-5.25*absf(sin(rotation.y))
	if rig:wall-=rig.overhang[0 if position.x<0 else 1]
	if absf(position.x)>wall:
		position.x=clampf(position.x,-wall,wall)
		if position.x*speed*turn<0:
			if rig:rig.strike(signf(position.x),absf(speed))
			shock(absf(speed)*.83)
			speed=move_toward(speed,0.,dt*33.)
	if position.z<GameState.END_Z or position.z>GameState.START_Z:
		position.z=clampf(position.z,GameState.END_Z,GameState.START_Z)
		shock(absf(speed))
		speed=0.
	if rig and speed!=0. and rig.obstacle(before):
		position=before
		shock(absf(speed))
		speed=0.
	roll_speed+=clampf(-turn*speed*.19,-1.5,1.5)*dt*(1.+(rig.moment.y/2050. if rig else 0.))
	pitch_speed-=(speed-previous)*.023
	suspend(dt)
	var distance=Vector2(position.x-before.x,position.z-before.z).length()
	GameState.fuel=maxf(0.,GameState.fuel-distance*GameState.fare()/GameState.DISTANCE*(1.+(rig.mass/2100. if rig else 0.)))
	GameState.parked=absf(speed)<.12
