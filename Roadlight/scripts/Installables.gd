extends RefCounted
## Unified installable database.
## Every installable belongs to one of two categories:
##   furniture  - non-structural, surface-attached, installed with the hammer
##   component  - structural, edited in the god-view build editor (internally still "extension")
## All placement, validation, storage, persistence and networking code consumes
## these definitions instead of hard-coded per-item coordinates.

const CAT_FURNITURE = "furniture"
const CAT_COMPONENT = "extension"
const CAT_EXTENSION = CAT_COMPONENT
const CATEGORY_LABEL = {"extension":"车辆组件","furniture":"家具"}

const PALETTE_DEFAULT = {
	"body":"f3ead6","trim":"33817d","accent":"ffb64f","floor":"b78052",
	"ceiling":"f6efdd","inner":"f1e6cf","frame":"274450","glass":"428e9f"
}

# ---------------------------------------------------------------------------
# Furniture (numeric IDs stay stable because storage, power and UI reference them)
# Local axes for a mounted piece: X width, Y height, Z depth.
# mount tags: floor / wall / ceiling / exterior_floor / exterior_wall / exterior_roof
# ---------------------------------------------------------------------------
const FURNITURE = [
	{
		"id":"island","model":"res://assets/models/furniture/island.glb","name":"木质岛台","roles":["储物","台面"],"category":"台柜",
		"desc":"带柜门的木质岛台，可收纳随身物件。","kg":35,"hp":125,"crate":2,
		"size":Vector3(.72,.92,1.62),"mount":["floor"],"locker":"island",
		"tags":["稳固","台面"],"color":"c58750"
	},
	{
		"id":"bed","model":"res://assets/models/furniture/bed.glb","name":"单人床","roles":["休息","储物"],"category":"休息",
		"desc":"睡一觉快速跳到清晨并恢复体力，床下抽屉可以储物。","kg":29,"hp":110,"crate":2,
		"size":Vector3(.92,.54,2.06),"mount":["floor"],"locker":"bed","interact":"sleep",
		"tags":["舒适"],"color":"f0c489"
	},
	{
		"id":"lamp","model":"res://assets/models/furniture/lamp.glb","name":"暖光顶灯","roles":["照明"],"category":"照明",
		"desc":"照亮所在区域，消耗生活电源。","kg":2,"hp":60,"crate":0,
		"size":Vector3(.46,.15,.46),"mount":["ceiling"],"watts":18,"interact":"lamp",
		"tags":["易碎"],"color":"ffcc84"
	},
	{
		"id":"fan","model":"res://assets/models/furniture/fan.glb","name":"循环风扇","roles":["温控","通风"],"category":"温控",
		"desc":"缓慢降低所在区域的温度。","kg":6,"hp":75,"crate":1,
		"size":Vector3(.54,.26,.54),"mount":["wall","ceiling"],"watts":52,"cool":3.,
		"interact":"fan","tags":["通风","高噪音"],"color":"788677"
	},
	{
		"id":"thermometer","model":"res://assets/models/furniture/thermometer.glb","name":"电子温度计","roles":["显示"],"category":"仪表",
		"desc":"显示所在舱室的环境温度。","kg":1,"hp":50,"crate":0,
		"size":Vector3(.30,.22,.07),"mount":["wall"],"interact":"thermometer",
		"tags":["易碎"],"color":"5d9b95"
	},
	{
		"id":"stool","model":"res://assets/models/furniture/stool.glb","name":"折叠矮凳","roles":["座具"],"category":"座具",
		"desc":"便携的木质坐具。","kg":3,"hp":80,"crate":1,
		"size":Vector3(.42,.44,.42),"mount":["floor","exterior_floor"],
		"tags":["可折叠"],"color":"c58750"
	},
	{
		"id":"cabinet_short","model":"res://assets/models/furniture/cabinet_short.glb","name":"短壁挂吊柜","roles":["储物"],"category":"储物",
		"desc":"利用墙面空间收纳小件。","kg":18,"hp":95,"crate":2,
		"size":Vector3(1.34,.35,.46),"mount":["wall"],"locker":"wall",
		"tags":["壁挂"],"color":"c58750"
	},
	{
		"id":"cabinet_long","model":"res://assets/models/furniture/cabinet_long.glb","name":"长条吊柜","roles":["储物"],"category":"储物",
		"desc":"整面墙的长条储物空间。","kg":21,"hp":95,"crate":2,
		"size":Vector3(2.28,.35,.46),"mount":["wall"],"locker":"wall",
		"tags":["壁挂"],"color":"865837"
	},
	{
		"id":"cabinet_tall","model":"res://assets/models/furniture/cabinet_tall.glb","name":"立式储物边柜","roles":["储物"],"category":"储物",
		"desc":"落地的立式边柜，适合放在门口或驾驶席旁。","kg":17,"hp":90,"crate":1,
		"size":Vector3(.42,.50,.59),"mount":["floor"],"locker":"floor",
		"tags":["落地"],"color":"264b51"
	},
	{
		"id":"cabinet_drawer","model":"res://assets/models/furniture/cabinet_drawer.glb","name":"抽屉地柜","roles":["储物"],"category":"储物",
		"desc":"带两层抽屉的矮柜，可放在岛台或床边。","kg":13,"hp":80,"crate":1,
		"size":Vector3(1.03,.60,.44),"mount":["floor"],"locker":"drawer",
		"tags":["落地"],"color":"cc9963"
	},
	{
		"id":"cooktop","model":"res://assets/models/furniture/cooktop.glb","name":"集成灶台","roles":["烹饪"],"category":"烹饪",
		"desc":"组合食材、控制火候完成料理，需要接入生活电源。","kg":24,"hp":95,"crate":1,
		"size":Vector3(.72,.92,.64),"mount":["floor"],"watts":720,"heat":9.,
		"interact":"cook","tags":["温度高"],"color":"44796f"
	},
	{
		"id":"fridge","model":"res://assets/models/furniture/fridge.glb","name":"车载冰箱","roles":["冷藏","储物"],"category":"冷藏",
		"desc":"通电开启后减缓柜内食物腐败。","kg":32,"hp":115,"crate":2,
		"size":Vector3(.58,.86,.53),"mount":["floor"],"watts":86,"locker":"chilled",
		"tags":["低噪音"],"color":"dfe8e2"
	},
	{
		"id":"solar_small","model":"res://assets/models/furniture/solar_small.glb","name":"简易太阳能板","roles":["发电"],"category":"电力",
		"desc":"接入生活电源后，在车顶或平台发电 125 W。","kg":9,"hp":65,"crate":1,
		"size":Vector3(.74,.085,1.16),"mount":["exterior_roof","exterior_floor"],"generate":125.,
		"tags":["易碎","户外"],"color":"284958"
	},
	{
		"id":"awning","model":"res://assets/models/furniture/awning.glb","name":"布面遮阳篷","roles":["户外","舒适"],"category":"户外",
		"desc":"安装在车外壁，按 E 收放遮阳布。","kg":15,"hp":90,"crate":2,
		"size":Vector3(2.19,.15,.13),"mount":["exterior_wall"],"interact":"awning",
		"tags":["可展开"],"color":"3b7f79"
	},
	{
		"id":"fan_auto","model":"res://assets/models/furniture/fan_auto.glb","name":"恒温风扇","roles":["温控","控制"],"category":"温控",
		"desc":"随所在区域温度自动启停，也可手动开关。","kg":5,"hp":120,"crate":1,
		"size":Vector3(.54,.26,.54),"mount":["wall","ceiling"],"watts":32,"cool":8.,
		"start":25.,"stop":22.,"interact":"fan","tags":["通风","低噪音"],"color":"4f8f88"
	},
	{
		"id":"painting","model":"res://assets/models/furniture/painting.glb","name":"装饰挂画","roles":["装饰"],"category":"装饰",
		"desc":"装点车内或车外的墙面。","kg":1,"hp":45,"crate":0,
		"size":Vector3(.63,.45,.05),"mount":["wall","exterior_wall"],
		"tags":["易碎"],"color":"ca98ff"
	},
	{
		"id":"cooler","model":"res://assets/models/furniture/cooler.glb","model_flat":"res://assets/models/furniture/cooler_flat.glb","name":"薄型冷机","roles":["温控"],"category":"温控",
		"desc":"接入电源后降低所在舱室的温度，可直接挂在车外壁或顶部。","kg":5,"hp":120,"crate":1,
		"size":Vector3(.72,.54,.25),"mount":["wall","ceiling","exterior_wall","exterior_roof"],
		"watts":212,"cool":8.,"interact":"cooler",
		"tags":["通风","低噪音"],"color":"d7e2df"
	},
	{
		"id":"solar_array","model":"res://assets/models/furniture/solar_array.glb","name":"光伏阵列","roles":["发电"],"category":"电力",
		"desc":"高效光伏阵列，接入生活电源后发电 345 W。","kg":26,"hp":100,"crate":2,
		"size":Vector3(1.42,.095,1.06),"mount":["exterior_roof","exterior_floor"],"generate":345.,
		"tags":["易碎","户外"],"color":"1f3b4b"
	},
	{
		"id":"chair","model":"res://assets/models/furniture/chair.glb","name":"折叠靠椅","roles":["座具"],"category":"座具",
		"desc":"带靠背的折叠椅，适合放在舱内或展开的平台上。","kg":5,"hp":85,"crate":1,
		"size":Vector3(.46,.78,.50),"mount":["floor","exterior_floor"],
		"tags":["可折叠"],"color":"4d8c84"
	},
	{
		"id":"shelf","model":"res://assets/models/furniture/shelf.glb","name":"开放置物架","roles":["储物","装饰"],"category":"储物",
		"desc":"开放式壁挂置物架，可收纳物品。","kg":10,"hp":80,"crate":1,
		"size":Vector3(1.10,.62,.26),"mount":["wall"],"locker":"shelf",
		"tags":["壁挂"],"color":"c08b5c"
	},
	{
		"id":"launcher_bench","name":"枪械改造台","roles":["制作"],"category":"制作",
		"desc":"手动台钳与配件匣。按 E 调整土豆发射器。","kg":27,"hp":115,"crate":2,
		"size":Vector3(1.08,1.19,.56),"mount":["floor","exterior_floor"],"interact":"gunsmith",
		"color":"4b9991"
	}
]

