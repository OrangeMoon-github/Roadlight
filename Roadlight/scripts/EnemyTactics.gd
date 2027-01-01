extends Node3D
const G=preload("res://scripts/Geo.gd")
const Lob=preload("res://scripts/ScrapLob.gd")
const TYPES={
	"prism":["折光手",94.,16.,3.12,"53dcfa"],
	"chime":["震音师",132.,28.,2.68,"ef8edc"],
	"runner":["绕锋",78.,14.,3.85,"f08347"],
	"ram":["撞钟",145.,30.,2.1,"dd5942"],
	"lobber":["抛罐手",90.,18.,2.48,"e8ae42"],
	"repair":["补锅匠",72.,15.,2.85,"55dfbb"],
	"scout":["红隼",58.,11.,4.1,"d078fc"],
	"burner":["燎炉",112.,22.,2.8,"ff6d2f"],
	"carrier":["渡车",178.,78.,2.9,"4cd6d6"],
	"crawler":["堡鲸",246.,128.,1.86,"ffa349"],
	"tyrant":["暴君追猎者",999999.,46.,4.4,"ff3b30"]
}
enum {SEEK, SWING, WIND_UP, RUSH, THROW, MEND, RECOVER, IGNITE, BURN, DEPLOY, SNIPE, PULSE}
const TELLS=["","挥击","冲撞","冲撞","抛罐","抢修","","预热","喷火","投送","追光","蓄震"]
var radar=preload("res://scripts/EnemyRadar.gd").new()
var cargo=[]
var deploy_cd=0.
var fire_cd=0.
var fire_mesh:Node3D
var vehicle=false
var search_angle=0.
var patrol_base=0.
var tracking=false
var e
var kind:String
var title:String
var state=SEEK
var timer=0.
var total=0.
var sense=0.
var memory=0.
var last_seen:Vector3
var target
var patient
var locked:Vector3
var destination:Vector3
var side=1.
var mend_cd=0.
var label:Label3D
var hint:Node3D
var beam:MeshInstance3D
var dial
var steer_cd=0.
var bypass=Vector3.ZERO
var separation=Vector3.ZERO
var separate_in=0.
var patrol_points:Array=[]
var patrol_idx:=0
var patrol_wait:=0.0
var patrol_anchor:=Vector3.ZERO
var relentless:=false
var damage_mult:=1.0
var expedition_tier=-1
var vision_cd:=0.0
var suspicion={}
var sticky_cd:=0.0
const FX=preload("res://scripts/FieldEffects.gd")
const SHOCK_RADIUS=4.65

func setup(body,id,flank):
	e=body
	kind=id if TYPES.has(id) else "runner"
	vehicle=kind in ["crawler","carrier"]
	if kind=="carrier":cargo=["runner","burner"]
	if kind=="crawler":cargo=["runner","repair"]
	add_child(radar)
	radar.setup(self)
	var spec=TYPES[kind]
	title=spec[0]
	e.hp=spec[1]
	e.max_hp=e.hp
	e.mass=spec[2]
	e.move_speed_max=spec[3]
	e.upright_stiffness*=e.mass/18.
	e.upright_damp*=e.mass/18.
	side=flank
	if kind=="tyrant":
		relentless=true
		damage_mult=3.4
		e.attack_cd=1.1
	else:
		e.attack_cd=.75
	label=Label3D.new()
	label.font=preload("res://assets/Roadlight.otf")
	label.font_size=30
	label.pixel_size=.005
	label.outline_size=8
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y=.17
	e.bar_root.add_child(label)
	hint=G.group(self)
	hint.top_level=true
	match kind:
		"ram","tyrant","carrier":
			for s in [-1,1]:
				G.box(hint,Vector3(.57*s,0,-4.6),Vector3(.045,.015,9.2),"ff6335")
				for i in 5:
					var arrow=G.box(hint,Vector3(.18*s,0,-1.4-i*1.65),Vector3(.06,.02,.56),"ffba59")
					arrow.rotation.y=.72*s
		"burner":
			fire_mesh=preload("res://scripts/ConvoyRig.gd").torch(hint)
		"lobber","crawler":
			Lob.ring(hint,Lob.RADIUS,"ffbf5a")
		"prism":
			beam=G.box(hint,Vector3.ZERO,Vector3.ONE,"55ebff")
			beam.material_override=StandardMaterial3D.new()
			beam.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"chime":
			Lob.ring(hint,SHOCK_RADIUS,"e572cc")
			dial=Lob.ring(hint,SHOCK_RADIUS,"ffdf89")
		"repair":
			beam=G.box(hint,Vector3.ZERO,Vector3.ONE,"62ffe1")
			var material=G.paint("62ffe1").duplicate()
			material.emission_enabled=true
			material.emission=Color("56f3b4")
			material.emission_energy_multiplier=2.
			beam.material_override=material
	_set(SEEK,0.)

