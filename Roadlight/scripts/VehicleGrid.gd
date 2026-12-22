extends Node3D
const G=preload("res://scripts/Geo.gd")
const Cargo=preload("res://scripts/CargoSystem.gd")
const TILE=Cargo.TILE
const COUNT=32
const ROWS=8
const FLOOR=.746
var cells=PackedInt32Array()
var loads={}
var installed={}
var temperature=[22.,22.]
var timer=0.
var dots=[]
var selection
var phantom
var valid_mat
var invalid_mat
signal damaged(id,kind,at,previous,current)
signal broken(kind:int,where:Vector3)

func _ready():
	cells.resize(COUNT)
	cells.fill(-1)
	for bay in 2:
		var group=G.group(self)
		dots.append(group)
		for row in 9:
			for col in 3:
				var pt=at(bay*16)+Vector3((col-.5)*TILE,.016,(row-.5)*TILE)
				G.oval(group,pt,Vector3(.043,.022,.043),"86ffde")
		group.hide()
	for i in COUNT:
		G.box(self,at(i)-Vector3.UP*.016,Vector3(.284,.03,.284),"245165" if i<16 else "905731")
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
	var x=(-.69 if i<16 else .69)+(i%2-.5)*TILE
	return Vector3(x,FLOOR,.30+floori((i%16)/2.)*TILE)

func code(i):
	return ("A" if i<16 else "B")+str(i%16+1)

func size_of(k,angle):
	var s=Cargo.TYPES[k].footprint
	return Vector2i(s.y,s.x) if angle%2 else s

func space(i,k,angle):
	var footprint=size_of(k,angle)
	if i<0 or i>=COUNT or i%2+footprint.x>2 or (i%16)/2+footprint.y>ROWS:return []
	var list=[]
	for z in footprint.y:
		for x in footprint.x:list.append(i+x+z*2)
	return list

func center(i,k,angle):
	var s=size_of(k,angle)
	return at(i)+Vector3((s.x-1)*TILE*.5,Cargo.TYPES[k].height*.5,(s.y-1)*TILE*.5)

func fits(i,k,angle):
	var list=space(i,k,angle)
	if list.is_empty():return false
	for cell in list:
		if cells[cell]!=-1:return false
	return true

func can_reach(p):
	if p.inside:return true
	var a=to_local(p.eye())
	var car=get_parent()
	var rear=car.opening[1]>.8 and a.z>3. and a.z<5.9 and absf(a.x)<1.68
	var side=car.opening[0]>.85 and a.x>1. and a.x<3.4 and absf(a.z+.51)<1.08
	return rear or side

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

# Intersect the camera ray with the two storage floors in vehicle coordinates.
# Both preview and host validation call this method, using their own transforms.
func aim(p,k,angle):
	var a=to_local(p.eye())
	var ray=global_basis.inverse()*p.aim()
	if ray.y>=-.025:return -1
	var t=(FLOOR-a.y)/ray.y
	if t<0 or t>4.6:return -1
	var hit=a+ray*t
	if hit.z<-.08 or hit.z>2.91 or absf(hit.x)>1.23:return -1
	if !can_reach(p):return -1
	var bay=0 if hit.x<0 else 1
	var s=size_of(k,angle)
	var rel=(hit-at(bay*16))/TILE
	var row=clampi(roundi(rel.z-(s.y-1)*.5),0,ROWS-s.y)
	var col=clampi(roundi(rel.x-(s.x-1)*.5),0,2-s.x)
	return bay*16+row*2+col

func preview(p,goods):
	selection.hide()
	for group in dots:group.hide()
	if p.held not in goods:return -1
	var k=goods[p.held].get_meta("kind")
	var i=aim(p,k,p.turn)
	if can_reach(p):
		for group in dots:group.show()
	if i<0:return -1
	selection.show()
	selection.position=center(i,k,p.turn)
	selection.rotation.y=p.turn*PI*.5
	phantom.scale=Cargo.dimensions(k)
	phantom.material_override=valid_mat if fits(i,k,p.turn) else invalid_mat
	return i

func put(i,k,angle=0,hp=100):
	if k<0 or k>2 or hp<=0 or !fits(i,k,angle):return false
	for cell in space(i,k,angle):cells[cell]=i
	loads[i]={"kind":k,"turn":angle,"hp":hp}
	var n=Cargo.model(self,k)
	n.position=center(i,k,angle)
	n.rotation.y=angle*PI*.5
	installed[i]=n
	EventBus.cargo_installed.emit(i/16,i%16,k)
	return true

func erase(i):
	if i not in loads:return
	for j in COUNT:
		if cells[j]==i:cells[j]=-1
	installed[i].queue_free()
	installed.erase(i)
	loads.erase(i)

func clear_all():
	for i in loads.keys():erase(i)
	temperature=[22.,22.]
	timer=0.
	selection.hide()
	for g in dots:g.hide()

func shock(strength):
	if strength<=2.:return
	for i in loads.keys():
		var d=loads[i]
		var before=d.hp
		d.hp=maxi(0,d.hp-ceili((strength-2.)*3.5))
		damaged.emit(-1-i,d.kind,installed[i].global_position,before,d.hp)
		if !d.hp:
			broken.emit(d.kind,installed[i].global_position)
			erase(i)

func tick(dt):
	timer+=dt
	if timer<1.:return
	timer-=1.
	for bay in 2:
		var target=22.
		for i in loads:
			if i/16==bay:target+=Cargo.TYPES[loads[i].kind].heat
		temperature[bay]=lerpf(temperature[bay],target,.18)

func total():
	var sum=0
	for d in loads.values():sum+=Cargo.TYPES[d.kind].value
	return sum

func sell():
	var amount=total()
	GameState.credits+=amount
	for i in loads.keys():erase(i)
	return amount

func compress(i):
	if i<0 or i>=COUNT or cells[i]<0 or GameState.fuel>=99.99:return false
	var key=cells[i]
	GameState.fuel=minf(100,GameState.fuel+Cargo.TYPES[loads[key].kind].liters)
	erase(key)
	return true

func pack():
	var data=PackedByteArray()
	for i in loads:
		var d=loads[i]
		data.append_array(PackedByteArray([i,d.kind+d.turn*4,d.hp]))
	return data

func sync(data):
	if data.size()%3!=0:return
	var seen=[]
	for j in range(0,data.size(),3):
		var i=int(data[j])
		var k=int(data[j+1])%4
		var a=int(data[j+1])/4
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
		put(int(data[j]),int(data[j+1])%4,int(data[j+1])/4,int(data[j+2]))
