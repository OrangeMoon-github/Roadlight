const ScrapLob=preload("res://scripts/ScrapLob.gd")
const FX=preload("res://scripts/FieldEffects.gd")
const G=preload("res://scripts/Geo.gd")
const EnemyBody=preload("res://scripts/EnemyBody.gd")
const Rewards=preload("res://scripts/ExpeditionRewards.gd")
const Parts=preload("res://scripts/WeaponParts.gd")
const Inventory=preload("res://scripts/Inventory.gd")
enum {OFF,ROUTE,COMBAT,REWARD,VICTORY,DEFEAT,DOCK}
# stage selects an independent play area. trip counts departures within the contract.
const TRIPS=3
const CHAPTERS=["湖畔镇","金草镇","南岸牧场"]
const CENTERS=[Vector2(-152,-52),Vector2(4075,1475),Vector2(3575,5350)]
# Main street, waterfront and the lanes linking them.
const LAKESIDE_HUBS=[Vector2(0,-38),Vector2(-341,-70),Vector2(-186,-89),Vector2(0,-38)]
const ENTRY_Z=82.
const ENTRIES=[Vector2(0,ENTRY_Z),Vector2(4075,1597),Vector2(3579,5450)]
const EXITS=[Vector2(0,-167.5),Vector2(4121,1355),Vector2(3577,5225)]
const HALF=[Vector2(354,244),Vector2(252,221),Vector2(272,242)]
const QUOTAS=[1500,2800,4600]
const VOTE_SECONDS=15.
const REQUESTS=["fragile","battery","beacon","heavy","siren","medkit"]
var cycle=1
var trip=1
var district=preload("res://scripts/DistrictOrders.gd").new()
var sales=0
var votes={}
var vote_time=0.
var demand=""
var tires_due=false
var boundary_node
var boundary_key=""
var road_pose:Transform3D
var road_fuel=0.
var road_wheels={}
var road_saved=false

func quota_for(period:int)->int:
	return QUOTAS[mini(2,period-1)]+maxi(0,period-3)*1500

func _road_snapshot():
	if !road_saved:
		road_pose=w.car.global_transform
		road_fuel=GameState.fuel
		for key in w.car.wheels:road_wheels[key]=w.car.wheels[key].tire.hp
		road_saved=true
	GameState.fuel=60.
	for unit in w.car.wheels.values():unit.tire.hp=100

func _return_road():
	if !road_saved:return
	road_saved=false
	GameState.fuel=road_fuel
	w.car.global_transform=road_pose
	_reset_motion()
	for key in road_wheels:w.car.wheels[key].tire.hp=road_wheels[key]
	for p in w.players.values():
		if !is_instance_valid(p):continue
		if !p.inside:
			p.inside=true
			p.roof=false
			p.offset=PASSENGER_SLOTS[p.peer%PASSENGER_SLOTS.size()]
		p.update_pose()

func vote(p,index:int):
	if !is_server() or !active or phase!=ROUTE or index<0 or index>=CHAPTERS.size():return
	if !is_instance_valid(p) or w.players.get(p.peer)!=p:return
	if votes.is_empty():vote_time=VOTE_SECONDS
	votes[p.peer]=index
	_poll(0.)

func _poll(dt:float):
	for peer in votes.keys():
		if !w.players.has(peer):votes.erase(peer)
	if votes.is_empty():
		vote_time=0.
		return
	vote_time=maxf(0.,vote_time-dt)
	if votes.size()<w.players.size() and vote_time>0.:return
	var result=int(votes.get(1,0))
	for i in CHAPTERS.size():
		if votes.values().count(i)>votes.values().count(result):result=i
	stage=result
	votes.clear()
	vote_time=0.
	_start_instance()

func _store_only():
	for id in loot_order.duplicate():
		var l=loot.get(id)
		if l!=null and l.state=="cargo":
			l.vel=Vector3.ZERO
			l.spin=0.
			continue
		_remove_loot_visual(id)
		loot.erase(id)
		loot_order.erase(id)

func quote(l)->int:
	return roundi(l.value*(1.35 if l.kind==demand else 1.))

# Disjoint pairs allow a deterministic quote without consuming anything
# during preview. Prices use residual value after damage and today's demand.
const SETS=[
	["lens","chip","光学模组",.35],
	["battery","coil","应急电源",.30],
	["medkit","spray","急救套装",.25],
	["beacon","flare","搜救套装",.32],
	["heavy","scrap","保险箱修复包",.22]
]

func bundle_quote():
	var by_kind={}
	var result={"bonus":0,"subtotal":0,"ids":[],"names":[]}
	for id in _cargo_ids():
		var l=loot[id]
		if !by_kind.has(l.kind):by_kind[l.kind]=[]
		by_kind[l.kind].append(id)
	for pair in SETS:
		var a=by_kind.get(pair[0],[])
		var b=by_kind.get(pair[1],[])
		var n=mini(a.size(),b.size())
		if n==0:continue
		for group in [a,b]:group.sort_custom(func(x,y):return loot[x].value>loot[y].value)
		result.names.append(pair[2]+" ×"+str(n))
		for i in n:
			var base=quote(loot[a[i]])+quote(loot[b[i]])
			result.subtotal+=base
			result.bonus+=roundi(base*pair[3])
			result.ids.append_array([a[i],b[i]])
	return result

func stock_value()->int:
	var amount=bundle_quote().bonus
	for id in _cargo_ids():amount+=quote(loot[id])
	return amount

func _wear()->bool:
	for unit in w.car.wheels.values():
		if unit.tire.hp<100:return true
	return false

# Only the host commits sales and spending. Quantity is always derived from live stock.
func service(p,code:int):
	if !active or !is_server() or phase!=DOCK or p.peer!=1:return
	if code==20:
		if coins>=60 and tires_due:
			for unit in w.car.wheels.values():unit.tire.hp=100
			tires_due=false
			coins-=60
		return
	if code==21:
		if coins>=40 and GameState.fuel<59.95:
			GameState.fuel=60.
			coins-=40
		return
	if code==22:
		if coins>=90 and lives<LIVES_START+2:
			lives+=1
			coins-=90
		return
	if code==30:
		if trip==TRIPS and sales<quota:
			if sales+stock_value()>=quota:
				_say("先出售货物补足配额","alert")
				return
			_defeat("周期配额不足 · 差 $%d"%(quota-sales))
			return
		phase=REWARD
		last_bonus=maxi(0,sales-quota)
		_generate_offer()
		return
	if code!=23 and (code<0 or code>LOOT_DEFS.size()):return
	var target="" if code in [0,23] else LOOT_DEFS.keys()[code-1]
	var combo=bundle_quote()
	var amount=combo.bonus if target=="" else 0
	for id in _cargo_ids():
		if code==23 and id not in combo.ids:continue
		var l=loot[id]
		if target!="" and target!=l.kind:continue
		amount+=quote(l)
		_remove_loot_visual(id)
		loot.erase(id)
		loot_order.erase(id)
	if amount==0:return
	var due=maxi(0,quota-sales)
	sales+=amount
	total_banked+=amount
	last_banked+=amount
	coins+=maxi(0,amount-due)
	last_bonus=maxi(0,sales-quota)

func _ground(v:Vector2)->Vector3:
	return Vector3(v.x,w.desert.height_at(v.x,v.y),v.y)

func limit_point(pt:Vector3,pad:float)->Vector3:
	var center=CENTERS[stage]
	var bounds=HALF[stage]-Vector2.ONE*pad
	return Vector3(clampf(pt.x,center.x-bounds.x,center.x+bounds.x),pt.y,clampf(pt.z,center.y-bounds.y,center.y+bounds.y))

func edge_info(pt:Vector3,pad:float)->Vector2:
	var d=Vector2(pt.x,pt.z)-CENTERS[stage]
	var gap=HALF[stage]-d.abs()-Vector2.ONE*pad
	if gap.x<gap.y:return Vector2(gap.x,0 if d.x>0 else 2)
	return Vector2(gap.y,1 if d.y>0 else 3)

func enforce_bounds():
	var car=w.car
	var at=car.global_position
	var clamped=limit_point(at,5.0)
	if !clamped.is_equal_approx(at):
		var outward=(at-clamped).normalized()
		if (-car.global_basis.z*car.speed).dot(outward)>0.:car.speed=0.
		car.global_position=clamped
	for p in w.players.values():
		if !is_instance_valid(p):continue
		if p.inside or p.roof or p.climb!=0.:
			p.update_pose()
			continue
		var pos=p.global_position
		var dest=limit_point(pos,.48)
		if !dest.is_equal_approx(pos):
			var dir=(pos-dest).normalized()
			p.velocity-=dir*maxf(0.,p.velocity.dot(dir))
			p.global_position=dest

func _hide_boundary():
	if is_instance_valid(boundary_node):boundary_node.queue_free()
	boundary_node=null
	boundary_key=""

func _boundary_frame():
	var p=c.local_player()
	if phase!=COMBAT or !is_instance_valid(p):
		_hide_boundary()
		return
	var at=w.car.global_position if p.inside else p.global_position
	var edge=edge_info(at,5. if p.inside else .48)
	if edge.x>32.:
		_hide_boundary()
		return
	var side=int(edge.y)
	var north_south=side%2==1
	var segment=roundi((at.x if north_south else at.z)/12.)
	var key="%d/%d/%d"%[stage,side,segment]
	if key==boundary_key:return
	_hide_boundary()
	boundary_key=key
	boundary_node=Node3D.new()
	w.add_child(boundary_node)
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("ffb854")
	var axis=Vector2.RIGHT if north_south else Vector2.DOWN
	var origin2=CENTERS[stage]+[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP][side]*HALF[stage]
	for j in range(-7,8):
		var a=origin2+axis*(segment*12.+j*4.-origin2.dot(axis))
		if absf((a-CENTERS[stage]).dot(axis))>HALF[stage].dot(axis):continue
		var node=G.group(boundary_node,_ground(a))
		node.rotation.y=0. if north_south else PI*.5
		var post=G.cyl(node,Vector3.UP*.63,.057,1.26,"214052")
		for y in [.94,1.14]:
			G.cyl(post.get_parent(),Vector3.UP*y,.062,.078,"ffb854").material_override=mat
		for s in [-1,1]:
			G.box(node,Vector3(.11*s,1.45,0),Vector3(.34,.057,.055),"ffb854").material_override=mat
			node.get_child(-1).rotation.z=s*.58

const HUNTER_WARN_LEAD:=10.0
const HUNTER_NAME:="暴君追猎者"
const LIVES_START:=3
const PICK_RADIUS:=2.75
const TOSS_RANGE:=6.0
const EXTRACT_TIME:=1.5
const REVIVE_TIME:=1.6
const SOLO_REDEPLOY:=2.2
const AUTO_RECALL:=18.0
const EXIT_RADIUS:=9.0
const CARGO_FLOOR_Y:=.70
const CARGO_X:=.86
const CARGO_Z_MIN:=-.9
const CARGO_Z_MAX:=4.9
const CARGO_IMPACT:=5.8
const SCAN_COOLDOWN:=6.0
const SCAN_RADIUS:=16.0
const SCAN_DURATION:=7.0
const REROLL_COST:=50
const PASSENGER_SLOTS=[Vector3(.22,.72,.2),Vector3(-.22,.72,1.0),Vector3(.12,.72,1.9)]
const LOOT_DEFS={
	"fragile":{"name":"易碎瓷瓶","size":"large","weight":0.9,"vmin":75,"vmax":115,"color":"e8d4b0","desc":"搬运者受伤会损失 25% 价值"},
	"medkit":{"name":"急救箱","size":"large","weight":0.8,"vmin":40,"vmax":60,"color":"7fe0c0","desc":"拾取时回复携带者 20 生命"},
	"siren":{"name":"尖叫图腾","size":"large","weight":1.2,"vmin":140,"vmax":200,"color":"ff8c5a","desc":"拾取时会惊动附近的巡逻队"},
	"beacon":{"name":"余晖共鸣器","size":"large","weight":1.0,"vmin":110,"vmax":160,"color":"ffd36b","desc":"携带时周期性吸引最近的巡逻队"},
	"battery":{"name":"不稳定电池","size":"large","weight":1.5,"vmin":100,"vmax":150,"color":"78d8ff","desc":"携带时周期性电击搬运者"},
	"heavy":{"name":"沉重保险箱","size":"large","weight":2.4,"vmin":170,"vmax":230,"color":"c2a378","desc":"很重，移动速度大幅降低"},
	"scrap":{"name":"回收零件","size":"small","inv":31,"value":42,"weight":0.25,"color":"a6b2ad","desc":"普通小物件，可放入背包"},
	"coil":{"name":"铜线圈","size":"small","inv":32,"value":58,"weight":0.35,"color":"c98d4e","desc":"回收小物件，可放入背包"},
	"lens":{"name":"光学镜片","size":"small","inv":33,"value":82,"weight":0.2,"color":"9fd6e8","desc":"回收小物件，可放入背包"},
	"chip":{"name":"余晖芯片","size":"small","inv":34,"value":108,"weight":0.2,"color":"ffd36b","desc":"高价值小物件，可放入背包"},
	"spray":{"name":"急救喷雾","size":"small","inv":35,"value":38,"weight":0.2,"color":"ff8f7a","desc":"小物件，使用回复 25 生命"},
	"flare":{"name":"探测信号棒","size":"small","inv":36,"value":46,"weight":0.25,"color":"ff9a47","desc":"小物件，使用发射 24m 探测波"}
}
const SMALL_TO_KIND={31:"scrap",32:"coil",33:"lens",34:"chip",35:"spray",36:"flare"}
const SQUAD_TABLE=[
	[["runner","runner","chime"],["ram","runner","lobber"],["runner","burner","scout"],["repair","runner","ram"],["carrier","runner","chime"]],
	[["runner","ram","prism"],["burner","scout","runner"],["carrier","runner","repair"],["chime","runner","lobber"],["burner","ram","prism"]],
	[["runner","burner","ram"],["scout","prism","runner"],["crawler","repair","runner"],["ram","chime","burner"],["carrier","runner","prism"],["lobber","runner","scout"]]
]
var c
var w
var view
var active=false
var phase=OFF
var phase_age=0.0
var seed_id=0
var rng=RandomNumberGenerator.new()
var stage=0
var quota=1500
var time_limit=1800.0
var time_left=1800.0
var banked=0
var coins=0
var lives=LIVES_START
var kills=0
var total_banked=0
var elapsed_total=0.0
var damage_mult=1.0
var last_banked=0
var last_bonus=0
var settled_total=0
var last_settled=0
var last_cargo_count=0
var defeat_reason=""
var vehicles:Array=[]
var furniture:Array=[]
var offer:Array=[]
var reward_picked:=-1
var reward_history:Array=[]
var saved_parts={}
var parts_saved=false
var saved_bags={}
var bags_saved=false
var cargo_vis:Array=[]
var reward_vis:Array=[]
var exit_node:Node3D
var scan_marks={}
var scan_cds={}
var scan_pulses:Array=[]
var echo_dir=Vector2.ZERO
var echo_until=0.

var scan_seq:=0
var rv_scan_timer:=0.0
var noise_tick:=0.0
var cargo_feed_cd:=0.0
var loot={}
var loot_order=[]
var loot_nodes={}
var next_loot_id=1
var sticky_bombs:Dictionary={}
var remote_sticky:Dictionary={}
var next_sticky_id=1
var enemy_ids={}
var next_enemy_id=1
var hunter_active=false
var hunter_id=-1
var hunter_age=0.0
var events:Array=[]
var event_seq:=0
var quota_hit:=false
var revive={}
var solo_down={}
var revive_age={}
var dodge_seen={}
var extract_t=0.0
var saved_tod=9.0
var saved_cycle=true
var saved_valid=false
var ghosts={}
var ghost_dead={}
var mats={}
var remote_offer:Array=[]
var remote_reward_picked:=-1
var remote_scan_pulses:Array=[]
var remote_scan_seq:=-1
var remote_vehicles:Array=[]
var remote_furniture:Array=[]

func setup(system):
	c=system
	w=c.w
	view=preload("res://scripts/ExpeditionOverlay.gd").new()
	view.run=self
	w.ui.game.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.visible=false

func is_server()->bool:
	return w.multiplayer.is_server()

func _say(message:String,kind:String="info"):
	if !is_server():return
	event_seq+=1
	events.append([event_seq,message,kind])
	if events.size()>8:events.pop_front()

func _sync_canonical_events_dummy():
	pass

func active_run()->bool:
	return active and phase!=OFF

func rpc_ready()->bool:
	return w!=null and NetworkManager.online

func _reset_players():
	for p in w.players.values():
		if !is_instance_valid(p):continue
		p.downed=false
		p.exp_guard=1.0
		p.dodge_cd_mult=1.0
		p.exp_speed_mult=1.0
		p.exp_stamina_drain_mult=1.0
		p.exp_stamina_regen_mult=1.0
		p.stamina=100.0
		p.stamina_exhausted=false
		p.stamina_recover_delay=0.0
		if p.life.hp<=0.0:p.life.hp=30.0
		p.velocity=Vector3.ZERO
		if p.has_method("update_pose"):p.update_pose()
	if w.car!=null:w.car.exp_turbo=1.0