func set_patrol(points:Array, anchor:Vector3=Vector3.ZERO):
	patrol_points=points.duplicate()
	patrol_anchor=anchor
	patrol_idx=0
	patrol_wait=1.2
	tracking=true
	patrol_base=e.visual_yaw

func _set(next,duration):
	state=next
	timer=duration
	total=duration
	hint.visible=state in [WIND_UP,THROW,MEND,IGNITE,BURN,SNIPE,PULSE]
	if fire_mesh:fire_mesh.visible=state==BURN
	if relentless:
		label.text=title+" · 无敌"
		label.modulate=Color("ff6954")
		return
	label.text=title if TELLS[state]=="" else title+" · "+TELLS[state]
	label.modulate=Color(TYPES[kind][4]) if TELLS[state]=="" or state==MEND else Color("ffc799")

func interrupt():
	if state in [RUSH,WIND_UP,THROW,MEND,SWING,IGNITE,BURN,DEPLOY,SNIPE,PULSE]:
		e.attack_cd=maxf(e.attack_cd,.65)
		if state==MEND:mend_cd=2.
		if state==DEPLOY:deploy_cd=1.6
	_set(SEEK,0.)
	patient=null
	e.attack_anim=0.

func _valid(p):
	return is_instance_valid(p) and !p.inside and !p.sleeping and p.life.hp>0. and p.get("downed")!=true

func clear_path(point:Vector3):
	var query=PhysicsRayQueryParameters3D.create(e.global_position+Vector3.UP*.16,point,Lob.SOLIDS)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _ally():
	var pick=null
	var need=.16
	for other in e.world.combat.enemies:
		if !is_instance_valid(other) or other==e or other.dead or other.frost>0.:continue
		var lost=1.-other.hp/other.max_hp
		if lost<=need or other.global_position.distance_squared_to(e.global_position)>=121.:continue
		if e.world.combat.enemies.any(func(bot):return is_instance_valid(bot) and bot!=e and !bot.dead and bot.tactics.state==MEND and bot.tactics.patient==other):continue
		if clear_path(other.global_position):
			need=lost
			pick=other
	return pick

func _steer(dir:Vector3,dt,speed):
	# Stagger separation sampling for large patrols. Wall probes still run independently.
	separate_in-=dt
	if separate_in<=0.:
		separate_in=.08 if expedition_tier>=0 else 0.
		separation=Vector3.ZERO
		var at=e.global_position
		for other in e.world.combat.enemies:
			if !is_instance_valid(other) or other==e or other.dead:continue
			var gap=at-other.global_position
			gap.y=0.
			if gap.length_squared()<2.56:separation+=gap.normalized()*(1.6-gap.length())
	dir=(dir+separation*1.4).normalized()
	# Hold a detour across frames to avoid oscillating against the same corner.
	steer_cd-=dt
	if steer_cd<=0. or bypass.dot(dir)<-.55:
		steer_cd=.10 if expedition_tier>=0 else .14
		var best=-INF
		var chosen=Vector3.ZERO
		var reach=2.35 if vehicle else 1.5
		if expedition_tier>=0:reach+=.38
		for angle in [0.,.74,-.74,1.48,-1.48,2.28,-2.28]:
			var candidate=dir.rotated(Vector3.UP,angle*side)
			var probe=e.global_position+candidate*reach
			var edge=candidate.cross(Vector3.UP)*(.77 if vehicle else .26)
			if !clear_path(probe+edge) or !clear_path(probe-edge):continue
			var score=candidate.dot(dir)+.38*candidate.dot(bypass)
			if score>best:
				chosen=candidate
				best=score
			if angle==0.:break
		bypass=chosen
	dir=bypass
	if e.world.combat.arena_active:
		var edge=e.global_position-e.world.combat.arena.center
		if absf(edge.x)>12.7 and dir.x*edge.x>0.:dir.x=0.
		if absf(edge.z)>12.7 and dir.z*edge.z>0.:dir.z=0.
	e._move(dir,dt,speed)

