extends RefCounted
## 夜潮远征抽卡奖励池：道具（小物件/消耗品）、武器配件、车辆配件、功能性家具。
const Parts=preload("res://scripts/WeaponParts.gd")
const S=preload("res://scripts/Survival.gd")
const CAT_WEIGHT={"item":0.46,"weapon":0.20,"vehicle":0.17,"furniture":0.17}
const CAT_LABEL={"item":"道具","weapon":"武器配件","vehicle":"车辆配件","furniture":"家具"}
const ITEM_CARDS=[
	{"id":"item_spray","kind":35,"name":"急救喷雾","desc":"小物件 · 放入背包 · 使用回复 25 生命\n也可扔进房车按 $38 结算","cat":"item","color":"ff8f7a"},
	{"id":"item_flare","kind":36,"name":"探测信号棒","desc":"小物件 · 使用发射 24m 探测波\n标记附近物品（背包内不计价）","cat":"item","color":"ff9a47"},
	{"id":"item_chip","kind":34,"name":"余晖芯片","desc":"高价值小物件 · 估值 $108\n需从背包扔进房车才会结算","cat":"item","color":"ffd36b"},
	{"id":"item_lens","kind":33,"name":"光学镜片","desc":"回收小物件 · 估值 $82\n可放入背包或扔进房车结算","cat":"item","color":"9fd6e8"},
	{"id":"item_coil","kind":32,"name":"铜线圈","desc":"回收小物件 · 估值 $58\n可放入背包或扔进房车结算","cat":"item","color":"c98d4e"},
	{"id":"item_scrap","kind":31,"name":"回收零件","desc":"普通小物件 · 估值 $42\n可放入背包或扔进房车结算","cat":"item","color":"a6b2ad"},
]
const VEHICLE_CARDS=[
	{"id":"veh_scanner","name":"余晖扫描仪","desc":"车辆配件 · 车顶扫描仪\n手动扫描范围 +10m；房车每 8 秒自动发出探测波","cat":"vehicle","color":"ffd36b"},
	{"id":"veh_pad","name":"缓冲货舱衬垫","desc":"车辆配件 · 高摩擦缓冲垫\n货物碰撞掉价 -65%，颠簸时更稳","cat":"vehicle","color":"7ee6c9"},
	{"id":"veh_silencer","name":"静音排气","desc":"车辆配件 · 消音排气管\n房车引擎噪音 -45%，不易引来怪物","cat":"vehicle","color":"9fc4ff"},
	{"id":"veh_turbo","name":"高扭矩涡轮","desc":"车辆配件 · 强化进气\n房车极速与加速 +25%","cat":"vehicle","color":"ff9a5c"},
]
const FURNITURE_CARDS=[
	{"id":"fur_cot","name":"折叠行军床","desc":"功能性家具 · 车顶行李架\n倒地拖回/扶起速度 +35%，复活生命提升","cat":"furniture","color":"ffb27a"},
	{"id":"fur_stove","name":"便携炉灶","desc":"功能性家具 · 车尾灶台\n冲刺体力消耗 -25%，体力恢复 +25%","cat":"furniture","color":"ffd36b"},
	{"id":"fur_radio","name":"车载无线电","desc":"功能性家具 · 仪表台\n扫描冷却 -35%，扫描标记持续 +60%","cat":"furniture","color":"7ee6c9"},
	{"id":"fur_cooler","name":"隔音保温柜","desc":"功能性家具 · 车尾储物柜\n易碎/电池/图腾/共鸣器负面效果 -40%","cat":"furniture","color":"9fc4ff"},
	{"id":"fur_med","name":"壁挂急救柜","desc":"功能性家具 · 车厢壁挂\n全队余命 +1，倒地恢复生命提升","cat":"furniture","color":"ff8f7a"},
]

static func _weapon_cards():
	var out=[]
	for slot in Parts.SLOTS:
		if slot=="finish":continue
		for part in Parts.PARTS.get(slot,[]):
			if slot in ["barrel","body","mag","sight","stock","payload","head"]:
				out.append({"id":"w_%s_%s"%[slot,part.id],"slot":slot,"part":part.id,
					"name":part.name,"desc":"武器配件 · %s\n%s"%[Parts.SLOT_NAMES.get(slot,slot),part.desc],
					"cat":"weapon","color":"7ee6c9"})
	return out

static func _available(state:Dictionary):
	var items=ITEM_CARDS.duplicate(true)
	var weapons=[]
	var cur_parts:Dictionary=state.get("parts",Parts.DEFAULTS)
	for c in _weapon_cards():
		if String(cur_parts.get(c.slot,""))!=String(c.part):weapons.append(c)
	var vehicles=[]
	var owned_v:Array=state.get("vehicles",[])
	for c in VEHICLE_CARDS:
		if !(c.id in owned_v):vehicles.append(c.duplicate(true))
	var furniture=[]
	var owned_f:Array=state.get("furniture",[])
	for c in FURNITURE_CARDS:
		if !(c.id in owned_f):furniture.append(c.duplicate(true))
	return {"item":items,"weapon":weapons,"vehicle":vehicles,"furniture":furniture}

static func roll_offer(rng:RandomNumberGenerator,state:Dictionary,bias:float=0.0)->Array:
	var pools=_available(state)
	var cats=["item","weapon","vehicle","furniture"]
	var weights=[]
	for c in cats:weights.append(float(CAT_WEIGHT[c]))
	var out=[]
	var used={}
	for i in 3:
		var pick="item"
		var total=0.0
		for ci in cats.size():
			if pools[cats[ci]].is_empty():continue
			total+=float(weights[ci])
		var roll=rng.randf()*maxf(total,.001)
		for ci in cats.size():
			var cat=cats[ci]
			if pools[cat].is_empty():continue
			roll-=float(weights[ci])
			if roll<=0.0:
				pick=cat
				break
		var pool:Array=pools[pick]
		if pool.is_empty():
			pool=pools["item"]
			pick="item"
		var choices=[]
		for c in pool:
			if !used.has(c.id):choices.append(c)
		if choices.is_empty():
			choices=pool
		var card:Dictionary=choices[rng.randi_range(0,choices.size()-1)].duplicate(true)
		used[card.id]=true
		var rare_chance=clampf(.16+bias*.42,.16,.7)
		card["rare"]=rng.randf()<rare_chance
		card["cat_label"]=CAT_LABEL.get(card.cat,"道具")
		out.append(card)
	return out
