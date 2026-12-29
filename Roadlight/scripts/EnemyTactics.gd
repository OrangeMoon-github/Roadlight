extends Node3D
const G=preload("res://scripts/Geo.gd")
const Lob=preload("res://scripts/ScrapLob.gd")
const TYPES={
	"runner":["绕锋",78.,14.,3.85,"f08347"],
	"ram":["撞钟",145.,30.,2.1,"dd5942"],
	"lobber":["抛罐手",90.,18.,2.48,"e8ae42"],
	"repair":["补锅匠",72.,15.,2.85,"55dfbb"]
}
enum {SEEK, SWING, WIND_UP, RUSH, THROW, MEND, RECOVER}
const TELLS=["","挥击","冲撞","冲撞","抛罐","抢修",""]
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

func setup(body,id,flank):
	e=body
	kind=id if TYPES.has(id) else "runner"
	var spec=TYPES[kind]
	title=spec[0]
	e.hp=spec[1]
	e.max_hp=e.hp
	e.mass=spec[2]
	e.move_speed_max=spec[3]
	e.upright_stiffness*=e.mass/18.
	e.upright_damp*=e.mass/18.
	side=flank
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
		"ram":
			for s in [-1,1]:
				G.box(hint,Vector3(.57*s,0,-4.6),Vector3(.045,.015,9.2),"ff6335")
				for i in 5:
					var arrow=G.box(hint,Vector3(.18*s,0,-1.4-i*1.65),Vector3(.06,.02,.56),"ffba59")
					arrow.rotation.y=.72*s
		"lobber":
			Lob.ring(hint,Lob.RADIUS,"ffbf5a")
		"repair":
			beam=G.box(hint,Vector3.ZERO,Vector3.ONE,"62ffe1")
			var material=G.paint("62ffe1").duplicate()
			material.emission_enabled=true
			material.emission=Color("56f3b4")
			material.emission_energy_multiplier=2.
			beam.material_override=material
	_set(SEEK,0.)

func _set(next,duration):
	state=next
	timer=duration
	total=duration
	hint.visible=state in [WIND_UP,THROW,MEND]
	label.text=title if TELLS[state]=="" else title+" · "+TELLS[state]
	label.modulate=Color(TYPES[kind][4]) if TELLS[state]=="" or state==MEND else Color("ffc799")

func interrupt():
	if state in [RUSH,WIND_UP,THROW,MEND,SWING]:
		e.attack_cd=maxf(e.attack_cd,.65)
		if state==MEND:mend_cd=2.
	_set(SEEK,0.)
	patient=null
	e.attack_anim=0.

func _valid(p):
	return is_instance_valid(p) and !p.inside and !p.sleeping and p.life.hp>0.

func clear_path(point:Vector3):
	var query=PhysicsRayQueryParameters3D.create(e.global_position+Vector3.UP*.16,point,Lob.SOLIDS)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _scan():
	var best=26.
	var chosen=null
	for pl in e.world.players.values():
		if !_valid(pl):continue
		var d=e.global_position.distance_to(pl.global_position)
		if d<best and clear_path(pl.global_position+Vector3.UP*.85):
			best=d
			chosen=pl
	target=chosen
	if target:
		memory=2.25
		last_seen=target.global_position

func _ally():
	var pick=null
	var need=.16
	for other in e.world.combat.enemies:
		if !is_instance_valid(other) or other==e or other.dead or other.frost>0.:continue
		var lost=1.-other.hp/other.max_hp
		if lost>need and other.global_position.distance_to(e.global_position)<11. and clear_path(other.global_position):
			need=lost
			pick=other
	return pick

func _steer(dir:Vector3,dt,speed):
	var avoid=Vector3.ZERO
	for other in e.world.combat.enemies:
		if !is_instance_valid(other) or other==e or other.dead:continue
		var gap=e.global_position-other.global_position
		gap.y=0.
		if gap.length_squared()<2.56:avoid+=gap.normalized()*(1.6-gap.length())
	dir=(dir+avoid*1.4).normalized()
	if !clear_path(e.global_position+dir*1.28):
		var across=dir.cross(Vector3.UP)*side
		dir=across if clear_path(e.global_position+across) else -across
	if e.world.combat.arena_active:
		var edge=e.global_position-e.world.combat.arena.center
		if absf(edge.x)>12.7 and dir.x*edge.x>0.:dir.x=0.
		if absf(edge.z)>12.7 and dir.z*edge.z>0.:dir.z=0.
	e._move(dir,dt,speed)