func _hurt(victim,damage,force,mode:="melee"):
	if victim.dodge_t>.075:return
	if victim.get("exp_guard")!=null:damage*=clampf(float(victim.exp_guard),0.1,2.0)
	damage*=damage_mult
	victim.life.hurt(damage)
	if e.world!=null and e.world.expedition!=null:e.world.expedition.on_player_hurt(victim,damage)
	var dir=locked if locked.length()>0.01 else Vector3.ZERO
	if victim.has_method("hit_feedback"):
		match mode:
			"ram":
				# charge/ram knocks the target down briefly (stays slight, auto-recovers)
				var kd=1.12 if kind=="tyrant" else .92
				victim.hit_feedback(dir,5.2 if kind=="tyrant" else 4.6,kd,0.0)
			"pulse":
				victim.hit_feedback(dir,3.0,0.0,0.0)
			"snipe":
				victim.hit_feedback(dir,1.6,0.0,0.0)
			"blast":
				victim.hit_feedback(dir,2.7,0.0,0.0)
			_:
				# ordinary melee: light shove/small hop, no knockdown
				victim.hit_feedback(dir,2.5 if kind!="tyrant" else 3.4,0.0,0.0)
	else:
		victim.velocity+=dir*force+Vector3.UP*(.6+force*.11)
	e.world.combat.enemy_attacked(e,victim,damage)

func _finish(delay):
	if expedition_tier>=0:delay*=.88-.055*expedition_tier
	e.attack_cd=delay
	side=-side
	_set(RECOVER,minf(.68,delay*.46))

