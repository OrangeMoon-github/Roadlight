extends Node
## Physics-driven potato launcher and workbench loadout.
## Default build: China-Lake-inspired single-shot launcher, transparent plastic barrel, short lobbed arc.
const G=preload("res://scripts/Geo.gd")
const EnemyBody=preload("res://scripts/EnemyBody.gd")
const PotatoProjectile=preload("res://scripts/PotatoProjectile.gd")
const CombatArena=preload("res://scripts/CombatArena.gd")
const Parts=preload("res://scripts/WeaponParts.gd")
const WeaponModel=preload("res://scripts/WeaponModel.gd")
const MAX_ENEMIES=4
const PUMP_TIME=0.34
var config_path="user://weapon_config.cfg"
var w
var cannon:Node3D
var cannon_base_pos=Vector3(.264,-.204,-.555)
var cannon_base_rot=Vector3(.042,.183,.134)
const CANNON_SCALE=0.86
const ADS_SIGHT_Y=0.200
var ads_pos=Vector3(0.0,-0.173,-0.39)
var ads_rot=Vector3.ZERO
var aiming=false
var aim_test=false
var ads_blend=0.0
var cannon_active=false
var exp_manual_stow=false
var cooldown=0.0
var handling=preload("res://scripts/Handling.gd").new()
var recoil=0.0
var flash_t=0.0
var bob_t=0.0
var muzzle_light:OmniLight3D
var muzzle_flash:Node3D
var jets
var muzzle_z=-.64
var pump_node:Node3D
var pump_base_z=0.0
var enemies:Array=[]
var hazards=[]
var debris=[]
var fields={}
const FX=preload("res://scripts/FieldEffects.gd")
const ROSTER=["runner","ram","lobber","repair"]
const CONVOY=["carrier","crawler","scout","burner"]
const SPECIALISTS=["prism","chime"]
const LINE=ROSTER+CONVOY
const ALL_TYPES=LINE+SPECIALISTS
const MODES=["混编","单挑","波次","警戒车队"]
const DRILL_ORDER=[0,3,1,2]
const WAVES=[["runner","runner"],["ram","lobber","runner"],ROSTER]
var relay=preload("res://scripts/RelayRun.gd").new()
var arena_mode=0
var arena_started=false
var round_id=0
var round_wait=false
var projectiles:Array=[]
var rng=RandomNumberGenerator.new()
var arena
var arena_active=false
var arena_return={}
var arena_respawn_timer=0.0
# modular build & ammo
var parts=Parts.DEFAULTS.duplicate()
var rig={}
var hands
var weapon_id=30
var ink=preload("res://scripts/InkSystem.gd").new()
const PaintRig=preload("res://scripts/PaintRig.gd")
func start_loadout():
	var p=local_player()
	if !p:return
	for k in p.life.favorites:
		if p.life.launcher_ready(k):
			switch_to(k,true)
			set_cannon(true)
			return

func switch_to(id,force=false):
	var p=local_player()
	if !p or !p.life.launcher_ready(id) or (id==weapon_id and !force):return
	ink.mags[weapon_id]=ammo_in_mag
	weapon_id=id
	_on_parts_changed()
	ammo_in_mag=clampi(ink.mags.get(id,_stats.capacity),0,_stats.capacity)
	draw_progress=0.
	ink.chain=0
	if !ammo_in_mag and cannon_active:start_reload()

var shot_serial=0
var swing_serial=0

# Cosmetic payload only. Combat authority never reads these bits.
func presentation(p):
	var barrel=Parts.PARTS.barrel.find(Parts.part("barrel",parts.barrel))
	return int(cannon_active and !p.hauling)|(maxi(0,barrel)<<1)|(int(reloading)<<4)|(shot_serial<<5)|(swing_serial<<13)|(maxi(0,weapon_id-36)<<17)

var recoil_speed=0.
var bloom=0.
var queue_time=0.
var charging=false
var compression=0.
var draw_progress=1.
var drum_phase=0.
var drum_goal=0.
var was_down=false
var _stats={}
var ammo_in_mag=1
var reloading=false
var reload_t=0.0
var pump_t=0.0

func setup(main_node):
	w=main_node
	rng.randomize()
	_load_config()
	_stats=Parts.assemble(parts)
	ammo_in_mag=int(_stats.capacity)
	_build_cannon()
	_sync_reticle_radius()
	arena=CombatArena.new()
	w.add_child(arena)
	arena.build(w)
	relay.setup(self)

# ---------------------------------------------------------------------------
# Modular parts config / data
# ---------------------------------------------------------------------------
func _load_config():
	var cf=ConfigFile.new()
	if cf.load(config_path)!=OK:return
	for slot in Parts.SLOTS:
		var id=str(cf.get_value("weapon",slot,Parts.DEFAULTS[slot]))
		if id in Parts.ids(slot):parts[slot]=id

func fit_parts(raw:Dictionary)->bool:
	if !w.paused or !w.ui.weapon_panel.visible or !w.bench_access(local_player(),w.bench_id):return false
	var next=Parts.normalize(raw)
	if !arena_active:
		var cf=ConfigFile.new()
		for slot in Parts.SLOTS:cf.set_value("weapon",slot,next[slot])
		if cf.save(config_path)!=OK:return false
	parts=next
	_on_parts_changed()
	return true

func stats()->Dictionary:
	return _stats

func _on_parts_changed():
	resume_reload=false
	bash_age=1.
	cancel_charge()
	aiming=false
	ads_blend=0.
	flash_t=0.
	was_down=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_stats=Parts.assemble(parts)
	if weapon_id>=37:
		ink.active_mod=local_player().life.valves[weapon_id-37]
		PaintRig.configure(_stats,weapon_id,ink.active_mod)
	ammo_in_mag=int(_stats.capacity)
	reloading=false
	reload_t=0.0
	cooldown=0.0
	pump_t=0.0
	_build_cannon()
	_sync_reticle_radius()
	_sync_aim_ui(false)
	if w!=null and w.ui!=null and w.ui.has_method("set_cannon_mode"):w.ui.set_cannon_mode(cannon_active)

func _mode_text()->String:
	return _stats.mode

func hud_status()->String:
	if weapon_id>=37:return ink.status(self)
	var st=_stats
	var field=fields.get(parts.barrel)
	if is_instance_valid(field) and !field.is_queued_for_deletion() and !reloading and !charging:
		var status=("电网" if field.wired else "再射地面连线") if field.type=="arc" else "涡流拦截"
		return "%s  ·  %d/%d  ·  %s %.1f s"%[st.barrel_name,ammo_in_mag,st.capacity,status,field.duration-field.age]
	if charging:return "风箱蓄压   %d%%   ·   松开发射   /   %s"%[roundi(compression*100.),st.head.name]
	if reloading:return "%s  ·  装填中 %.1fs  ·  %s"%[st.barrel_name,maxf(reload_t,0.0),_mode_text()]
	var stt=st.payload.name+(" · "+st.head.name if parts.head!="open" else "") if (cooldown<=0.0 and ammo_in_mag>0) else "冷却"
	return "%s  ·  %d/%d  ·  %s  ·  %s"%[st.barrel_name,ammo_in_mag,int(st.capacity),_mode_text(),stt]

