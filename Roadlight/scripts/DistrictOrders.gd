extends RefCounted
## Side contracts attach to actual patrols, never scatter interactables on roads.
const TITLES=["解除封锁","截停车队","窃听电台","抢修电网","猎杀头机"]
const TIPS=["清除巡逻队","击毁标记运输机","蹲伏接收信号","守住现场","击毁金色标记目标"]
const BONUS=["动能增幅","抢修车体","静默航线","电弧回路","弱点增幅"]
const FX=preload("res://scripts/FieldEffects.gd")
var jobs=[]
var reboot=0.
var grace=0.
var cooldown=0.
var shield=100.
var perks=0
var ram={}
var target_cd=.0
var pulse_cd=0.
var packets=[]

func clear(run):
	jobs.clear()
	pulse_cd=0.
	target_cd=0.
	ram.clear()
	packets.clear()
	reboot=0.
	shield=100.
	perks=0
	grace=0.
	cooldown=0.
	if run.w and run.w.car:run.w.car.exp_stalled=false

func start(run):
	clear(run)
	var rng=RandomNumberGenerator.new()
	rng.seed=run.seed_id+run.stage*103+run.trip*799
	var groups={}
	for id in run.enemy_ids:
		var e=run.enemy_ids[id]
		if !is_instance_valid(e) or e.tactics.patrol_points.is_empty():continue
		var at=e.tactics.patrol_points[0]
		if !groups.has(at):groups[at]=[]
		groups[at].append(id)
	var choices=[0,1,2,3,4]
	var count=[2,3,5][run.risk(run.stage)]
	while jobs.size()<count and choices and groups:
		var mode=choices.pop_at(rng.randi_range(0,choices.size()-1))
		var places=groups.keys()
		if mode==1:
			var escorts=places.filter(func(pos):return groups[pos].any(func(id):return run.enemy_ids[id].tactics.vehicle))
			if escorts:places=escorts
			else:mode=4
		var at=places[rng.randi_range(0,places.size()-1)]
		var ids=groups[at]
		groups.erase(at)
		if mode==1:ids=ids.filter(func(id):return run.enemy_ids[id].tactics.vehicle)
		if mode==4:ids=[ids.front()]
		var job={"type":mode,"ids":ids,"at":at,"progress":0.,"done":false,"active":false,"kills":0,"cost":40+20*run.risk(run.stage)}
		for id in ids:
			var bot=run.enemy_ids[id]
			if mode in [1,4]:
				bot.tactics.title="◆ "+bot.tactics.title
				bot.tactics.label.text=bot.tactics.title
				bot.tactics.label.modulate=Color("ffc473")
		jobs.append(job)
	pack()

func pack():
	packets=[]
	for j in jobs:
		if !j.done:packets.append([j.type,j.at,roundi(j.progress*100.),j.cost])

func kill(run,e):
	for j in jobs:
		if j.done or j.type not in [0,1,4] or e.get_meta("exp_id",-1) not in j.ids:continue
		j.kills+=1
		j.progress=j.kills/float(j.ids.size())
		if j.progress>=1.:complete(run,j)
		pack()

func complete(run,j):
	if j.done:return
	j.done=true
	perks|=1<<j.type
	run.coins+=j.cost
	if j.type==1:
		shield=100.
		reboot=0.
		run.w.car.exp_stalled=false
	run._say("%s  +$%d  ·  %s"%[TITLES[j.type],j.cost,BONUS[j.type]],"gold")
	run._overload(j.at+Vector3.UP)

func nearest(pos):
	var best=40.
	var found=[]
	for row in packets:
		var d=pos.distance_to(row[1])
		if d<best:
			best=d
			found=row
	return found

func tick(run,dt):
	cooldown-=dt
	grace-=dt
	if cooldown>0.:return
	var step=.16-cooldown
	cooldown=.16
	var crew=run._waiting_players()
	for j in jobs:
		if j.done:continue
		if j.type in [1,4]:
			var enemy=run.enemy_ids.get(j.ids[0])
			if is_instance_valid(enemy):j.at=enemy.global_position
		var inside=false
		for p in crew:
			if p.inside or p.global_position.distance_squared_to(j.at)>81.:continue
			if j.type==2 and !p.crouched:continue
			inside=true
			break
		if j.type not in [2,3]:continue
		if inside and !j.active:
			j.active=true
			if j.type==3:run.on_noise(j.at,44.,"gun")
		j.progress=clampf(j.progress+step*((.2 if j.type==2 else .085) if inside else -.047),0.,1.)
		if j.progress>=1.:complete(run,j)
	pack()
	_vehicle(run,crew,step)

func _vehicle(run,crew,dt):
	var car=run.w.car
	if reboot>0.:
		var crew_outside=crew.any(func(p):return !p.inside and p.crouched and run._near_rv(p))
		reboot=maxf(0.,reboot-dt*(3. if crew_outside else 1.))
		if reboot<=0.:
			shield=65.
			grace=10.
			car.exp_stalled=false
			run._say("房车已恢复动力","mint")
		return
	if run.phase_age<15.:return
	var loud=car.headlights or car.horn_time>0. or absf(car.speed)>2.
	var here=car.global_position+Vector3.UP*1.12
	target_cd-=dt
	for id in run.enemy_ids:
		var bot=run.enemy_ids[id]
		if !is_instance_valid(bot) or bot.dead or bot.invincible or bot.frost>0.:continue
		var dist=here.distance_squared_to(bot.global_position)
		if dist>28.*28.:continue
		var gap=car.to_local(bot.global_position)
		if absf(car.speed)>5. and absf(gap.x)<1.96 and absf(gap.z)<5.4 and gap.z*car.speed<0. and float(ram.get(id,-1.))<run.phase_age:
			ram[id]=run.phase_age+1.2
			var dir=Vector3.FORWARD.rotated(Vector3.UP,car.rotation.y)*signf(car.speed)
			bot.take_hit(bot.global_position,dir,(dir+Vector3.UP*.35)*bot.mass*6.,absf(car.speed),absf(car.speed)*5.,2.,false)
			continue
		var t=bot.tactics
		if t._valid(t.target) or bot.stagger>0. or (!loud and t.memory<=0.):continue
		var ray=PhysicsRayQueryParameters3D.create(bot.global_position,here,1|2|32)
		var h=run.w.get_world_3d().direct_space_state.intersect_ray(ray)
		if h and h.collider!=car and !car.is_ancestor_of(h.collider):continue
		if dist>55.:
			if loud and t.memory<1.:t.radar.receive(here)
			continue
		if grace>0. or target_cd>0. or !h:continue
		target_cd=1.62
		t._set(t.RECOVER,.58)
		bot.attack_anim=.31
		FX.line(run.w,bot.global_position,h.position,"ffc675",.024,.025)
		run.c.ink.audio.cue(run.w,"strike",h.position,.82,3)
		run.c.ink.surface.burst(h.position,h.normal,Color("ff9a4a"),14)
		shield=maxf(0.,shield-(16. if t.vehicle else 10.))
		if shield<=0.:
			car.exp_stalled=true
			reboot=12.
			run._say("动力中断 · 车外蹲伏加快抢修","alert")
		break

func frame(run,dt):
	pulse_cd-=dt
	if pulse_cd>0.:return
	pulse_cd=.98
	var cam=run.w.camera
	for j in packets:
		if cam.global_position.distance_squared_to(j[1])>56.*56.:continue
		var at=j[1]+Vector3.UP*.12
		if j[0] in [2,3]:FX.pulse(run.w,at,9.,"58dffc")
		else:FX.pulse(run.w,at,1.4,"ffbf62")