func _restore_time():
	if !saved_valid:return
	saved_valid=false
	if w.desert!=null:
		w.desert.set_day_cycle_enabled(saved_cycle)
		w.desert.set_time_of_day(saved_tod)

func _set_tod(hour:float):
	if w.desert==null:return
	w.desert.set_day_cycle_enabled(false)
	w.desert.set_time_of_day(hour)
	if rpc_ready():w.exp_set_time_rpc.rpc(hour)

func _equip_all():
	if c!=null:
		c.exp_manual_stow=false
		c.ink.reset()
		c.start_loadout()
	if is_server() and rpc_ready():w.exp_equip_rpc.rpc()

func _sync_local_cannon():
	if c==null:return
	c.exp_manual_stow=false
	if phase==COMBAT:c.start_loadout()
	else:c.set_cannon(false)

func _save_bags():
	if bags_saved:return
	bags_saved=true
	saved_bags.clear()
	for p in w.players.values():
		if !is_instance_valid(p):continue
		saved_bags[p.peer]={"items":p.life.items.duplicate(true),"batch":p.life.batch.duplicate(true),"favorites":p.life.favorites.duplicate(),"valves":p.life.valves.duplicate()}

func _restore_bags():
	if !bags_saved:return
	bags_saved=false
	for p in w.players.values():
		if !is_instance_valid(p) or !saved_bags.has(p.peer):continue
		var b:Dictionary=saved_bags[p.peer]
		p.life.items=Array(b["items"]).duplicate(true)
		p.life.batch=Dictionary(b["batch"]).duplicate(true)
		p.life.favorites=Array(b["favorites"]).duplicate()
		p.life.valves=b.get("valves",[0,0,0,0,0]).duplicate()
		p.life.deliver_launcher()
	saved_bags.clear()

func _reset_backpack(p):
	if p==null or !is_instance_valid(p):return
	var L=p.life.LAUNCHER
	p.life.items=[[37,0,0],[L,16,0],[5,6,0]]
	p.field_active=false
	p.life.valves=[0,0,0,0,0]
	p.life.batch={16:[0,100.],6:[0,100.]}
	p.life.favorites=[37,L,37,L]
	p.life.launcher_pending=false
	p.held=-1
	p.hammer=false
	p.wire_tool=false
	p.gear=-1
	p.cook=[]
	p.plan=-1
	p.sleeping=false
	p.roof=false
	p.climb=0.0
	p.downed=false

func _equip_launcher(p):
	if p==null or !is_instance_valid(p):return
	var L=p.life.LAUNCHER
	if !p.life.has_kind(L):p.life.add(L)
	if !p.life.launcher_ready():p.life.favorites[0]=L
	p.life.deliver_launcher()

func _apply_rewards_to_players(p=null):
	var targets=[]
	if p!=null:
		if is_instance_valid(p):targets.append(p)
	else:
		for q in w.players.values():
			if is_instance_valid(q):targets.append(q)
	for q in targets:
		q.exp_guard=1.0
		q.dodge_cd_mult=1.0
		q.exp_stamina_drain_mult=.75 if "fur_stove" in furniture else 1.0
		q.exp_stamina_regen_mult=1.25 if "fur_stove" in furniture else 1.0
	if w.car!=null:w.car.exp_turbo=1.25 if "veh_turbo" in vehicles else 1.0

func _restore_weapon_parts():
	if !parts_saved:return
	parts_saved=false
	if c!=null and !saved_parts.is_empty():
		c.weapon_id=30
		c.ink.reset()
		c.parts=saved_parts.duplicate(true)
		c._on_parts_changed()
	saved_parts={}

func _reset_carry_visual():
	for id in movers.keys():_free_mover(id)
	for player in w.players.values():
		if is_instance_valid(player):player.hauling=false

func _clear_reward_visuals():
	for n in reward_vis:
		if is_instance_valid(n):n.queue_free()
	reward_vis.clear()

func _add_reward_root(pos:Vector3)->Node3D:
	var root=Node3D.new()
	w.car.add_child(root)
	root.position=pos
	reward_vis.append(root)
	return root

func _sync_reward_visuals():
	_clear_reward_visuals()
	if w==null or w.car==null:return
	for id in vehicles:
		match String(id):
			"veh_scanner":
				var r=_add_reward_root(Vector3(0,3.12,-1.9))
				G.part(r,Vector3(0,.06,0),Vector3(.34,.1,.34),"2c444b","alloy",.04)
				G.cyl(r,Vector3(0,.18,0),.04,.24,"c9a15a",.9,16)
				var dish=G.cyl(r,Vector3(0,.36,0),.24,.08,"e5c37a",.55,20)
				dish.rotation.x=.55
				G.cyl(r,Vector3(0,.45,.07),.02,.18,"b8c7c8",1.,10)
			"veh_pad":
				var r=_add_reward_root(Vector3(0,0,0))
				G.part(r,Vector3(0,.704,2.0),Vector3(1.72,.012,4.1),"3d484d","rubber",.02)
			"veh_silencer":
				var r=_add_reward_root(Vector3(.55,.56,4.55))
				var pipe=G.cyl(r,Vector3(0,0,0),.085,.52,"5d6d72",1.,16)
				pipe.rotation.x=PI*.5
				G.cyl(r,Vector3(0,0,.27),.11,.12,"9aa9aa",1.,16).rotation.x=PI*.5
			"veh_turbo":
				var r=_add_reward_root(Vector3(0,3.1,3.15))
				G.part(r,Vector3(0,.05,0),Vector3(.42,.16,.46),"394a52","alloy",.05)
				G.cyl(r,Vector3(.0,.13,.06),.085,.18,"c9a15a",.9,16)
				G.part(r,Vector3(0,.02,-.2),Vector3(.3,.08,.18),"222c30","steel",.03)
	for id in furniture:
		match String(id):
			"fur_cot":
				var r=_add_reward_root(Vector3(-.5,3.08,.8))
				var roll=G.cyl(r,Vector3(0,.11,0),.13,1.15,"a45c3a",1.,16)
				roll.rotation.z=PI*.5
				G.part(r,Vector3(-.32,.11,0),Vector3(.07,1.32,.1),"c98e57","hide",.03)
				G.part(r,Vector3(.32,.11,0),Vector3(.07,1.32,.1),"c98e57","hide",.03)
				G.part(r,Vector3(0,.2,0),Vector3(.38,.19,.2),"d8c39a","hide",.05)
			"fur_stove":
				var r=_add_reward_root(Vector3(.5,3.08,.7))
				G.part(r,Vector3(0,.13,0),Vector3(.46,.24,.36),"4f6064","steel",.05)
				G.part(r,Vector3(0,.26,0),Vector3(.36,.03,.27),"232b2e","steel",.02)
				G.cyl(r,Vector3(-.11,.06,.18),.032,.14,"c9a15a",1.,12).rotation.x=PI*.35
				G.cyl(r,Vector3(.11,.06,.18),.032,.14,"c9a15a",1.,12).rotation.x=PI*.35
			"fur_radio":
				var r=_add_reward_root(Vector3(0,3.08,-2.45))
				G.part(r,Vector3(0,.1,0),Vector3(.36,.18,.25),"354850","enamel",.04)
				G.part(r,Vector3(0,.13,-.13),Vector3(.22,.09,.03),"0f1719","steel",.015)
				G.cyl(r,Vector3(.1,.36,.05),.016,.44,"b8c7c8",1.,10)
				G.part(r,Vector3(-.04,.2,0),Vector3(.08,.06,.08),"edb85c","alloy",.02)
			"fur_cooler":
				var r=_add_reward_root(Vector3(.5,3.08,2.65))
				G.part(r,Vector3(0,.16,0),Vector3(.58,.3,.4),"dbe4e0","enamel",.06)
				G.part(r,Vector3(0,.32,0),Vector3(.6,.07,.42),"5d7f86","enamel",.04)
				G.part(r,Vector3(0,.17,-.21),Vector3(.16,.05,.02),"8ca3a5","alloy",.01)
			"fur_med":
				var r=_add_reward_root(Vector3(-.5,3.08,2.55))
				G.part(r,Vector3(0,.17,0),Vector3(.44,.32,.25),"e9efe9","enamel",.05)
				G.part(r,Vector3(0,.17,-.13),Vector3(.2,.055,.02),"d9483e","enamel",.01)
				G.part(r,Vector3(0,.17,-.13),Vector3(.055,.18,.02),"d9483e","enamel",.01)

func _entry_pos()->Vector3:
	return _ground(ENTRIES[stage])

func _exit_pos()->Vector3:
	return _ground(EXITS[stage])

func _reset_motion():
	w.car.speed=0.
	w.car.yaw_rate=0.
	w.car.steer_phi=0.
	w.car.heave=0.
	w.car.pitch_speed=0.
	w.car.roll_speed=0.
	w.car.contacts=0
	for unit in w.car.wheels.values():
		unit.ground=-INF
		unit.ground_speed=0.
		unit.height=INF
		unit.travel=0.
		unit.vertical_speed=0.
		unit.omega=0.
		unit.contact=false
		unit.peak_impact=0.

func _place_at_entry():
	if w.car==null:return
	w.car.global_transform=Transform3D(Basis.IDENTITY,_entry_pos())
	_reset_motion()
	w.car.driver=0
	var list=[]
	for p in w.players.values():
		if is_instance_valid(p):list.append(p)
	list.sort_custom(func(a,b):return a.peer<b.peer)
	var driver=null
	for p in list:
		if p.peer==1:driver=p
	if driver==null and list.size()>0:driver=list[0]
	var pi=0
	for p in list:
		p.velocity=Vector3.ZERO
		p.axes=Vector2.ZERO
		p.inside=true
		p.roof=false
		p.climb=0.0
		p.sleeping=false
		p.downed=false
		p.dodge_t=0.0
		p.lift=0.0
		p.grounded=true
		if p==driver:
			p.offset=Vector3(.24,.72,-1.16)
			p.yaw=0.0
			p.pitch=-.045
			p.update_pose()
			p.seat()
			if w.car.driver==0:w.car.driver=p.peer
			p.update_pose()
		else:
			p.offset=PASSENGER_SLOTS[pi%PASSENGER_SLOTS.size()]
			pi+=1
			p.yaw=0.0
			p.pitch=-.04
			p.update_pose()
	if w.fps_view!=null and w.fps_view.has_method("snap_next"):w.fps_view.snap_next()

func _clear_exit_zone():
	_hide_boundary()
	if exit_node!=null and is_instance_valid(exit_node):exit_node.queue_free()
	exit_node=null

func _ensure_exit_zone():
	if exit_node!=null and is_instance_valid(exit_node):return
	var pos=_exit_pos()
	var root=Node3D.new()
	w.add_child(root)
	root.global_position=pos
	var col="7ee6c9"
	var ring=FX.Lob.ring(root,EXIT_RADIUS,col)
	ring.position.y=.06
	var inner=FX.Lob.ring(root,EXIT_RADIUS*.55,col)
	inner.position.y=.07
	var beam=MeshInstance3D.new()
	var mesh=CylinderMesh.new()
	mesh.top_radius=.16
	mesh.bottom_radius=.42
	mesh.height=13.0
	mesh.radial_segments=16
	beam.mesh=mesh
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(col)
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a=.15
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	beam.material_override=mat
	beam.position=Vector3(0,6.5,0)
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	G.part(root,Vector3(0,.26,0),Vector3(2.4,.5,.7),"294b4d","enamel",.09)
	G.part(root,Vector3(0,.55,0),Vector3(2.1,.1,.62),"7ee6c9","alloy",.03)
	# sign faces the entry road (+Z)
	var sign=G.sign_text(root,Vector3(0,2.25,.15),"撤 离 点   E X I T","c8ffe8",.30,0)
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test=true
	var light=OmniLight3D.new()
	light.light_color=Color(col)
	light.light_energy=1.1
	light.omni_range=13.0
	light.position=Vector3(0,2.0,0)
	root.add_child(light)
	exit_node=root

func reset():
	district.clear(self)
	_return_road()
	if c!=null:c.set_cannon(false)
	_clear_sticky_all()
	_clear_loot_all()
	_clear_ghosts()
	_clear_exp_enemies()
	if c!=null and c.hazards!=null:
		for h in c.hazards:
			if is_instance_valid(h):h.queue_free()
		c.hazards.clear()
	if c!=null and c.projectiles!=null:
		for pr in c.projectiles:
			if is_instance_valid(pr):pr.queue_free()
		c.projectiles.clear()
	_clear_exit_zone()
	_clear_reward_visuals()
	_restore_weapon_parts()
	_restore_bags()
	_reset_carry_visual()
	_reset_players()
	_restore_time()
	phase=OFF
	active=false
	revive.clear();solo_down.clear();revive_age.clear();dodge_seen.clear()
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	events.clear();quota_hit=false
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	offer.clear();remote_offer.clear();reward_picked=-1;remote_reward_picked=-1
	vehicles.clear();furniture.clear();remote_vehicles.clear();remote_furniture.clear()
	remote_scan_pulses.clear();remote_scan_seq=-1
	settled_total=0;last_settled=0;last_cargo_count=0
	phase_age=0.0
	if view!=null:
		view.visible=false
		view.queue_redraw()

func begin_run(force_seed:int=-1):
	if !is_server():return
	if c.relay.active():c.relay.stop()
	if c.arena_active:c.exit_arena(false)
	_clear_host_world()
	_clear_loot_all()
	_clear_ghosts()
	_clear_exit_zone()
	_clear_reward_visuals()
	_reset_carry_visual()
	if c!=null:c.set_cannon(false)
	if !parts_saved:
		saved_parts=c.parts.duplicate(true) if (c!=null) else {}
		parts_saved=true
	if c!=null:
		c.parts=Parts.DEFAULTS.duplicate(true)
		c._on_parts_changed()
	_save_bags()
	seed_id=force_seed if force_seed>=0 else randi_range(1,999999)
	rng.seed=seed_id
	stage=0
	_road_snapshot()
	cycle=1
	trip=1
	sales=0
	demand=""
	lives=LIVES_START
	coins=0
	kills=0
	total_banked=0
	elapsed_total=0.0
	vehicles=[]
	furniture=[]
	offer=[]
	reward_picked=-1
	reward_history=[]
	settled_total=0
	last_settled=0
	last_cargo_count=0
	last_banked=0
	last_bonus=0
	defeat_reason=""
	damage_mult=1.0
	scan_seq=0
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	events.clear();quota_hit=false
	for p in w.players.values():
		if !is_instance_valid(p):continue
		_reset_backpack(p)
		_apply_rewards_to_players(p)
		_equip_launcher(p)
	if !saved_valid:
		saved_valid=true
		saved_cycle=w.desert.day_cycle_enabled if w.desert!=null else true
		saved_tod=w.desert.day_hour if w.desert!=null else 9.0
	_prepare_briefing()

func _prepare_briefing():
	_clear_host_world()
	_clear_ghosts()
	_store_only()
	_clear_exit_zone()
	_reset_carry_visual()
	revive.clear();solo_down.clear();revive_age.clear();dodge_seen.clear()
	extract_t=0.0
	banked=0
	settled_total=0
	last_settled=0
	last_cargo_count=0
	last_banked=0
	last_bonus=0
	quota=quota_for(cycle)
	votes.clear()
	vote_time=0.
	time_limit=1800.
	time_left=time_limit
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	events.clear();quota_hit=false
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	rv_scan_timer=0.0;noise_tick=0.0
	offer=[];reward_picked=-1
	active=true
	phase=ROUTE
	phase_age=0.0
	for p in w.players.values():
		if !is_instance_valid(p):continue
		_apply_rewards_to_players(p)
		_equip_launcher(p)
		p.downed=false
		p.life.food=90.0
		p.life.hp=90.0
		p.life.burning=0.0
		p.life.heat_time=0.0
		p.exp_speed_mult=1.0
		p.knockdown_t=0.0
		p.stick_t=0.0
		p.stamina=100.0
		p.stamina_exhausted=false
		p.stamina_recover_delay=0.0
		p.velocity=Vector3.ZERO
		p.axes=Vector2.ZERO
		p.held=-1
		p.hammer=false
		p.wire_tool=false
		p.gear=-1
		p.cook=[]
		p.plan=-1
		p.sleeping=false
		if p.driving():w.car.driver=0
	_place_at_entry()
	_sync_reward_visuals()
	if c!=null:
		c.set_cannon(false)
		c.exp_manual_stow=false
	_set_tod(21.6+float(stage)*0.4)
	view.visible=true
	view.queue_redraw()

func _start_instance():
	_clear_host_world()
	_clear_ghosts()
	_store_only()
	_reset_carry_visual()
	revive.clear();solo_down.clear();revive_age.clear();dodge_seen.clear()
	banked=0
	settled_total=0
	last_settled=0
	last_cargo_count=0
	last_banked=0
	last_bonus=0
	time_left=time_limit
	extract_t=0.0
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	events.clear();quota_hit=false
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	rv_scan_timer=0.0;noise_tick=0.0
	offer=[];reward_picked=-1
	phase=COMBAT
	phase_age=0.0
	for p in w.players.values():
		if !is_instance_valid(p):continue
		dodge_seen[p.peer]=p.dodge_serial
		_apply_rewards_to_players(p)
		p.held=-1;p.hammer=false;p.wire_tool=false;p.gear=-1;p.cook=[];p.plan=-1
	_place_at_entry()
	_sync_reward_visuals()
	_equip_all()
	_set_tod(21.6+float(stage)*0.4)
	_ensure_exit_zone()
	_spawn_loot()
	_spawn_squads()
	district.start(self)
	view.visible=true
	view.queue_redraw()