func hud_controls(arena_mode:=false)->String:
	if weapon_id>=37:return "R 换弹   L 色剂   V 枪托   J 整备   按住 E 牵引"
	var s="按住左键蓄压 · 松开发射" if _stats.charge else "左键 开火"
	s+="  右键 竖切" if parts.head=="fries" else "  右键 机瞄"
	s+="  V 枪托  R 换弹"
	if !relay.active():s+="  X 收起"
	if arena_mode:s+="  Esc 试装  P 返回"
	return s

# ---------------------------------------------------------------------------
# Model construction (delegated to WeaponModel: glass barrels, metal trims, iron sights)
# ---------------------------------------------------------------------------
func _build_cannon():
	if cannon!=null and is_instance_valid(cannon):cannon.queue_free()
	cannon=G.group(w.camera,cannon_base_pos)
	cannon.rotation=cannon_base_rot
	cannon.scale=Vector3(CANNON_SCALE,CANNON_SCALE,CANNON_SCALE)
	cannon.visible=cannon_active
	pump_node=null
	pump_base_z=0.0
	muzzle_z=-.675
	rig=PaintRig.build(cannon,weapon_id,ink.active_mod,ink.ammo) if weapon_id>=37 else WeaponModel.build(cannon,parts.barrel,parts.body,parts.mag,parts)
	hands=preload("res://scripts/Courier.gd").new()
	hands.accent="da6736" if w.multiplayer.get_unique_id()==1 else "278d91"
	hands.make_hands(cannon,Parts.DEFAULTS if weapon_id>=37 else parts,rig.mag if rig.has("pod") else null)
	handling.bind(rig,weapon_id,parts.mag)
	var info=rig
	drum_phase=0.
	drum_goal=0.
	bloom=0.
	recoil=0.
	recoil_speed=0.
	queue_time=0.
	muzzle_z=float(info.get("muzzle_z",-.675))
	pump_node=info.get("pump_node",null)
	pump_base_z=float(info.get("pump_base_z",0.0))
	var sy=float(info.get("sight_y",ADS_SIGHT_Y))
	ads_pos=Vector3(0.0,-sy*CANNON_SCALE,-0.39)
	# muzzle flash + light
	var muzzle_y=info.get("muzzle_y",.028)
	muzzle_flash=null
	jets=null
	if weapon_id>=37:
		jets=preload("res://scripts/MarkerBurst.gd").new()
		cannon.add_child(jets)
	else:
		muzzle_flash=G.group(cannon,Vector3(0,muzzle_y,muzzle_z))
		var fm=StandardMaterial3D.new()
		fm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color=Color("aefbff" if parts.barrel=="arc" else "ffd27a")
		fm.emission_enabled=true
		fm.emission=Color("4fd5ff" if parts.barrel=="arc" else "ffb55a")
		fm.emission_energy_multiplier=3.0
		fm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		fm.albedo_color.a=.65
		var form=preload("res://scripts/FormMesh.gd")
		var core=form.lathe(muzzle_flash,[[-.01,.022],[.03,.045],[.083,.023],[.185,.001]],fm,2,14)
		core.rotation.x=-PI*.5
		core.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 7:
			var ray=G.group(muzzle_flash)
			ray.rotation.z=TAU*i/7.
			var spark=form.foil(ray,[[.012,0.,-.012,.002,.002],[.047,0.,-.06,.013,.027],[.13+.022*(i%3),0.,-.16-.042*(i%4),.001,.001]],fm,2)
			spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		muzzle_flash.visible=false
	muzzle_light=OmniLight3D.new()
	muzzle_light.light_color=Color("4fd5ff" if parts.barrel=="arc" else "ffb55a")
	muzzle_light.light_energy=0.0
	muzzle_light.omni_range=4.5
	muzzle_light.position=Vector3(0,muzzle_y,muzzle_z-.08)
	cannon.add_child(muzzle_light)
	# subtle viewmodel-only fill light (light cull mask 2 = weapon layer only; never lights the world)
	var fill=OmniLight3D.new()
	fill.position=Vector3(.16,.28,.52)
	fill.light_color=Color("ffe4c2")
	fill.light_energy=.85
	fill.omni_range=2.2
	fill.omni_attenuation=1.4
	fill.light_cull_mask=2
	fill.shadow_enabled=false
	cannon.add_child(fill)
	if weapon_id>=37:
		ink.recolor(self)
		for piece in cannon.find_children("*","MeshInstance3D",true,false):
			piece.layers=2
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if pump_node!=null:pump_node.position.z=pump_base_z

func _sync_reticle_radius():
	if w==null or w.ui==null or !w.ui.has_method("set_hip_reticle_radius"):return
	var r:float=clampf(23.0+float(_stats.get("spread",.012))*240.0,24.0,38.0)
	w.ui.set_hip_reticle_radius(r)

func local_player():
	if w==null:return null
	return w.players.get(w.multiplayer.get_unique_id())

func ready() -> bool:
	return bash_age>=BASH_RECOVER and cooldown<=0.0 and !reloading and ammo_in_mag>0

func set_cannon(on:bool):
	if on:
		exp_manual_stow=false
		if w==null or !w.active or w.paused or (w.editor and w.editor.active) or (w.world_map and w.world_map.opened) or w.tablet.opened:
			return
		var p=local_player()
		if p!=null and !p.life.launcher_ready(weapon_id) and p.life.launcher_ready():
			start_loadout()
			return
		if p==null or p.hauling or !p.life.launcher_ready(weapon_id) or p.held>=0 or p.cook or p.driving() or p.sleeping or p.climb!=0.0:
			return
		p.field_active=false
		p.hammer=false
		p.gear=-1
		p.plan=-1
		p.wire_tool=false
		p.cook=[]
		was_down=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if on and !cannon_active:
		handling.stow=1.
		draw_progress=0.
		last_look=w.look
		sway=Vector2.ZERO
		sprint_blend=0.
	if !on:
		cancel_charge()
		if jets:jets.reset()
	cannon_active=on
	if on and arena_active:arena_started=true
	if cannon!=null:cannon.visible=on
	if on and ammo_in_mag==0:start_reload()
	if on==false:
		reloading=false
		reload_t=0.
		handling.reset()
		resume_reload=false
		recoil_speed=0.
		queue_time=0.
		recoil=0.0
		flash_t=0.0
		aiming=false
		aim_test=false
		ads_blend=0.0
		_sync_aim_ui(false)
		if muzzle_light!=null:muzzle_light.light_energy=0.0
		if muzzle_flash!=null:muzzle_flash.visible=false
	if w!=null and w.ui!=null and w.ui.has_method("set_cannon_mode"):w.ui.set_cannon_mode(on)

