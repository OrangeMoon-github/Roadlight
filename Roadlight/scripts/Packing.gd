extends RefCounted
const G=preload("res://scripts/Geo.gd")
const DB=preload("res://scripts/Installables.gd")
const NAMES=["木质岛台","单人床","暖光顶灯","循环风扇","电子温度计","折叠矮凳","短壁挂吊柜","长条吊柜","立式储物边柜","抽屉地柜","集成灶台","车载冰箱","简易太阳能板","布面遮阳篷","恒温风扇","装饰挂画","薄型冷机","光伏阵列","折叠靠椅","开放置物架","枪械改造台"]
const SIZES=[2,2,0,1,0,1,2,2,1,1,1,2,1,2,1,0,1,2,1,1,2]
const CLASS=["台柜","休息","照明","温控","仪表","座具","储物","储物","储物","储物","烹饪","冷藏","电力","户外","温控","装饰","温控","电力","座具","储物","制作"]
const ENGINE=DB.EQUIP_BASE
const CELL=DB.EQUIP_BASE+2
const SIZE_TEXT=["小","中","大"]
const COLORS=["78c6b1","f5b75c","eb8059"]

# Save IDs 23..25 are engines and a battery, even after the catalogue grows.
static func cargo_id(k:int)->int:
	return k+3 if k<ENGINE-3 else k+6

static func piece_id(kind:int)->int:
	return kind-3 if kind<ENGINE else kind-6 if kind>CELL else -1

static func catalogue():
	var out=[]
	for kind in range(3,DB.furniture_count()+6):
		var i=piece_id(kind)
		var d=preload("res://data/CargoData.gd").new()
		if i>=0:
			var def=DB.FURNITURE[i]
			var j=int(def.crate)
			d.title=def.name
			d.footprint=DB.crate_footprint(j)
			d.height=DB.crate_height(j)
			d.color=Color(DB.CRATE_COLORS[j])
			d.category=DB.CRATE_SIZE_TEXT[j]+"号箱"
			d.traits=PackedStringArray(["小锤 · E 拆包","耐久 %d"%def.hp])
		else:
			var k=kind-ENGINE
			d.title=["旅行引擎","重载引擎","动力电池"][k]
			d.footprint=Vector2i(2,2)
			d.height=.45
			d.color=Color("f3be55")
			d.category="车辆设备"
			d.traits=PackedStringArray(["车头 · E 更换" if k<2 else "电源 · E 补电"])
		out.append(d)
	return out

static func crate(parent,k,size):
	var n=G.group(parent)
	var idx=piece_id(k)
	var def=DB.furniture_def(idx) if idx>=0 else null
	var j=int(def.crate) if def else 1
	var color=COLORS[j] if idx>=0 else "f3be55"
	var wood="be8b59" if idx>=0 else "284958"
	G.part(n,Vector3.ZERO,size-Vector3.ONE*.009,wood,"oak" if idx>=0 else "steel",.016)
	for s in [-1,1]:
		var x=s*size.x*.34
		G.part(n,Vector3(x,0,0),Vector3(.026,size.y,size.z),"283e45","rubber",.005)
		G.part(n,Vector3(x,size.y*.5,.02),Vector3(.039,.012,.056),color,"alloy")
		G.part(n,Vector3(0,.025,s*size.z*.5),Vector3(size.x*.52,.105,.008),"f5e6c3")
		var label=G.sign_text(n,Vector3(0,.025,s*(size.z*.5+.006)),["S","M","L"][j] if idx>=0 else ["V4","V8","+"][k-ENGINE],"213c40",.062,0 if s>0 else PI)
		label.shaded=false
		G.part(n,Vector3(0,-.056,s*size.z*.5),Vector3(size.x*.52,.021,.009),color)
	if idx<0:
		for j2 in 6:G.part(n,Vector3(0,size.y*.5,(j2-2.5)*.034),Vector3(size.x*.5,.018,.016),"849b99","alloy")
		for s in [-1,1]:G.cyl(n,Vector3(s*size.x*.21,size.y*.5,.102),.024,.043,"ea654b" if s>0 else "142b39")
	return n

static func is_package(kind):
	return piece_id(kind)>=0 and piece_id(kind)<DB.furniture_count()

# Zero protection is still a portable package. Only overflow reaches the item.
static func strike(room,kind,shield,amount):
	if is_package(kind) and amount>shield:room.damage(piece_id(kind),amount-shield)
	return maxi(0,shield-amount)

static func boxed(room,k):
	var world=room.world
	var cargo_kind=cargo_id(k)
	for b in world.cargo.goods.values():
		if b.get_meta("kind")==cargo_kind:return true
	var grid_list=[world.grid]
	if world.rig and world.rig.grids:grid_list.append_array(world.rig.grids.values())
	for grid in grid_list:
		if grid==null or !is_instance_valid(grid):continue
		for d in grid.loads.values():
			if d.kind==cargo_kind:return true
	return false

static func pack(room,k,p):
	var w=room.world
	var id=w.cargo.free_id()
	if id<0:return false
	var pos=room.drop_position_for_crate(k)
	var body=w.cargo.create(id,cargo_id(k),pos)
	body.global_basis=room.global_basis
	body.linear_velocity=Vector3.FORWARD.rotated(Vector3.UP,room.car.rotation.y)*room.car.speed
	return true