func _resolve(dt):
	timer=maxf(timer-dt,0.)
	if state==RECOVER:
		if timer<=0.:_set(SEEK,0.)
		return
	if state in [PULSE,SNIPE]:
		_special(dt)
		return
	if state==MEND:
		if !is_instance_valid(patient) or patient.dead or patient.frost>0. or e.global_position.distance_to(patient.global_position)>7.5 or !clear_path(patient.global_position):
			interrupt()
			return
		var a=e.global_position+Vector3.UP*.32
		var b=patient.global_position
		if a.distance_to(b)>.05:
			hint.global_position=(a+b)*.5
			hint.look_at(b,Vector3.UP if absf((b-a).normalized().y)<.995 else Vector3.RIGHT)
			var width=.036+.007*sin(timer*24.)
			beam.scale=Vector3(width,width,a.distance_to(b))
		if timer<=0.:
			patient.hp=minf(patient.max_hp,patient.hp+26.)
			patient.delayed_hp=patient.hp/patient.max_hp
			mend_cd=5.
			_finish(1.1)
		return
	if state==DEPLOY:
		if timer<=0.:
			if _unload():cargo.pop_front()
			deploy_cd=4.6 if kind=="crawler" else 2.2
			_finish(.8)
		return
	if state in [IGNITE,BURN]:
		_torch(dt)
		return
	if !_valid(target):
		interrupt()
		return
	e._face(locked,dt)
	var delta=target.global_position+Vector3.UP*.8-e.global_position
	var flat=Vector3(delta.x,0.,delta.z)
	if state==RUSH:
		var hit_wall=!clear_path(e.global_position+locked*(1.36 if vehicle else .88))
		if hit_wall or timer<=0.:
			e.linear_velocity*=.14
			if hit_wall:e.stagger=.9
			_finish(2.05 if kind=="tyrant" else 2.7)
		elif flat.length()<(1.65 if kind=="tyrant" else 1.15) and absf(delta.y)<1.35 and flat.dot(locked)>-.24 and clear_path(e.global_position+delta):
			_hurt(target,12.,9.,"ram")
			e.attack_anim=e.ATTACK_TIME
			e.linear_velocity*=.18
			_finish(2.05 if kind=="tyrant" else 2.7)
		else:e._move(locked,dt,1.45 if kind=="tyrant" else 4.5)
		return
	if timer>0.:return
	match state:
		SWING:
			e.attack_anim=e.ATTACK_TIME
			if flat.length()<=(3.2 if kind=="tyrant" else 2.1) and absf(delta.y)<1.35 and flat.normalized().dot(locked)>.42 and clear_path(e.global_position+delta):
				_hurt(target,10. if kind=="tyrant" else (7. if kind=="ram" else 4.),4.5 if kind=="tyrant" else 4.,"melee")
			_finish(.95 if kind=="tyrant" else 1.22)
		WIND_UP:_set(RUSH,1.04)
		THROW:
			if kind=="tyrant":
				_launch_sticky()
				e.attack_anim=e.ATTACK_TIME
				_finish(2.15)
				return
			var lob=Lob.new()
			e.world.add_child(lob)
			e.world.combat.hazards.append(lob)
			var origin=e.global_position+Vector3.UP*.58
			if kind=="crawler":origin+=locked*.98+Vector3.UP*.16
			lob.damage_scale=damage_mult
			lob.launch(e.world,origin,destination)
			e.attack_anim=e.ATTACK_TIME
			_finish(2.85)

func _sticky_goal(t):
	var lead=t.global_position+Vector3(t.velocity.x,0.0,t.velocity.z)*.32
	var space=get_world_3d().direct_space_state
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(lead+Vector3.UP*1.2,lead-Vector3.UP*6.0,Lob.SOLIDS))
	if !hit.is_empty() and hit.normal.y>.55:return hit.position
	return Vector3(lead.x,e.spawn_pos.y,lead.z)

func _launch_sticky():
	var bomb=preload("res://scripts/StickyBomb.gd").new()
	e.world.add_child(bomb)
	var origin=e.global_position+Vector3.UP*1.45+locked*.55
	bomb.launch(e.world,origin,destination,e)

func _torch(dt):
	var origin=e.global_position+Vector3.UP*.05
	hint.global_position=origin
	hint.look_at(origin+locked)
	var space=get_world_3d().direct_space_state
	var stop=space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+locked*6.,Lob.SOLIDS))
	var reach=origin.distance_to(stop.position) if stop else 6.
	fire_mesh.scale.z=maxf(.01,(reach-.54)/5.46)
	if state==IGNITE:
		if timer<=0.:
			fire_cd=0.
			_set(BURN,1.52)
		return
	fire_cd-=dt
	if fire_cd<=0.:
		fire_cd=.23
		for p in e.world.players.values():
			if !_valid(p):continue
			var delta=p.global_position+Vector3.UP*.84-origin
			if delta.length()>reach or delta.normalized().dot(locked)<.947:continue
			if !clear_path(p.global_position+Vector3.UP*.84):continue
			if p.dodge_t>.075:continue
			p.life.hurt(1.6)
			if p.life.burning<=0.:e.world.combat.enemy_attacked(e,p,1.6)
			p.life.burning=maxf(p.life.burning,1.85)
	if timer<=0.:_finish(2.65)

func _can_launch()->bool:
	if cargo.is_empty():return false
	var limit=e.world.expedition.enemy_limit() if expedition_tier>=0 else 8
	return e.world.combat.alive_enemies()<limit