func on_play():
	weapon_id=30
	ink.reset()
	relay.stop()
	clear_world()
	if arena!=null and arena.has_method("exit_space"):arena.exit_space()
	arena_active=false
	arena_return={}
	arena_respawn_timer=0.0
	cannon_active=false
	cooldown=0.0
	recoil=0.0
	flash_t=0.0
	reloading=false
	reload_t=0.0
	pump_t=0.0
	ammo_in_mag=int(_stats.get("capacity",1))
	aiming=false
	aim_test=false
	ads_blend=0.0
	_sync_aim_ui(false)
	if w!=null and w.fps_view!=null:w.fps_view.ads_blend=0.0
	if cannon!=null:cannon.visible=false
	if w!=null and w.ui!=null:
		if w.ui.has_method("set_cannon_mode"):w.ui.set_cannon_mode(false)
		if w.ui.has_method("set_arena_mode"):w.ui.set_arena_mode(false)

func place_field(kind,at,power=1.):
	var previous=fields.get(kind)
	if is_instance_valid(previous) and !previous.is_queued_for_deletion():
		if kind=="arc" and previous.connect_pin(at):return
		previous.queue_free()
	var field=preload("res://scripts/SignalField.gd").new()
	field.place(self,kind,at,power)
	fields[kind]=field

func clear_world(keep_fragments=false):
	ink.clear()
	bash_clock.clear()
	bash_age=1.
	resume_reload=false
	for field in fields.values():
		if is_instance_valid(field):field.queue_free()
	fields.clear()
	if !keep_fragments:
		for part in debris:
			if is_instance_valid(part):part.queue_free()
		debris.clear()
	for hazard in hazards:
		if is_instance_valid(hazard):hazard.queue_free()
	hazards.clear()
	for pr in projectiles:
		if is_instance_valid(pr):pr.queue_free()
	projectiles.clear()
	for e in enemies:
		if is_instance_valid(e):e.queue_free()
	enemies.clear()

func reset():
	relay.stop()
	if arena_active and arena_return.has("parts"):
		parts=arena_return.parts
		_on_parts_changed()
	clear_world()
	set_cannon(false)
	if arena!=null and arena.has_method("exit_space"):arena.exit_space()
	arena_active=false
	arena_return={}
	arena_respawn_timer=0.0
	if cannon!=null:cannon.visible=false
	cooldown=0.0
	recoil=0.0
	flash_t=0.0
	reloading=false
	reload_t=0.0
	pump_t=0.0
	ammo_in_mag=int(_stats.get("capacity",1))
	aiming=false
	aim_test=false
	ads_blend=0.0
	_sync_aim_ui(false)
	if w!=null and w.fps_view!=null:w.fps_view.ads_blend=0.0
	if muzzle_light!=null:muzzle_light.light_energy=0.0
	if muzzle_flash!=null:muzzle_flash.visible=false
	if w!=null and w.ui!=null and w.ui.has_method("set_arena_mode"):w.ui.set_arena_mode(false)

func cancel_charge():
	charging=false
	compression=0.

# Start the pose immediately. Only the host resolves contact, once on the
# crossing frame, from that player's eye and collision world.
const BASH_HIT=.117
const BASH_RECOVER=.34
const BASH_INTERVAL=.63
var bash_age=1.
var bash_impact=0.
var bash_clock={}
var sway=Vector2.ZERO
var last_look=Vector2.ZERO
var sprint_blend=0.
var obstruction=0.
var landing=0.
var prior_vertical=0.

func _can_strike(p):
	if !is_instance_valid(p) or !p.life.launcher_ready() or p.downed or p.sleeping or p.driving():return false
	if p.knockdown_t>0. or p.climb!=0. or p.dodge_t>0. or p.held>=0 or p.cook or p.hammer or p.wire_tool or p.gear>=0:return false
	if w.expedition and w.expedition.active_run():
		if w.expedition.phase!=w.expedition.COMBAT or w.expedition.carried_id(p.peer)>=0:return false
	return true

func bash(p):
	if !cannon_active or bash_age<BASH_INTERVAL or p!=local_player() or !_can_strike(p):return false
	if !w.active or w.paused or w.tablet.opened or w.kit.radial or w.kit.service_open:return false
	handling.begin_strike(self)
	bash_age=0.
	swing_serial=(swing_serial+1)%16
	bash_impact=0.
	queue_time=0.
	cancel_charge()
	# A half-seated magazine cannot silently finish during the swing.
	if reloading:
		reloading=false
		reload_t=0.
		handling.cancel()
		resume_reload=true
	aiming=false
	_sync_aim_ui(false)
	w.issue("bash",0)
	if w.audio:w.audio.swing()
	return true

var resume_reload=false

func begin_strike(p):
	if !w.multiplayer.is_server() or bash_clock.has(p.peer) or !_can_strike(p):return
	if p==local_player() and !cannon_active:return
	bash_clock[p.peer]=0.

func tick_strikes(dt):
	for peer in bash_clock.keys():
		var age=bash_clock[peer]
		var p=w.players.get(peer)
		if age<BASH_HIT and age+dt>=BASH_HIT and _can_strike(p):
			if p!=local_player() or cannon_active:_strike(p)
		if age+dt>=BASH_INTERVAL or !is_instance_valid(p):bash_clock.erase(peer)
		else:bash_clock[peer]=age+dt

func _strike(p):
	var eye=p.eye()
	var forward=p.aim()
	var target=null
	var point=Vector3.ZERO
	var best=INF
	var space=w.get_world_3d().direct_space_state
	for bot in enemies:
		if !is_instance_valid(bot) or bot.dead or bot.is_queued_for_deletion():continue
		var chest=bot.global_position+Vector3.UP*.16
		var delta=chest-eye
		var facing=delta.normalized().dot(forward)
		# A forgiving downward arc for waist-height drones.
		if facing<.53 or delta.length_squared()>10.:continue
		var ray=PhysicsRayQueryParameters3D.create(eye,chest,1|2|4|32|64)
		var hit=space.intersect_ray(ray)
		if hit.is_empty() or hit.collider!=bot:continue
		var range_m=eye.distance_to(hit.position)
		if range_m>1.94:continue
		var score=range_m+.86*(1.-facing)
		if score<best:
			target=bot
			point=hit.position
			best=score
	if !target:return
	var dir=eye.direction_to(target.global_position)
	var push=Vector3(dir.x,.16,dir.z).normalized()
	var damage=32.
	if target.frost>0. and !target.invincible:
		target.shatter()
		damage+=24.
	target.set_meta("exp_attacker",p.peer)
	target.take_hit(point,dir,push*(23. if target.tactics.vehicle else 48.),14.,damage,1.,false)
	impact_fx(point,14.,false,-dir,Color("ffc572"))
	if p==local_player():
		register_hit(target,point,damage,false,target.dead)
		bash_feedback()
	elif NetworkManager.online:
		w.bash_confirm.rpc_id(p.peer,damage,target.dead,point)
	if w.expedition:w.expedition.on_noise(point,10.,"bash")