const FUNCTIONS = ["烹饪","种植","养殖","温度","舒适","照明","储物","制作","安全","装饰","显示","控制","其他"]
const PARTS = [1,2,3,5]
static var SPECS = FURNITURE
const EQUIP_BASE = 3 + 20
const QUALITY = ["三级","二级","一级","特级"]
const CRATE_SIZE_TEXT = ["小","中","大"]
const CRATE_COLORS = ["78c6b1","f5b75c","eb8059"]
const MOUNT_LABELS = {
	"floor":"地面","wall":"墙面","ceiling":"天花板",
	"exterior_floor":"车外平台","exterior_wall":"车外壁","exterior_roof":"车顶外表面"
}

# ---------------------------------------------------------------------------
# Extensions
# main_cabin: box = outer shell bounds (vehicle local)
# structure:  parametric slab. axis y = horizontal slab (floor/roof),
#             x = longitudinal side wall, z = cross wall / partition.
# opening:    cut into a host face, adaptive openings resize to the free span.
# attachment: exterior/interior module attached to a host face; may cut a portal.
# ---------------------------------------------------------------------------
const EXTENSIONS = {
	# ------------------------------- main cabins ---------------------------
	"cabin_compact":{
		"id":"cabin_compact","name":"紧凑露营舱","type":"main_cabin","kg":88,"hp":100,
		"desc":"短轴距的轻量主舱，灵活省重。",
		"box":AABB(Vector3(-1.36,.664,-1.13),Vector3(2.72,2.016,4.78)),
		"style":{"body":"f3ead6","trim":"33817d","accent":"ffb64f","floor":"b78052",
			"ceiling":"f6efdd","inner":"f1e6cf","frame":"274450","glass":"428e9f"},
		"insulation":.12
	},
	"cabin_standard":{
		"id":"cabin_standard","name":"标准旅行舱","type":"main_cabin","kg":118,"hp":100,
		"desc":"均衡的标准房车车厢，前端自动与驾驶室贯通。",
		"box":AABB(Vector3(-1.50,.664,-1.13),Vector3(3.00,2.256,6.57)),
		"style":{"body":"f3ead6","trim":"33817d","accent":"ffb64f","floor":"b78052",
			"ceiling":"f6efdd","inner":"f1e6cf","frame":"274450","glass":"428e9f"},
		"insulation":.2
	},
	"cabin_highroof":{
		"id":"cabin_highroof","name":"高顶保温舱","type":"main_cabin","kg":152,"hp":100,
		"desc":"加高车顶并加强保温层，重量更大但隔热更好。",
		"box":AABB(Vector3(-1.52,.664,-1.13),Vector3(3.04,2.776,6.73)),
		"style":{"body":"f4eedc","trim":"2e6f78","accent":"ffb64f","floor":"b78052",
			"ceiling":"f8f1e0","inner":"f2e8d4","frame":"274450","glass":"428e9f"},
		"insulation":.34
	},
	"cabin_longexp":{
		"id":"cabin_longexp","name":"远征长舱","type":"main_cabin","kg":190,"hp":100,
		"desc":"加长加宽的远征车厢，提供最大的改造空间。",
		"box":AABB(Vector3(-1.56,.664,-1.13),Vector3(3.12,2.396,8.03)),
		"style":{"body":"efe9d8","trim":"3f6f66","accent":"e8a84b","floor":"a9784f",
			"ceiling":"f4ecd9","inner":"efe2cb","frame":"243f47","glass":"3f8b9c"},
		"insulation":.26
	},

	# ------------------------------- structural parts ----------------------
	"struct_floor":{
		"id":"struct_floor","name":"地板","type":"structure","axis":"y","kg_m2":18.,
		"default_size":Vector3(2.40,.06,2.00),"min_size":Vector3(.40,.05,.40),
		"max_size":Vector3(3.20,.12,4.00),"desc":"可自由拖拽尺寸的地板结构。",
		"piece":"floor","unlimited":true,"color":"b78052","material":"oak"
	},
	"struct_roof":{
		"id":"struct_roof","name":"车顶","type":"structure","axis":"y","kg_m2":14.,
		"default_size":Vector3(2.40,.06,2.00),"min_size":Vector3(.40,.05,.40),
		"max_size":Vector3(3.20,.12,4.00),"desc":"可自由拖拽尺寸的车顶结构。",
		"piece":"roof","unlimited":true,"color":"f3ead6","material":"enamel"
	},
	"struct_wall":{
		"id":"struct_wall","name":"侧墙","type":"structure","axis":"x","kg_m2":15.,
		"default_size":Vector3(.06,2.00,2.00),"min_size":Vector3(.05,.30,.30),
		"max_size":Vector3(.12,4.20,4.50),"desc":"沿车身纵向的可调墙板。",
		"piece":"wall","unlimited":true,"color":"f3ead6","material":"enamel"
	},
	"struct_partition":{
		"id":"struct_partition","name":"隔断墙","type":"structure","axis":"z","kg_m2":15.,
		"default_size":Vector3(2.40,2.00,.06),"min_size":Vector3(.30,.30,.05),
		"max_size":Vector3(3.20,4.20,.12),"desc":"横向隔断或端墙，可自由调整宽高。",
		"piece":"partition","unlimited":true,"color":"f3ead6","material":"enamel"
	},

	# ------------------------------- openings ------------------------------
	"door_side":{
		"id":"door_side","name":"标准侧门","type":"opening","opening":"door","kg":22,"hp":100,
		"size":Vector2(.92,2.02),"adaptive":false,"opens":true,"color":"e9e3d2",
		"leaf_model":"res://assets/models/vehicle/door_side.glb",
		"desc":"固定尺寸的功能门，可安装在任意墙面。"
	},
	"door_armored":{
		"id":"door_armored","name":"加固车门","type":"opening","opening":"door","kg":28,"hp":130,
		"size":Vector2(.95,2.04),"adaptive":false,"opens":true,"color":"76918f",
		"leaf_model":"res://assets/models/vehicle/door_armored.glb",
		"desc":"带装甲板的加固门，耐久更高。"
	},
	"door_rollup":{
		"id":"door_rollup","name":"卷帘门","type":"opening","opening":"rollup","kg":20,"hp":95,
		"size":Vector2(1.40,1.92),"adaptive":true,"min_size":Vector2(.90,1.70),
		"max_size":Vector2(2.20,2.04),"opens":true,"color":"9aaeb5",
		"desc":"宽度可随安装位置自动收边的卷帘门。"
	},
	"window_travel":{
		"id":"window_travel","name":"基础方形车窗","type":"opening","opening":"window","shape":"rect","kg":10,"hp":80,
		"size":Vector2(1.20,.86),"adaptive":true,"resizable":true,
		"min_size":Vector2(.50,.40),"edge_margin":.06,"opens":false,"color":"428e9f",
		"desc":"可自由调整长宽的基础方形车窗，与驾驶室同款圆角金属包边和透明玻璃；尺寸可在墙面上自由拉伸，只需保持完整贴合墙面并可自动避让其他组件。"
	},
	"window_round":{
		"id":"window_round","name":"基础圆形车窗","type":"opening","opening":"window","shape":"ellipse","resize_mode":"round_ellipse","kg":9,"hp":78,
		"size":Vector2(1.00,1.00),"adaptive":true,"resizable":true,
		"min_size":Vector2(.50,.50),"edge_margin":.06,"opens":false,"color":"428e9f",
		"desc":"与基础方形车窗同款的圆角金属包边圆形车窗；拖上下/左右边框可拉伸成椭圆，拖四角沿 45° 方向等比缩放，可自动避让其他组件。"
	},
	"hatch_roof":{
		"id":"hatch_roof","name":"车顶天窗","type":"opening","opening":"hatch","kg":10,"hp":80,
		"size":Vector2(.82,.82),"adaptive":true,"resizable":true,
		"min_size":Vector2(.50,.50),"edge_margin":.06,"opens":false,"color":"5e969e",
		"desc":"装在天花板或车顶的采光天窗，可自由调整长宽。"
	},

	# ------------------------------- attachments ---------------------------
	"bay_side":{
		"id":"bay_side","name":"侧挂货舱","type":"attachment","attach":"side","kg":295,"hp":100,
		"size":Vector3(.98,2.30,2.06),"portal":Vector2(.92,1.96),"depth":.98,
		"model":"res://assets/models/vehicle/bay_side.glb",
		"grid":[3,5],"desc":"向外伸出的侧挂货舱，入口开在安装墙面上。",
		"color":"f3ead6","trim":"33817d"
	},
	"platform_fold":{
		"id":"platform_fold","name":"折叠平台","type":"attachment","attach":"any",
		"kg":61,"hp":100,"size":Vector3(1.22,.14,1.56),"portal":Vector2.ZERO,
		"fold":true,"move":Vector3(1.22,0,0),"grid":[4,4],
		"model":"res://assets/models/vehicle/platform_fold.glb","model_folded":"res://assets/models/vehicle/platform_fold_folded.glb",
		"desc":"可收放的承重平台，展开后顶部可以放家具和货物。",
		"color":"f3ead6","trim":"33817d"
	},
	"canopy_retract":{
		"id":"canopy_retract","name":"伸缩侧棚","type":"attachment","attach":"side",
		"kg":120,"hp":100,"size":Vector3(2.00,2.02,2.00),"portal":Vector2(1.92,1.96),
		"fold":true,"slide_depth":2.00,"space":2.00,"grid":[4,4],
		"model":"res://assets/models/vehicle/canopy_retract.glb","model_folded":"res://assets/models/vehicle/canopy_retract_folded.glb",
		"desc":"平时与车侧齐平，展开后增加约 4 平方米的舱内空间。",
		"color":"f3ead6","trim":"33817d"
	}
}

