extends RefCounted
const G=preload("res://scripts/Geo.gd")
const NAMES=["木质岛台","房车单人床","暖光顶灯","老旧风扇","壁挂温度计","折叠矮凳","破旧吊柜","破旧吊柜","破旧边柜","嵌入式壁柜","基础厨具","车载冰箱","简易太阳能板","布面遮阳篷","恒温风扇","装饰挂画"]
const SIZES=[2,2,0,1,0,1,2,2,1,1,1,2,1,2,1,0]
const CLASS=["台柜","休息","照明","电器","仪表","座具","储物","储物","储物","储物","烹饪","电器","发电","户外","电器","装饰"]
const ENGINE=19
const CELL=21
const SIZE_TEXT=["小","中","大"]
const COLORS=["78c6b1","f5b75c","eb8059"]
static func catalogue():
	var out=[]
	for i in NAMES.size()+3:
		var d=preload("res://data/CargoData.gd").new()
		var j=SIZES[i] if i<NAMES.size() else 1 if i==18 else 2
		d.title=NAMES[i] if i<NAMES.size() else ["旅行引擎","重载引擎","动力电池"][i-16]
		d.footprint=[Vector2i(2,1),Vector2i(3,2),Vector2i(4,3)][j] if i<16 else Vector2i(2,2)
		d.height=[.315,.485,.665][j] if i<16 else .45
		d.color=Color(COLORS[j])
		d.category=SIZE_TEXT[j]+"号箱" if i<16 else "车辆设备"
		d.traits=PackedStringArray(["小锤 · E 拆包" if i<16 else "车头 · E 更换" if i<18 else "电源 · E 补电"])
		out.append(d)
	return out

static func crate(parent,k,size):
	var n=G.group(parent)
	var idx=k-3
	var color=COLORS[SIZES[idx]] if idx<16 else "f3be55"
	var wood="be8b59" if idx<16 else "284958"
	G.part(n,Vector3.ZERO,size-Vector3.ONE*.009,wood,"oak" if idx<16 else "steel",.016)
	for s in [-1,1]:
		var x=s*size.x*.34
		G.part(n,Vector3(x,0,0),Vector3(.026,size.y,size.z),"283e45","rubber",.005)
		G.part(n,Vector3(x,size.y*.5,.02),Vector3(.039,.012,.056),color,"alloy")
		G.part(n,Vector3(0,.025,s*size.z*.5),Vector3(size.x*.52,.105,.008),"f5e6c3")
		var label=G.sign_text(n,Vector3(0,.025,s*(size.z*.5+.006)),["S","M","L"][SIZES[idx]] if idx<16 else ["V4","V8","+"][idx-16],"213c40",.062,0 if s>0 else PI)
		label.shaded=false
		G.part(n,Vector3(0,-.056,s*size.z*.5),Vector3(size.x*.52,.021,.009),color)
	if idx>=16:
		for j in 6:G.part(n,Vector3(0,size.y*.5,(j-2.5)*.034),Vector3(size.x*.5,.018,.016),"849b99","alloy")
		for s in [-1,1]:G.cyl(n,Vector3(s*size.x*.21,size.y*.5,.102),.024,.043,"ea654b" if s>0 else "142b39")
	return n

static func is_package(kind):
	return kind>=3 and kind<19

# Zero protection is still a portable package. Only overflow reaches the item.
static func strike(room,kind,shield,amount):
	if is_package(kind) and amount>shield:room.damage(kind-3,amount-shield)
	return maxi(0,shield-amount)

static func boxed(room,k):
	var world=room.world
	for b in world.cargo.goods.values():
		if b.get_meta("kind")==3+k:return true
	for grid in [world.grid]+room.car.rig.grids.values():
		for d in grid.loads.values():
			if d.kind==3+k:return true
	return false

static func pack(room,k,p):
	var w=room.world
	var id=w.cargo.free_id()
	if id<0:return false
	var size=w.cargo.dimensions(3+k)
	var center=room.pieces[k].pos
	var dir=(p.offset-center).normalized()
	if !p.inside:dir=(room.to_local(p.position)-center).normalized()
	var options=[center+dir*.35,center]
	for z in [center.z,p.offset.z,2.15,3.24,4.15,5.]:
		for x in [0.,-.49,.49]:options.append(Vector3(x,1.22,z))
	for pos in options:
		if absf(pos.x)<1.51:pos.y=clampf(pos.y,1.09,2.45)
		var box=AABB(pos-size*.5,size)
		if room.car.rig.occupied(box) or !room.car.rig.affected(box).is_empty():continue
		if w.rig.body_in(box,2):continue
		var body=w.cargo.create(id,k+3,room.to_global(pos))
		body.global_basis=room.global_basis
		body.linear_velocity=Vector3.FORWARD.rotated(Vector3.UP,room.car.rotation.y)*room.car.speed
		return true
	return false