func bash_feedback():
	bash_impact=1.
	handling.contact(bash_age,BASH_HIT)
	if w.fps_view:w.fps_view.kick(.012*w.fps_view.shake_scale,-.009*w.fps_view.shake_scale)
	if w.audio:w.audio.bash_hit()

func _swing_pose():
	handling.strike(cannon,bash_age,bash_impact,BASH_HIT,BASH_RECOVER)

func trigger(p):
	if !_stats.charge:return fire(p)
	if !ready() or !cannon_active or !p.life.launcher_ready() or w.paused:return false
	charging=true
	compression=0.
	return true

func release_trigger(p):
	if !charging:return false
	var ratio=lerpf(.46,1.,smoothstep(0.,1.,compression))
	cancel_charge()
	return fire(p,ratio)

func start_reload():
	if !cannon_active or reloading:return
	if bash_age<BASH_RECOVER:
		resume_reload=true
		return
	var st=_stats
	if ammo_in_mag>=int(st.capacity):return
	cancel_charge()
	reloading=true
	reload_t=handling.start(self)
	if w!=null and w.audio and w.audio.has_method("cannon_bounce"):w.audio.cannon_bounce(.3)

func _sync_aim_ui(on:bool):
	if w==null or w.ui==null:return
	if w.ui.has_method("set_aim_mode"):w.ui.set_aim_mode(on)