# ---------------------------------------------------------------------------
# Base vehicle components: every vehicle is assembled from these four parts,
# all simulated by the 3D physics / vehicle solver. They are fixed for now but
# exposed as first-class components for inspection, weight reporting and future
# replacement mods. Internal coordinates match VehicleController/WheelUnit.
# ---------------------------------------------------------------------------
const BASE_COMPONENTS = {
	"chassis_standard":{
		"id":"chassis_standard","name":"标准车底盘","type":"base","role":"chassis","kg":1550.,
		"size":Vector3(2.94,.29,8.96),"origin":Vector3(0,.55,1.25),
	"model":"res://assets/models/vehicle/chassis.glb",
		"desc":"承重的梯形车架与底板，不含上方车厢和车头；四个车轮与车厢都安装在它上面。",
		"wheel_anchors":{"LF":Vector3(-1.41,.52,-2.06),"RF":Vector3(1.41,.52,-2.06),
			"LB":Vector3(-1.41,.52,4.56),"RB":Vector3(1.41,.52,4.56)}
	},
	"wheel_road":{
		"id":"wheel_road","name":"公路轮胎","type":"base","role":"wheel","kg":24.,"count":4,
		"radius":.52,"width":.33,"slots":["LF","RF","LB","RB"],
	"model":"res://assets/models/vehicle/wheel.glb",
		"desc":"四个独立接地的车轮组件，分别由悬挂弹簧/减振/轮胎接触物理求解，可单独更换与损坏。"
	},
	"cab_standard":{
		"id":"cab_standard","name":"标准车头 / 驾驶室","type":"base","role":"cab","kg":260.,
		"box":AABB(Vector3(-1.55,.45,-3.25),Vector3(3.10,2.55,2.12)),
		"seat":Vector3(-.42,.72,-1.66),"seat_offset":Vector3(.24,.72,-1.16),
		"desc":"包含前风挡、两侧驾驶窗、中控和驾驶座的固定车头；后部与主车厢贯通。"
	},
	"fuel_tank":{
		"id":"fuel_tank","name":"标准油箱","type":"base","role":"fuel_tank","kg":42.,
		"capacity":100.,"size":Vector3(.78,.36,1.28),"origin":Vector3(.55,.50,1.55),
	"model":"res://assets/models/vehicle/fuel_tank.glb",
		"desc":"决定车辆最大存油量与油箱盖压油口；必备车辆组件，可拆到地面或装回底盘。"
	}
}

