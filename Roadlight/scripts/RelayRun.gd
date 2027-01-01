extends RefCounted
# A run owns its trial inventory and drops. The travel inventory is never mutated.
const FX=preload("res://scripts/FieldEffects.gd")
const Bench=preload("res://scripts/LauncherBench.gd")
const G=preload("res://scripts/Geo.gd")
enum {OFF,ARMORY,FIGHT,SALVAGE,WON,LOST}
const CHIPS={
	"ice":["冷媒泄放","闪避时冻结周围 3.5 米敌人","追击冻住的目标可碎冰"],
	"refund":["弹道回收","每次击杀补回一发薯弹","打断空仓装填，适合单发枪"],
	"heart":["医疗整流","击中头部回复 5 点生命","每 1.5 秒可触发一次"],
	"boost":["冲刺电容","闪避后下一次射击伤害 +65%","限 3 秒，整次齐射生效"],
	"echo":["回声电路","击中头部向附近敌人跳电","最多两跳，可叠加雷邮"],
	"patch":["战地修补","立刻回满生命与体力","清除燃烧，单次使用"]
}
const DECK=[
	["雷邮电弧弩","直击跳电 · 射两处地面布网","最长 12 米 · 电网持续 5 秒"],
	["潮汐打捞泵","朝落点开火，卷走敌方抛罐","涡流聚敌 · 自动反投"],
	["自带方案","复制当前工作台配置","本局改装不会带回旅途"]
]
const NAMES=["破译前哨","切断中继","守住天线","截停母舰"]
var c
var view
var road_life
var initial
var phase=OFF
var wave=0
var options=[]
var chips=[]
var kills=0
var elapsed=0.
var phase_age=0.
var dodge=0
var stored=0.
var heal_cd=0.
var boss
var towers
var dishes=[]
var sealed=0.
var enraged=false

func setup(system):
	c=system
	view=preload("res://scripts/RelayOverlay.gd").new()
	view.run=self
	c.w.ui.game.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.hide()

func active():
	return phase!=OFF

func set_phase(next):
	phase=next
	phase_age=0.
	view.visible=active()
	view.queue_redraw()

func start(p):
	if NetworkManager.online:
		c.w.note(p,"中继试炼目前仅限单人模式")
		return
	if active() or p.sleeping or p.driving() or p.climb!=0. or p.cook or p.held>=0:
		c.w.note(p,"请先停止作业、放下物品并离开驾驶位")
		return
	if !c.arena_active:c.enter_arena(p,true)
	if !c.arena_active:return
	if !towers:build_masts()
	towers.show()
	c.w.note(p,"中继试炼 · 选择本局装备")
	road_life=p.life
	initial=c.parts.duplicate()
	reset_round(p)

func reset_round(p):
	c.clear_world()
	c.set_cannon(false)
	p.life=preload("res://scripts/Survival.gd").new()
	p.life.favorites[0]=p.life.LAUNCHER
	c.weapon_id=30
	c.parts=initial.duplicate()
	c._on_parts_changed()
	c.arena_started=false
	c.round_wait=false
	sealed=0.
	p.position=c.arena.player_spawn
	p.velocity=Vector3.ZERO
	p.yaw=0.
	p.pitch=-.03
	p.dodge_t=0.
	p.dodge_cd=0.
	dodge=p.dodge_serial
	c.w.look=Vector2(p.yaw,p.pitch)
	p.update_pose()
	c.w.fps_view.snap_next()
	kills=0
	elapsed=0.
	heal_cd=0.
	stored=0.
	chips.clear()
	options.clear()
	wave=0
	boss=null
	enraged=false
	set_phase(ARMORY)

func stop():
	if !active():return
	var p=c.local_player()
	if p:
		p.life=road_life
		p.dodge_t=0.
		p.dodge_cd=0.
	towers.hide()
	road_life=null
	boss=null
	chips.clear()
	stored=0.
	set_phase(OFF)

func input(e,p):
	if e is InputEventKey and e.pressed and !e.echo:
		if e.keycode==KEY_P:
			c.exit_arena()
			return true
		if e.keycode==KEY_ESCAPE:return false
		if phase in [WON,LOST] and e.keycode==KEY_K:
			reset_round(p)
			return true
		if phase in [ARMORY,SALVAGE] and e.keycode in [KEY_1,KEY_2,KEY_3]:
			choose(e.keycode-KEY_1,p)
			return true
		if phase==FIGHT and e.keycode in [KEY_SPACE,KEY_R]:return false
	return phase!=FIGHT or !(e is InputEventMouseButton or e is InputEventMouseMotion)

func choose(i,p):
	if i<0 or i>=3 or phase not in [ARMORY,SALVAGE]:return
	if phase==ARMORY:
		if i<2:
			var kit=Bench.PRESETS[6+i][1]
			for j in kit.size():c.parts[Bench.Parts.SLOTS[j]]=kit[j]
	else:
		var id=options[i]
		chips.append(id)
		if id=="patch":
			p.life.food=90.
			p.life.hp=90.
			p.life.burning=0.
		wave+=1
	c._on_parts_changed()
	c.set_cannon(true)
	deploy(p)