func update(dt:float):
	if w==null or (w.paused and !NetworkManager.online):return
	if w.active:ink.step(self,dt)
	cooldown=0. if cooldown<=dt+.000001 else cooldown-dt
	# Exact damped slide response, stable across frame rates.
	handling.decay(dt)
	bash_age=minf(1.,bash_age+dt)
	bash_impact*=exp(-dt*23.)
	if bash_age>=BASH_RECOVER and resume_reload:
		resume_reload=false
		start_reload()
	var omega=33.*_stats.recovery
	var v=recoil_speed+omega*recoil
	var decay=exp(-omega*dt)
	recoil=(recoil+v*dt)*decay
	recoil_speed=(recoil_speed-v*omega*dt)*decay
	bloom=maxf(0.,bloom-dt*2.45*_stats.recovery)
	queue_time=maxf(0.,queue_time-dt)
	if reloading:
		reload_t=maxf(0.0,reload_t-dt)
		handling.advance(self)
		if reload_t<=0.0:
			reloading=false
			handling.cancel()
			ammo_in_mag=int(_stats.capacity)
	if pump_t>0.0:pump_t=maxf(0.0,pump_t-dt)
	if flash_t>0.0:
		flash_t-=dt
		if muzzle_light!=null:
			var decay_light=clampf(flash_t/.07,0.,1.)
			muzzle_light.light_energy=1.8*decay_light*decay_light if jets else 2.6*decay_light
		if muzzle_flash!=null:
			muzzle_flash.visible=flash_t>0.0
			var kf=clampf(flash_t/.07,0.0,1.0)
			muzzle_flash.scale=Vector3.ONE*(.7+kf*.42)
			muzzle_flash.rotation.z=shot_serial*2.4+kf*.34
			muzzle_flash.get_child(0).material_override.albedo_color.a=kf*.73
	else:
		if muzzle_light!=null:muzzle_light.light_energy=0.0
		if muzzle_flash!=null:muzzle_flash.visible=false
	var p=local_player()
	if !w.active:
		if cannon_active:set_cannon(false)
		return
	if cannon_active and p!=null:
		var exp_modal=w.expedition!=null and w.expedition.active and w.expedition.phase!=w.expedition.COMBAT
		if exp_modal or p.hauling or !p.life.launcher_ready(weapon_id) or p.held>=0 or p.hammer or p.gear>=0 or p.wire_tool or p.cook or p.driving() or p.sleeping or p.climb!=0.0 or p.knockdown_t>0.0 or (w.editor and w.editor.active) or (w.world_map and w.world_map.opened):
			set_cannon(false)
	if ink.opened() or w.tablet.opened or w.kit.radial or w.kit.service_open or w.paused:
		cancel_charge()
		queue_time=0.
	if w.tablet.opened and cannon_active:set_cannon(false)
	if charging:compression=minf(1.,compression+dt/.95)
	# aim-down-sights (hold right mouse) -> iron sights aligned to center + zoomed FOV
	var want_aim:=false
	if cannon_active and p!=null and !ink.opened() and bash_age>=BASH_RECOVER and !reloading and !p.driving() and !p.sleeping and p.climb==0.0 and !(w.editor and w.editor.active) and !w.tablet.opened:
		if w.auto_test:want_aim=aim_test
		elif !w.paused and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			want_aim=Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if w.paused:want_aim=false
	if want_aim!=aiming:
		aiming=want_aim
		_sync_aim_ui(aiming)
	ads_blend=move_toward(ads_blend,1.0 if aiming else 0.0,dt*(1.17/_stats.ads_time if aiming else (16. if bash_age<BASH_RECOVER else 11.)))
	if w.fps_view!=null:
		w.fps_view.ads_blend=ads_blend if cannon_active else 0.0
		w.fps_view.ads_zoom=_stats.zoom
	# viewmodel recoil / bob / reload dip / pump rack / ADS pose blend
	if !cannon_active and handling.stow<1. and is_instance_valid(cannon):
		handling.lower_step(cannon,dt)
		hands.pose_hands(cannon,0.,0.,0.,0.,0.,handling)
	if cannon_active and cannon!=null and cannon.visible and p!=null:
		var aim_ease:float=ads_blend*ads_blend*(3.0-2.0*ads_blend)
		var speed:float=Vector2(p.velocity.x,p.velocity.z).length() if !p.inside else 0.0
		bob_t+=dt*(1.4+speed*1.35)
		var amp:float=clampf(speed/4.2,0.0,1.0)*(0.0 if !p.grounded else 1.0)
		var bob:Vector3=Vector3(sin(bob_t*.5)*.0045*amp,absf(sin(bob_t))*.0050*amp,0.0)*(1.0-aim_ease*.78)
		bob+=Vector3(0.0,sin(bob_t*.35)*.0012*(1.0-aim_ease*.7),0.0)
		draw_progress=move_toward(draw_progress,1.,dt*6.4)
		var draw_down=1.-smoothstep(0.,.94,draw_progress)
		if rig.bellows:rig.bellows.scale.z=1.-compression*.67
		if weapon_id==30 and parts.head=="fries":rig.head.rotation.z=aim_ease*PI*.5
		var k:float=recoil
		drum_phase=lerpf(drum_phase,drum_goal,1.-exp(-dt*24.))
		rig.rotor.rotation.x=drum_phase
		if rig.get("needle"):
			rig.needle.rotation.z=lerpf(rig.needle.rotation.z,1.9-3.8*ammo_in_mag/float(_stats.capacity),1.-exp(-dt*18.))
		for i in rig.rounds.size():rig.rounds[i].visible=i<ammo_in_mag
		for i in rig.feeds.size():rig.feeds[i].visible=i<ammo_in_mag
		w.ui.set_hip_reticle_radius(clampf(22.+float(_stats.spread)*240.*(.82 if p.crouched else 1.)+10.*bloom+speed*.9,22.,52.))
		var u=handling.progress if reloading else 0.
		var reload_arc=smoothstep(.015,.25,u)*(1.-smoothstep(.74,1.,u))
		WeaponModel.animate_action(rig.action,dt,k,compression,reload_arc)
		rig.stock.position.z=-k*.035 if parts.stock=="spring" else 0.
		# Exponential return keeps the short turn lag independent of frame rate.
		var motion=Vector2(wrapf(w.look.x-last_look.x,-PI,PI),w.look.y-last_look.y)
		last_look=w.look
		sway=(sway*exp(-dt*15.)+motion*.24).limit_length(.045)
		var running=p.running and speed>4. and cooldown<=0. and !reloading and !charging and bash_age>=BASH_RECOVER
		sprint_blend=move_toward(sprint_blend,1. if running else 0.,dt*(5. if running else 12.))
		var slide=k if weapon_id<37 else 0.
		var hip_pos:Vector3=cannon_base_pos+bob+Vector3(0,slide*.023,slide*.093)
		var hip_rot:Vector3=cannon_base_rot+Vector3(slide*.152,slide*.035,slide*.075)
		hip_pos+=Vector3(sway.x,-sway.y,0.)*.42+Vector3(-.032,-.041,.021)*sprint_blend
		hip_rot+=Vector3(-sway.y,-sway.x,-sway.x*.65)+Vector3(-.15,.16,.19)*sprint_blend
		var ads_bob:Vector3=Vector3(sin(bob_t*.5)*.0010*amp,absf(sin(bob_t))*.0012*amp,0.0)*(1.0-aim_ease*.5)
		var ads_p:Vector3=ads_pos+ads_bob+Vector3(0.0,slide*.012-reload_arc*.10,slide*.052)
		var ads_r:Vector3=ads_rot+Vector3(slide*.075-reload_arc*.36,-reload_arc*.10,slide*.018+reload_arc*.22)
		var settle=sin(PI*smoothstep(.54,1.,draw_progress))
		cannon.position=hip_pos.lerp(ads_p,aim_ease)+Vector3(.084,-.54,.065)*draw_down+Vector3(0,.012*settle,0.)
		cannon.rotation=hip_rot.lerp(ads_r,aim_ease)+Vector3(-.64,0,.18)*draw_down+Vector3(.036*settle,0,-.045*settle)
		if weapon_id>=37:handling.rise(cannon,k,aim_ease)
		if reloading:handling.pose(self,u)
		if weapon_id>=37 and p:
			var viewpoint=w.camera.global_position
			var near=PhysicsRayQueryParameters3D.create(viewpoint,viewpoint-w.camera.global_basis.z*.89,1|2|32)
			var wall=w.get_world_3d().direct_space_state.intersect_ray(near)
			obstruction=lerpf(obstruction,1.-smoothstep(.19,.89,viewpoint.distance_to(wall.position)) if wall else 0.,1.-exp(-dt*17.))
			var dy=p.velocity.y
			if prior_vertical< -2.8 and dy>-.4:landing=minf(1.,-prior_vertical*.13)
			prior_vertical=dy
			landing*=exp(-dt*11.)
			var duck=(1.-aim_ease)*(1.-reload_arc)
			cannon.position+=Vector3(-.019*obstruction,-landing*.033-.039*obstruction,.068*obstruction)*duck
			cannon.rotation+=Vector3(-obstruction*.56-landing*.13,obstruction*.13,.17*obstruction)*duck
		if bash_age<BASH_RECOVER:_swing_pose()
		elif !reloading:handling.hand_target=null
		if pump_node!=null:
			var pa:float=0.0
			if pump_t>0.0:pa=sin(clampf(1.0-pump_t/PUMP_TIME,0.0,1.0)*PI)
			pump_node.position.z=pump_base_z+pa*.105
		hands.pose_hands(cannon,k,pump_node.position.z-pump_base_z if pump_node else 0.,reload_arc,0.,0.,handling)
	# hold-to-fire only when a full-auto receiver is installed
	if cannon_active and p!=null and !w.paused and !w.auto_test and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		var held=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if !held:was_down=false
		if (queue_time>0. or (_stats.full_auto and held and !was_down)) and !w.tablet.opened and !(w.kit and w.kit.radial) and !p.cook and ready():
			fire(p)
	projectiles=projectiles.filter(func(x):return is_instance_valid(x))
	hazards=hazards.filter(func(x):return is_instance_valid(x))
	enemies=enemies.filter(func(x):return is_instance_valid(x))
	if arena_active and !w.paused and p!=null and !(w.editor and w.editor.active):
		_arena_update_keep(dt,p)