func _hurt(victim,damage,force):
	victim.life.hurt(damage)
	victim.velocity+=locked*force+Vector3.UP*(.6+force*.11)
	e.world.combat.enemy_attacked(e,victim,damage)

func _finish(delay):
	e.attack_cd=delay
	side=-side
	_set(RECOVER,minf(.68,delay*.46))

func _resolve(dt):
	timer=maxf(timer-dt,0.)
	if state==RECOVER:
		if timer<=0.:_set(SEEK,0.)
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
	if !_valid(target):
		interrupt()
		return
	e._face(locked,dt)
	var delta=target.global_position+Vector3.UP*.8-e.global_position
	var flat=Vector3(delta.x,0.,delta.z)
	if state==RUSH:
		var hit_wall=!clear_path(e.global_position+locked*.88)
		if hit_wall or timer<=0.:
			e.linear_velocity*=.14
			if hit_wall:e.stagger=.9
			_finish(2.7)
		elif flat.length()<1.15 and absf(delta.y)<1.18 and flat.dot(locked)>-.24 and clear_path(e.global_position+delta):
			_hurt(target,12.,9.)
			e.attack_anim=e.ATTACK_TIME
			e.linear_velocity*=.18
			_finish(2.7)
		else:e._move(locked,dt,4.5)
		return
	if timer>0.:return
	match state:
		SWING:
			e.attack_anim=e.ATTACK_TIME
			if flat.length()<=2.1 and absf(delta.y)<1.16 and flat.normalized().dot(locked)>.5 and clear_path(e.global_position+delta):
				_hurt(target,7. if kind=="ram" else 4.,4.)
			_finish(1.22)
		WIND_UP:_set(RUSH,1.04)
		THROW:
			var lob=Lob.new()
			e.world.add_child(lob)
			e.world.combat.hazards.append(lob)
			lob.launch(e.world,e.global_position+Vector3.UP*.58,destination)
			e.attack_anim=e.ATTACK_TIME
			_finish(2.85)

func step(dt):
	if !_valid(target):target=null
	mend_cd=maxf(mend_cd-dt,0.)
	if state!=SEEK:
		_resolve(dt)
		return
	sense-=dt
	memory-=dt
	if sense<=0.:
		sense=.15
		_scan()
		if kind=="repair":patient=_ally()
	var seen=_valid(target)
	var goal=target.global_position if seen else (last_seen if memory>0. else e.spawn_pos)
	var delta=goal-e.global_position
	delta.y=0.
	var d=delta.length()
	var dir=delta.normalized()
	e._face(dir,dt)
	if !seen:
		if d>1.:_steer(dir,dt,.8 if memory>0. else .45)
		return
	var tangent=dir.cross(Vector3.UP)*side
	if kind=="repair" and d>3. and is_instance_valid(patient) and !patient.dead:
		var move=patient.global_position-e.global_position
		move.y=0.
		if move.length()>6.4:_steer(move.normalized(),dt,1.)
		elif e.attack_cd<=0. and mend_cd<=0.:
			e._face(move.normalized(),dt)
			_set(MEND,1.3)
		return
	if e.attack_cd<=0. and clear_path(goal+Vector3.UP*.85):
		locked=dir if d>.01 else Vector3.FORWARD
		if d<1.72:
			_set(SWING,.38 if kind=="runner" else .55)
			return
		if kind=="ram" and d>=3. and d<9.:
			_set(WIND_UP,.88)
			var ground=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(e.global_position,e.global_position+Vector3.DOWN*2.,Lob.SOLIDS))
			hint.global_position=ground.get("position",e.global_position-Vector3.UP)+Vector3.UP*.034
			hint.look_at(hint.global_position+locked)
			return
		if kind=="lobber" and d>=3. and d<18.:
			destination=goal+Vector3(target.velocity.x,0,target.velocity.z).limit_length(4.)*.32
			var ray=PhysicsRayQueryParameters3D.create(destination+Vector3.UP,destination-Vector3.UP*4.,Lob.SOLIDS)
			var ground=get_world_3d().direct_space_state.intersect_ray(ray)
			if ground:
				destination=ground.position
				_set(THROW,.67)
				hint.global_position=destination+Vector3.UP*.035
				return
	var drive=dir
	if kind=="lobber":
		if d<6.5:drive=-dir+tangent*.35
		elif d<11.:drive=tangent
	elif kind=="runner" and d>2.6:
		drive=dir+tangent*.68
	elif d<1.55:drive=tangent*.5
	_steer(drive,dt,1.)
