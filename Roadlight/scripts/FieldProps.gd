extends Node3D
# IDs 0..255 belong to cargo, 256..257 to hinges. Scene props are deterministic.
const G=preload("res://scripts/Geo.gd")
const FIRST=260
const STRIDE=11
var bodies={}
var homes={}
var changed={}
var authority=false

func make(title,at,kg,size,cylinder=false,requested_id=-1):
	var b=preload("res://scripts/Movable.gd").new()
	var id=FIRST+bodies.size() if requested_id<0 else requested_id
	b.set_meta("pid",id)
	b.set_meta("title",title)
	b.set_meta("holder",0)
	b.collision_layer=4
	b.collision_mask=G.INTERACT_MASK|G.SECURED_LAYER
	b.freeze=true
	b.mass=kg
	b.continuous_cd=true
	b.max_contacts_reported=4
	b.angular_damp=.72
	b.linear_damp=.16
	b.physics_material_override=PhysicsMaterial.new()
	b.physics_material_override.friction=.72
	b.physics_material_override.bounce=.085
	add_child(b)
	b.position=at
	if cylinder:
		var hit=CollisionShape3D.new()
		hit.shape=CylinderShape3D.new()
		hit.shape.radius=size.x*.5
		hit.shape.height=size.y
		b.add_child(hit)
	else:G.collider(b,Vector3.ZERO,size)
	bodies[id]=b
	homes[id]=b.transform
	return b

func _ready():
	for stop in GameState.STOPS+1:
		var base=Vector3.ZERO
		if stop==0:base=Vector3.ZERO
		elif stop==1:base=GameState.station_position(1)
		elif stop==2:base=GameState.station_position(2)
		else:base=Vector3(120.0,0.0,-20.0)
		base.y=GameState.height_at(base.x,base.z)
		barrel(base+Vector3(6.92,.452,-2.78))
		cone(base+Vector3(5.14,.343,-3.84))
		cone(base+Vector3(5.14,.343,-5.08))
		var board=make("木跳板",base+Vector3(7.89,.066,-2.12),6.,Vector3(.61,.125,2.43))
		for i in [-1,0,1]:
			G.part(board,Vector3(i*.203,0,0),Vector3(.199,.116,2.428),"b77c48" if i else "d69752","oak",.012)
			for side in [-1,1]:G.cyl(board,Vector3(i*.203,.058,side*1.04),.019,.008,"344a52")
		for side in [-1,1]:
			G.part(board,Vector3(0,0,1.124*side),Vector3(.618,.124,.084),"39565a","steel",.009)
		if stop:
			for i in 3:
				for z in [-1,1]:
					crate(base+Vector3(14+i*1.22,.54,z*8.6))

func barrel(at):
	var b=make("空油桶",at,10.,Vector3(.66,.9,.66),true)
	G.cyl(b,Vector3.ZERO,.313,.88,"197975",1.,40).material_override=G.finish("21756c","enamel")
	for y in [-.426,-.205,.205,.426]:
		G.cyl(b,Vector3.UP*y,.33,.048,"2d4047",1.,40).material_override=G.finish("304753","steel")
	G.cyl(b,Vector3.ZERO,.315,.265,"ffd075",1.,40)
	G.cyl(b,Vector3.UP*.444,.29,.012,"3f6469",1.,40)
	G.cyl(b,Vector3(.154,.453,0),.051,.028,"b7b6a4")
	for i in 4:
		var ring=G.group(b)
		ring.rotation.y=i*PI/2
		G.box(ring,Vector3(0,0,.316),Vector3(.105,.105,.009),"344753").rotation.z=PI/4