# Starting stocks. Structural blueprints are unlimited and handled separately.
const START_INVENTORY = {
	"cabin_compact":1,"cabin_highroof":1,"cabin_longexp":1,
	"door_side":4,"door_armored":2,"door_rollup":3,
	"window_travel":9,"window_round":4,"hatch_roof":2,
	"bay_side":3,"platform_fold":3,"canopy_retract":2
}

static func furniture_count():
	return FURNITURE.size()

static func furniture_def(k:int) -> Dictionary:
	return FURNITURE[k]

static func furniture_id(k:int) -> String:
	return FURNITURE[k].id

static func furniture_index(id:String) -> int:
	for i in FURNITURE.size():
		if FURNITURE[i].id==id:return i
	return -1

static func extension(id:String) -> Dictionary:
	# Compatibility: panorama window merged into the unified base window.
	if id=="window_panorama":id="window_travel"
	return EXTENSIONS.get(id,{})

static func extension_ids() -> Array:
	var out=[]
	for id in EXTENSIONS:out.append(id)
	return out

static func is_structure(id:String) -> bool:
	var d=EXTENSIONS.get(id,{})
	return d.get("type","")=="structure"

static func is_unlimited(id:String) -> bool:
	return EXTENSIONS.get(id,{}).get("unlimited",false)