func fire(p,pressure:=1.0) -> bool:
	if ink.opened() or (weapon_id==41 and ink.vent>0.):return false
	if !cannon_active or p==null or w==null or !w.active or w.paused:return false
	if p.hauling or !p.life.launcher_ready(weapon_id) or p!=local_player() or p.held>=0 or p.cook or w.kit.radial or w.kit.service_open:return false
	if bash_age<BASH_RECOVER:
		if !_stats.charge and BASH_RECOVER-bash_age<.09:queue_time=.10
		return false
	if cooldown>0.0 or reloading:
		if !_stats.charge and maxf(cooldown,reload_t)<.115:queue_time=.12
		return false
	queue_time=0.
	if ammo_in_mag<=0:
		start_reload()
		return false
	if p.driving() or p.sleeping or p.climb!=0.0 or p.knockdown_t>0.0 or (w.editor and w.editor.active) or w.tablet.opened:return false
	var st=_stats
	var charged=relay.stored>0.
	relay.stored=0.
	var volley:=1 if weapon_id>=37 else mini(int(st.pellets),ammo_in_mag)
	cooldown=float(st.fire_delay)
	var kick=st.kick*pressure*(1.+.18*(volley-1))
	if weapon_id>=37:
		var force=handling.impulse(weapon_id,ads_blend>.6,p.crouched)
		kick=minf(1.22,kick*.92+.35*force)
		if w.fps_view:
			w.fps_view.kick(force*.012*w.fps_view.shake_scale,handling.drift*.009*w.fps_view.shake_scale)
	recoil=minf(1.4,recoil+.29*kick)
	recoil_speed+=minf(115.,65.*st.recovery*kick)
	sprint_blend=0.
	drum_goal+=TAU*volley/6.
	flash_t=.07
	# Even a short frame must show the first flash before decay.
	if muzzle_flash:
		muzzle_flash.visible=true
		muzzle_flash.get_child(0).material_override.albedo_color.a=.73
	if muzzle_light:muzzle_light.light_energy=1.8 if jets else 2.6
	if st.pump:pump_t=PUMP_TIME
	if volley>=1:ammo_in_mag-=volley
	if w.fps_view!=null and w.fps_view.has_method("kick"):
		w.fps_view.kick(.019*kick*w.fps_view.shake_scale,rng.randf_range(-.005,.005)*kick*w.fps_view.shake_scale)
	var cam=w.camera
	if cam==null:return false
	var basis:Basis=cam.global_basis
	var origin:Vector3=cam.global_position
	var base_dir:Vector3=(-basis.z).normalized()
	if weapon_id>=37:
		shot_serial=(shot_serial+1)%256
		bloom=minf(1.5,bloom+kick*.55)
		var line=PhysicsRayQueryParameters3D.create(origin,origin+base_dir*10.,ink.MASK)
		var point=w.get_world_3d().direct_space_state.intersect_ray(line).get("position",line.to)
		var tip=Vector3(0.,rig.get("muzzle_y",.028),muzzle_z)
		jets.emit(cannon,tip,rig.spinner,weapon_id,Color(PaintRig.TINT[ink.ammo]),point,ads_blend>.6,shot_serial)
		ink.shoot(self,p,origin,base_dir,ads_blend>.8)
		if w.fps_view:w.fps_view.shot_pulse(kick)
		w.ui.cannon_fire_pulse()
		return true
	var world3d:World3D=w.get_world_3d()
	var pv:Vector3=p.velocity if p is CharacterBody3D else Vector3.ZERO
	# muzzle offsets in camera space (viewmodel right/up)
	var muzzle_offset:Vector3=(basis.x*.115-basis.y*.075)*(1.-ads_blend)
	var spawn_base:Vector3=origin+muzzle_offset+base_dir*.62
	if world3d!=null:
		var q:=PhysicsRayQueryParameters3D.create(origin,spawn_base+base_dir*.11,1|2|4|32|64)
		var hit=world3d.direct_space_state.intersect_ray(q)
		if !hit.is_empty():
			var hd:float=origin.distance_to(hit.position as Vector3)
			spawn_base=origin+origin.direction_to(hit.position)*maxf(0.,hd-.11)
	var scatter=(.82 if p.crouched else 1.)*st.spread*lerpf(1.,st.precision,ads_blend)*(1.+bloom*.63+minf(.44,pv.length()*.04))
	bloom=minf(1.6,bloom+kick*.62)
	for i in volley:
		var spread_x:float=0.0
		var spread_y:float=0.0
		if volley>1:
			spread_x=(float(i)-float(volley-1)*.5)*2.0*float(scatter)
			spread_y=((float(i%2)*2.0-1.0)*0.5)*float(scatter)
		else:
			spread_x=rng.randf_range(-1.0,1.0)*float(scatter)
			spread_y=rng.randf_range(-.7,.7)*float(scatter)
		# A cutter consumes one round per barrel. Share its mass across five
		# independent strips, rotating the fan with the visible head during ADS.
		var fan=basis.x.rotated(basis.z,ads_blend*PI*.5)
		for strip in st.pieces:
			var offset=strip-(st.pieces-1)*.5
			var dir=(base_dir+basis.x*spread_x+basis.y*spread_y+fan*offset*.093).normalized()
			var vel=dir*st.velocity*pressure+Vector3(pv.x,0.0,pv.z)*.25
			var potato=PotatoProjectile.new()
			potato.setup(w,st.mass/st.pieces,st.gravity,st.damage_coeff)
			potato.set_payload(st.payload)
			potato.process_round(st.head)
			if charged:potato.damage_scale*=1.65
			potato.platform=parts.barrel
			potato.field_source=strip==st.pieces/2
			potato.precision=parts.sight=="iris" and ads_blend>.94
			if parts.mag=="mag_cell" and ammo_in_mag==0 and i==volley-1:potato.damage_scale*=1.4
			if potato.platform in ["arc","tide"]:
				var shell=potato.mesh.material_override
				shell.emission_enabled=true
				shell.emission=Color("2deeff" if potato.platform=="arc" else "ffa350")
				shell.emission_energy_multiplier=.9
			w.add_child(potato)
			potato.global_position=spawn_base+basis.x*(i-(volley-1)*.5)*.11
			potato.last_pos=origin
			potato.linear_velocity=vel
			if st.pieces>1:
				potato.global_basis=Basis.looking_at(dir,basis.y)
				potato.angular_velocity=dir*4.0
			else:
				potato.angular_velocity=Vector3(rng.randf_range(-9,9),rng.randf_range(-6,6),rng.randf_range(-9,9))
			projectiles.append(potato)
	shot_serial=(shot_serial+1)%256
	if w.fps_view:w.fps_view.shot_pulse(kick)
	if w.audio and w.audio.has_method("cannon_fire"):w.audio.cannon_fire(clampf(1.0/sqrt(st.mass/.8),.75,1.23))
	if w.ui and w.ui.has_method("cannon_fire_pulse"):w.ui.cannon_fire_pulse()
	if p is CharacterBody3D and !p.inside:
		p.velocity -= base_dir*pressure*(0.45+0.12*float(volley))
	if w.expedition!=null and w.expedition.active_run():
		w.expedition.on_noise(spawn_base,46.0,"gun")
	if ammo_in_mag<=0:start_reload()
	return true

func register_hit(enemy,pos:Vector3,damage:float,headshot:bool,killed:bool,zone:String="body"):
	if w==null:return
	relay.on_hit(enemy,damage,headshot)
	if w.expedition!=null:
		w.expedition.on_hit(enemy,damage,headshot,int(enemy.get_meta("exp_attacker",1)))
	if w.ui and w.ui.has_method("combat_hit"):w.ui.combat_hit(killed,headshot,damage,zone)
	if w.fps_view and cannon_active:
		w.fps_view.kick((.007 if killed else .0025)*w.fps_view.shake_scale,0.)
	if w.audio and w.audio.has_method("cannon_hit"):w.audio.cannon_hit(killed)
	if killed and w.has_method("note"):
		var p=local_player()
		if p!=null:w.note(p,"击倒 · "+enemy.tactics.title)