func _clear_instance():
	# Legacy helper name kept for tests/tools: behaves like a successful settle when quota met.
	_settle_chapter()

func _settle_chapter():
	var count=_cargo_count()
	var total=_cargo_total()
	last_cargo_count=count
	last_settled=total
	settled_total=total
	last_banked=0
	last_bonus=0
	demand=REQUESTS[rng.randi_range(0,REQUESTS.size()-1)]
	tires_due=_wear()
	w.car.speed=0.
	w.car.driver=0
	if c!=null:c.set_cannon(false)
	_clear_host_world()
	_clear_ghosts()
	_store_only()
	_clear_exit_zone()
	_reset_carry_visual()
	revive.clear();solo_down.clear();revive_age.clear()
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	time_left=0.0
	extract_t=0.0
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	for p in w.players.values():
		if !is_instance_valid(p):continue
		p.downed=false
		p.life.hp=90.0
		p.life.food=90.0
		p.life.burning=0.0
		p.life.heat_time=0.0
		p.exp_speed_mult=1.0
		p.knockdown_t=0.0
		p.stick_t=0.0
		p.stamina=100.0
		p.stamina_exhausted=false
		p.stamina_recover_delay=0.0
		p.velocity=Vector3.ZERO
		p.axes=Vector2.ZERO
		p.held=-1;p.hammer=false;p.wire_tool=false;p.gear=-1;p.cook=[];p.plan=-1
		if p.driving():w.car.driver=0
		p.inside=true
		p.roof=false
		p.climb=0.0
		p.offset=Vector3(.22,.72,-.18)
		p.update_pose()
	phase=DOCK
	phase_age=0.
	events.clear()
	reward_picked=-1
	view.visible=true
	view.queue_redraw()

func _victory():
	if c!=null:c.set_cannon(false)
	_clear_host_world()
	_clear_ghosts()
	_clear_loot_all()
	_clear_exit_zone()
	_reset_carry_visual()
	revive.clear();solo_down.clear();revive_age.clear()
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	for p in w.players.values():
		if !is_instance_valid(p):continue
		if p.downed:
			p.downed=false
			p.life.hp=45.0
		p.held=-1
	phase=VICTORY
	phase_age=0.0
	view.queue_redraw()

func _defeat(reason:String):
	defeat_reason=reason
	if phase==COMBAT and settled_total<=0:
		last_settled=_cargo_total()
		last_cargo_count=_cargo_count()
	if c!=null:c.set_cannon(false)
	_clear_host_world()
	_clear_ghosts()
	_clear_loot_all()
	_clear_exit_zone()
	_reset_carry_visual()
	for p in w.players.values():
		if !is_instance_valid(p):continue
		if p.downed:
			p.downed=false
			p.life.hp=30.0
		p.life.burning=0.0
		p.velocity=Vector3.ZERO
		p.exp_speed_mult=1.0
		p.held=-1
		p.update_pose()
	revive.clear();solo_down.clear();revive_age.clear()
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	phase=DEFEAT
	phase_age=0.0
	view.queue_redraw()

func restart():
	if !is_server():return
	begin_run()

func stop_run():
	if !is_server():return
	_return_road()
	if c!=null:c.set_cannon(false)
	_clear_host_world()
	_clear_ghosts()
	_clear_loot_all()
	_clear_exit_zone()
	_clear_reward_visuals()
	_reset_carry_visual()
	_reset_players()
	_restore_weapon_parts()
	_restore_bags()
	_restore_time()
	phase=OFF
	active=false
	defeat_reason=""
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	events.clear();quota_hit=false
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	offer.clear();reward_picked=-1
	vehicles.clear();furniture.clear()
	remote_scan_pulses.clear();remote_scan_seq=-1
	revive.clear();solo_down.clear();revive_age.clear()
	view.visible=false
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.queue_redraw()
	if w.has_method("note"):
		for p in w.players.values():
			if is_instance_valid(p):w.note(p,"已离开夜潮远征 · 回到自由公路")

func on_player_joined(p):
	if !active or p==null or !is_instance_valid(p):return
	if bags_saved and !saved_bags.has(p.peer):
		saved_bags[p.peer]={"items":p.life.items.duplicate(true),"batch":p.life.batch.duplicate(true),"favorites":p.life.favorites.duplicate(),"valves":p.life.valves.duplicate()}
	_reset_backpack(p)
	_equip_launcher(p)
	_apply_rewards_to_players(p)
	p.life.food=90.0
	p.life.hp=90.0
	p.life.burning=0.0
	p.life.heat_time=0.0
	p.downed=false
	p.knockdown_t=0.0
	p.stick_t=0.0
	p.exp_speed_mult=1.0
	p.stamina=100.0
	p.stamina_exhausted=false
	p.stamina_recover_delay=0.0
	p.inside=true
	p.roof=false
	p.climb=0.0
	p.offset=PASSENGER_SLOTS[p.peer%PASSENGER_SLOTS.size()]
	p.yaw=0.0
	p.pitch=-.04
	p.update_pose()

# ---------------------------------------------------------------------------
# Input handlers / gacha draw
# ---------------------------------------------------------------------------
func handle_key(keycode:int)->bool:
	if !active:return false
	if phase==COMBAT and keycode==KEY_C:
		w.issue("crouch",0)
		return true
	if keycode==KEY_P:
		w.issue("exp_leave",0)
		return true
	if phase==ROUTE:
		if keycode>=KEY_1 and keycode<=KEY_3:w.issue("exp_vote",keycode-KEY_1)
		elif keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:w.issue("exp_vote",votes.get(w.multiplayer.get_unique_id(),0))
		return keycode!=KEY_ESCAPE
	if phase==DOCK:
		if keycode==KEY_A:w.issue("exp_service",0)
		if keycode in [KEY_ENTER,KEY_KP_ENTER] and (trip<TRIPS or sales>=quota):w.issue("exp_service",30)
		return keycode!=KEY_ESCAPE
	if phase==REWARD:
		if keycode>=KEY_1 and keycode<=KEY_3:
			w.issue("exp_choice",keycode-KEY_1)
			return true
		if keycode==KEY_R:
			w.issue("exp_reroll",0)
			return true
		if keycode in [KEY_ENTER,KEY_KP_ENTER]:
			w.issue("exp_continue",0)
			return true
		if keycode==KEY_ESCAPE:return false
		return true
	if phase in [VICTORY,DEFEAT]:
		if keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_R,KEY_1]:
			w.issue("exp_restart",0)
			return true
		if keycode==KEY_ESCAPE:return false
		return true
	return false

func _generate_offer():
	var st={"parts":c.parts.duplicate(true) if (c!=null) else Parts.DEFAULTS,"vehicles":vehicles,"furniture":furniture}
	var bias=clampf(float(last_bonus)/900.0,0.0,1.0)
	offer=Rewards.roll_offer(rng,st,bias)
	reward_picked=-1
	phase_age=0.0

func player_choice(p,idx:int):
	if !is_server() or !active:return
	if phase==REWARD:
		if reward_picked>=0 or idx<0 or idx>=offer.size():return
		if _apply_reward(idx,p):
			reward_picked=idx

func player_reroll(p):
	if !is_server() or !active or phase!=REWARD or reward_picked>=0:return
	if coins<REROLL_COST:
		_say("余额不足 · 刷新卡池需要 $%d"%REROLL_COST,"alert")
		return
	coins-=REROLL_COST
	_generate_offer()
	_say("刷新卡池 · -$%d"%REROLL_COST,"gold")

func player_continue(p):
	if !is_server() or !active or phase!=REWARD or reward_picked<0:return
	if trip==TRIPS:
		cycle+=1
		trip=1
		sales=0
	else:trip+=1
	_prepare_briefing()

func _apply_reward(idx:int,p)->bool:
	if idx<0 or idx>=offer.size():return false
	var card:Dictionary=offer[idx]
	var cat=String(card.get("cat","item"))
	var cname=String(card.get("name",""))
	match cat:
		"item":
			var kind=int(card.get("kind",31))
			var added=0
			for q in w.players.values():
				if !is_instance_valid(q):continue
				if q.life.add(kind):added+=1
			_say("获得道具 · %s（已放入背包）"%cname,"gold")
		"weapon":
			var slot=String(card.get("slot",""));var wid=String(card.get("part",""))
			if c!=null and slot!="" and wid in Parts.ids(slot):
				c.parts[slot]=wid
				c._on_parts_changed()
			_say("武器改造 · %s"%cname,"mint")
		"vehicle":
			var vid=String(card.get("id",""))
			if !(vid in vehicles):
				vehicles.append(vid)
				_apply_rewards_to_players()
				_sync_reward_visuals()
			_say("车辆配件 · %s"%cname,"mint")
		"furniture":
			var fid=String(card.get("id",""))
			if !(fid in furniture):
				furniture.append(fid)
				if fid=="fur_med":lives+=1
				_apply_rewards_to_players()
				_sync_reward_visuals()
			_say("家具 · %s"%cname,"mint")
		_:
			return false
	reward_history.append(String(card.get("id","")))
	return true

func _fmt_time(sec:float)->String:
	var s=maxi(0,int(ceil(sec)))
	return "%02d:%02d"%[s/60,s%60]

func _safe_spot(center:Vector3,min_d:float,max_d:float,min_sep:float,taken:Array)->Vector3:
	for attempt in 180:
		var ang=rng.randf_range(0.0,TAU)
		var dist=rng.randf_range(min_d,max_d)
		var px=center.x+cos(ang)*dist
		var pz=center.z+sin(ang)*dist
		if edge_info(Vector3(px,0,pz),5.).x<0.:continue
		var spot=c._safe_ground(px,pz)
		if spot.is_empty():continue
		if absf(float(spot.y)-w.desert.height_at(px,pz))>0.8:continue
		var ok=true
		for t in taken:
			if Vector2(float(t.x)-px,float(t.z)-pz).length()<min_sep:
				ok=false;break
		if !ok:continue
		var p=Vector3(px,float(spot.y),pz)
		taken.append(p)
		return p
	# fallback ring on nominal terrain
	var ang2=rng.randf_range(0.0,TAU)
	var px2=center.x+cos(ang2)*(min_d+max_d)*.5
	var pz2=center.z+sin(ang2)*(min_d+max_d)*.5
	var p2=limit_point(Vector3(px2,0,pz2),6.)
	p2.y=w.desert.height_at(p2.x,p2.z)+.05
	taken.append(p2)
	return p2

func _spawn_loot():
	preload("res://scripts/SalvageSites.gd").populate(self)

func _make_loot(kind:String,pos:Vector3,value:int,state:String="world")->Dictionary:
	var def:Dictionary=LOOT_DEFS[kind]
	return {"hp":100,"id":next_loot_id,"kind":kind,"size":String(def.size),"pos":pos,"local":Vector3.ZERO,"rot":Vector3.ZERO,
		"value":value,"base_value":value,"state":state,"grabbed":0,"used":false,"fx_t":0.0,"hit_cd":0.0,
		"flight_t":0.0,"flight_dur":.4,"flight_from":Vector3.ZERO,"flight_to":Vector3.ZERO,"flight_arc":.9,"spin":0.0,"vel":Vector3.ZERO}

func _lm(color:String,metal:=0.0,rough:=0.42,clear:=0.0):
	var key=color+"|"+str(metal)+"|"+str(rough)+"|"+str(clear)
	if !mats.has(key):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(color)
		m.metallic=metal
		m.roughness=rough
		if clear>0.0:
			m.clearcoat_enabled=true
			m.clearcoat=clear
			m.clearcoat_roughness=.12
		mats[key]=m
	return mats[key]

func _pcyl(parent,pos,r,h,color,top:=1.0,metal:=.55,rough:=.32):
	var n=G.cyl(parent,pos,r,h,color,top,24)
	n.material_override=_lm(color,metal,rough)
	return n

func _poval(parent,pos,size,color,metal:=.1,rough:=.22,clear:=0.0):
	var n=G.oval(parent,pos,size,color)
	n.material_override=_lm(color,metal,rough,clear)
	return n

func _pbox(parent,pos,size,color,mode:="enamel",radius:=.02):
	return G.part(parent,pos,size,color,mode,radius)