func deploy(p):
	c.clear_world()
	var left=c.rng.randi_range(0,1)
	var group=[
		["runner","prism"],
		["chime","burner" if left else "runner","scout"],
		["prism","lobber","repair","ram" if left else "runner"],
		["crawler","chime","scout" if left else "repair"]
	][wave]
	var pads=c.arena.spawn_pads.duplicate()
	# A survivor can finish a fight on top of a pad. Use the rear reserve lane.
	for j in pads.size():
		if pads[j].distance_to(p.position)<4.:
			pads[j]=c.arena.center+Vector3((j-1.5)*3.5,0,-10.)
	pads.sort_custom(func(a,b):return a.distance_squared_to(p.position)>b.distance_squared_to(p.position))
	for i in group.size():
		var e=c._spawn_arena_enemy(pads[i],p.position,group[i])
		e.attack_cd=1.45+i*.29
		FX.pulse(c.w,pads[i]+Vector3.UP*.08,.96,"ffe4a6",true)
		e.tactics.radar.receive(p.position)
		if group[i]=="crawler":
			boss=e
			e.tactics.title="灯船号 · 中继母舰"
			e.max_hp=390.
			e.hp=e.max_hp
			e.tactics.cargo=["runner","prism"]
			for s in [-1.,1.]:
				var mast=G.group(e.visual,Vector3(s*.59,.43,.51))
				e._disc(mast,Vector3.UP*.43,.047,.92,e.NICKEL)
				for j in 4:
					e._disc(mast,Vector3.UP*(.36+j*.11),.174-.02*j,.033,e.BRASS)
				e._orb(mast,Vector3.UP*.905,Vector3.ONE*.15,"ff4951",true)
	sealed=0.
	set_phase(FIGHT)

func end(next):
	c.clear_world(true)
	c.set_cannon(false)
	c.arena_started=false
	if next==SALVAGE:
		var pool=CHIPS.keys().filter(func(id):return id not in chips)
		options=[]
		for j in 3:options.append(pool.pop_at(c.rng.randi_range(0,pool.size()-1)))
	set_phase(next)

func tick(dt,p):
	phase_age+=dt
	for dish in dishes:dish.rotation.y+=dt*(1.14 if !enraged else 2.7)
	view.queue_redraw()
	if phase!=FIGHT:return
	elapsed+=dt
	heal_cd=maxf(0.,heal_cd-dt)
	stored=maxf(0.,stored-dt)
	if p.life.hp<=0.:
		end(LOST)
		return
	if is_instance_valid(boss) and !boss.dead and !enraged and boss.hp<=boss.max_hp*.5:
		enraged=true
		boss.tactics.title="灯船号 · 紧急投送"
		boss.tactics.cargo.push_front("burner")
		boss.tactics.deploy_cd=0.
		boss.move_speed_max*=1.55
		FX.pulse(c.w,boss.position,3.,"ff7047")
	if p.dodge_serial!=dodge:
		dodge=p.dodge_serial
		if "boost" in chips:stored=3.
		if "ice" in chips:
			var origin=p.global_position+Vector3.UP*.62
			FX.pulse(c.w,origin,3.5,"66eeff")
			for e in c.enemies:
				if !e.dead and e.position.distance_to(origin)<3.5 and FX.visible_from(c.w,origin,e.global_position):e.chill()
	if c.alive_enemies()==0:
		p.life.burning=0.
		# Leave the last dismantling visible before putting up the next card.
		sealed+=dt
		if sealed>=.48:end(WON if wave==3 else SALVAGE)

func on_hit(enemy,damage,headshot):
	if !headshot or phase!=FIGHT:return
	if "echo" in chips:FX.chain(c,enemy,damage*.72)
	if "heart" in chips and heal_cd<=0.:
		var life=c.local_player().life
		life.hp=minf(life.cap(),life.hp+5.)
		heal_cd=1.5

func on_kill():
	if phase!=FIGHT:return
	kills+=1
	if "refund" in chips:
		c.ammo_in_mag=mini(c.ammo_in_mag+1,c.stats().capacity)
		c.reloading=false
		c.reload_t=0.

# Keep machinery beyond the playable slab so it never hides a collidable edge.
func build_masts():
	towers=G.group(c.arena)
	for x in [-1,1]:
		for z in [-1,1]:
			var base=G.group(towers,Vector3(12.8*x,0,15.1*z))
			G.cyl(base,Vector3.DOWN*2.,1.21,7.,"233d49",.62,32)
			for y in [.18,1.,1.42]:
				G.cyl(base,Vector3.UP*y,.88,.13,"cf9250",1.,32)
			G.cyl(base,Vector3.UP*2.68,.34,2.44,"538786",.64,24)
			for j in 5:
				G.cyl(base,Vector3.UP*(1.75+j*.38),.4,.08,"25323d")
			var turret=G.group(base,Vector3.UP*4.)
			dishes.append(turret)
			var dish=G.group(turret,Vector3.UP*.32)
			dish.rotation.x=1.14
			for j in 6:
				G.cyl(dish,Vector3.UP*(j*.06),.37+.117*j,.064,"e6ca99" if j==5 else "407579",1.14,36)
			G.cyl(dish,Vector3.UP*.54,.053,.63,"d7b26c")
			G.oval(dish,Vector3.UP*.88,Vector3.ONE*.27,"ff9552")
			FX.Lob.ring(dish,.97,"77dbda").position.y=.33
