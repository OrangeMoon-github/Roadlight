extends Node3D
const G=preload("res://scripts/Geo.gd")
const Packing=preload("res://scripts/Packing.gd")
static var TYPES = [preload("res://data/alloy.tres"),preload("res://data/coil.tres"),preload("res://data/motor.tres")]+Packing.catalogue()
const LoadBody=preload("res://scripts/LoadBody.gd")
const TILE=.295
var goods={}
var stations=0
signal damaged(id,kind,at,previous,current)
var muted_markers={}
signal destroyed(id:int,kind:int,where:Vector3)
static func dimensions(k):
	var d=TYPES[k]
	return Vector3(d.footprint.x*TILE-.025,d.height,d.footprint.y*TILE-.025)

var start_points = {}
var labels = {}

const Models=preload("res://scripts/CargoMesh.gd")
static func model(parent,k):
	if k>=3:return Packing.crate(parent,k,dimensions(k))
	return Models.instance(parent,k,dimensions(k),TYPES[k].color)

static func weight(k):
	if k<3:return [3.5,2.1,8.][k]
	if k>=Packing.ENGINE and k<=Packing.CELL:return [92.,138.,13.][k-Packing.ENGINE]
	var def=preload("res://scripts/Installables.gd").furniture_def(Packing.piece_id(k))
	return def.kg+[.5,1.,2.][int(def.crate)]

func populate(station):
	if stations & (1<<station):return
	stations |= 1<<station
	if station==0:
		for k in 3:create(k,k,Vector3(3.4+.75*k,.36,-.55+k*1.24))
		return
	var rand=RandomNumberGenerator.new()
	rand.seed=GameState.seed_id+station*107
	var list = [Vector2(6.6,-.5),Vector2(8,3.7),Vector2(9,-4),Vector2(13,2),Vector2(14,-3),Vector2(17,5),Vector2(17,-5),Vector2(18,0),Vector2(7.4,-8),Vector2(11,8)]
	var base=GameState.station_position(station)
	for i in (10 if GameState.scenic else 7):
		var k=rand.randi_range(0,2)
		if i<3:
			k=i
		var px=base.x+list[i].x+rand.randf_range(-.49,.49)
		var pz=base.z+list[i].y+rand.randf_range(-.61,.61)
		var py=GameState.height_at(px,pz)+.36
		create(station*10+i,k,Vector3(px,py,pz))

func create(id,k,p):
	var rb=LoadBody.new()
	add_child(rb)
	rb.position=p
	rb.collision_layer=4
	rb.collision_mask=G.INTERACT_MASK|G.SECURED_LAYER
	rb.mass=weight(k)
	rb.freeze=!multiplayer.is_server()
	rb.continuous_cd=true
	rb.max_contacts_reported=6
	rb.contact_monitor=true
	var grip=PhysicsMaterial.new()
	grip.friction=4.2
	grip.bounce=.02
	grip.rough=true
	rb.physics_material_override=grip
	rb.angular_damp=3.0
	rb.linear_damp=.82
	rb.set_meta("kind",k)
	rb.set_meta("holder",0)
	rb.set_meta("cid",id)
	rb.damaged.connect(damaged.emit)
	G.collider(rb,Vector3.ZERO,dimensions(k))
	model(rb,k)
	var l=G.sign_text(self,p+Vector3.UP*.62,"◆",TYPES[k].color.to_html(false),.095)
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size=5
	l.visibility_range_end=24
	labels[id]=l
	goods[id]=rb
	start_points[id]=p
	return rb

func _process(_dt):
	for i in goods:
		var b=goods[i]
		labels[i].position=b.position+Vector3.UP*.58
		labels[i].visible=b.get_meta("holder")==0 and !muted_markers.has(i)

func remove(id):
	if goods.has(id):
		goods[id].collision_layer=0
		goods[id].queue_free()
		goods.erase(id)
		labels[id].queue_free()
		labels.erase(id)
		start_points.erase(id)

func clear_all():
	stations=0
	muted_markers.clear()
	for i in goods.keys():
		remove(i)

func tick():
	for id in goods.keys():
		var b=goods[id]
		if (b.hp<=0 and !Packing.is_package(b.get_meta("kind"))) or b.position.y< -4:
			destroyed.emit(id,b.get_meta("kind"),b.position)
			remove(id)

func free_id():
	for id in range(40,256):
		if !goods.has(id):return id
	return -1

# World positions are signed centimetres with Z relative to mid-route.
# Smallest collision boxes are 27 cm. Quaternion components use signed bytes.
const STRIDE=17
func pack():
	var bytes=PackedByteArray()
	bytes.resize(goods.size()*STRIDE)
	var i=0
	for id in goods:
		var b=goods[id]
		bytes[i]=id
		bytes[i+1]=b.get_meta("kind")
		bytes[i+2]=b.hp
		bytes.encode_u32(i+3,b.get_meta("holder"))
		var pos=b.position+Vector3(0,0,270)
		for j in 3:bytes.encode_s16(i+7+j*2,clampi(roundi(pos[j]*100),-32768,32767))
		var q=b.quaternion
		for j in 4:bytes.encode_s8(i+13+j,roundi([q.x,q.y,q.z,q.w][j]*127))
		i+=STRIDE
	return bytes

func sync(bytes:PackedByteArray):
	if bytes.size()%STRIDE!=0:return
	var live=[]
	for i in range(0,bytes.size(),STRIDE):
		var id=bytes[i]
		var p=Vector3.ZERO
		for j in 3:p[j]=bytes.decode_s16(i+7+j*2)*.01
		p.z-=270
		var q=Quaternion(bytes.decode_s8(i+13),bytes.decode_s8(i+14),bytes.decode_s8(i+15),bytes.decode_s8(i+16))
		live.append(id)
		if goods.has(id) and goods[id].get_meta("kind")!=bytes[i+1]:remove(id)
		if !goods.has(id):create(id,bytes[i+1],p)
		goods[id].transform=Transform3D(Basis(q.normalized()),p)
		goods[id].hp=bytes[i+2]
		goods[id].set_meta("holder",bytes.decode_u32(i+3))
	for id in goods.keys():
		if id not in live:remove(id)