func _make_loot_prop(kind:String)->Node3D:
	var def:Dictionary=LOOT_DEFS[kind]
	var col=String(def.color)
	var root=Node3D.new()
	match kind:
		"fragile":
			_pcyl(root,Vector3(0,.03,0),.16,.06,"2d5360",.86,.25,.25)
			_pcyl(root,Vector3(0,.055,0),.17,.02,"d4af62",1.0,.7,.25)
			_poval(root,Vector3(0,.25,0),Vector3(.24,.42,.24),"ede5d2",.05,.14,1.0)
			_pcyl(root,Vector3(0,.465,0),.062,.13,"e5decc",1.0,.05,.12)
			_pcyl(root,Vector3(0,.535,0),.09,.035,"f4ecd9",1.0,.05,.12)
			_pcyl(root,Vector3(0,.255,0),.123,.055,"3e7f92",1.0,.35,.22)
			var crack=_pbox(root,Vector3(0,.255,.118),Vector3(.012,.17,.02),"6b5d46","enamel",.004)
			crack.rotation.z=.35
			_poval(root,Vector3(0,.48,0),Vector3(.11,.025,.11),"d2ac63",.7,.22)
		"medkit":
			_pbox(root,Vector3(0,.17,0),Vector3(.46,.29,.31),"e7efe9","enamel",.05)
			_pbox(root,Vector3(0,.17,-.165),Vector3(.235,.065,.025),"d9483e","enamel",.012)
			_pbox(root,Vector3(0,.17,-.165),Vector3(.065,.215,.025),"d9483e","enamel",.012)
			_pbox(root,Vector3(0,.325,.02),Vector3(.24,.045,.09),"52646c","alloy",.02)
			_pbox(root,Vector3(0,.35,.02),Vector3(.13,.035,.06),"b8c4c8","alloy",.015)
			for sx in [-1,1]:
				_pbox(root,Vector3(.215*sx,.17,0),Vector3(.035,.24,.26),"7f8e93","alloy",.012)
		"siren":
			_pcyl(root,Vector3(0,.065,0),.19,.13,"34383b",.86,.35,.45)
			_pcyl(root,Vector3(0,.075,0),.205,.025,"8a7a5d",1.0,.65,.35)
			_pcyl(root,Vector3(0,.3,0),.105,.38,"7f2c22",.76,.3,.4)
			for y in [.18,.32,.44]:
				_pcyl(root,Vector3(0,y,0),.112,.035,col,.95,.35,.35)
			var horn=_pcyl(root,Vector3(0,.34,-.16),.105,.24,"d4a25f",.38,.7,.3)
			horn.rotation.x=PI*.5
			_poval(root,Vector3(0,.58,-.02),Vector3(.15,.14,.15),"ffd27a",.05,.28)
			for sx in [-1,1]:
				var h2=_pcyl(root,Vector3(.14*sx,.56,0),.035,.2,"b18a55",.16,.7,.3)
				h2.rotation.z=-.5*sx
			_pbox(root,Vector3(0,.13,-.16),Vector3(.2,.12,.04),"d6a35f","alloy",.025)
		"beacon":
			_pcyl(root,Vector3(0,.055,0),.2,.1,"3b464c",.9,.55,.4)
			_pcyl(root,Vector3(0,.07,0),.21,.025,"d6ae62",1.0,.72,.28)
			for i in 3:
				var a=TAU*float(i)/3.0
				var strut=_pcyl(root,Vector3(cos(a)*.13,.15,sin(a)*.13),.028,.2,"8d7a58",.85,.65,.35)
				strut.rotation.z=cos(a)*-.22
			_pcyl(root,Vector3(0,.28,0),.055,.24,"7c6a4c",.85,.65,.32)
			_poval(root,Vector3(0,.58,0),Vector3(.19,.19,.19),"ffd36b",.2,.22)
			for i in 2:
				var torus=TorusMesh.new()
				torus.inner_radius=.125+float(i)*.03
				torus.outer_radius=.15+float(i)*.028
				torus.rings=28
				torus.ring_segments=8
				var ring=G.shape(root,torus,Vector3(0,.58,0),Vector3.ONE,"ffd36b")
				ring.material_override=_lm("ffd36b",.8,.25)
				ring.rotation.x=PI*.38 if i==0 else -PI*.28
				ring.rotation.z=.5 if i>0 else 0.0
		"battery":
			_pcyl(root,Vector3(0,.22,0),.15,.42,"344a54",.98,.62,.36)
			for y in [.08,.17,.26,.35]:
				_pcyl(root,Vector3(0,y,0),.158,.04,col,1.0,.4,.3)
			_pcyl(root,Vector3(0,.45,0),.15,.05,"cfd6d4",1.0,.75,.28)
			_pcyl(root,Vector3(0,.5,0),.065,.075,"b7c3c6",1.0,.75,.28)
			_pcyl(root,Vector3(.08,.495,0),.028,.07,"d8b25f",1.0,.7,.3)
			_pbox(root,Vector3(0,.23,-.15),Vector3(.12,.16,.02),"e7c24d","enamel",.01)
			for sx in [-1,1]:
				_pbox(root,Vector3(.14*sx,.42,0),Vector3(.03,.1,.06),"6b7c82","alloy",.012)
		"heavy":
			_pbox(root,Vector3(0,.25,0),Vector3(.5,.46,.4),"465158","steel",.06)
			_pbox(root,Vector3(0,.26,-.21),Vector3(.41,.34,.035),"313b42","steel",.03)
			for sx in [-1,1]:
				for sy in [0,1]:
					_poval(root,Vector3(.19*sx,.11+.28*sy,-.22),Vector3(.045,.045,.035),"b58c52",.75,.25)
			_pbox(root,Vector3(0,.49,-.02),Vector3(.12,.06,.3),"6e7b80","alloy",.025)
			for sx in [-1,1]:
				_pbox(root,Vector3(.17*sx,.47,0),Vector3(.045,.07,.3),"839196","alloy",.018)
			var wheel=_pcyl(root,Vector3(0,.26,-.245),.095,.05,"d2aa61",1.0,.8,.25)
			wheel.rotation.x=PI*.5
			var hub=_pcyl(root,Vector3(0,.26,-.28),.035,.035,"343c41",1.0,.55,.35)
			hub.rotation.x=PI*.5
			for i in 3:
				var spoke=_pbox(root,Vector3(0,.26,-.272),Vector3(.17,.032,.025),"c69c57","alloy",.015)
				spoke.rotation.z=PI*float(i)/3.0
		"scrap":
			_pcyl(root,Vector3(0,.045,0),.16,.09,"39454c",.95,.62,.5)
			_pbox(root,Vector3(0,.12,0),Vector3(.28,.09,.22),"89959b","steel",.025)
			var g1=_pcyl(root,Vector3(-.05,.19,.02),.11,.05,"c9954b",1.0,.78,.28)
			g1.rotation.x=.06
			_pcyl(g1,Vector3(0,.04,0),.038,.035,"4e5c62",1.0,.5,.35)
			var g2=_pcyl(root,Vector3(.09,.17,-.05),.07,.045,"d6aa5d",1.0,.78,.28)
			g2.rotation.z=.2
			var pipe=_pcyl(root,Vector3(-.15,.07,.08),.025,.28,"9e7a45",1.0,.65,.35)
			pipe.rotation.z=PI*.5
			_pbox(root,Vector3(.04,.11,.11),Vector3(.1,.11,.06),"5b737d","enamel",.02)
		"coil":
			_pcyl(root,Vector3(0,.12,0),.1,.18,"8a7a62",.95,.5,.4)
			_pcyl(root,Vector3(0,.025,0),.14,.035,"4a5458",1.0,.65,.35)
			_pcyl(root,Vector3(0,.215,0),.14,.035,"4a5458",1.0,.65,.35)
			for y in [.06,.1,.14,.18]:
				var wire=_pcyl(root,Vector3(0,y,0),.126,.026,col,1.0,.78,.28)
				wire.rotation.z=.07
			_pcyl(root,Vector3(0,.235,0),.03,.05,"d5b06a",1.0,.78,.3)
			var lead=_pcyl(root,Vector3(.13,.06,-.02),.016,.2,col,1.0,.78,.28)
			lead.rotation.z=-.5
		"lens":
			_pcyl(root,Vector3(0,.035,0),.12,.07,"3b4b52",.85,.55,.4)
			var frame=_pcyl(root,Vector3(0,.18,0),.125,.055,"c9a15a",1.0,.8,.28)
			frame.rotation.x=PI*.5
			var glass=_pcyl(root,Vector3(0,.18,.022),.098,.028,"9fd6e8",1.0,.15,.08)
			glass.rotation.x=PI*.5
			glass.material_override=_lm("9fd6e8",.1,.06,.85)
			for sx in [-1,1]:
				_pbox(root,Vector3(.16*sx,.06,0),Vector3(.025,.11,.08),"b58a52","alloy",.015).rotation.z=-.3*sx
		"chip":
			_pbox(root,Vector3(0,.035,0),Vector3(.26,.035,.2),"28343a","enamel",.015)
			_pbox(root,Vector3(0,.06,0),Vector3(.22,.018,.16),"1d4d4a","steel",.01)
			_pbox(root,Vector3(0,.075,0),Vector3(.095,.022,.095),"d6b05f","alloy",.012)
			for i in 3:
				_pbox(root,Vector3(-.07+i*.07,.076,.055),Vector3(.035,.012,.035),"d8b25f","alloy",.006)
			for sx in [-1,1]:
				for sz in [-1,1]:
					_pcyl(root,Vector3(.105*sx,.075,.07*sz),.014,.02,"d2a85b",1.0,.8,.3)
		"spray":
			_pcyl(root,Vector3(0,.17,0),.068,.26,"f1ede2",1.0,.35,.3)
			_pcyl(root,Vector3(0,.14,0),.07,.11,"e06154",1.0,.3,.3)
			_pbox(root,Vector3(0,.14,-.071),Vector3(.065,.065,.015),"fff4e6","enamel",.01)
			_pcyl(root,Vector3(0,.315,0),.045,.05,"c9c3b5",1.0,.6,.35)
			_pcyl(root,Vector3(0,.355,0),.035,.045,"d9483e",1.0,.35,.35)
			_pbox(root,Vector3(0,.35,-.04),Vector3(.03,.025,.05),"2c3438","steel",.01)
		"flare":
			_pcyl(root,Vector3(0,.18,0),.032,.36,"ff9a47",1.0,.35,.4)
			_pcyl(root,Vector3(0,.38,0),.038,.07,"3a4246",1.0,.55,.35)
			_pcyl(root,Vector3(0,.05,0),.036,.05,"d8c9a8",1.0,.4,.4)
			for y in [.14,.24]:
				_pcyl(root,Vector3(0,y,0),.035,.035,"fff0cf",1.0,.25,.35)
			_pbox(root,Vector3(0,.42,0),Vector3(.05,.03,.05),"ffd27a","enamel",.01)
		_:
			_pbox(root,Vector3(0,.12,0),Vector3(.28,.22,.24),col,"enamel",.03)
	return root

func _spawn_loot_node(kind:String,pos:Vector3,rot:=Vector3.ZERO)->Node3D:
	var root=Node3D.new()
	w.add_child(root)
	root.global_position=pos
	root.rotation=rot
	var prop=_make_loot_prop(kind)
	prop.scale=Vector3.ONE*(1.0 if String(LOOT_DEFS[kind].size)=="small" else 1.12)
	root.add_child(prop)
	return root

func _apply_node_state(l,node):
	if node==null or !is_instance_valid(node):return
	if l.state=="cargo":
		if node.get_parent()!=w.car:node.reparent(w.car,false)
		node.position=l.local
		node.rotation=l.rot
		node.visible=true
	else:
		if node.get_parent()!=w:node.reparent(w,false)
		node.global_position=l.pos
		node.rotation=l.rot
		node.visible=true

func _remove_loot_visual(id:int):
	_free_mover(id)
	if loot_nodes.has(id):
		var n=loot_nodes[id]
		if is_instance_valid(n):n.queue_free()
		loot_nodes.erase(id)

func _clear_loot_all():
	for id in loot_nodes.keys():
		var n=loot_nodes[id]
		if is_instance_valid(n):n.queue_free()
	loot_nodes.clear()
	loot.clear()
	loot_order.clear()
	scan_marks.clear()
	scan_pulses.clear()

func _carried_id(peer:int)->int:
	if peer<=0:return -1
	for id in loot_order:
		var l=loot.get(id)
		if l!=null and String(l.state)=="carried" and int(l.grabbed)==peer:return int(id)
	return -1

func carried_id(peer:int)->int:
	return _carried_id(peer)

func _cargo_ids()->Array:
	var out=[]
	for id in loot_order:
		var l=loot.get(id)
		if l!=null and String(l.state)=="cargo":out.append(int(id))
	return out

func _cargo_count()->int:
	return _cargo_ids().size()

func _cargo_total()->int:
	var t=0
	for id in _cargo_ids():t+=int(loot[id].value)
	return t

func _loot_half(kind:String)->float:
	return .14 if String(LOOT_DEFS[kind].size)=="small" else .25

func _loot_radius(kind:String)->float:
	return .14 if String(LOOT_DEFS[kind].size)=="small" else .24

# A dropped prop should rest on a shop floor or raised pier, not the
# underlying height field. Prefer the requested direction then the player's feet.
func _drop_surface(p,reach):
	var space=w.get_world_3d().direct_space_state
	for fraction in [1.,.5,0.]:
		var point=limit_point(p.global_position+Vector3.FORWARD.rotated(Vector3.UP,p.yaw)*reach*fraction,.5)
		var q=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.48,point+Vector3.DOWN*3.,1|32)
		var hit=space.intersect_ray(q)
		if hit.is_empty() or hit.normal.y<.76:continue
		q.from=p.eye()
		q.to=hit.position+Vector3.UP*.14
		if space.intersect_ray(q).is_empty():return hit.position+Vector3.UP*.012
	return _ground(Vector2(p.position.x,p.position.z))+Vector3.UP*.02

# The host sweeps the actual volume, including during the lift. Once it
# settles it becomes static network stock again. No camera-space duplicate.
var movers={}
const SIZES={
	"heavy":Vector3(.63,.62,.62),"fragile":Vector3(.35,.61,.35),
	"beacon":Vector3(.42,.65,.42),"battery":Vector3(.48,.56,.42),
	"medkit":Vector3(.56,.4,.38),"siren":Vector3(.42,.61,.42)
}

func _make_mover(l):
	if movers.has(l.id):return movers[l.id]
	var body=CharacterBody3D.new()
	body.name="Lifted_%d"%l.id
	body.collision_layer=128
	body.collision_mask=1|2|4|32|64|128
	var size=SIZES[l.kind]
	G.collider(body,Vector3.UP*size.y*.5,size)
	w.add_child(body)
	body.global_position=l.pos
	body.rotation.y=l.rot.y
	movers[l.id]=body
	return body

func _free_mover(id):
	var body=movers.get(id)
	if is_instance_valid(body):
		body.collision_layer=0
		body.queue_free()
	movers.erase(id)

func _drop_carry(p):
	if !is_instance_valid(p):return -1
	var id=_carried_id(p.peer)
	if id<0:return -1
	if p.inside:
		_toss_carry(p)
		return id
	var l=loot[id]
	l.state="loose"
	l.grabbed=0
	l.fx_t=0.
	l.vel=l.vel.limit_length(4.5)
	p.hauling=false
	p.exp_speed_mult=1.
	return id

func _haul_tick(dt):
	for id in movers.keys():
		var l=loot.get(id)
		if !l or l.state not in ["loose","carried"]:
			_free_mover(id)
			continue
		var body=movers[id]
		var half=SIZES[l.kind].y*.5
		var weight=float(LOOT_DEFS[l.kind].weight)
		l.hit_cd=maxf(0.,l.hit_cd-dt)
		var p=w.players.get(l.grabbed)
		if l.state=="carried":
			if !is_instance_valid(p):
				l.state="loose"
				l.grabbed=0
			elif p.inside or p.downed or p.sleeping or !p.life.has_kind(5) or p.eye().distance_to(l.pos)>5.8:
				_drop_carry(p)
				continue
			else:
				var dir=p.aim()
				var target=p.eye()+dir*p.reach+Vector3.DOWN*(half+.18)
				var angle=lerp_angle(l.rot.y,l.get("turn_target",l.rot.y),1.-exp(-dt*13.))
				if absf(angle-l.rot.y)>.00001:
					var candidate=body.global_transform
					candidate.basis=Basis(Vector3.UP,angle)
					if !body.test_move(candidate,Vector3.ZERO,null,.001,true):
						body.rotation.y=angle
						l.rot.y=angle
				target.y=maxf(p.position.y+.055,target.y)
				var stiffness=16./sqrt(weight+.6)
				var desired=(target-l.pos)*stiffness
				l.vel=l.vel.lerp(desired.limit_length(8.7),1.-exp(-dt*stiffness*1.9))
		if l.state=="loose":l.vel.y-=9.81*dt
		var motion=l.vel*dt
		var grounded=false
		for pass_index in 3:
			var hit=body.move_and_collide(motion)
			if !hit:break
			var normal=hit.get_normal()
			var impact=maxf(0.,-l.vel.dot(normal))
			if normal.y>.67:grounded=true
			# Waist-height releases fall at about 4 m/s. A lateral
			# swing into a solid wall has a lower damage threshold.
			var threshold=5.6 if normal.y>.67 and l.state=="loose" else 3.6
			if impact>threshold and l.hit_cd<=0.:
				var severity=impact*(1.4 if l.kind=="fragile" else 1.)
				_damage_cargo(l,severity,"碰撞")
				if l.hp<=0:break
			if hit.get_collider() is RigidBody3D and impact>1.:
				hit.get_collider().apply_central_impulse(-normal*impact*weight*.42)
			l.vel=l.vel.slide(normal)
			motion=hit.get_remainder().slide(normal)
			if motion.length_squared()<.000001:break
		l.pos=body.global_position
		if l.hp<=0. or l.pos.y<w.desert.height_at(l.pos.x,l.pos.z)-12.:
			if is_instance_valid(p):
				p.exp_speed_mult=1.
				p.hauling=false
			_say(LOOT_DEFS[l.kind].name+" · 损毁","alert")
			_remove_loot_visual(id)
			loot.erase(id)
			loot_order.erase(id)
			scan_marks.erase(id)
			continue
		if l.state=="loose" and grounded:
			l.vel*=exp(-dt*11.)
			if l.vel.length()<.12:
				l.vel=Vector3.ZERO
				l.state="world"
				_free_mover(id)
		if loot_nodes.has(id):_apply_node_state(l,loot_nodes[id])

func _apply_carry_speed(p,l):
	var weight=float(LOOT_DEFS[l.kind].weight)
	p.exp_speed_mult=clampf(1.0-maxf(0.0,weight-0.9)*0.24,0.55,1.0)

func _pickup_small(p,l)->bool:
	var inv=int(LOOT_DEFS[l.kind].get("inv",31))
	if !p.life.add(inv):
		_say("背包已满 · 无法装入 %s"%String(LOOT_DEFS[l.kind].name),"alert")
		return false
	var id=int(l.id)
	var nm=String(LOOT_DEFS[l.kind].name)
	loot.erase(id)
	loot_order.erase(id)
	scan_marks.erase(id)
	_remove_loot_visual(id)
	if w.audio and w.audio.has_method("cue"):w.audio.cue()
	_say("装入背包 · %s"%nm,"gold")
	return true

func _pickup_large(p,l):
	var id=int(l.id)
	l.state="carried"
	l.grabbed=p.peer
	l.fx_t=0.0
	p.hauling=true
	p.reach=1.85
	l.turn_target=l.rot.y
	_make_mover(l)
	_apply_carry_speed(p,l)
	var kind=String(l.kind)
	var cool=0.6 if "fur_cooler" in furniture else 1.0
	if kind=="medkit" and !bool(l.used):
		l.used=true
		p.life.hp=minf(p.life.cap(),p.life.hp+20.0)
		_say("急救箱 · 生命 +20","mint")
	elif kind=="siren":
		_alert_enemies_near(p.global_position,72.0*cool,p.global_position,true)
		FX.pulse(w,p.global_position+Vector3.UP*.7,3.2,"ff8c5a")
		_say("尖叫图腾 · 惊动附近巡逻队","alert")
	if w.audio and w.audio.has_method("cue"):w.audio.cue()

func _toss_carry(p)->bool:
	var id=_carried_id(p.peer)
	if id<0:return false
	var l=loot[id]
	var half=_loot_half(l.kind)
	var lp_local=Vector3.ZERO
	if p.inside:
		lp_local=p.offset
	else:
		lp_local=w.car.to_local(p.global_position)
	var target=Vector3(clampf(lp_local.x+rng.randf_range(-.3,.3),-CARGO_X+.25,CARGO_X-.25),
		CARGO_FLOOR_Y+half,
		clampf((lp_local.z+.55) if p.inside else (3.2+rng.randf_range(-.45,.45)),CARGO_Z_MIN+.35,CARGO_Z_MAX-.35))
	if p.inside and lp_local.z>=0.0:
		target.z=clampf(lp_local.z+.5,CARGO_Z_MIN+.35,CARGO_Z_MAX-.35)
		target.x=clampf(lp_local.x,-CARGO_X+.28,CARGO_X-.28)
	var from=l.pos
	if !p.inside:
		var gate=PhysicsRayQueryParameters3D.create(from+Vector3.UP*.22,w.car.to_global(target+Vector3.UP*.24),1|32)
		if !w.get_world_3d().direct_space_state.intersect_ray(gate).is_empty():return false
	p.hauling=false
	_free_mover(id)
	l.vel=Vector3.ZERO
	if p.inside:
		from=w.car.to_global(Vector3(lp_local.x,1.05,clampf(lp_local.z+.25,CARGO_Z_MIN,CARGO_Z_MAX)))
	var to_world=w.car.to_global(target)
	l.state="flying"
	l.grabbed=0
	l.flight_from=from
	l.flight_to=target
	l.flight_t=0.0
	l.flight_dur=clampf(from.distance_to(to_world)*.055,.24,.52)
	l.flight_arc=.72 if String(l.size)=="large" else .45
	l.spin=rng.randf_range(-3.2,3.2)
	p.exp_speed_mult=1.0
	if loot_nodes.has(id):
		var n=loot_nodes[id]
		if is_instance_valid(n):
			if n.get_parent()!=w:n.reparent(w,false)
			n.visible=true
			n.global_position=from
	if w.audio and w.audio.has_method("cue"):w.audio.cue()
	return true