func register_kill(enemy):
	relay.on_kill()
	if w.expedition!=null:
		w.expedition.on_kill(enemy,int(enemy.get_meta("exp_attacker",1)))
	FX.explode(self,enemy)

func enemy_attacked(enemy,target,damage:float=4.0):
	if w==null:return
	if w.ui and w.ui.has_method("player_hit"):w.ui.player_hit()
	if w.audio and w.audio.has_method("cannon_hit"):w.audio.cannon_hit(false,.55)

func impact_fx(pos:Vector3,speed:float,mashed:bool,dir:=Vector3.UP,tint:=Color("e8bf6b")):
	if w==null or !w.is_inside_tree():return
	var p=CPUParticles3D.new()
	p.one_shot=true
	p.amount=12 if mashed else 8
	p.lifetime=.46 if mashed else .205
	p.explosiveness=.95
	p.randomness=.45
	p.gravity=Vector3(0,-9.8,0)
	p.direction=dir.normalized() if dir.length_squared()>.05 else Vector3.UP
	p.spread=65. if mashed else 38.
	p.initial_velocity_min=1.6+minf(speed,45.0)*.05
	p.initial_velocity_max=3.4+minf(speed,45.0)*.11
	p.scale_amount_min=.6
	p.scale_amount_max=1.45
	var m=SphereMesh.new()
	m.radius=.024 if mashed else .008
	m.height=.048 if mashed else .054
	m.radial_segments=6;m.rings=3
	p.particle_flag_align_y=!mashed
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=tint.lightened(.22) if mashed else Color("ffcf73")
	mat.emission_enabled=!mashed
	mat.emission=Color("ff9737")
	mat.emission_energy_multiplier=2.1
	m.material=mat
	p.mesh=m
	w.add_child(p)
	p.global_position=pos
	p.emitting=true
	w.get_tree().create_timer(1.3).timeout.connect(p.queue_free)

func spawn_enemy_at(feet_pos:Vector3,kind="runner"):
	var e=EnemyBody.new()
	e.setup(w,kind,1. if enemies.size()%2 else -1.)
	e.spawn_pos=feet_pos
	w.add_child(e)
	e.global_position=feet_pos+Vector3.UP*.80
	enemies.append(e)
	return e

func spawn_ghost_enemy(exp_id:int,kind:String,pos:Vector3,yaw:float,invincible:=false):
	# Client-side visual/physical proxy for a host-authoritative expedition enemy.
	# Frozen on layer 64 so local potato sweeps can hit it and forward the hit to host.
	var e=EnemyBody.new()
	e.setup(w,kind,1.)
	e.invincible=invincible
	if invincible:
		if e.bar_bg!=null:e.bar_bg.visible=false
		if e.bar_fill!=null:e.bar_fill.visible=false
		if e.trail_bar!=null:e.trail_bar.visible=false
	e.name="ScrapGhost_%d"%exp_id
	e.network_ghost=true
	e.freeze=true
	e.set_physics_process(false)
	e.set_meta("exp_ghost",true)
	e.set_meta("exp_id",exp_id)
	e.collision_layer=64
	e.collision_mask=0
	w.add_child(e)
	e.global_position=pos
	e.global_rotation=Vector3.ZERO
	e.visual_yaw=yaw
	e.ghost_target_pos=pos
	e.ghost_target_yaw=yaw
	e.ghost_hp_ratio=1.0
	if e.tactics!=null:
		if e.tactics.label!=null:e.tactics.label.visible=false
		if e.tactics.hint!=null:e.tactics.hint.visible=false
		if e.tactics.radar!=null:e.tactics.radar.disable()
	enemies.append(e)
	return e

func spawn_enemy_near(center:Vector3,min_d:=7.0,max_d:=14.0):
	for attempt in 48:
		var ang=rng.randf_range(0.0,TAU)
		var dist=rng.randf_range(min_d,max_d)
		var px=center.x+cos(ang)*dist
		var pz=center.z+sin(ang)*dist
		var spot=_safe_ground(px,pz)
		if spot.is_empty():continue
		return spawn_enemy_at(Vector3(px,float(spot.y),pz),ALL_TYPES[rng.randi_range(0,ALL_TYPES.size()-1)])
	return null

func _safe_ground(px:float,pz:float)->Dictionary:
	if w==null or w.desert==null:return {}
	if w.desert.ripples!=null and !w.desert.ripples.surface(Vector2(px,pz)).is_empty():
		return {}
	var space=w.get_world_3d().direct_space_state
	if space==null:return {}
	var hy:float=w.desert.height_at(px,pz)
	var from=Vector3(px,hy+18.0,pz)
	var to=Vector3(px,hy-24.0,pz)
	var q:=PhysicsRayQueryParameters3D.create(from,to,1|2|4|32)
	var hit=space.intersect_ray(q)
	if hit.is_empty():return {}
	var point:Vector3=hit.position as Vector3
	var normal:Vector3=hit.normal as Vector3
	if normal.y<.72:return {}
	if absf(point.y-hy)>4.0:return {}
	var shape=CapsuleShape3D.new()
	shape.radius=.38
	shape.height=1.5
	var sq:=PhysicsShapeQueryParameters3D.new()
	sq.shape=shape
	sq.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.97)
	sq.collision_mask=1|2|4|32
	if !space.intersect_shape(sq,1).is_empty():return {}
	return {"y":point.y}

func alive_enemies() -> int:
	var n=0
	for e in enemies:
		if is_instance_valid(e) and !e.dead:n+=1
	return n

# ---------------------------------------------------------------------------
# Isolated sky test arena
# ---------------------------------------------------------------------------
func toggle_arena(p=null):
	if p==null:p=local_player()
	if arena_active:exit_arena(true)
	else:enter_arena(p)

