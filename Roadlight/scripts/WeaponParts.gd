extends RefCounted
## Modular potato-launcher components: barrel / receiver(body) / magazine.
## All stats are data-driven so assembling parts changes velocity, kinetic damage, arc, spread, fire mode & capacity.
const SLOTS=["barrel","body","mag"]
const SLOT_NAMES={"barrel":"枪管","body":"枪身","mag":"发射物仓"}
const BASE_VELOCITY=28.0
const BASE_MASS=0.8
const BASE_GRAVITY=1.0
const DAMAGE_COEFF=0.082
const PARTS={
	"barrel":[
		{"id":"barrel_single","name":"透明玻璃单管","desc":"短玻璃枪管 · 单发 · 初速 ×1.00（默认）","pellets":1,"vel":1.00,"spread":0.012,"cycle":1.00,"pump":false},
		{"id":"barrel_multi","name":"三管集束","desc":"三根玻璃管 · 齐射最多 3 粒（受弹仓限制）· 初速 ×0.90","pellets":3,"vel":0.90,"spread":0.050,"cycle":1.35,"pump":false},
		{"id":"barrel_pump","name":"泵动式长管","desc":"长玻璃枪管 + 滑动泵动护木 · 初速 ×1.15 · 射速慢","pellets":1,"vel":1.15,"spread":0.007,"cycle":1.55,"pump":true},
	],
	"body":[
		{"id":"body_single","name":"单发机匣","desc":"每次点击发射一发（默认）","full_auto":false,"vel":1.00,"fire_delay":0.42,"spread":1.00},
		{"id":"body_auto","name":"连发机匣","desc":"按住左键连续发射 · 间隔更短 · 散布 ×1.25","full_auto":true,"vel":1.00,"fire_delay":0.22,"spread":1.25},
		{"id":"body_pressure","name":"增压机匣","desc":"初速 ×1.18 · 动能/伤害/射程更高 · 射速稍慢","full_auto":false,"vel":1.18,"fire_delay":0.52,"spread":0.95},
	],
	"mag":[
		{"id":"mag_single","name":"单发弹仓","desc":"弹容 1 · 换弹 0.62s（默认单发）","capacity":1,"reload":0.62},
		{"id":"mag_tube","name":"管式弹仓","desc":"弹容 4 · 换弹 1.25s","capacity":4,"reload":1.25},
		{"id":"mag_drum","name":"转轮弹仓","desc":"弹容 6 · 旋转供弹 · 换弹 1.85s","capacity":6,"reload":1.85},
	]
}
const DEFAULTS={"barrel":"barrel_single","body":"body_single","mag":"mag_single"}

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