func _unload():
	var combat=e.world.combat
	if !_can_launch():return false
	var space=get_world_3d().direct_space_state
	var catapult=kind=="crawler"
	var start=e.global_position+Vector3.UP*(1.05 if catapult else .51)
	var right=locked.cross(Vector3.UP)
	var flank=1. if cargo.size()==2 else -1.
	for turn in [flank,-flank]:
		var offset=locked*4.65+right*turn*1.65 if catapult else right*turn*2.25
		var end=e.global_position+offset
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(end+Vector3.UP*1.35,end-Vector3.UP*2.,Lob.SOLIDS))
		if !hit or hit.normal.y<.82 or absf(hit.position.y-e.spawn_pos.y)>.85:continue
		end=hit.position+Vector3.UP*1.02
		var query=PhysicsShapeQueryParameters3D.new()
		query.shape=SphereShape3D.new()
		query.shape.radius=.78
		query.collision_mask=Lob.SOLIDS|64
		query.transform.origin=end
		if !space.intersect_shape(query,1).is_empty():continue
		if combat.arena_active:
			var gap=end-combat.arena.center
			if maxf(absf(gap.x),absf(gap.z))>combat.arena.HALF-1.:continue
		if e.world.players.values().any(func(p):return _valid(p) and p.global_position.distance_to(hit.position)<1.2):continue
		var duration=.91 if catapult else .48
		var velocity=(end-start)/duration+Vector3.UP*4.9*duration
		# Check clearance for the entire pod, including low roofs.
		query.collision_mask=Lob.SOLIDS
		query.shape.radius=.57
		var blocked=false
		for j in 11:
			var t=duration*j/10.
			query.transform.origin=start+velocity*t-Vector3.UP*4.9*t*t
			if !space.intersect_shape(query,1).is_empty():
				blocked=true
				break
		if blocked:continue
		var bot=combat.spawn_enemy_at(hit.position,cargo.front())
		bot.global_position=start
		bot.linear_damp=0.
		bot.linear_velocity=velocity
		bot.flight=duration
		bot.attack_cd=duration+.55
		bot.visual_yaw=atan2(-locked.x,-locked.z)
		bot.tactics.radar.receive(last_seen)
		return true
	return false

func _vision_reach()->float:
	if kind=="tyrant":return 33.
	if kind=="scout":return 26.0
	if kind in ["crawler","carrier"]:return 21.0
	if kind=="ram":return 19.0
	return 17.5

func _sees(p)->bool:
	if e.blind>0.:return false
	if !_valid(p):return false
	var eye=e.global_position+Vector3.UP*(1.12 if vehicle else .84)
	var chest=p.global_position+Vector3.UP*(.72 if p.crouched else .98)
	var delta=chest-eye
	var flat=Vector3(delta.x,0.0,delta.z)
	var d=flat.length()
	var aware=_valid(target) or memory>0.0
	var reach=_vision_reach()*(1.18 if aware else 1.0)
	if expedition_tier>=0:reach*=1.18+.09*expedition_tier
	# Crouching helps evade an unaware observer. A pursuer still needs to
	# lose the player behind cover, not just see them press a key.
	if p.crouched and target!=p:
		reach*=.89 if relentless or kind=="scout" else (.78 if aware else .60)
	if d>reach:return false
	if d>.05:
		var fwd=Vector3.FORWARD.rotated(Vector3.UP,e.visual_yaw)
		var half=PI if relentless and (aware or d<3.) else (PI*.62 if aware else PI*.42)
		if flat.normalized().dot(fwd)<cos(half):return false
	if absf(delta.y)>3.8:return false
	var space=e.get_world_3d().direct_space_state
	if space==null:return true
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,chest,Lob.SOLIDS))
	return hit.is_empty()