static func base_components() -> Array:
	var out=[]
	for id in BASE_COMPONENTS:out.append(BASE_COMPONENTS[id])
	return out

static func component_label(cat:String) -> String:
	return CATEGORY_LABEL.get(cat,cat)

static func start_inventory() -> Dictionary:
	return START_INVENTORY.duplicate()

static func mount_text(k:int) -> String:
	var names=[]
	for tag in FURNITURE[k].get("mount",[]):names.append(MOUNT_LABELS.get(tag,tag))
	return " / ".join(names)

static func temperature_label(value:float) -> String:
	if value>=100.:return "温度极高"
	if value>=70.:return "温度很高"
	if value>=30.:return "温度高"
	if value<=0.:return "冰冷"
	return "偏凉" if value<15. else "常温"

static func furniture_by_interact(action:String) -> Array:
	var out=[]
	for k in FURNITURE.size():
		if FURNITURE[k].get("interact","")==action:out.append(k)
	return out

static func crate_footprint(crate_size:int) -> Vector2i:
	return [Vector2i(2,1),Vector2i(3,2),Vector2i(4,3)][clampi(crate_size,0,2)]

static func crate_height(crate_size:int) -> float:
	return [.315,.485,.665][clampi(crate_size,0,2)]

# ---------------------------------------------------------------------------
# Surface tags used by furniture placement.
# ---------------------------------------------------------------------------
static func surface_tag(normal:Vector3, exterior:bool) -> String:
	if absf(normal.y)>.5:
		var up=normal.y>0.
		if exterior:return "exterior_roof" if up else "exterior_ceiling"
		return "floor" if up else "ceiling"
	if exterior:return "exterior_wall"
	return "wall"

static func furniture_fits_mount(k:int,tag:String) -> bool:
	return tag in FURNITURE[k].get("mount",[])

static func mount_list_text(k:int) -> String:
	return mount_text(k)
