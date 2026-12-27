extends Node3D
const G=preload("res://scripts/Geo.gd")
const Cargo=preload("res://scripts/CargoSystem.gd")
const TILE=Cargo.TILE
var COLS=8
var ROWS=8
var COUNT=COLS*ROWS
var FLOOR=.711
var FRONT=2.69
var WIDTH=COLS*TILE
var DEPTH=ROWS*TILE
var cells=PackedInt32Array()
var loads={}
var installed={}
var area
var selection
var phantom
var valid_mat
var invalid_mat
signal damaged(id,kind,at,previous,current)
signal broken(kind:int,where:Vector3)

var module_id=0
var excluded=[]
func configure(id,at,cols,rows):
	module_id=id
	COLS=cols
	ROWS=rows
	COUNT=cols*rows
	WIDTH=cols*TILE
	DEPTH=rows*TILE
	FRONT=-DEPTH*.5
	FLOOR=0.
	position=at

func _ready():
	cells.resize(COUNT)
	cells.fill(-1)
	area=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(WIDTH,DEPTH)
	area.mesh=plane
	area.position=Vector3(0,FLOOR+.007,FRONT+DEPTH*.5)
	area.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/cargo_area.gdshader")
	mat.set_shader_parameter("cells",Vector2(COLS,ROWS))
	area.material_override=mat
	area.hide()
	add_child(area)
	selection=G.group(self)
	phantom=G.box(selection,Vector3.ZERO,Vector3.ONE,"62ffe5")
	valid_mat=tint("58ffb8")
	invalid_mat=tint("ff4831")
	selection.hide()

func tint(color):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(color,.5)
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test=true
	return m

func at(i):
	return Vector3((i%COLS+.5)*TILE-WIDTH*.5,FLOOR,FRONT+(i/COLS+.5)*TILE)

func code(i):
	return "%c%d"%[65+i%COLS,1+i/COLS]

# M2 and M3 used two separate 2x8 racks. Preserve each footprint and side.
func legacy_cell(i):
	return (i%16)/2*COLS+i%2+(COLS-2 if i>=16 else 0)

func size_of(k,angle):
	var s=Cargo.TYPES[k].footprint
	return Vector2i(s.y,s.x) if angle%2 else s

func space(i,k,angle):
	var footprint=size_of(k,angle)
	if i<0 or i>=COUNT or i%COLS+footprint.x>COLS or i/COLS+footprint.y>ROWS:return []
	var list=[]
	for z in footprint.y:
		for x in footprint.x:list.append(i+x+z*COLS)
	return list

func center(i,k,angle):
	var s=size_of(k,angle)
	return at(i)+Vector3((s.x-1)*TILE*.5,Cargo.TYPES[k].height*.5,(s.y-1)*TILE*.5)

func _build():
	var par=get_parent()
	if par and par.has_method("affected"):return par
	return par.rig if par else null

func fits(i,k,angle):
	var list=space(i,k,angle)
	if list.is_empty():return false
	var bld=_build()
	if bld:
		var size=Cargo.dimensions(k)
		if angle%2:size=Vector3(size.z,size.y,size.x)
		var c_local=transform*center(i,k,angle)
		var box=AABB(c_local-size*.5,size)
		if bld.affected(box.grow(.009)):return false
	for cell in list:
		if cells[cell]!=-1 or cell in excluded:return false
	return true

func can_reach(p):
	var bld=_build()
	if module_id:
		var uid=String(get_meta("owner_uid",""))
		if uid!="" and bld and bld.has_method("can_reach_grid"):
			return bld.can_reach_grid(p,uid)
		if p.driving() or global_position.distance_to(p.eye())>5.6:return false
		return p.inside and !p.roof
	if p.inside:return !p.roof
	var car=get_parent()
	if car and car.rig and car.rig.has_method("near_open_door_local"):
		var local_eye=car.to_local(p.eye())
		return car.rig.near_open_door_local(local_eye)
	return false

# A raised lid can obscure the floor several tiles behind the actual load.
func pointed_load(p):
	if p.driving() or loads.is_empty() or !can_reach(p):return -1
	var eye=to_local(p.eye())
	var end=eye+global_basis.inverse()*p.aim()*4.6
	var closest=INF
	var result=-1
	for i in loads:
		var d=loads[i]
		var size=Cargo.dimensions(d.kind)
		if d.turn%2:size=Vector3(size.z,size.y,size.x)
		var bounds=AABB(installed[i].position-size*.5,size)
		var hit=bounds.intersects_segment(eye,end)
		if hit!=null and eye.distance_squared_to(hit)<closest:
			closest=eye.distance_squared_to(hit)
			result=i
	if result>=0:
		var ray=PhysicsRayQueryParameters3D.create(p.eye(),p.eye()+p.aim()*sqrt(closest),G.INTERACT_MASK)
		if !get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return -1
	return result