func _perceive(dt:float):
	vision_cd-=dt
	if vision_cd>0.0:return
	vision_cd=.11
	if _valid(target):
		if _sees(target):
			target.exposure=1.
			last_seen=target.global_position
			memory=4.5
			return
		# Lost line of sight: remember the last spot and fall back to a radar search.
		target=null
		memory=maxf(memory,3.2)
		if state in [SWING,WIND_UP,RUSH,THROW,SNIPE,PULSE]:interrupt()
	var best_p=null
	var best_d=INF
	for pl in e.world.players.values():
		if !_sees(pl):
			if is_instance_valid(pl) and suspicion.has(pl.peer):
				var left=float(suspicion[pl.peer])-.23
				if left<=0.:suspicion.erase(pl.peer)
				else:suspicion[pl.peer]=left
			continue
		var dd=pl.global_position.distance_squared_to(e.global_position)
		if pl.crouched and dd>3.5*3.5:
			var gain=.15 if dd>64. else .23
			if memory>0. or relentless or kind=="scout":gain*=1.8
			var level=minf(1.,suspicion.get(pl.peer,0.)+gain)
			suspicion[pl.peer]=level
			pl.exposure=maxf(pl.exposure,level)
			if level<1.:continue
		suspicion.erase(pl.peer)
		if expedition_tier>=0:dd+=pressure(pl)*65.
		if dd<best_d:
			best_d=dd;best_p=pl
	if best_p!=null:
		radar.contact(best_p)

func _tyrant_radar_off():
	if radar.moving:radar.stop_wave()
	radar.visible=false
	radar.reporting=0.
	radar.received=0.
	radar.signal_ring.hide()
	var st="追踪"
	if _valid(target):
		st="追击"
		if state==WIND_UP:st="蓄力"
		elif state==RUSH:st="冲锋"
		elif state==SWING:st="挥爪"
		elif state==THROW:st="黏弹"
	label.text=title+" · 无敌 · "+st
	label.modulate=Color("ff6954")