func _land_cargo(l):
	var id=int(l.id)
	l.state="cargo"
	l.grabbed=0
	l.local=l.flight_to
	l.rot=Vector3(0,rng.randf_range(-.4,.4),0)
	l.vel=Vector3(l.vel.x,.25,l.vel.z)
	l.spin=rng.randf_range(-1.2,1.2)
	l.pos=w.car.to_global(l.local)
	if loot_nodes.has(id):_apply_node_state(l,loot_nodes[id])
	if cargo_feed_cd<=0.0:
		cargo_feed_cd=.55
		_say("装车 · %d 件"%_cargo_count(),"gold")

func _tick_flight(dt:float):
	for id in loot_order:
		var l=loot.get(id)
		if l==null or String(l.state)!="flying":continue
		l.flight_t=float(l.flight_t)+dt
		var u=clampf(float(l.flight_t)/maxf(float(l.flight_dur),.01),0.0,1.0)
		var to_world=w.car.to_global(l.flight_to)
		var pos=l.flight_from.lerp(to_world,u)+Vector3.UP*sin(u*PI)*float(l.flight_arc)
		l.pos=pos
		l.rot=Vector3(u*2.4,float(l.rot.y)+float(l.spin)*dt,u*.8)
		if loot_nodes.has(id):
			var n=loot_nodes[id]
			if is_instance_valid(n):
				if n.get_parent()!=w:n.reparent(w,false)
				n.visible=true
				n.global_position=pos
				n.rotation=l.rot
		if u>=1.0:_land_cargo(l)

func _cargo_tick(dt:float):
	for id in _cargo_ids():
		if loot[id].hp<=0:
			_say(LOOT_DEFS[loot[id].kind].name+" · 损毁","alert")
			_remove_loot_visual(id)
			loot_order.erase(id)
			loot.erase(id)
	var ids=_cargo_ids()
	if ids.is_empty():return
	if cargo_feed_cd>0.0:cargo_feed_cd=maxf(0.0,cargo_feed_cd-dt)
	for id in ids:
		var l=loot[id]
		if float(l.hit_cd)>0.0:l.hit_cd=float(l.hit_cd)-dt
		var half=_loot_half(l.kind)
		var rad=_loot_radius(l.kind)
		var rest=CARGO_FLOOR_Y+half
		var local:Vector3=l.local
		var vel:Vector3=l.vel
		vel.y-=9.8*dt
		local+=vel*dt
		if local.y<=rest:
			var impact=maxf(0.0,-vel.y)
			local.y=rest
			if impact>CARGO_IMPACT:_damage_cargo(l,impact,"落地")
			vel.y=0.0 if impact<1.6 else -vel.y*.05
			var fr=exp(-dt*12.0)
			vel.x*=fr
			vel.z*=fr
			l.spin=float(l.spin)*exp(-dt*9.0)
			if Vector2(vel.x,vel.z).length()<.16:
				vel.x=0.0
				vel.z=0.0
			if absf(float(l.spin))<.08:l.spin=0.0
		var lx=CARGO_X-rad
		var lz0=CARGO_Z_MIN+rad
		var lz1=CARGO_Z_MAX-rad
		if absf(local.x)>lx:
			var hit_speed=absf(vel.x)
			if hit_speed>CARGO_IMPACT:_damage_cargo(l,hit_speed,"撞墙")
			local.x=clampf(local.x,-lx,lx)
			vel.x=-vel.x*.12
		if local.z<lz0:
			var hs=absf(vel.z)
			if hs>CARGO_IMPACT:_damage_cargo(l,hs,"撞墙")
			local.z=lz0
			vel.z=absf(vel.z)*.12
		elif local.z>lz1:
			var hs2=absf(vel.z)
			if hs2>CARGO_IMPACT:_damage_cargo(l,hs2,"撞墙")
			local.z=lz1
			vel.z=-absf(vel.z)*.12
		l.local=local
		l.vel=vel
		if absf(float(l.spin))>0.001:
			l.rot.y=float(l.rot.y)+float(l.spin)*dt
		l.pos=w.car.to_global(l.local)
		if loot_nodes.has(id):_apply_node_state(l,loot_nodes[id])
	for i in ids.size():
		var a=loot[ids[i]]
		if !loot.has(a.id):continue
		for j in range(i+1,ids.size()):
			var b=loot.get(ids[j])
			if b==null:continue
			var ra=_loot_radius(a.kind)+_loot_radius(b.kind)
			var delta:Vector3=a.local-b.local
			var d=delta.length()
			if d>=ra or d<=0.0001:continue
			var n=delta/d
			var pen=(ra-d)*.5
			a.local+=n*pen
			b.local-=n*pen
			var rel=float(a.vel.dot(n))-float(b.vel.dot(n))
			if rel>CARGO_IMPACT*.9:
				_damage_cargo(a,rel,"货物碰撞")
				_damage_cargo(b,rel*.8,"货物碰撞")
			var impulse=n*rel*.35
			a.vel-=impulse
			b.vel+=impulse
			a.local.y=clampf(a.local.y,CARGO_FLOOR_Y+_loot_half(a.kind),2.5)
			b.local.y=clampf(b.local.y,CARGO_FLOOR_Y+_loot_half(b.kind),2.5)

func _damage_cargo(l,severity:float,label:String="碰撞"):
	if float(l.hit_cd)>0.0:return
	var pad=.35 if l.state=="cargo" and "veh_pad" in vehicles else 1.0
	var threshold=CARGO_IMPACT if l.state=="cargo" else 3.6
	var loss=clampf((severity-threshold)*.06,.02,.4)*pad
	if l.size=="large":l.hp=maxi(0,l.hp-maxi(1,roundi(loss*100.)))
	if loss<=0.0:return
	l.hit_cd=.35
	var old=int(l.value)
	var nv=maxi(5,int(round(float(old)*(1.0-loss))))
	if nv>=old:return
	l.value=nv
	var at=l.pos+Vector3.UP*.25
	FX.pulse(w,at,.7,"ffb07a")
	if w.audio and w.audio.has_method("cue"):w.audio.cue()
	_say("%s · %s $%d → $%d"%[label,String(LOOT_DEFS[l.kind].name),old,nv],"alert")

func on_car_impact(strength:float):
	if !is_server() or !active or phase!=COMBAT:return
	if strength<.25:return
	for id in _cargo_ids():
		var l=loot[id]
		var kick=Vector3(rng.randf_range(-1.0,1.0),rng.randf_range(.2,1.0),rng.randf_range(-1.0,1.0))
		l.vel=Vector3(l.vel.x,l.vel.y,l.vel.z)+kick*strength*3.6
		l.spin=float(l.spin)+rng.randf_range(-1.5,1.5)*strength
		if strength>1.05:_damage_cargo(l,CARGO_IMPACT+strength*2.0,"车身冲击")
	if strength>.6:FX.pulse(w,w.car.global_position+Vector3.UP*.8,2.2,"ffb07a")

func drop_backpack_item(p,index:int,inv)->bool:
	if !is_server() or !active or phase!=COMBAT or p==null or !is_instance_valid(p):return false
	if inv!=p.life or index<0 or index>=inv.items.size():return false
	var kind=int(inv.items[index][0])
	if kind<31 or !SMALL_TO_KIND.has(kind):return false
	inv.erase_item(index)
	var lkind=String(SMALL_TO_KIND[kind])
	var def:Dictionary=LOOT_DEFS[lkind]
	var value=int(def.value)
	var id=next_loot_id
	next_loot_id+=1
	var half=_loot_half(lkind)
	var inside_zone=p.inside or _near_rv(p)
	if inside_zone:
		var lp=w.car.to_local(p.global_position) if !p.inside else p.offset
		var target=Vector3(clampf(lp.x+rng.randf_range(-.25,.25),-CARGO_X+.25,CARGO_X-.25),
			CARGO_FLOOR_Y+half,
			clampf(lp.z+.5,CARGO_Z_MIN+.35,CARGO_Z_MAX-.35))
		var l=_make_loot(lkind,w.car.to_global(target),value,"cargo")
		l.id=id
		l.local=target
		l.rot=Vector3(0,rng.randf_range(-.5,.5),0)
		if p.inside:
			l.vel=Vector3(rng.randf_range(-.4,.4),0.0,rng.randf_range(.2,.6))
			l.spin=rng.randf_range(-1.0,1.0)
		else:
			var from=p.global_position+Vector3.UP*1.2
			l.state="flying"
			l.pos=from
			l.flight_from=from
			l.flight_to=target
			l.flight_t=0.0
			l.flight_dur=clampf(from.distance_to(w.car.to_global(target))*.055,.22,.48)
			l.flight_arc=.45
			l.spin=rng.randf_range(-2.5,2.5)
		loot[id]=l
		loot_order.append(id)
		loot_nodes[id]=_spawn_loot_node(lkind,l.pos,l.rot)
		if l.state=="cargo":_apply_node_state(l,loot_nodes[id])
	else:
		var pt=_drop_surface(p,.8)
		var l=_make_loot(lkind,pt,value,"world")
		l.id=id
		l.rot=Vector3(0,p.yaw,0)
		loot[id]=l
		loot_order.append(id)
		loot_nodes[id]=_spawn_loot_node(lkind,pt,l.rot)
	if w.audio and w.audio.has_method("cue"):w.audio.cue()
	if p.inside:_say("已从背包丢进车厢 · %s"%String(def.name),"info")
	elif inside_zone:_say("已从背包扔进房车 · %s"%String(def.name),"gold")
	else:_say("已从背包丢出 · %s"%String(def.name),"info")
	return true

func use_small_item(p,index:int,inv):
	if !is_server() or !active or phase!=COMBAT or p==null or !is_instance_valid(p):return false
	if inv!=p.life or index<0 or index>=inv.items.size():return false
	var kind=int(inv.items[index][0])
	if kind==35:
		if p.life.hp>=p.life.cap():
			_say("生命已满","info")
			return false
		p.life.hp=minf(p.life.cap(),p.life.hp+25.0)
		inv.erase_item(index)
		_say("使用急救喷雾 · 生命 +25","mint")
		if w.audio and w.audio.has_method("cue"):w.audio.cue()
		return true
	if kind==36:
		inv.erase_item(index)
		_trigger_scan(p,24.0,true,p.global_position,true)
		_say("探测信号棒 · 发射 24m 探测波","gold")
		return true
	return false

func scan_radius(p=null)->float:
	var r=SCAN_RADIUS
	if p!=null and "veh_scanner" in vehicles:r+=10.0
	return r

# An empty handheld sweep returns a coarse bearing, never a distant item ID.
func _bearing(origin:Vector3,radius:float)->Vector2:
	var nearest=85.
	var direction=Vector2.ZERO
	for item in loot.values():
		if item.state!="world":continue
		var delta=Vector2(item.pos.x-origin.x,item.pos.z-origin.z)
		var d=delta.length()
		if d<=radius:return Vector2.ZERO
		if d>=nearest or !item.has("site") or item.pos.distance_to(item.approach)>2.:continue
		direction=Vector2.from_angle(snappedf(delta.angle(),PI/8.))
		nearest=d
	return direction

func _receive_echo(pulse):
	if pulse.size()<5 or pulse[3]!=w.multiplayer.get_unique_id():return
	echo_dir=pulse[4]
	echo_until=phase_age+2.6 if echo_dir!=Vector2.ZERO else 0.

func _trigger_scan(p,radius_override:=0.0,free:=false,origin_override=Vector3.ZERO,ignore_cd:=false):
	if !is_server() or !active or phase!=COMBAT:return false
	var peer=p.peer if p!=null else -1
	if !free and p!=null and !ignore_cd:
		if float(scan_cds.get(peer,0.0))>0.0:return false
	var radius=scan_radius(p) if radius_override<=0.0 else radius_override
	if radius_override>=24.0 and "veh_scanner" in vehicles:radius+=6.0
	var dur=SCAN_DURATION*(1.6 if "fur_radio" in furniture else 1.0)
	if p!=null and !free and !ignore_cd:
		var cd=SCAN_COOLDOWN*(.65 if "fur_radio" in furniture else 1.0)
		scan_cds[peer]=cd
	var origin=origin_override
	if origin==Vector3.ZERO:
		origin=p.global_position if p!=null else w.car.global_position
	for id in loot_order:
		var l=loot.get(id)
		if l==null:continue
		var st=String(l.state)
		if st!="world" and st!="cargo":continue
		var lp:Vector3=l.pos
		if st=="cargo":lp=w.car.to_global(l.local)
		if Vector2(lp.x-origin.x,lp.z-origin.z).length()<=radius:
			scan_marks[id]=maxf(float(scan_marks.get(id,0.0)),dur)
	scan_seq+=1
	var pulse=[scan_seq,origin,radius]
	if p!=null and !free:
		pulse.append_array([peer,_bearing(origin,radius)])
		_receive_echo(pulse)
	scan_pulses.append(pulse)
	while scan_pulses.size()>4:scan_pulses.pop_front()
	FX.pulse(w,origin+Vector3.UP*.12,radius,"7ee6c9")
	if w.audio and w.audio.has_method("cue"):w.audio.cue()
	return true

func _scan_marks_tick(dt:float):
	for k in scan_marks.keys():
		scan_marks[k]=float(scan_marks[k])-dt
		if float(scan_marks[k])<=0.0:scan_marks.erase(k)
	for k in scan_cds.keys():
		scan_cds[k]=maxf(0.0,float(scan_cds[k])-dt)
	if "veh_scanner" in vehicles:
		rv_scan_timer+=dt
		if rv_scan_timer>=8.0:
			rv_scan_timer=0.0
			_trigger_scan(null,28.0,true,w.car.global_position,true)

# Compare the reticle with each oriented box. Use a small angular margin,
# then reject occluded targets on both the client and the authority.
func field_target(p)->int:
	if !active or phase!=COMBAT or p.hauling or p.held>=0 or p.inside or p.downed or !p.life.has_kind(5):return -1
	var eye=p.eye()
	var axis=p.aim()
	var best=-1
	var depth=4.6
	for id in loot_order:
		var l=loot.get(id)
		if !l or l.state!="world" or l.size!="large" or l.pos.distance_squared_to(eye)>28.:continue
		var basis=Basis(Vector3.UP,l.rot.y)
		var dim=SIZES[l.kind]
		var box=AABB(Vector3(-dim.x*.5,0.,-dim.z*.5),dim).grow(.095)
		var pin=box.intersects_ray(basis.inverse()*(eye-l.pos),basis.inverse()*axis)
		if pin==null:continue
		var point=l.pos+basis*pin
		var distance=point.distance_to(eye)
		if distance>=depth:continue
		var ray=PhysicsRayQueryParameters3D.create(eye,point,1|2|4|32|64|128)
		if !w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
		best=id
		depth=distance
	return best

func field_action(p,action,id):
	if !is_server() or !active or phase!=COMBAT or p.downed or p.sleeping or p.driving():return
	if action=="field_lift":
		if id>=0 and field_target(p)==id:_pickup_large(p,loot[id])
		return
	if id<0 or _carried_id(p.peer)!=id:return
	var l=loot[id]
	match action:
		"throw":
			var push=p.aim()*clampf(12.-2.*LOOT_DEFS[l.kind].weight,6.,11.)+Vector3.UP*1.6
			_drop_carry(p)
			if l.state=="loose":l.vel=push
		"rotate":l.turn_target=l.get("turn_target",l.rot.y)+PI*.5
		"closer","farther":p.reach=clampf(p.reach+(.32 if action=="farther" else -.32),1.05,3.95)
		"drop":_drop_carry(p)
		"exp_toss":
			if _near_rv(p):_toss_carry(p)

func nearest_pickup(peer:int,small_only=false)->Dictionary:
	if !active or phase!=COMBAT:return {}
	var p=w.players.get(peer)
	if p==null or !is_instance_valid(p) or p.downed:return {}
	if _carried_id(peer)>=0:return {}
	var best=-1
	var best_d=PICK_RADIUS
	for id in loot_order:
		var l=loot.get(id)
		if l==null or String(l.state)!="world" or (small_only and l.size!="small"):continue
		var pos:Vector3=l.pos
		if absf(pos.y-p.global_position.y)>2.4:continue
		var d=Vector2(pos.x-p.global_position.x,pos.z-p.global_position.z).length()
		if d<best_d:
			var eye=p.eye()
			var ray=PhysicsRayQueryParameters3D.create(eye,pos+Vector3.UP*.14,1|32)
			if !w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
			best_d=d;best=id
	if best<0:return {}
	return {"id":best,"dist":best_d}

func _near_rv(p)->bool:
	if p==null:return false
	return p.inside or Vector2(p.global_position.x-w.car.global_position.x,p.global_position.z-w.car.global_position.z).length()<=TOSS_RANGE

