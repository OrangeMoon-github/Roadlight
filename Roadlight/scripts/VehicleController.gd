extends CharacterBody3D
const G = preload("res://scripts/Geo.gd")
const CAM = preload("res://assets/Camper.glb")
const PALETTE = {"Rubber":"222739","Trim":"274450","Belt":"15908b","Tail":"ee4933","Porcelain":"fff0cd","Rim":"e39a52","Lamp":"fff4c2","Glass":"428e9f"}
var wheels=[]
var speed := 0.0
var driver := 1
var in_sand=false
var dash
var steer
var km
var shell


func _ready():
	collision_layer = 2
	collision_mask = 0
	G.collider(self,Vector3(0,1.53,0),Vector3(2.31,2.93,6.5))
	# Open rear leaf and side panel are physical even while parked.
	var leaf=G.collider(self,Vector3(-1.082,1.73,4.09),Vector3(.13,2.08,1.60))
	leaf.rotation.y=-deg_to_rad(20)
	G.collider(self,Vector3(1.263,1.73,.5),Vector3(.12,2.08,1))
	shell = CAM.instantiate()
	add_child(shell)
	for n in shell.find_children("*","Node3D"):
		if n.name.begins_with("Wheel_"):
			wheels.append(n)
		if n is MeshInstance3D:
			var mat = n.mesh.surface_get_material(0)
			var key = mat.resource_name if mat else ""
			if key in PALETTE:
				var m=G.paint(PALETTE[key])
				if key=="Glass":
					m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color.a=.125
					n.cast_shadow=0
				if key=="Lamp":
					m.emission_enabled=true
					m.emission=Color("fff1c1")
				n.material_override=m
	dash=G.group(self,Vector3(0,0,0))
	G.box(dash,Vector3(0,1.377,-2.89),Vector3(2.02,.165,.49),"29414a")
	G.box(dash,Vector3(0,1.288,-2.84),Vector3(2.03,.09,.46),"d68949")
	steer=G.group(dash,Vector3(-.42,1.53,-2.51))
	steer.rotation.x=-.44
	var ring=TorusMesh.new()
	ring.inner_radius=.22
	ring.outer_radius=.284
	G.shape(steer,ring,Vector3.ZERO,Vector3.ONE,"263340").rotation.x=PI/2
	G.box(steer,Vector3.ZERO,Vector3(.504,.07,.046),"263340")
	G.box(steer,Vector3(0,-.112,0),Vector3(.066,.22,.046),"263340")
	G.cyl(steer,Vector3.ZERO,.098,.096,"d78b4c").rotation.x=PI/2
	G.box(dash,Vector3(.22,1.511,-2.718),Vector3(.543,.22,.08),"152535")
	km=G.sign_text(dash,Vector3(.22,1.51,-2.671),"00  KM/H","78f6cf",.09)
	G.box(dash,Vector3(0,.694,-.28),Vector3(1.94,.022,5.47),"a47256")
	for i in range(7):
		G.box(dash,Vector3((i-3)*.24,.708,-.28),Vector3(.009,.003,5.47),"64473e")
	G.box(dash,Vector3(-.78,.89,-1.32),Vector3(.447,.42,.86),"255058")
	G.box(dash,Vector3(-.78,1.127,-1.32),Vector3(.49,.075,.94),"fab155")
	G.sign_text(dash,Vector3(-.546,.90,-1.32),"TRADE","fff4cc",.117,PI/2)
	G.box(dash,Vector3(.01,2.83,0),Vector3(.21,.033,2.8),"fff5da")

func _process(delta):
	for n in wheels:
		n.rotate_x(-speed*delta/.405)
	km.text="%02d  KM/H" % roundi(speed*3.6)

func drive(dt: float, axes: Vector2):
	if GameState.parked:
		return
	var cap := 14.0 + GameState.motor * 3
	if GameState.fuel<=0:
		cap=4
	in_sand=false
	for patch in GameState.sand_patches():
		if absf(position.z-patch.y)<3.5 and absf(position.x-patch.x)<2.65:
			in_sand=true
			cap=minf(cap,5.5)
			speed=minf(speed,cap)
	var accel := 7.0 if axes.y < 0 else (21.0 if axes.y>0 else 4.0)
	speed=move_toward(speed,cap if axes.y<0 else 0.0,dt*accel)
	var steer_angle := -axes.x * (.39-.18*speed/cap)
	if absf(position.x)>3.05 and signf(axes.x)==signf(position.x):
		steer_angle=0
	rotation.y=lerp_angle(rotation.y,steer_angle,minf(1,dt*4))
	steer.rotation.z=-axes.x*.6
	var before := position.z
	velocity=-basis.z*speed
	move_and_slide()
	position.x=clampf(position.x,-3.34,3.34)
	var ray=PhysicsRayQueryParameters3D.create(position+Vector3.UP,position+Vector3.DOWN*2,1)
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		position.y=hit.position.y
	position.z=maxf(-GameState.DISTANCE,position.z)
	GameState.fuel=maxf(0,GameState.fuel-(before-position.z)*GameState.fare()/GameState.DISTANCE)
	if position.z<=-GameState.DISTANCE:
		speed=0
		rotation.y=0
		GameState.parked=true
		GameState.leg+=1