# Intersect the camera ray with the rear storage floor in vehicle coordinates.
# Both preview and host validation call this method, using their own transforms.
func aim(p,k,angle):
	var a=to_local(p.eye())
	var ray=global_basis.inverse()*p.aim()
	if ray.y>=-.025:return -1
	var t=(FLOOR-a.y)/ray.y
	if t<0 or t>4.6:return -1
	var hit=a+ray*t
	if hit.z<FRONT or hit.z>FRONT+DEPTH or absf(hit.x)>WIDTH*.5:return -1
	if !can_reach(p):return -1
	if module_id:
		var raycast=PhysicsRayQueryParameters3D.create(p.eye(),to_global(hit)+Vector3.UP*.035,1|2|8)
		if get_world_3d().direct_space_state.intersect_ray(raycast):return -1
	var s=size_of(k,angle)
	var rel=(hit-at(0))/TILE
	var row=clampi(roundi(rel.z-(s.y-1)*.5),0,ROWS-s.y)
	var col=clampi(roundi(rel.x-(s.x-1)*.5),0,COLS-s.x)
	return row*COLS+col

func height_at(point):
	var col=floori((point.x+WIDTH*.5)/TILE)
	var row=floori((point.z-FRONT)/TILE)
	if col<0 or col>=COLS or row<0 or row>=ROWS:return 0.
	var anchor=cells[row*COLS+col]
	return 0. if anchor<0 else Cargo.TYPES[loads[anchor].kind].height

func preview(p,goods):
	selection.hide()
	area.visible=p.held in goods and can_reach(p)
	if !area.visible:return -1
	var k=goods[p.held].get_meta("kind")
	var i=aim(p,k,p.turn)
	if i<0:return -1
	selection.show()
	selection.position=center(i,k,p.turn)
	selection.rotation.y=p.turn*PI*.5
	phantom.scale=Cargo.dimensions(k)
	phantom.material_override=valid_mat if fits(i,k,p.turn) else invalid_mat
	return i

func put(i,k,angle=0,hp=100):
	if k<0 or k>=Cargo.TYPES.size() or hp<0 or (hp==0 and !Cargo.Packing.is_package(k)) or !fits(i,k,angle):return false
	for cell in space(i,k,angle):cells[cell]=i
	loads[i]={"kind":k,"turn":angle,"hp":hp}
	var n=Cargo.model(self,k)
	n.position=center(i,k,angle)
	n.rotation.y=angle*PI*.5
	# Hands pick the footprint via pointed_load, dynamic bodies hit the real case.
	var solid=G.wall(n,Vector3.ZERO,Cargo.dimensions(k))
	solid.collision_layer=G.SECURED_LAYER
	solid.collision_mask=0
	solid.name="Secured"
	installed[i]=n
	EventBus.cargo_installed.emit(0,i,k)
	return true

func erase(i):
	if i not in loads:return
	for j in COUNT:
		if cells[j]==i:cells[j]=-1
	installed[i].get_node("Secured").collision_layer=0
	installed[i].queue_free()
	installed.erase(i)
	loads.erase(i)

func clear_all():
	for i in loads.keys():erase(i)
	selection.hide()
	area.hide()

func shock(strength):
	if strength<=2.:return
	for i in loads.keys():
		var d=loads[i]
		var before=d.hp
		d.hp=Cargo.Packing.strike(get_parent().cabin,d.kind,d.hp,ceili((strength-2.)*3.5))
		if before!=d.hp:damaged.emit(-1-i-module_id*64,d.kind,installed[i].global_position,before,d.hp)
		if !d.hp and !Cargo.Packing.is_package(d.kind):
			broken.emit(d.kind,installed[i].global_position)
			erase(i)

func total():
	var sum=0
	for d in loads.values():sum+=Cargo.TYPES[d.kind].value
	return sum

func sell():
	var amount=total()
	GameState.credits+=amount
	for i in loads.keys():
		if loads[i].kind<3:erase(i)
	return amount

func pack():
	var data=PackedByteArray()
	for i in loads:
		var d=loads[i]
		data.append_array(PackedByteArray([i,d.kind+d.turn*4 if d.kind<3 else 16+d.kind*4+d.turn,d.hp]))
	return data

static func decode_kind(code):
	return code%4 if code<16 else (code-16)/4

static func decode_angle(code):
	return code/4 if code<16 else code%4

func sync(data):
	if data.size()%3!=0:return
	var seen=[]
	for j in range(0,data.size(),3):
		var i=int(data[j])
		var k=decode_kind(int(data[j+1]))
		var a=decode_angle(int(data[j+1]))
		if i not in loads or loads[i].kind!=k or loads[i].turn!=a:
			# Replacement may overlap a previous multi-cell box.
			clear_slots(data)
			return
		loads[i].hp=int(data[j+2])
		seen.append(i)
	for i in loads.keys():
		if i not in seen:erase(i)

func clear_slots(data):
	for i in loads.keys():erase(i)
	for j in range(0,data.size(),3):
		put(int(data[j]),decode_kind(int(data[j+1])),decode_angle(int(data[j+1])),int(data[j+2]))