func cone(at):
	var b=make("反光路锥",at,1.6,Vector3(.49,.075,.49))
	b.get_child(0).position.y=-.304
	G.part(b,Vector3(0,-.304,0),Vector3(.49,.075,.49),"274250","rubber",.026)
	var points=PackedVector3Array()
	for level in [0,1]:
		for i in 12:
			var radius=.047 if level else .182
			points.append(Vector3(radius*cos(i*PI/6),-.27+level*.61,radius*sin(i*PI/6)))
	var hit=CollisionShape3D.new()
	var hull=ConvexPolygonShape3D.new()
	hull.points=points
	hit.shape=hull
	b.add_child(hit)
	b.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass=Vector3(0,-.19,0)
	G.cyl(b,Vector3.UP*.035,.182,.61,"f17126",.258,32)
	for h in [.02,.235]:
		var radius=.185-(h+.22)*.221
		G.cyl(b,Vector3.UP*h,radius,.10,"fff1ce",1.-.0221/radius,32)

func crate(at):
	var b=make("周转木箱",at,21.,Vector3(1.17,1.07,1.21))
	G.part(b,Vector3.ZERO,Vector3(1.17,1.02,1.17),"ab7046","oak",.032)
	for k in [-.34,.34]:
		G.part(b,Vector3(k,0,0),Vector3(.1,1.07,1.21),"583e32","hide",.019)
	for y in [-.35,.35]:
		G.part(b,Vector3(0,y,0),Vector3(1.18,.111,1.19),"d1965c","oak",.012)

func reset(active):
	authority=active and multiplayer.is_server()
	changed.clear()
	for id in bodies.keys():
		var b=bodies.get(id)
		if !is_instance_valid(b):
			bodies.erase(id)
			homes.erase(id)
			continue
		b.set_meta("holder",0)
		b.freeze=true
		rest(id)
		b.freeze=!authority or !b.visible
		b.sleeping=true

func rest(id):
	var b=bodies[id]
	b.transform=homes[id]
	b.linear_velocity=Vector3.ZERO
	b.angular_velocity=Vector3.ZERO
	b.gravity_scale=1.
	b.angular_damp=.72

func tick():
	for id in bodies.keys():
		var b=bodies.get(id)
		if !is_instance_valid(b):
			bodies.erase(id);homes.erase(id);continue
		if b.visible and (b.position.y<GameState.height_at(b.position.x,b.position.z)-16. or b.position.x<GameState.WORLD_MIN_X or b.position.x>GameState.WORLD_MAX_X or b.position.z<GameState.WORLD_MIN_Z or b.position.z>GameState.WORLD_MAX_Z):
			rest(id)

# A sparse full snapshot: no reliance on delivery of a previous UDP frame.
func pack():
	var bytes=PackedByteArray()
	for id in bodies.keys():
		var b=bodies.get(id)
		if !is_instance_valid(b):
			bodies.erase(id);homes.erase(id);continue
		if !b.visible:continue
		if b.position.distance_squared_to(homes[id].origin)<.0001 and absf(b.quaternion.w)>.99995:continue
		var i=bytes.size()
		bytes.resize(i+STRIDE)
		bytes[i]=id-FIRST
		var pos=b.position+Vector3(0,0,270)
		for j in 3:bytes.encode_s16(i+1+j*2,clampi(roundi(pos[j]*100),-32768,32767))
		var q=b.quaternion
		for j in 4:bytes.encode_s8(i+7+j,roundi([q.x,q.y,q.z,q.w][j]*127))
	return bytes

func sync(bytes):
	if bytes.size()%STRIDE:return
	var seen={}
	for i in range(0,bytes.size(),STRIDE):
		var id=FIRST+bytes[i]
		if !bodies.has(id):continue
		var pos=Vector3(0,0,-270)
		for j in 3:pos[j]+=bytes.decode_s16(i+1+j*2)*.01
		var q=Quaternion(bytes.decode_s8(i+7),bytes.decode_s8(i+8),bytes.decode_s8(i+9),bytes.decode_s8(i+10))
		if q.length_squared()<1.:continue
		seen[id]=true
		bodies[id].transform=Transform3D(Basis(q.normalized()),pos)
		if authority:bodies[id].sleeping=false
	for id in changed:
		if bodies.has(id) and !seen.has(id):rest(id)
	changed=seen