func step(dt):
	mend_cd=maxf(mend_cd-dt,0.)
	deploy_cd=maxf(deploy_cd-dt,0.)
	sticky_cd=maxf(sticky_cd-dt,0.)
	if e!=null and e.tyrant_down_t>0.0:
		# knocked down by accumulated damage: no movement, no attacks, no scan
		if state!=SEEK:interrupt()
		state=SEEK
		timer=0.0
		e.attack_anim=0.0
		e.linear_velocity.x=move_toward(e.linear_velocity.x,0.0,dt*14.0)
		e.linear_velocity.z=move_toward(e.linear_velocity.z,0.0,dt*14.0)
		e.attack_cd=maxf(e.attack_cd,.45)
		_tyrant_radar_off()
		if hint!=null:hint.visible=false
		if label!=null:
			label.text=title+" · 失衡倒地 %.1fs"%maxf(e.tyrant_down_t,0.0)
			label.modulate=Color("ffd27a")
		return
	if !_valid(target):target=null
	_perceive(dt)
	if state!=SEEK:
		if kind=="scout":radar.observe(dt)
		_resolve(dt)
		return
	radar.observe(dt)
	var status=radar.status()
	label.text=title+(" · "+status if status!="" else "")
	label.modulate=Color("ff6954") if status!="" else Color(TYPES[kind][4])
	sense-=dt
	if sense<=0.:
		sense=.15
		if kind=="repair":patient=_ally()
	var seen=_valid(target)
	var patrol_here=patrol_points.size()>0
	var patrol_goal=patrol_points[patrol_idx%patrol_points.size()] if patrol_here else e.spawn_pos
	var goal=target.global_position if seen else (last_seen if memory>0. else patrol_goal)
	var delta=goal-e.global_position
	delta.y=0.
	var d=delta.length()
	var dir=delta.normalized()
	if !seen and memory<=0. and !patrol_here and d<1.:
		if !tracking:
			tracking=true
			patrol_base=e.visual_yaw
		if !radar.moving:
			search_angle+=dt*.86
			e.visual_yaw=patrol_base+sin(search_angle)*1.12
		return
	if !seen and memory<=0. and patrol_here and d<1.35:
		if !tracking:
			tracking=true
			patrol_base=e.visual_yaw
		patrol_wait-=dt
		if patrol_wait<=0.:
			patrol_idx=(patrol_idx+1)%patrol_points.size()
			patrol_wait=1.3+float(patrol_idx%3)*.45
			tracking=false
			return
		if !radar.moving:
			search_angle+=dt*.72
			e.visual_yaw=patrol_base+sin(search_angle)*1.12
		return
	tracking=false
	e._face(dir,dt)
	if radar.reporting>0.:return
	if !seen:
		if d>1.:
			var speed_scale=.8 if memory>0. else (.42 if patrol_here else .45)
			if expedition_tier>=0:speed_scale=.97 if memory>0. else .58
			_steer(dir,dt,speed_scale)
		elif !radar.moving:e.visual_yaw+=dt*1.1*side
		return
	var tangent=dir.cross(Vector3.UP)*side
	var can_launch=vehicle and d<15. and _can_launch()
	if can_launch and deploy_cd<=0. and e.attack_cd<=0.:
		locked=dir if d>.1 else Vector3.FORWARD
		_set(DEPLOY,1.22 if kind=="crawler" else .92)
		return
	if kind=="carrier" and can_launch and d<12.:
		# Keep a clear unloading lane before accelerating into a ram.
		if d<4.:_steer(-dir,dt,.64)
		return
	if kind=="scout" and d>1.72:
		var drift=tangent*.6+dir*clampf((d-8.)*.6,-1.,1.)
		_steer(drift,dt,.85)
		return
	if kind=="repair" and d>3. and is_instance_valid(patient) and !patient.dead:
		var move=patient.global_position-e.global_position
		move.y=0.
		if move.length()>6.4:_steer(move.normalized(),dt,1.)
		elif e.attack_cd<=0. and mend_cd<=0.:
			e._face(move.normalized(),dt)
			_set(MEND,1.3)
		return
	if kind=="tyrant" and e.attack_cd<=0.0:
		locked=dir if d>.01 else Vector3.FORWARD
		if d<=3.15:
			# point-blank claws: always retaliates immediately when in reach
			_set(SWING,.32)
			return
		if sticky_cd<=0.0 and d>=4.2 and d<=34.0 and clear_path(goal+Vector3.UP*.85):
			destination=_sticky_goal(target)
			_set(THROW,.66)
			sticky_cd=3.4
			hint.global_position=destination+Vector3.UP*.04
			hint.look_at(hint.global_position+Vector3(0,0,-1.0))
			return
	if e.attack_cd<=0. and clear_path(goal+Vector3.UP*.85) and pressure(target)<(3 if expedition_tier==2 else 2):
		if kind=="prism" and d>3.:
			_set(SNIPE,1.56)
			_special(0.)
			return
		if kind=="chime" and d<4.:
			var foot=e.global_position
			var floor_hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot,foot+Vector3.DOWN*3.,Lob.SOLIDS))
			if floor_hit:
				destination=floor_hit.position+Vector3.UP*.055
				hint.global_position=destination
				_set(PULSE,1.28)
				_special(0.)
				return
		locked=dir if d>.01 else Vector3.FORWARD
		if kind=="burner" and d<5.75:
			_set(IGNITE,.85)
			_torch(0.)
			return
		if d<1.72:
			_set(SWING,.38 if kind=="runner" else .55)
			return
		if kind in ["ram","tyrant","carrier"] and d>=3. and d<9.:
			_set(WIND_UP,.88)
			var ground=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(e.global_position,e.global_position+Vector3.DOWN*2.,Lob.SOLIDS))
			hint.global_position=ground.get("position",e.global_position-Vector3.UP)+Vector3.UP*.034
			hint.look_at(hint.global_position+locked)
			return
		if kind in ["lobber","crawler"] and d>=3. and d<18.:
			destination=goal+Vector3(target.velocity.x,0,target.velocity.z).limit_length(4.)*.32
			var ray=PhysicsRayQueryParameters3D.create(destination+Vector3.UP,destination-Vector3.UP*4.,Lob.SOLIDS)
			var ground=get_world_3d().direct_space_state.intersect_ray(ray)
			if ground:
				destination=ground.position
				_set(THROW,.67)
				hint.global_position=destination+Vector3.UP*.035
				return
	var drive=dir
	if kind=="prism":
		drive=tangent*.65+dir*clampf((d-11.)*.55,-1.,1.)
	elif kind in ["lobber","crawler"]:
		if d<6.5:drive=-dir+tangent*.35
		elif d<11.:drive=Vector3.ZERO if vehicle else tangent
	elif kind=="burner" and d<4.:drive=tangent
	elif kind=="runner" and d>2.6:
		drive=dir+tangent*.68
		if expedition_tier>=0:
			# Intercept a sprint, split on opposite flanks, then commit in close.
			var lead=Vector3(target.velocity.x,0,target.velocity.z).limit_length(6.)*minf(.48,d*.065)
			drive=(delta+lead).normalized()+tangent*clampf((d-3.)*.065,.04,.44)
	elif d<1.55:drive=tangent*.5
	_steer(drive,dt,1.)

