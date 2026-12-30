extends RefCounted
## Eight workbench slots. Old three-slot loadouts inherit the other defaults.
## All stats are data-driven so assembling parts changes velocity, kinetic damage, arc, spread, fire mode & capacity.
const SLOTS=["barrel","body","mag","sight","stock","payload","finish","head"]
const SLOT_NAMES={"barrel":"枪管","body":"枪身","mag":"供弹仓","sight":"瞄具","stock":"后托","payload":"薯弹","finish":"涂装","head":"加工头"}
const BASE_VELOCITY=28.0
const BASE_MASS=0.8
const BASE_GRAVITY=1.0
const DAMAGE_COEFF=0.082
const PARTS={
	"head":[
		{"id":"open","name":"原装管口","desc":"保留整颗薯弹和原有弹道。","delay":1.0,"pieces":1,"color":"daa55d"},
		{"id":"fries","name":"薯条切刀","desc":"一薯切五条 · 腰射横扫，机瞄竖切。每条独立碰撞，保留薯种效果。","delay":1.28,"pieces":5,"color":"ffd676"},
		{"id":"brine","name":"冰盐冷凝套","desc":"直击冻住傀儡 2.5 秒 · 再次命中碎冰，额外造成 24 伤害。","delay":1.24,"pieces":1,"color":"6eebff"},
		{"id":"kettle","name":"汽鸣壶嘴","desc":"首次撞击释放蒸汽 · 推开 3 米内的傀儡和松散物件，蓄压提高推力。","delay":1.36,"pieces":1,"color":"ff9161"}
	],
	"barrel":[
		{"id":"barrel_single","name":"透明玻璃单管","desc":"短玻璃枪管 · 单发 · 初速 ×1.00（默认）","pellets":1,"vel":1.00,"spread":0.012,"cycle":1.00,"pump":false},
		{"id":"barrel_multi","name":"三管集束","desc":"三根玻璃管 · 齐射最多 3 粒（受弹仓限制）· 初速 ×0.90","pellets":3,"vel":0.90,"spread":0.050,"cycle":1.35,"pump":false},
		{"id":"barrel_pump","name":"泵动式长管","desc":"长玻璃枪管 + 滑动泵动护木 · 初速 ×1.15 · 射速慢","pellets":1,"vel":1.15,"spread":0.007,"cycle":1.55,"pump":true},
		{"id":"arc","name":"雷邮电弧枪","desc":"线圈加速 · 直击后向 6 米内的可见敌人跳电两次，伤害逐跳衰减。","pellets":1,"vel":1.13,"spread":.009,"cycle":1.38,"pump":false},
		{"id":"tide","name":"潮汐牵引炮","desc":"首个落点产生 5 米引力涡旋 · 可打地面聚敌，重型目标不易移动。","pellets":1,"vel":.96,"spread":.016,"cycle":1.85,"pump":false},
	],
	"body":[
		{"id":"body_single","name":"单发机匣","desc":"每次点击发射一发（默认）","full_auto":false,"vel":1.00,"fire_delay":0.42,"spread":1.00},
		{"id":"body_auto","name":"连发机匣","desc":"按住左键连续发射 · 间隔更短 · 散布 ×1.25","full_auto":true,"vel":1.00,"fire_delay":0.22,"spread":1.25},
		{"id":"body_pressure","name":"增压机匣","desc":"初速 ×1.18 · 动能/伤害/射程更高 · 射速稍慢","full_auto":false,"vel":1.18,"fire_delay":0.52,"spread":0.95},
		{"id":"bellows","name":"手风琴风箱","desc":"按住左键蓄压，松开发射 · 轻点近抛，蓄满提高初速与冲击。面板按满压计算。","full_auto":false,"vel":1.45,"fire_delay":.32,"spread":.90},
	],
	"mag":[
		{"id":"mag_single","name":"单发弹仓","desc":"弹容 1 · 换弹 0.62s（默认单发）","capacity":1,"reload":0.62},
		{"id":"mag_tube","name":"管式弹仓","desc":"弹容 4 · 换弹 1.25s","capacity":4,"reload":1.25},
		{"id":"mag_drum","name":"转轮弹仓","desc":"弹容 6 · 旋转供弹 · 换弹 1.85s","capacity":6,"reload":1.85},
		{"id":"mag_cell","name":"蜂巢电仓","desc":"八格双排供弹 · 换弹较慢，最后一发提供 40% 额外动能伤害。","capacity":8,"reload":2.45},
	],
	"sight":[
		{"id":"iron","name":"黄铜环瞄","desc":"轻巧通透，适合行进中快速瞄准。","zoom":.76,"raise":1.,"aim":.66},
		{"id":"reflex","name":"萤火反射镜","desc":"琥珀光点与开阔视野，抬枪最快。","zoom":.87,"raise":1.32,"aim":.72},
		{"id":"survey","name":"巡林短镜","desc":"高倍率，瞄准更集中，抬枪较慢。","zoom":.53,"raise":.72,"aim":.32},
		{"id":"iris","name":"鸢尾测距镜","desc":"开镜稳定后击中头部提升 50% 直击伤害，举枪偏慢。","zoom":.62,"raise":.8,"aim":.45}
	],
	"stock":[
		{"id":"bare","name":"轻便尾盖","desc":"反应迅速，连续射击时枪口上跳明显。","kick":1.,"raise":1.,"recover":1.},
		{"id":"walnut","name":"胡桃木肩托","desc":"压低后坐和连射散布，略微牺牲举枪速度。","kick":.66,"raise":.82,"recover":1.12},
		{"id":"spring","name":"弹簧缓冲托","desc":"滑套吸收冲击，第二发回正更快。","kick":.83,"raise":.91,"recover":1.53}
	],
	"payload":[
		{"id":"plain","name":"黄心薯","desc":"飞行平稳，落地后翻滚。","vel":1.,"kg":.8,"bounce":.22,"color":"d6a35e"},
		{"id":"heavy","name":"铁皮紫薯","desc":"飞行较慢，抛物线明显，擅长推倒目标。","vel":.81,"kg":1.55,"bounce":.10,"color":"955981"},
		{"id":"rubber","name":"弹跳青薯","desc":"轻快而富有弹性，可在场地中连续跳弹。","vel":1.13,"kg":.51,"bounce":.86,"color":"a5c866"},
		{"id":"mash","name":"糯米白薯","desc":"击中后糊住傀儡关节，短时减速。","vel":.94,"kg":.66,"bounce":.04,"color":"ffe5af"}
	],
	"finish":[
		{"id":"quay","name":"湖港青瓷","desc":"深青烤漆、象牙色嵌板与抛光黄铜。","shell":"29565a","trim":"f3dfb2","metal":"daa55d"},
		{"id":"rust","name":"落日邮车","desc":"陶红釉面，配旧铜和亚麻白饰边。","shell":"a34334","trim":"ffe2b4","metal":"cb894e"},
		{"id":"night","name":"深夜航线","desc":"墨蓝珐琅、灰蓝握片与银镍包边。","shell":"263352","trim":"729298","metal":"c5d9e3"}
	]
}
const DEFAULTS={"barrel":"barrel_single","body":"body_single","mag":"mag_single","sight":"iron","stock":"bare","payload":"plain","finish":"quay","head":"open"}