func enter_arena(p,trial=false):
	if arena_active or p==null or w==null or !w.active or w.paused:return
	if p.sleeping or p.driving() or p.climb!=0.0:return
	if p.held>=0:
		if w.has_method("note"):w.note(p,"请先放下手中物品")
		return
	if arena==null:return
	var carry=cannon_active
	arena_return={"id":weapon_id,"parts":parts.duplicate(),"ammo":ammo_in_mag,"inside":p.inside,"offset":p.offset,"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"roof":p.roof,"climb":p.climb}
	if w.car and w.car.cabin:w.car.cabin.work.cancel(p)
	p.hammer=false;p.plan=-1;p.wire_tool=false;p.cook=[]
	clear_world()
	set_cannon(false)
	arena_active=true
	_on_parts_changed()
	if arena.has_method("enter_space"):arena.enter_space(w)
	p.inside=false
	p.roof=false
	p.climb=0.0
	p.offset=Vector3.ZERO
	arena_mode=0
	if !trial:
		start_drill(p)
		if carry:set_cannon(true)
	if w.ui and w.ui.has_method("set_arena_mode"):w.ui.set_arena_mode(true)
	if !trial and w.has_method("note"):w.note(p,"战斗测试场 · 收藏键取出发射器 · Esc 试装 · P 返回" if p.life.launcher_ready() else "请先在背包收藏土豆发射器")

func exit_arena(restore=true):
	if !arena_active:return
	relay.stop()
	var ret=arena_return
	if ret.has("parts"):
		weapon_id=ret.get("id",30)
		parts=ret.parts
		_on_parts_changed()
		ammo_in_mag=clampi(ret.ammo,0,int(_stats.capacity))
	clear_world()
	set_cannon(false)
	arena_active=false
	if arena!=null and arena.has_method("exit_space"):arena.exit_space()
	arena_return={}
	arena_respawn_timer=0.0
	if w!=null and w.ui!=null and w.ui.has_method("set_arena_mode"):w.ui.set_arena_mode(false)
	var p=local_player()
	if restore and p!=null and is_instance_valid(p) and !ret.is_empty():
		p.inside=bool(ret.get("inside",false))
		p.offset=ret.get("offset",p.offset)
		p.roof=bool(ret.get("roof",false))
		p.climb=float(ret.get("climb",0.0))
		p.yaw=float(ret.get("yaw",0.0))
		p.pitch=float(ret.get("pitch",-0.03))
		p.velocity=Vector3.ZERO
		p.position=ret.get("pos",p.position)
		p.update_pose()
		if w!=null:
			w.look=Vector2(p.yaw,p.pitch)
			if w.fps_view!=null:w.fps_view.snap_next()
			if w.has_method("note"):w.note(p,"已返回房车")

func drill_title():
	var title=MODES[arena_mode]
	if arena_mode==2:title+=" %d/%d"%[round_id+1,WAVES.size()]
	if !arena_started:return title+" · 取出发射器开始"
	if round_wait:return title+" · 下一轮准备中"
	var tracked=false
	var alarm=false
	for e in enemies:
		if !is_instance_valid(e) or e.dead:continue
		var t=e.tactics
		if t.radar.reporting>0.:alarm=true
		if t.kind=="scout" and t._valid(t.target):tracked=true
	if tracked:title+=" · 红隼定位中"
	elif alarm:title+=" · 敌方通报"
	return title+" · 剩余 %d"%alive_enemies()

func cycle_drill(p):
	if !arena_active or w.paused or relay.active():return
	arena_mode=DRILL_ORDER[(DRILL_ORDER.find(arena_mode)+1)%MODES.size()]
	start_drill(p)
	w.note(p,MODES[arena_mode]+"训练 · Y 切换模式")

func start_drill(p):
	clear_world()
	cancel_charge()
	round_id=0
	arena_started=cannon_active
	# A fresh drill starts at a known safe distance from the pads.
	p.position=arena.player_spawn
	p.velocity=Vector3.ZERO
	p.yaw=0.
	p.pitch=-.03
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)
	w.fps_view.snap_next()
	_spawn_round(p)

func _spawn_round(p):
	round_wait=false
	arena_respawn_timer=2.
	var lineup=ROSTER
	if arena_mode==1:lineup=[ALL_TYPES[round_id%ALL_TYPES.size()]]
	if arena_mode==3:lineup=CONVOY
	if arena_mode==2:lineup=WAVES[round_id]
	var pads=arena.spawn_pads.duplicate()
	pads.sort_custom(func(a,b):return a.distance_squared_to(p.position)>b.distance_squared_to(p.position))
	for i in lineup.size():
		var enemy=_spawn_arena_enemy(pads[i],p.position,lineup[i])
		if arena_mode==1:enemy.tactics.cargo.clear()
		if arena_mode==3:
			enemy.tactics.radar.pause_left=1.85+.44*i
			enemy.visual_yaw+=(-1. if i%2 else 1.)*1.24
			enemy.visual.rotation.y=enemy.visual_yaw
		if pads[i].distance_to(p.position)<4.:enemy.attack_cd=1.8

func _spawn_arena_enemy(pad:Vector3,player_pos:Vector3,kind):
	if arena==null:return null
	var feet=Vector3(pad.x,arena.floor_y,pad.z)
	var e=spawn_enemy_at(feet,kind)
	if e!=null:
		e.spawn_pos=feet
		var dir:Vector3=player_pos-feet;dir.y=0.0
		if dir.length_squared()>.001:
			e.visual_yaw=atan2(-dir.x,-dir.z)
			e.visual.rotation.y=e.visual_yaw
	return e

func _arena_update_keep(dt:float,p):
	if !arena_active or arena==null:return
	if p==null or !is_instance_valid(p):
		exit_arena(false)
		return
	if p.inside or Vector2(p.position.x-arena.center.x,p.position.z-arena.center.z).length()>30.0:
		exit_arena(false)
		return
	if p.position.y < arena.floor_y-4.0:
		p.position=arena.player_spawn+Vector3(0.0,.08,0.0)
		p.velocity=Vector3.ZERO
		p.update_pose()
		if w.has_method("note"):w.note(p,"已回到测试平台")
	for e in enemies:
		if is_instance_valid(e) and !e.dead and e.global_position.y < arena.floor_y-5.0:
			e.queue_free()
	enemies=enemies.filter(func(x):return is_instance_valid(x))
	arena_respawn_timer-=dt
	if relay.active():
		relay.tick(dt,p)
		return
	var alive:=alive_enemies()
	if !arena_started:return
	if arena_mode!=0:
		if alive>0:return
		if !round_wait:
			round_wait=true
			arena_respawn_timer=2.2
		elif arena_respawn_timer<=0.:
			round_id+=1
			if arena_mode==2 and round_id>=WAVES.size():
				round_id=0
				w.note(p,"三波清场 · 新一轮开始")
			_spawn_round(p)
		return
	if alive>=MAX_ENEMIES or arena_respawn_timer>0.:return
	var missing=ROSTER.duplicate()
	for e in enemies:
		if !e.dead:missing.erase(e.tactics.kind)
	for pad in arena.spawn_pads:
		if missing.is_empty():break
		if p.position.distance_to(pad)<4.5:continue
		if enemies.any(func(e):return !e.dead and e.global_position.distance_to(pad)<2.):continue
		_spawn_arena_enemy(pad,p.position,missing.pop_front())
	arena_respawn_timer=2.6
