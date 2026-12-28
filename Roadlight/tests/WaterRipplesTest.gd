extends Node3D
# Headless deterministic test with real NZ elevation, shoreline maps and water meshes.
class WaterMap:
	extends "res://scripts/MapNZ.gd"
	func _ready():
		add_child(sun)
		cloud_state=CLOUD_PRESETS.fair.duplicate()
		_load_data()
		_build_water()
	func _process(_dt):pass

class Axle:
	extends CharacterBody3D
	var wheels={}
	var wheel_installed={}

var failed=0
var count=0
var r
var paused=false

func check(ok,label):
	count+=1
	if !ok:failed+=1
	print("PASS " if ok else "FAIL ",label)

func step(n=1):
	for i in n:r._physics_process(1./60.)

func _ready():
	var m=WaterMap.new()
	add_child(m)
	var cam=Camera3D.new()
	add_child(cam)
	cam.position=Vector3(-642,-4.,18.4)
	cam.current=true
	r=m.ripples
	r.set_physics_process(false)
	step()
	var c=Vector2(-642,18.4)
	var lake=r.surface(c)
	var y=lake.y
	var p=Vector3(c.x,y,c.y)
	check(lake.channel==1 and absf(lake.mat.get_shader_parameter("tide_offset")+m.water_levels.waka-y)<.001,"Waka shader and contact tide match")
	check(r.surface(Vector2.ZERO).is_empty(),"town is dry")
	var river_found=false
	for channel in m.meta.water.rivers:
		for point in channel.pts:
			var sample=r.surface(Vector2(point[0],point[1]))
			if sample.has("mat") and sample.mat.get_shader_parameter("mode")==3:
				river_found=true
				break
		if river_found:break
	check(river_found,"terrain-following channel has a water surface")
	var actor=preload("res://scripts/PlayerController.gd").new()
	actor.inside=false
	add_child(actor)
	actor.position=p+Vector3.UP
	step()
	actor.position.x+=.8
	step()
	check(r.waves.is_empty(),"walking above water stays dry")
	actor.position.y=y-.12
	step()
	check(r.waves.size()==1,"landing generates one pulse")
	step(150)
	check(r.waves.is_empty() and lake.mat.get_shader_parameter("wake_count")==0,"standing is silent and old shader data expires")
	for i in 36:
		actor.position.x+=.05
		step()
	check(r.waves.size()==2 and r.tracks[actor].wake_len>1.7,"walking creates small step rings plus a growing V wake")
	check(lake.mat.get_shader_parameter("trail_count")==1 and r.tracks[actor].wake_dir.x>.99,"V is aligned with travel")
	check(lake.mat.get_shader_parameter("wake_count")==2 and m.water_mats[0].get_shader_parameter("wake_count")==0,"disturbance stays on its own water body")
	paused=true
	var age=r.waves[0].age
	step(30)
	check(age==r.waves[0].age,"offline pause freezes waves")
	paused=false
	actor.position.y=y+.6
	step()
	check(r.waves.size()==3,"leaving water makes a final ripple")
	actor.free()
	check(r.tracks.is_empty() and r.bodies.is_empty(),"removed bodies release their contacts")
	step(151)
	var box=RigidBody3D.new()
	box.freeze=true
	add_child(box)
	var hit=CollisionShape3D.new()
	hit.shape=BoxShape3D.new()
	hit.shape.size=Vector3(.8,.27,.5)
	box.add_child(hit)
	p.y=lake.y
	box.position=p+Vector3.UP*.31
	step()
	box.rotation.z=PI*.5
	step()
	check(r.waves.size()==1,"a rotating held box touches water with its long side")
	for i in 15:
		box.position.z+=.05
		step()
	check(r.waves.size()==1 and r.tracks[box].wake_dir.y>.99 and lake.mat.get_shader_parameter("trail_count")==1,"dragging cargo leaves a V wake without duplicate rings")
	box.position=p+Vector3.UP
	step(150)
	box.position=p-Vector3.UP
	step()
	check(r.waves.size()==1 and r.waves[0].power>.7,"fast crossing in one tick splashes")
	box.position.x+=.85
	step()
	check(r.waves.size()==1,"fully submerged objects do not trail surface rings")
	box.position.x+=35.
	box.position.y=y
	step()
	check(r.waves.size()==1,"teleports do not splash")
	box.free()
	step(150)
	var car=Axle.new()
	add_child(car)
	var unit=preload("res://scripts/WheelUnit.gd").new()
	car.add_child(unit)
	unit.hub=Node3D.new()
	unit.add_child(unit.hub)
	car.wheels.LF=unit
	p.y=lake.y
	car.position=p+Vector3.UP*.8
	step()
	unit.hub.position.y=-.5
	step()
	check(r.waves.size()==1,"wheel hub follows suspension into water")
	car.wheel_installed.LF=false
	step()
	check(!r.tracks.has(unit),"detached wheel stops emitting")
	car.free()
	for i in 50:r._pulse(lake.mat,c,.4)
	step()
	check(r.waves.size()==r.LIMIT and lake.mat.get_shader_parameter("wake_data").size()==r.LIMIT,"many hits have a bounded shader budget")
	print("RIPPLE TEST ",count," checks, failures=",failed)
	get_tree().quit(1 if failed else 0)