static func normalize(raw:Dictionary)->Dictionary:
	var result=DEFAULTS.duplicate()
	for slot in SLOTS:
		if raw.get(slot) in ids(slot):result[slot]=raw[slot]
	return result

static func assemble(raw:Dictionary)->Dictionary:
	var config=normalize(raw)
	var st=stats(config.barrel,config.body,config.mag)
	var sight=part("sight",config.sight)
	var stock=part("stock",config.stock)
	var ammo=part("payload",config.payload)
	st.head=part("head",config.head)
	st.pieces=st.head.pieces
	st.charge=config.body=="bellows"
	st.fire_delay*=st.head.delay
	st.mass=ammo.kg
	st.velocity*=ammo.vel
	st.kinetic=.5*st.mass*st.velocity*st.velocity
	st.damage=clampf(st.kinetic*DAMAGE_COEFF/st.pieces,3./st.pieces,140.)
	st.volley=mini(st.pellets,st.capacity)
	st.payload=ammo
	st.ads_time=.155/(sight.raise*stock.raise)
	st.zoom=sight.zoom
	st.precision=sight.aim
	st.kick=stock.kick*sqrt((st.mass*st.velocity)/(BASE_MASS*BASE_VELOCITY))
	st.recovery=stock.recover
	st.mode="连发" if st.full_auto else ("泵动" if st.pump else "单发")
	if st.charge:st.mode="蓄压"
	if st.pellets>1:st.mode+=" · 每次最多 %d 粒"%st.volley
	return st

static func part(slot:String,id:String)->Dictionary:
	for p in PARTS.get(slot,[]):
		if p.id==id:return p
	return {}

static func ids(slot:String)->Array:
	var out=[]
	for p in PARTS.get(slot,[]):out.append(p.id)
	return out

static func stats(barrel_id:String,body_id:String,mag_id:String)->Dictionary:
	var b=part("barrel",barrel_id);if b.is_empty():b=PARTS["barrel"][0]
	var body=part("body",body_id);if body.is_empty():body=PARTS["body"][0]
	var m=part("mag",mag_id);if m.is_empty():m=PARTS["mag"][0]
	var vel=float(BASE_VELOCITY)*float(b.vel)*float(body.vel)
	var kinetic=0.5*float(BASE_MASS)*vel*vel
	var pellets=int(b.pellets)
	var capacity=int(m.capacity)
	return {
		"barrel_id":b.id,"barrel_name":b.name,"barrel_desc":b.desc,
		"body_id":body.id,"body_name":body.name,"body_desc":body.desc,
		"mag_id":m.id,"mag_name":m.name,"mag_desc":m.desc,
		"pellets":pellets,"capacity":capacity,
		"velocity":vel,"kinetic":kinetic,"damage":kinetic*DAMAGE_COEFF,
		"mass":BASE_MASS,"gravity":BASE_GRAVITY,
		"damage_coeff":DAMAGE_COEFF,
		"spread":float(b.spread)*float(body.spread),
		"fire_delay":float(body.fire_delay)*float(b.cycle),
		"reload":float(m.reload),
		"full_auto":bool(body.full_auto),
		"pump":bool(b.pump),
	}