# Reserve only committed attack windows. A heal or a scout report costs no slot.
func pressure(p):
	var count=0
	for bot in e.world.combat.enemies:
		if !is_instance_valid(bot) or bot==e or bot.dead:continue
		var t=bot.tactics
		if t.target==p and t.state in [SWING,THROW,WIND_UP,RUSH,BURN,IGNITE,SNIPE,PULSE]:count+=1
	return count

func _special(dt):
	if state==PULSE:
		dial.scale=Vector3.ONE*maxf(.02,1.-timer/total)
		if timer>0.:return
		var origin=destination+Vector3.UP*.16
		FX.pulse(e.world,origin,SHOCK_RADIUS,"ffaddf")
		for p in e.world.players.values():
			if !_valid(p):continue
			var delta=p.global_position-destination
			if absf(delta.y)>.55:continue
			delta.y=0.
			if delta.length()>SHOCK_RADIUS or !FX.visible_from(e.world,origin,p.global_position+Vector3.UP*.45):continue
			locked=delta.normalized()
			_hurt(p,10.,8.,"pulse")
		e.attack_anim=e.ATTACK_TIME
		_finish(3.1)
		return
	if !_valid(target):
		interrupt()
		return
	var start=e.global_position+Vector3.UP*.44
	if timer>.58:
		var aim=target.global_position+Vector3.UP*(.68 if target.crouched else .94)
		if !FX.visible_from(e.world,start,aim):
			interrupt()
			return
		locked=start.direction_to(aim)
	else:label.text=title+" · 锁定"
	e._face(Vector3(locked.x,0.,locked.z).normalized(),dt)
	var stop=start+locked*23.
	var wall=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,stop,Lob.SOLIDS))
	if wall:stop=wall.position
	hint.global_position=(start+stop)*.5
	if start.distance_to(stop)>.01:hint.look_at(stop,Vector3.RIGHT if absf(locked.y)>.99 else Vector3.UP)
	var r=.018 if timer>.58 else .038
	beam.scale=Vector3(r,r,maxf(.01,start.distance_to(stop)))
	beam.material_override.albedo_color=Color("62e9ff" if timer>.58 else "ff6246")
	if timer>0.:return
	# Fire on the displayed line, even if the original target has since dodged.
	var closest=start.distance_to(stop)
	var victim=null
	for p in e.world.players.values():
		if !_valid(p):continue
		var off=p.global_position+Vector3.UP*(.66 if p.crouched else .93)-start
		var along=off.dot(locked)
		if along<0. or along>=closest:continue
		var miss=off-locked*along
		if Vector2(miss.x,miss.z).length()>.4 or absf(miss.y)>(.53 if p.crouched else .8):continue
		closest=along
		victim=p
	if victim:_hurt(victim,14.,3.,"snipe")
	var impact=start+locked*closest
	FX.line(e.world,start,impact,"92fcff",.052,0.)
	e.world.combat.impact_fx(impact,20.,false)
	e.attack_anim=e.ATTACK_TIME
	_finish(2.55)