func player_action(p,action:String,cell:int=0)->bool:
	if !is_server() or !active or phase!=COMBAT:return false
	if p==null or !is_instance_valid(p) or p.downed:return false
	if action=="scan":
		_trigger_scan(p)
		return true
	var carry=_carried_id(p.peer)
	if action=="drop":
		if carry>=0:
			if p.inside:_toss_carry(p)
			else:_drop_carry(p)
			return true
		return false
	if action!="use":return false
	if carry>=0:
		if _near_rv(p):_toss_carry(p)
		return true
	var best=nearest_pickup(p.peer,true).get("id",-1)
	if best>=0:
		var l=loot[best]
		_pickup_small(p,l)
		return true
	return false

func on_player_hurt(p,amount:float):
	if !is_server() or !active or phase!=COMBAT:return
	if p==null or !is_instance_valid(p):return
	var id=_carried_id(p.peer)
	if id<0:return
	var l=loot.get(id)
	if l==null or String(l.kind)!="fragile":return
	var old=int(l.value)
	var rate=.15 if "fur_cooler" in furniture else .25
	var nv=maxi(15,int(round(float(old)*(1.0-rate))))
	if nv<old:
		l.value=nv
		FX.pulse(w,p.global_position+Vector3.UP*.8,1.2,"e8d4b0")
		_say("易碎瓷瓶受损 · $%d → $%d"%[old,nv],"alert")

func _loot_effects_tick(dt:float):
	var cool=0.6 if "fur_cooler" in furniture else 1.0
	for id in loot_order:
		var l=loot.get(id)
		if l==null or String(l.state)!="carried" or int(l.grabbed)<=0:continue
		var p=w.players.get(int(l.grabbed))
		if p==null or !is_instance_valid(p) or p.downed:continue
		var kind=String(l.kind)
		if kind=="beacon":
			l.fx_t=float(l.fx_t)+dt
			if float(l.fx_t)>=4.6/cool:
				l.fx_t=0.0
				_alert_enemies_near(p.global_position,82.0*cool,p.global_position,true)
				FX.pulse(w,p.global_position+Vector3.UP*.65,2.8,"ffd36b")
				if !bool(l.get("noted_pulse",false)):
					l["noted_pulse"]=true
					_say("余晖共鸣器脉冲 · 巡逻队被吸引","alert")
		elif kind=="battery":
			l.fx_t=float(l.fx_t)+dt
			if float(l.fx_t)>=2.4/cool:
				l.fx_t=0.0
				var dmg=5.0*(.55 if "fur_cooler" in furniture else 1.0)
				p.life.hurt(dmg)
				FX.pulse(w,p.global_position+Vector3.UP*.7,1.15,"78d8ff")
				if !bool(l.get("noted_shock",false)):
					l["noted_shock"]=true
					_say("不稳定电池电击 · 生命 -%d"%int(round(dmg)),"alert")

func _alert_enemies_near(origin:Vector3,radius:float,target_pos:Vector3,live:=true):
	for e in enemy_ids.values():
		if !is_instance_valid(e) or e.dead:continue
		if e.global_position.distance_to(origin)<=radius:
			e.tactics.radar.receive(target_pos,live)

func _alert_nearest(origin:Vector3,count:int,max_dist:float):
	var cand=[]
	for e in enemy_ids.values():
		if !is_instance_valid(e) or e.dead:continue
		var d=e.global_position.distance_to(origin)
		if d<=max_dist:cand.append([d,e])
	cand.sort_custom(func(a,b):return a[0]<b[0])
	for i in mini(count,cand.size()):
		cand[i][1].tactics.radar.receive(origin,true)

func _noise_tick(dt:float):
	noise_tick+=dt
	if noise_tick<.12:return
	noise_tick=0.0
	for p in w.players.values():
		if !is_instance_valid(p) or p.downed or p.inside or p.sleeping:continue
		var spd=Vector2(p.velocity.x,p.velocity.z).length()
		if spd<.55:continue
		var rad=5.2
		if p.running and p.axes.length()>.1:rad=14.5
		elif spd>2.5:rad=8.5
		if p.crouched:
			rad=1.65 if _carried_id(p.peer)<0 else 3.1
			if spd>2.5:rad=5.2
		if p.dodge_t>0.0:rad=maxf(rad,9.5)
		_emit_noise(p.global_position,rad,false)
	if absf(w.car.speed)>.6:
		var cr=clampf(7.0+absf(w.car.speed)*1.45,9.0,27.0)
		if "veh_silencer" in vehicles:cr*=.55
		_emit_noise(w.car.global_position,cr,false)

func _emit_noise(origin:Vector3,radius:float,live:=false,at_override=null):
	if !is_server():return
	var space=w.get_world_3d().direct_space_state
	for e in enemy_ids.values():
		if !is_instance_valid(e) or e.dead or e.tactics==null:continue
		var d=e.global_position.distance_to(origin)
		var hearing=radius*(1.65 if e.tactics.kind=="tyrant" else 1.)
		if d>hearing:continue
		var eff=hearing
		if d>hearing*.55 and space!=null:
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(e.global_position+Vector3.UP*.9,origin+Vector3.UP*.65,1|2|4|32))
			if !hit.is_empty():eff=hearing*.6
		if d<=eff:
			e.tactics.radar.hear(at_override if at_override!=null else origin,true)

func on_noise(pos:Vector3,radius:float,kind:String=""):
	if !active or phase!=COMBAT:return
	if !is_server():
		if kind=="gun":w.issue("exp_gun",0)
		return
	if kind=="gun":
		if district.perks&4:radius*=.58
		last_shot=pos
		shot_age=0.
		if waves==0:response_in=minf(response_in,7.+(2-risk(stage))*2.)
	_emit_noise(pos,radius,true)

# Risk is a function of the playable footprint, independent of vote order.
const BANDS=[
	{"name":"普通","squads":7,"loot":48,"yield_pct":100,"wake":300.,"speed":1.01,"power":1.32,"interval":36.},
	{"name":"危险","squads":9,"loot":56,"yield_pct":130,"wake":420.,"speed":1.09,"power":1.51,"interval":28.},
	{"name":"极危","squads":12,"loot":88,"yield_pct":165,"wake":540.,"speed":1.17,"power":1.72,"interval":21.}
]

func risk(i:int)->int:
	var area=4.*HALF[i].x*HALF[i].y
	return 2 if area>=300000. else (1 if area>=240000. else 0)

func profile(i:int)->Dictionary:
	return BANDS[risk(i)]

func patrol_count(i:int)->int:
	return profile(i).squads+clampi(w.players.size()-1,0,3)

func enemy_limit()->int:
	# Last four places are reserved for troops launched by transports.
	return patrol_count(stage)*3+12+clampi(w.players.size()-1,0,3)*2

var response_in=0.
var last_shot=Vector3.ZERO
var shot_age=INF
var waves=0
var salvage_count=0
var streak=0
var streak_left=0.

func _tune(e,crew:int):
	var t=e.tactics
	var tier=risk(stage)
	if t.kind=="tyrant":
		e.move_speed_max=4.3+tier*.25
		return
	var spec=profile(stage)
	e.move_speed_max*=spec.speed
	t.damage_mult=spec.power
	t.expedition_tier=tier
	t.radar.radio*=1.2+tier*.12
	t.radar.reach*=1.1+tier*.08
	t.radar.material_override.set_shader_parameter("limit",t.radar.reach)
	# Let extra bodies carry most of the co-op scaling. Keep light bots fragile.
	var crew_bonus=clampi(crew-1,0,3)*(.25 if t.vehicle else .13)
	e.max_hp*=1.+crew_bonus+tier*(.09 if t.vehicle else .04)
	e.hp=e.max_hp

func _spawn_squads():
	response_in=profile(stage).interval
	shot_age=INF
	waves=0
	salvage_count=0
	streak=0
	streak_left=0.
	var taken=[_entry_pos(),_exit_pos()]
	var groups=SQUAD_TABLE[risk(stage)]
	var outskirts={}
	for supply in loot.values():
		if supply.has("block"):outskirts[supply.block]=supply.pos
	var watch_side=rng.randi_range(0,1) if stage==0 else 0
	for si in patrol_count(stage):
		var hub=_ground(LAKESIDE_HUBS[si%4] if stage==0 else CENTERS[stage])
		var radius=108. if stage==0 else 182.
		# Seed the approach and the first junction. Leave the RV a safe start.
		if si<2:
			hub=_entry_pos().move_toward(_exit_pos(),50.+si*55.)
			radius=15.
		# Keep the first two patrols and the port. Six squads now guard
		# alternating sections of the delivery route rather than open fields.
		var block=(si-2)*2+watch_side
		var guard=outskirts.has(block)
		if guard:
			hub=outskirts[block]
			radius=32.
		var anchor=_safe_spot(hub,4. if si<2 else (9. if guard else 21.),radius,27.,taken)
		_post_group(anchor,groups[si%groups.size()])

func _post_group(anchor:Vector3,group:Array,investigate=false)->int:
	var route=[anchor]
	for k in 3:
		var dir=Vector3.FORWARD.rotated(Vector3.UP,k*TAU/3.+rng.randf_range(-.5,.5))
		var pos=anchor+dir*rng.randf_range(8.,17.)
		if edge_info(pos,4.).x<0.:continue
		var sp=c._safe_ground(pos.x,pos.z)
		if !sp.is_empty():route.append(Vector3(pos.x,sp.y,pos.z))
	var members=[]
	for j in group.size():
		var feet=anchor
		if j>0:
			for attempt in 16:
				var pos=anchor+Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(0.,TAU))*rng.randf_range(2.2,4.5)
				if edge_info(pos,3.).x<0. or members.any(func(v):return v.distance_squared_to(pos)<3.6):continue
				var sp=c._safe_ground(pos.x,pos.z)
				if sp.is_empty() or absf(sp.y-anchor.y)>1.:continue
				feet=Vector3(pos.x,sp.y,pos.z)
				break
			if feet==anchor:continue
		members.append(feet)
		var bot=_spawn_host_enemy(group[j],feet,false,j,w.players.size(),false)
		bot.tactics.set_patrol(route,anchor)
		bot.tactics.patrol_idx=(j+1)%route.size()
		bot.attack_cd=1.25+.23*j
		if investigate:
			bot.tactics.radar.receive(last_shot)
			bot.tactics.memory=9.
	return members.size()

# Do not materialize a wave in view of any crew member, including split parties.
func _screened(pos:Vector3)->bool:
	if edge_info(pos,9.).x<0. or pos.distance_to(w.car.global_position)<24. or pos.distance_to(_exit_pos())<17.:return false
	for p in w.players.values():
		if !is_instance_valid(p):continue
		var delta=pos-p.global_position
		delta.y=0.
		if delta.length()<29.:return false
		if Vector3.FORWARD.rotated(Vector3.UP,p.yaw).dot(delta.normalized())<-.35:continue
		var ray=PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*1.65,pos+Vector3.UP*1.8,1|32)
		var hit=w.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.position.distance_to(pos)<6.:return false
	for bot in enemy_ids.values():
		if is_instance_valid(bot) and !bot.dead and bot.global_position.distance_squared_to(pos)<81.:return false
	return true

func _response_tick(dt:float):
	arc_life=maxf(0.,arc_life-dt)
	streak_left=maxf(0.,streak_left-dt)
	if streak_left<=0.:streak=0
	shot_age+=dt
	response_in-=dt
	if response_in>0. or extract_t>0. or time_left<=8.:return
	response_in=4.
	var crew=_waiting_players()
	if crew.is_empty():return
	var loud=shot_age<12.
	var focus=last_shot if loud else crew[waves%crew.size()].global_position
	var cap=6+risk(stage)*2+2*(crew.size()-1)
	var local=0
	var distant=[]
	for bot in enemy_ids.values():
		if !is_instance_valid(bot) or bot.dead:continue
		if bot.global_position.distance_to(focus)<53.:local+=1
		elif bot.tactics.memory<=0. and !bot.invincible:distant.append(bot)
	if local>=cap-1:return
	var room=enemy_limit()-4-_alive_enemies_count()
	if room<3:
		# Bring existing patrols across town instead of deleting live enemies.
		distant.sort_custom(func(a,b):return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
		for i in mini(3,distant.size()):
			var t=distant[i].tactics
			if loud:
				t.radar.receive(last_shot)
				t.memory=18.
			else:
				t.set_patrol([limit_point(focus+Vector3.RIGHT.rotated(Vector3.UP,waves*2.)*19.,6.),t.patrol_anchor],t.patrol_anchor)
		response_in=profile(stage).interval
		waves+=1
		return
	var groups=SQUAD_TABLE[risk(stage)]
	for trial in 28:
		var pos=focus+Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(0.,TAU))*rng.randf_range(34.,48.)
		if edge_info(pos,9.).x<0.:continue
		var sp=c._safe_ground(pos.x,pos.z)
		if sp.is_empty() or absf(sp.y-w.desert.height_at(pos.x,pos.z))>.8:continue
		pos.y=sp.y
		if !_screened(pos):continue
		var squad=groups[(waves+1)%groups.size()].duplicate()
		if crew.size()>1 and room>=4:squad.append("runner")
		var made=_post_group(pos,squad.slice(0,cap-local),loud)
		if made==0:continue
		waves+=1
		# A breather after every third engagement. Quiet crews get roving patrols.
		response_in=profile(stage).interval*(1. if loud else 1.45)+(12. if waves%3==0 else 0.)
		return

func _spawn_host_enemy(kind:String,feet:Vector3,is_boss:bool,index:int,player_count:int,alert:=true)->EnemyBody:
	var e=c.spawn_enemy_at(feet,kind)
	var id=next_enemy_id
	next_enemy_id+=1
	e.set_meta("exp_id",id)
	e.set_meta("exp_attacker",1)
	enemy_ids[id]=e
	_tune(e,player_count)
	if alert:_alert_to_nearest(e)
	return e

func _alert_to_nearest(e):
	if !is_instance_valid(e):return
	var best=INF
	var pick=null
	for p in _waiting_players():
		var d=p.global_position.distance_squared_to(e.global_position)
		if d<best:
			best=d;pick=p
	if pick!=null and e.tactics!=null and e.tactics.radar!=null:
		e.tactics.radar.contact(pick)

func _adopt_stray_enemies():
	for e in c.enemies:
		if !is_instance_valid(e) or e.dead or e.has_meta("exp_id"):continue
		var id=next_enemy_id
		next_enemy_id+=1
		e.set_meta("exp_id",id)
		e.set_meta("exp_attacker",1)
		enemy_ids[id]=e
		_tune(e,w.players.size())
		_alert_to_nearest(e)

func _waiting_players()->Array:
	var out=[]
	for p in w.players.values():
		if is_instance_valid(p) and !p.downed and p.life.hp>0.0:out.append(p)
	return out

func _alive_enemies_count()->int:
	var n=0
	for id in enemy_ids.keys():
		var e=enemy_ids[id]
		if is_instance_valid(e) and !e.dead:n+=1
	return n

func register_sticky(bomb)->int:
	if !is_server() or bomb==null:return -1
	var id=next_sticky_id
	next_sticky_id+=1
	sticky_bombs[id]=bomb
	return id

func unregister_sticky(id:int):
	sticky_bombs.erase(id)

func _clear_sticky_all():
	for id in sticky_bombs.keys():
		var b=sticky_bombs[id]
		if is_instance_valid(b):
			b.remote=true
			b.queue_free()
	sticky_bombs.clear()
	for id in remote_sticky.keys():
		var rb=remote_sticky[id]
		if is_instance_valid(rb):rb.queue_free()
	remote_sticky.clear()

func _sync_sticky_remote(rows):
	var seen={}
	for row in rows:
		if !(row is Array) or row.size()<4:continue
		var id=int(row[0])
		var pos:Vector3=row[1]
		var st=int(row[2])
		var rad=float(row[3])
		seen[id]=true
		var b=remote_sticky.get(id)
		if b==null or !is_instance_valid(b):
			b=preload("res://scripts/StickyBomb.gd").new()
			w.add_child(b)
			b.setup_remote(self,w)
			b.bomb_id=id
			remote_sticky[id]=b
		b.apply_remote(pos,st,rad)
	for id in remote_sticky.keys():
		if !seen.has(id):
			var old=remote_sticky[id]
			if is_instance_valid(old):old.queue_free()
			remote_sticky.erase(id)

func _clear_host_world():
	district.clear(self)
	response_in=INF
	arc_life=0.
	arc_event=[]
	streak=0
	streak_left=0.
	for field in c.fields.values():
		if is_instance_valid(field):field.queue_free()
	c.fields.clear()
	_clear_sticky_all()
	_clear_exp_enemies()
	if c.hazards!=null:
		for h in c.hazards:
			if is_instance_valid(h):h.queue_free()
		c.hazards.clear()
	if c.projectiles!=null:
		for pr in c.projectiles:
			if is_instance_valid(pr):pr.queue_free()
		c.projectiles.clear()

func _clear_exp_enemies():
	for id in enemy_ids.keys():
		var e=enemy_ids[id]
		if is_instance_valid(e):e.queue_free()
	enemy_ids.clear()
	if c!=null and c.enemies!=null:
		c.enemies=c.enemies.filter(func(x):return is_instance_valid(x) and !x.is_queued_for_deletion() and !x.has_meta("exp_id"))

func _clear_ghosts():
	_sync_shells([])
	remote_arc=-1
	for id in ghosts.keys():
		var g=ghosts[id]
		if is_instance_valid(g):g.queue_free()
	ghosts.clear()
	ghost_dead.clear()
	if c!=null and c.enemies!=null:
		c.enemies=c.enemies.filter(func(x):return is_instance_valid(x) and !x.is_queued_for_deletion() and x.get("network_ghost")!=true)

# ---------------------------------------------------------------------------
# Armoured stalker investigates a last known position and can lose the crew.
# ---------------------------------------------------------------------------
func hunter_spawn_time()->float:
	return profile(stage).wake

func _spawn_hunter():
	if hunter_active:return
	var center=w.car.global_position
	var feet=Vector3.ZERO
	for attempt in 24:
		var ang=rng.randf_range(0.0,TAU)
		var dist=rng.randf_range(32.0,52.0)
		var px=center.x+cos(ang)*dist
		var pz=center.z+sin(ang)*dist
		if edge_info(Vector3(px,0,pz),5.).x<0.:continue
		var spot=c._safe_ground(px,pz)
		if spot.is_empty():continue
		if absf(float(spot.y)-w.desert.height_at(px,pz))>0.8:continue
		feet=Vector3(px,float(spot.y)+.05,pz)
		# keep spawn away from the crew so the warning gives them a head start
		var far=true
		for p in w.players.values():
			if is_instance_valid(p) and p.global_position.distance_to(feet)<24.0:far=false
		if far:break
	if feet==Vector3.ZERO:
		feet=_safe_spot(center,32.0,46.0,4.0,[])
	var pc=maxi(1,w.players.size())
	var e=_spawn_host_enemy("tyrant",feet,false,0,pc,false)
	if e==null:
		hunter_active=false
		return
	e.invincible=true
	e.max_hp=999999.0
	e.hp=e.max_hp
	e.attack_cd=.8
	e.tactics.title=HUNTER_NAME
	e.tactics.relentless=true
	e.tactics.radar.hear(w.car.global_position,false)
	e.tactics.damage_mult=3.4
	if e.bar_bg!=null:e.bar_bg.visible=false
	if e.bar_fill!=null:e.bar_fill.visible=false
	if e.trail_bar!=null:e.trail_bar.visible=false
	hunter_id=int(e.get_meta("exp_id"))
	hunter_active=true
	hunter_age=0.0
	FX.pulse(w,e.global_position+Vector3.UP*.9,5.2,"ff3b30")
	if w.audio and w.audio.has_method("cannon_hit"):w.audio.cannon_hit(false)
	if w.audio and w.audio.has_method("cue"):w.audio.cue()
	_say("暴君已苏醒","alert")

func _hunter_tick(dt:float):
	if !hunter_active:return
	hunter_age+=dt
	var h=enemy_ids.get(hunter_id)
	if !is_instance_valid(h) or h.dead:
		hunter_active=false
		hunter_id=-1
		return
	h.invincible=true
	if h.global_position.y<w.desert.height_at(h.position.x,h.position.z)-8.:
		# Recover terrain falls without disclosing the crew's position.
		var anchor=h.spawn_pos
		var feet=_safe_spot(anchor,10.0,18.0,2.0,[])
		h.global_position=feet
		h.linear_velocity=Vector3.ZERO

# ---------------------------------------------------------------------------
# Host tick: timer, lives/revive, loot effects, extraction, tyrant hunter
# ---------------------------------------------------------------------------
func _all_at_exit()->bool:
	if w.players.is_empty():return false
	var ep=_exit_pos()
	if Vector2(w.car.global_position.x-ep.x,w.car.global_position.z-ep.z).length()>EXIT_RADIUS:return false
	var any=false
	for p in w.players.values():
		if !is_instance_valid(p) or p.downed:continue
		any=true
		if p.inside:continue
		if Vector2(p.global_position.x-ep.x,p.global_position.z-ep.z).length()>EXIT_RADIUS:return false
	return any

func tick(dt:float):
	if !is_server() or !active:return
	phase_age+=dt
	if phase==ROUTE:
		_poll(dt)
		return
	_adopt_stray_enemies()
	for id in enemy_ids.keys():
		if !is_instance_valid(enemy_ids[id]):enemy_ids.erase(id)
	if phase!=COMBAT:return
	enforce_bounds()
	elapsed_total+=dt
	time_left=maxf(0.0,time_left-dt)
	if !hunter_active and time_left<=hunter_spawn_time() and time_left>0.0:
		_spawn_hunter()
	_hunter_tick(dt)
	district.tick(self,dt)
	_response_tick(dt)
	var cot=.65 if "fur_cot" in furniture else 1.0
	for p in w.players.values():
		if !is_instance_valid(p):continue
		if p.downed:
			if solo_down.has(p.peer):
				solo_down[p.peer]=float(solo_down[p.peer])-dt*cot
				if float(solo_down[p.peer])<=0.0:
					solo_down.erase(p.peer)
					_revive_player(p,true)
					revive.erase(p.peer);revive_age.erase(p.peer)
				continue
			revive_age[p.peer]=float(revive_age.get(p.peer,0.0))+dt
			var helper=false
			for q in _waiting_players():
				if q==p:continue
				if q.global_position.distance_to(p.global_position)<=2.7:
					helper=true;break
			if helper:
				revive[p.peer]=float(revive.get(p.peer,0.0))+dt/cot
				if float(revive[p.peer])>=REVIVE_TIME:
					_revive_player(p,false)
					revive.erase(p.peer);revive_age.erase(p.peer)
					FX.pulse(w,p.global_position+Vector3.UP*.7,1.35,"9dffd0")
					_say("队友已被扶起","mint")
			else:
				revive[p.peer]=maxf(0.0,float(revive.get(p.peer,0.0))-dt*0.8)
			if p.downed and float(revive_age.get(p.peer,0.0))>=AUTO_RECALL*cot:
				_revive_player(p,true)
				revive.erase(p.peer);revive_age.erase(p.peer)
				_say("倒地队友已自动拖回车旁","info")
		else:
			revive.erase(p.peer)
			revive_age.erase(p.peer)
	_haul_tick(dt)
	_loot_effects_tick(dt)
	_tick_flight(dt)
	_cargo_tick(dt)
	_scan_marks_tick(dt)
	_noise_tick(dt)
	if phase!=COMBAT:return
	if time_left<=0.0:
		_defeat("时间耗尽 · 未能在出口撤离")
		return
	if _all_at_exit():
		extract_t+=dt
		if extract_t>=EXTRACT_TIME:
			_settle_chapter()
			return
	else:
		extract_t=0.0

func _revive_player(p,at_rv:bool):
	if p==null or !is_instance_valid(p):return
	p.downed=false
	p.life.hp=minf(p.life.cap(),60.0 if "fur_cot" in furniture else (52.0 if "fur_med" in furniture else 45.0))
	p.life.burning=0.0
	p.life.heat_time=0.0
	p.exp_speed_mult=1.0
	p.knockdown_t=0.0
	p.stick_t=0.0
	p.stamina=100.0
	p.stamina_exhausted=false
	p.stamina_recover_delay=0.0
	p.velocity=Vector3.ZERO
	p.axes=Vector2.ZERO
	p.dodge_t=0.0
	if at_rv:
		p.inside=true
		p.roof=false
		p.climb=0.0
		p.offset=Vector3(.22,.72,-.18)
	p.update_pose()

func down_player(p):
	if !is_server() or !active:return
	if p==null or !is_instance_valid(p) or p.downed:return
	if _carried_id(p.peer)>=0:
		if p.inside:_toss_carry(p)
		else:_drop_carry(p)
	p.downed=true
	p.knockdown_t=0.0
	p.stick_t=0.0
	p.life.hp=0.0
	p.life.burning=0.0
	p.life.heat_time=0.0
	p.velocity=Vector3.ZERO
	p.axes=Vector2.ZERO
	p.dodge_t=0.0
	p.exp_speed_mult=1.0
	if p.driving():w.car.driver=0
	if w.car!=null and w.car.cabin!=null:w.car.cabin.work.cancel(p)
	if w.utility!=null:w.utility.cancel_cook(p)
	c.set_cannon(false)
	p.update_pose()
	if lives<=0:
		_defeat("余命耗尽 · 车队覆没")
		return
	lives-=1
	if lives<=0:
		_defeat("余命耗尽 · 车队覆没")
		return
	if w.players.size()<=1:
		solo_down[p.peer]=SOLO_REDEPLOY
		revive.erase(p.peer);revive_age.erase(p.peer)
		_say("倒地 · 余命 -1 · 2 秒后拖回车旁","alert")
	else:
		revive[p.peer]=0.0
		revive_age[p.peer]=0.0
		_say("队友倒地 · 余命 -1 · 靠近 1.6 秒扶起","alert")

# ---------------------------------------------------------------------------
# Combat hooks (host) & client hit forwarding
# ---------------------------------------------------------------------------
func on_hit(enemy,damage:float,headshot:bool,attacker:int=1):
	pass

func on_kill(enemy,attacker:int=1):
	if !is_server() or !active or phase!=COMBAT:return
	kills+=1
	if !is_instance_valid(enemy) or !enemy.has_meta("exp_id"):return
	district.kill(self,enemy)
	streak+=1
	streak_left=7.
	if streak%3==0:_overload(enemy.global_position)
	if enemy.tactics.vehicle or kills%3==0:_salvage(enemy.global_position,enemy.tactics.vehicle)

# Salvage belongs to the physical loot pool. A team chain grants space to
# reload, without damage recursion, wall penetration or disabling the Tyrant.
var arc_seq=0
var arc_event=[]
var arc_life=0.
var remote_arc=-1

func _arc_visual(event:Array):
	var source=event[1]
	FX.pulse(w,source,6.5,"58dffc")
	for end in event[2]:
		FX.line(w,source,end,"a5ffff",.025,.21)

func _overload(at:Vector3):
	var ends=[]
	for bot in enemy_ids.values():
		if !is_instance_valid(bot) or bot.dead or bot.invincible:continue
		var offset=bot.global_position-at
		if offset.length()>6.5 or !FX.visible_from(w,at,bot.global_position):continue
		bot.stagger=maxf(bot.stagger,.82)
		bot.tactics.interrupt()
		bot.apply_central_impulse((offset.normalized()*2.8+Vector3.UP*.8)*bot.mass)
		ends.append(bot.global_position)
	arc_seq+=1
	arc_event=[arc_seq,at,ends]
	arc_life=.45
	_arc_visual(arc_event)

func _salvage(at:Vector3,heavy:bool):
	if salvage_count>=18:return
	var pos=limit_point(at,.8)
	var sp=c._safe_ground(pos.x,pos.z)
	if sp.is_empty():return
	pos.y=sp.y+.04
	var kind="chip" if heavy else ["spray","coil","lens"][salvage_count%3]
	var item=_make_loot(kind,pos,int(LOOT_DEFS[kind].value))
	next_loot_id+=1
	loot[item.id]=item
	loot_order.append(item.id)
	loot_nodes[item.id]=_spawn_loot_node(kind,pos)
	salvage_count+=1

func client_fire_hit(body,point:Vector3,normal:Vector3,dir:Vector3,impulse:Vector3,speed:float,damage:float,mass:float,headshot:bool,head_id:String,platform:String,payload_id:String,drive_id:String):
	if is_server() or body==null:return
	if !body.has_meta("exp_id"):return
	if body.get("invincible")==true and body.tactics.kind!="tyrant":
		if w.combat!=null:w.combat.impact_fx(point,speed,false,normal)
		if w.audio and w.audio.has_method("cannon_bounce"):w.audio.cannon_bounce(.7)
		return
	var id=int(body.get_meta("exp_id"))
	var zone="head" if headshot else "body"
	if w.ui and w.ui.has_method("combat_hit"):
		w.ui.combat_hit(false,headshot,damage,zone)
	if w.audio and w.audio.has_method("cannon_hit"):
		w.audio.cannon_hit(false)
	if w.combat!=null:w.combat.impact_fx(point,speed,false,normal)
	if NetworkManager.online:
		w.exp_hit_request.rpc_id(1,id,point,dir,impulse,speed,damage,mass,headshot,head_id,platform,payload_id,drive_id)

func host_client_hit(peer:int,id:int,point:Vector3,dir:Vector3,impulse:Vector3,speed:float,damage:float,mass:float,headshot:bool,head_id:String,platform:String,payload_id:String,drive_id:String):
	if !is_server() or !active:return
	var e=enemy_ids.get(id)
	if !is_instance_valid(e) or e.dead:return
	if e.global_position.distance_to(point)>14.0:return
	if e.invincible:
		if e.tactics!=null and e.tactics.kind=="tyrant":
			# invincible tyrant still accumulates stagger from forwarded client hits
			var sdmg=clampf(damage,0.0,260.0)
			e.set_meta("exp_attacker",peer)
			e.take_hit(point,dir,impulse,speed,sdmg,mass,headshot)
			c.impact_fx(point,speed,false,Vector3.UP)
			c.register_hit(e,point,sdmg,headshot,false,"head" if headshot else "body")
		else:
			c.impact_fx(point,speed,false,Vector3.UP)
		return
	e.set_meta("exp_attacker",peer)
	var dmg=clampf(damage,0.0,260.0)
	if head_id=="brine" and e.has_method("chill"):e.chill()
	if e.frost>0.0 and e.has_method("shatter"):
		e.shatter()
		dmg+=24.0
	if payload_id=="mash" and !e.dead and e.has_method("gum_up"):e.gum_up(point)
	if drive_id!="" and e.hull!=null and e.hull.has_method("cut_drive"):
		e.hull.cut_drive(drive_id)
	e.take_hit(point,dir,impulse,speed,dmg,mass,headshot)
	if is_instance_valid(e) and platform=="arc":
		FX.chain(c,e,dmg)
	c.impact_fx(point,speed,false,Vector3.UP)
	var killed=!is_instance_valid(e) or e.dead
	c.register_hit(e,point,dmg,headshot,killed,"head" if headshot else "body")
	if killed and NetworkManager.online:
		w.exp_kill_confirm.rpc_id(peer,headshot,dmg,"head" if headshot else "body")

# ---------------------------------------------------------------------------
# Network state
# ---------------------------------------------------------------------------
func tyrant_break_info()->Dictionary:
	var info={"ratio":0.0,"down":0.0,"down_total":2.4}
	if !hunter_active:return info
	if is_server():
		var ty=enemy_ids.get(hunter_id) if hunter_id>=0 else null
		if ty!=null and is_instance_valid(ty):
			info["ratio"]=ty.tyrant_stagger_ratio()
			info["down"]=ty.tyrant_down_t
			info["down_total"]=ty.tyrant_down_total
	else:
		var gh=ghosts.get(hunter_id) if hunter_id>=0 else null
		if gh!=null and is_instance_valid(gh):
			info["ratio"]=clampf(gh.ghost_stagger_ratio,0.0,1.0)
			info["down"]=gh.tyrant_down_t
			info["down_total"]=preload("res://scripts/EnemyBody.gd").TYRANT_DOWN_TIME
	return info

func _pack_sticky_rows()->Array:
	var rows=[]
	for id in sticky_bombs.keys():
		var b=sticky_bombs[id]
		if is_instance_valid(b):
			rows.append([int(id),b.global_position,int(b.stage),float(b.radius)])
	return rows

# Only send an extra transform when there is a telegraph. Ghosts never run
# attack logic; even a mid-attack join receives the current aiming line.
func _attack_pose(t)->Array:
	if !t.hint.visible:return []
	var child=t.fire_mesh if t.fire_mesh!=null else (t.beam if t.beam!=null else t.dial)
	return [t.state,t.hint.global_transform,child.scale if child!=null else Vector3.ONE,t.timer]

func _show_attack(t,pose:Array):
	t.hint.visible=!pose.is_empty()
	if pose.is_empty():
		t.state=t.SEEK
		return
	t.state=pose[0]
	t.hint.global_transform=pose[1]
	if t.fire_mesh!=null:
		t.fire_mesh.visible=t.state==t.BURN
		t.fire_mesh.scale=pose[2]
	if t.dial!=null:t.dial.scale=pose[2]
	if t.beam!=null:
		t.beam.scale=pose[2]
		if t.kind=="prism":t.beam.material_override.albedo_color=Color("62e9ff" if pose[3]>.58 else "ff6246")

var remote_shells={}
func _shell_rows():
	var rows=[]
	for lob in c.hazards:
		if !is_instance_valid(lob) or !(lob is ScrapLob) or lob.spent:continue
		rows.append([lob.get_instance_id(),lob.start,lob.landing,lob.elapsed,lob.shell.global_position])
	return rows

func _sync_shells(rows):
	var live={}
	for row in rows:
		var key=row[0]
		live[key]=true
		var shell=remote_shells.get(key)
		if !is_instance_valid(shell):
			shell=ScrapLob.new()
			w.add_child(shell)
			shell.set_physics_process(false)
			shell.launch(w,row[1],row[2])
			remote_shells[key]=shell
		shell.pose(row[4],clampf(row[3]/shell.duration,0.,1.))
	for key in remote_shells.keys():
		if live.has(key):continue
		var shell=remote_shells[key]
		if is_instance_valid(shell):
			if phase==COMBAT:FX.pulse(w,shell.shell.global_position,2.05,"ff9449")
			shell.queue_free()
		remote_shells.erase(key)

func pack_state()->Dictionary:
	if !is_server():return {}
	var rows=[]
	for id in enemy_ids.keys():
		var e=enemy_ids[id]
		if !is_instance_valid(e) or e.dead:continue
		rows.append([int(id),String(e.tactics.kind),e.global_position,e.visual_yaw,clampf(e.hp/maxf(e.max_hp,1.0),0.0,1.0),float(e.frost),bool(e.invincible),float(e.tyrant_down_t),float(e.tyrant_stagger_ratio()),e.tactics.radar.age if e.tactics.radar.moving else -1.,_attack_pose(e.tactics),e.attack_anim,e.damage_flags()])
	var loot_rows=[]
	for id in loot_order:
		var l=loot.get(id)
		if l==null:continue
		var state=String(l.state)
		var pv:Vector3=l.local if state=="cargo" else l.pos
		loot_rows.append([int(l.id),String(l.kind),state,pv,l.rot,int(l.value),int(l.grabbed),bool(l.used),int(l.hp)])
	var rev={}
	for k in revive.keys():rev[int(k)]=float(revive[k])
	return {
		"district":[district.packets,roundi(district.shield),snappedf(district.reboot,.1),district.perks],
		"active":active,"phase":int(phase),"seed":seed_id,"stage":stage,
		"cycle":cycle,"trip":trip,"sales":sales,"votes":votes.duplicate(),"vote_time":vote_time,
		"demand":demand,"tires_due":tires_due,
		"quota":quota,"time_limit":time_limit,"time_left":time_left,
		"coins":coins,"lives":lives,"kills":kills,
		"total_banked":total_banked,"elapsed":elapsed_total,
		"settled":settled_total,"last_settled":last_settled,"last_cargo":last_cargo_count,
		"last_banked":last_banked,"last_bonus":last_bonus,"defeat_reason":defeat_reason,
		"vehicles":vehicles.duplicate(),"furniture":furniture.duplicate(),
		"offer":offer.duplicate(true),"reward_picked":reward_picked,
		"parts":c.parts.duplicate(true) if (c!=null) else {},
		"hunter_active":hunter_active,"hunter_id":hunter_id,"hunter_age":hunter_age,
		"extract":extract_t,
		"events":events.duplicate(true),
		"sticky":_pack_sticky_rows(),"shells":_shell_rows(),
		"arc":arc_event if arc_life>0. else [],"streak":streak,"chain_t":streak_left,
		"scan_marks":scan_marks.duplicate(),"scan_cds":scan_cds.duplicate(),
		"scan_pulses":scan_pulses.duplicate(true),
		"tod":w.desert.day_hour if w.desert!=null else 22.0,
		"loot":loot_rows,"enemies":rows,"revive":rev
	}

func apply_state(st):
	if st==null or !(st is Dictionary):return
	if !bool(st.get("active",false)):
		if active or !loot.is_empty() or !ghosts.is_empty():
			_deactivate_client()
		return
	if !active:
		saved_valid=true
		saved_cycle=w.desert.day_cycle_enabled if w.desert!=null else true
		saved_tod=w.desert.day_hour if w.desert!=null else 9.0
		if !parts_saved and c!=null:
			saved_parts=c.parts.duplicate(true)
			parts_saved=true
		active=true
		view.visible=true
		_reset_carry_visual()
		offer=[]
		reward_picked=-1
		events=Array(st.get("events",[])).duplicate(true)
		remote_scan_seq=-1
		for pu in st.get("scan_pulses",[]):remote_scan_seq=maxi(remote_scan_seq,int(pu[0]))
		phase=OFF
		phase_age=0.0
	var district_state=st.get("district",[[],100,0.,0])
	district.packets=district_state[0]
	district.shield=district_state[1]
	district.reboot=district_state[2]
	district.perks=district_state[3]
	var prev_phase=phase
	var next_phase=int(st.get("phase",OFF))
	seed_id=int(st.get("seed",0))
	var previous_stage=stage
	stage=int(st.get("stage",0))
	cycle=int(st.get("cycle",1))
	trip=int(st.get("trip",1))
	sales=int(st.get("sales",0))
	votes=st.get("votes",{}).duplicate()
	vote_time=float(st.get("vote_time",0.))
	demand=String(st.get("demand",""))
	tires_due=bool(st.get("tires_due",false))
	if next_phase!=COMBAT or previous_stage!=stage:_clear_exit_zone()
	if next_phase==COMBAT:_ensure_exit_zone()
	quota=int(st.get("quota",450))
	time_limit=float(st.get("time_limit",240.0))
	time_left=float(st.get("time_left",0.0))
	coins=int(st.get("coins",0))
	lives=int(st.get("lives",LIVES_START))
	kills=int(st.get("kills",0))
	total_banked=int(st.get("total_banked",0))
	elapsed_total=float(st.get("elapsed",0.0))
	settled_total=int(st.get("settled",0))
	last_settled=int(st.get("last_settled",0))
	last_cargo_count=int(st.get("last_cargo",0))
	last_banked=int(st.get("last_banked",0))
	last_bonus=int(st.get("last_bonus",0))
	defeat_reason=String(st.get("defeat_reason",""))
	damage_mult=1.0
	var nveh=Array(st.get("vehicles",[])).duplicate()
	var nfur=Array(st.get("furniture",[])).duplicate()
	if nveh!=vehicles or nfur!=furniture:
		vehicles=nveh
		furniture=nfur
		_sync_reward_visuals()
		_apply_rewards_to_players()
	var noffer=Array(st.get("offer",[])).duplicate(true)
	var offer_changed=noffer!=offer
	if offer_changed:
		offer=noffer
		phase_age=0.0
	reward_picked=int(st.get("reward_picked",-1))
	var pt=st.get("parts",{})
	if pt is Dictionary and !pt.is_empty() and c!=null:
		if pt!=c.parts:
			c.parts=pt.duplicate(true)
			c._on_parts_changed()
	var next_hunter=bool(st.get("hunter_active",false))
	if next_hunter and !hunter_active:
		if w.audio and w.audio.has_method("cannon_hit"):w.audio.cannon_hit(false)
		if w.audio and w.audio.has_method("cue"):w.audio.cue()
	hunter_id=int(st.get("hunter_id",-1))
	hunter_active=next_hunter
	hunter_age=float(st.get("hunter_age",0.0))
	extract_t=float(st.get("extract",0.0))
	events=Array(st.get("events",[])).duplicate(true)
	scan_marks={}
	var sm=st.get("scan_marks",{})
	if sm is Dictionary:
		for k in sm.keys():scan_marks[int(k)]=float(sm[k])
	scan_cds={}
	var sc=st.get("scan_cds",{})
	if sc is Dictionary:
		for k in sc.keys():scan_cds[int(k)]=float(sc[k])
	var pulses=st.get("scan_pulses",[])
	for pu in pulses:
		var seq=int(pu[0])
		if seq>remote_scan_seq:
			remote_scan_seq=seq
			_receive_echo(pu)
			if w!=null:FX.pulse(w,(pu[1] as Vector3)+Vector3.UP*.12,float(pu[2]),"7ee6c9")
	revive={}
	var rev=st.get("revive",{})
	if rev is Dictionary:
		for k in rev.keys():revive[int(k)]=float(rev[k])
	if w.desert!=null:
		var tod=float(st.get("tod",w.desert.day_hour))
		if absf(tod-w.desert.day_hour)>.02:
			w.desert.set_day_cycle_enabled(false)
			w.desert.set_time_of_day(tod)
	if st.has("loot"):_sync_loot_rows(st.loot)
	if next_phase==COMBAT:
		_sync_ghosts(st.get("enemies",[]))
		_sync_shells(st.get("shells",[]))
	elif prev_phase==COMBAT:
		# Transition cleanup is not a simultaneous kill of every active bot.
		_clear_ghosts()
	_sync_sticky_remote(st.get("sticky",[]))
	streak=int(st.get("streak",0))
	streak_left=float(st.get("chain_t",0.))
	var arc=st.get("arc",[])
	if !arc.is_empty() and arc[0]>remote_arc:
		remote_arc=arc[0]
		_arc_visual(arc)
	if next_phase!=prev_phase:
		if next_phase==COMBAT:c.ink.reset()
		phase=next_phase
		phase_age=0.0
		_sync_local_cannon()
	else:
		phase=next_phase
	if phase==REWARD and not offer.is_empty():
		pass
	_sync_mouse()
	view.visible=true

func _deactivate_client():
	if c!=null:c.set_cannon(false)
	_clear_sticky_all()
	_restore_weapon_parts()
	_clear_ghosts()
	_clear_loot_all()
	_clear_exit_zone()
	_clear_reward_visuals()
	_reset_carry_visual()
	active=false
	phase=OFF
	hunter_active=false;hunter_id=-1;hunter_age=0.0
	events.clear();quota_hit=false
	offer.clear();reward_picked=-1
	vehicles.clear();furniture.clear()
	remote_scan_pulses.clear();remote_scan_seq=-1
	scan_marks.clear();scan_cds.clear();scan_pulses.clear();echo_until=0.
	revive.clear()
	_restore_time()
	_reset_players()
	view.visible=false
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.queue_redraw()
	_sync_mouse()

func _sync_loot_rows(rows):
	var seen={}
	for row in rows:
		var id=int(row[0])
		seen[id]=true
		var kind=String(row[1])
		var state=String(row[2])
		var pv:Vector3=row[3]
		var rot:Vector3=row[4]
		var value=int(row[5])
		var grabbed=int(row[6])
		var used=bool(row[7])
		var l=loot.get(id)
		if l==null:
			var pos=pv
			var local=Vector3.ZERO
			if state=="cargo":
				local=pv
				pos=w.car.to_global(local)
			l=_make_loot(kind,pos,value,state)
			l.id=id
			l.local=local
			l.rot=rot
			l.grabbed=grabbed
			l.used=used
			loot[id]=l
			loot_order.append(id)
			loot_nodes[id]=_spawn_loot_node(kind,pos,rot)
		else:
			l.kind=kind
			l.state=state
			l.size=String(LOOT_DEFS[kind].size)
			l.value=value
			l.grabbed=grabbed
			l.used=used
			l.rot=rot
			if state=="cargo":
				l.local=pv
				l.pos=w.car.to_global(l.local)
			else:
				l.pos=pv
		l.hp=int(row[8]) if row.size()>8 else 100
		if loot_nodes.has(id):_apply_node_state(l,loot_nodes[id])
	for id in loot.keys():
		if !seen.has(id):
			_remove_loot_visual(id)
			loot.erase(id)
			loot_order.erase(id)
			scan_marks.erase(id)
	for k in scan_marks.keys():
		if !loot.has(k):scan_marks.erase(k)

func _sync_ghosts(rows):
	var seen={}
	for row in rows:
		var id=int(row[0])
		seen[id]=true
		if ghost_dead.has(id):continue
		var kind=String(row[1])
		var pos:Vector3=row[2]
		var yaw=float(row[3])
		var ratio=float(row[4])
		var frost=float(row[5])
		var invinc=bool(row[6]) if row.size()>6 else false
		var tdown=float(row[7]) if row.size()>7 else 0.0
		var tstg=float(row[8]) if row.size()>8 else 0.0
		var e=ghosts.get(id)
		if e==null or !is_instance_valid(e):
			e=c.spawn_ghost_enemy(id,kind,pos,yaw,invinc)
			ghosts[id]=e
			if e!=null:_tune(e,w.players.size())
		if e!=null:
			e.invincible=invinc
			e.ghost_target_pos=pos
			e.ghost_target_yaw=yaw
			e.ghost_hp_ratio=ratio
			e.ghost_frost=frost
			e.tyrant_down_t=tdown
			e.tyrant_down_total=preload("res://scripts/EnemyBody.gd").TYRANT_DOWN_TIME if tdown>0.0 else e.tyrant_down_total
			e.ghost_stagger_ratio=tstg
			if row.size()>9:e.tactics.radar.remote_wave(float(row[9]))
			if row.size()>11:
				_show_attack(e.tactics,row[10])
				e.attack_anim=row[11]
			if row.size()>12:
				var damage=int(row[12])
				if damage&4:e.break_radio()
				if damage&3:e.break_side((damage&3)==2,Vector3.FORWARD)
	for id in ghosts.keys():
		if seen.has(id):continue
		var e=ghosts[id]
		if !is_instance_valid(e):
			ghosts.erase(id)
			continue
		if !e.dead:
			e.dead=true
			e.death_timer=.42
			ghost_dead[id]=true
			e.tactics.hint.hide()
			if w.camera.global_position.distance_squared_to(e.global_position)<55.*55.:
				FX.explode(c,e)
			if e.bar_root!=null:e.bar_root.visible=false
			if e.tactics!=null and e.tactics.radar!=null:e.tactics.radar.disable()

# ---------------------------------------------------------------------------
# Per-frame visuals (host + client)
# ---------------------------------------------------------------------------
func _sync_mouse():
	if w==null or view==null:return
	var blocked=w.paused or (w.tablet!=null and w.tablet.opened) or (w.editor!=null and w.editor.active)
	if active and phase in [REWARD,ROUTE,DOCK]:
		view.mouse_filter=Control.MOUSE_FILTER_STOP
		if !blocked:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	else:
		view.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if active and !blocked:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _manage_local_cannon():
	if c==null:return
	var lp=c.local_player()
	if lp==null or !is_instance_valid(lp):return
	if phase!=COMBAT:return
	if c.cannon_active:
		if lp.hauling or lp.inside or lp.driving() or lp.downed or (w.tablet!=null and w.tablet.opened):
			c.set_cannon(false)
	else:
		if !w.direct_field and !lp.hauling and !lp.field_active and !c.exp_manual_stow and !lp.inside and !lp.driving() and !lp.downed and !lp.hammer and !lp.cook and lp.held<0 and lp.life.launcher_ready() and !(w.tablet!=null and w.tablet.opened) and !(w.editor!=null and w.editor.active) and !w.paused:
			c.set_cannon(true)

func frame(dt:float):
	if !active:
		view.visible=false
		return
	if phase==COMBAT:district.frame(self,dt)
	if !is_server():
		phase_age+=dt
		_client_visual(dt)
	_boundary_frame()

	_manage_local_cannon()
	_sync_mouse()
	view.visible=true
	view.queue_redraw()

func _client_visual(dt:float):
	for id in ghosts.keys():
		var e=ghosts[id]
		if !is_instance_valid(e):
			ghosts.erase(id);ghost_dead.erase(id)
			continue
		if e.dead:
			e.death_timer-=dt
			if e.visual!=null:
				var k=clampf(e.death_timer/.42,0.0,1.0)
				e.visual.scale=Vector3.ONE*maxf(.001,smoothstep(0.,.42,k))
			if e.death_timer<=0.0:
				e.queue_free()
				ghosts.erase(id);ghost_dead.erase(id)
			continue
		var k=1.0-exp(-dt*14.0)
		var prev_pos=e.global_position
		e.global_position=e.global_position.lerp(e.ghost_target_pos,k)
		e.global_rotation=Vector3.ZERO
		e.visual_yaw=lerp_angle(e.visual_yaw,e.ghost_target_yaw,1.0-exp(-dt*12.0))
		var moved=prev_pos.distance_to(e.global_position)/maxf(dt,.001)
		e.hp=e.max_hp*clampf(e.ghost_hp_ratio,0.0,1.0)
		e.frost=e.ghost_frost
		e.move_anim=lerpf(e.move_anim,1.0 if moved>.25 else 0.0,1.0-exp(-dt*7.0))
		e.hover_phase+=dt*(3.25+minf(moved,6.0)*.32)
		if e.crystals!=null:e.crystals.visible=e.frost>0.0
		if e.tactics.vehicle:
			if e.visual!=null:e.visual.rotation=Vector3(0.0,e.visual_yaw-e.global_rotation.y,0.0)
		else:
			e._animate_visual()
		e.tactics.radar.animate_eyes(dt)
		if e.plume!=null:
			e.plume.visible=e.frost<=0.0 and e.tactics.kind!="tyrant"
		if e.bar_root!=null:
			var bar_h=1.36 if e.tactics.vehicle else (2.14 if e.tactics.kind=="tyrant" else 1.09)
			e.bar_root.global_position=e.global_position+Vector3.UP*bar_h
			var ratio=clampf(e.ghost_hp_ratio,.001,1.0)
			if e.invincible:
				if e.bar_bg!=null:e.bar_bg.visible=false
				if e.bar_fill!=null:e.bar_fill.visible=false
				if e.trail_bar!=null:e.trail_bar.visible=false
			else:
				if e.bar_fill!=null:e.bar_fill.scale.x=ratio
				if e.trail_bar!=null:e.trail_bar.scale.x=ratio
				if e.bar_fill_mat!=null:
					e.bar_fill_mat.albedo_color=Color("76e6ff") if e.frost>0.0 else (Color("ffbc52") if ratio>.5 else (Color("ff9a4d") if ratio>.25 else Color("ff6a4b")))
			var cam=w.get_viewport().get_camera_3d() if w.get_viewport()!=null else null
			e.bar_root.visible=(e.invincible and cam!=null and e.global_position.distance_to(cam.global_position)<22.0) or (!e.invincible and (e.ghost_hp_ratio<.999 or (cam!=null and e.global_position.distance_to(cam.global_position)<16.0)))
