extends RefCounted
## First-person camera + viewmodel feel rig.
## Owns cosmetic camera motion (eye smoothing, landing spring, head bob, speed FOV,
## driving lean, viewmodel sway/bob/recoil and wall push) while gameplay aim stays on
## the raw `look` vector so interaction raycasts are not affected by camera bob.
const CFG_PATH="user://view_settings.cfg"

# ---- user settings (persisted to user://view_settings.cfg) ----
var base_fov:=76.0
var sensitivity:=0.0023
var invert_y:=false
var bob_scale:=1.0
var shake_scale:=1.0
var sway_scale:=1.0
var grain_scale:=0.5

# ---- rig refs / bases ----
var camera:Camera3D
var gun:Node3D
var hammer:Node3D
var welder:Node3D
var gun_base_pos:=Vector3(.294,-.244,-.508)
var gun_base_rot:=Vector3(.117,.187,0.0)
var hammer_base_pos:=Vector3(.277,-.22,-.48)
var hammer_base_rot:=Vector3(0.0,0.0,-.2)
var welder_base_pos:=Vector3(.283,-.252,-.531)
var welder_base_rot:=Vector3(.13,.21,0.0)

# ---- runtime state ----
var _gun_stow:=Vector3(.294,-.244,-.508)
var _eye_init:=false
var _snap:=false
var eye_pos:=Vector3.ZERO
var fov_cur:=76.0
var ads_zoom=.76
var ads_blend:=0.0
var bob_phase:=0.0
var bob_amp:=0.0
var land_y:=0.0
var land_vy:=0.0
var land_pitch:=0.0
var land_pvel:=0.0
var prev_land_shake:=0.0
var time_acc:=0.0
var prev_look:=Vector2.ZERO
var sway:=Vector2.ZERO
var recoil_pitch:=0.0
var recoil_yaw:=0.0
const SHOT_DURATION=.075
var shot_age:=SHOT_DURATION
var shot_strength:=0.
var shot_side:=1.
var wall_push:=0.0
var drive_lean:=0.0
var drive_pitch:=0.0
var dodge_env:=0.0
var dodge_side_s:=0.0
var dodge_fwd_s:=0.0
var _dodge_serial:=0
var prev_car_speed:=0.0
var _in_car:=false
var _car_eye_local:=Vector3.ZERO

func setup(cam:Camera3D,gun_node:Node3D,hammer_node:Node3D,welder_node:Node3D)->void:
	camera=cam;gun=gun_node;hammer=hammer_node;welder=welder_node
	if gun:
		gun_base_pos=gun.position;gun_base_rot=gun.rotation;_gun_stow=gun_base_pos
	if hammer:
		hammer_base_pos=hammer.position;hammer_base_rot=hammer.rotation
	if welder:
		welder_base_pos=welder.position;welder_base_rot=welder.rotation
	load_settings()

func load_settings()->void:
	var cf:=ConfigFile.new()
	if cf.load(CFG_PATH)==OK:
		base_fov=clampf(float(cf.get_value("view","fov",base_fov)),62.0,96.0)
		sensitivity=clampf(float(cf.get_value("view","sensitivity",sensitivity)),0.0008,0.006)
		invert_y=bool(cf.get_value("view","invert_y",invert_y))
		bob_scale=clampf(float(cf.get_value("view","bob_scale",bob_scale)),0.0,1.5)
		shake_scale=clampf(float(cf.get_value("view","shake_scale",shake_scale)),0.0,1.5)
		sway_scale=clampf(float(cf.get_value("view","sway_scale",sway_scale)),0.0,1.5)
		grain_scale=clampf(float(cf.get_value("view","grain_scale",grain_scale)),0.0,1.0)
	_sync_film_grain()

func _sync_film_grain()->void:
	var tree=Engine.get_main_loop() as SceneTree
	if tree==null:return
	var fg=tree.root.get_node_or_null("FilmGrain")
	if fg!=null and fg.has_method("set_strength"):fg.set_strength(grain_scale)

func save_settings()->void:
	var cf:=ConfigFile.new()
	cf.set_value("view","fov",base_fov)
	cf.set_value("view","sensitivity",sensitivity)
	cf.set_value("view","invert_y",invert_y)
	cf.set_value("view","bob_scale",bob_scale)
	cf.set_value("view","shake_scale",shake_scale)
	cf.set_value("view","sway_scale",sway_scale)
	cf.set_value("view","grain_scale",grain_scale)
	cf.save(CFG_PATH)
	_sync_film_grain()

func look_input(angles:Vector2,rel:Vector2)->Vector2:
	var gain=sensitivity*lerpf(1.,ads_zoom,ads_blend)
	var sy=rel.y*gain*(-1.0 if invert_y else 1.0)
	return Vector2(wrapf(angles.x-rel.x*gain,-PI,PI),clampf(angles.y-sy,-1.45,1.45))

func reset_state(cam:Camera3D=null)->void:
	if cam:camera=cam
	if camera:
		camera.fov=base_fov
	_eye_init=false
	_snap=false
	fov_cur=base_fov
	bob_phase=0.0;bob_amp=0.0
	land_y=0.0;land_vy=0.0;land_pitch=0.0;land_pvel=0.0
	prev_land_shake=0.0;sway=Vector2.ZERO;wall_push=0.0
	drive_lean=0.0;drive_pitch=0.0;prev_car_speed=0.0
	dodge_env=0.0;dodge_side_s=0.0;dodge_fwd_s=0.0;_dodge_serial=0
	recoil_pitch=0.0;recoil_yaw=0.0
	shot_age=SHOT_DURATION
	_in_car=false;_car_eye_local=Vector3.ZERO
	_gun_stow=gun_base_pos

func kick(pitch:float,yaw:float)->void:
	recoil_pitch=minf(recoil_pitch+pitch,0.11)
	recoil_yaw=clampf(recoil_yaw+yaw,-0.07,0.07)

# One small impulse per trigger event, separate from the slower recoil spring.
func shot_pulse(power:float)->void:
	shot_strength=clampf(power,.65,1.2)*lerpf(1.,.55,ads_blend)
	shot_side=-shot_side
	shot_age=0.

func _shot_offset(dt:float)->Vector3:
	if shot_age>=SHOT_DURATION:return Vector3.ZERO
	# Sample first so a long frame cannot swallow the initial impact.
	var t=shot_age/SHOT_DURATION
	shot_age=minf(SHOT_DURATION,shot_age+dt)
	var pulse:float=cos(TAU*t)*pow(1.-t,1.5)*shot_strength*shake_scale
	return Vector3(.0023,.0017*shot_side,-.0026*shot_side)*pulse

func snap_next()->void:
	_snap=true

func mark_editor()->void:
	_snap=true
	fov_cur=base_fov
	prev_look=Vector2.ZERO
	dodge_env=0.0;dodge_side_s=0.0;dodge_fwd_s=0.0

func update(dt:float,main_node,p,stow_pos:Vector3)->void:
	if camera==null or p==null:return
	dt=clampf(dt,0.0,0.05)
	time_acc+=dt
	var car=main_node.car
	var driving=p.driving()
	var raw_look:Vector2=main_node.look

	# ---- eye position smoothing (seat / roof / ladder / sleeping / entering transition) ----
	# When inside the RV, the eye follows the car frame rigidly (smoothing only the local
	# seat/aisle offset) so a moving vehicle never leaves the camera lagging behind.
	var inside_car:bool=p.inside and car!=null
	if inside_car!=_in_car:
		_snap=true
		_in_car=inside_car
	var target_eye:Vector3=p.eye()
	if _snap or !_eye_init or target_eye.distance_to(eye_pos)>1.8:
		eye_pos=target_eye
		if inside_car:_car_eye_local=car.to_local(target_eye)
		if !_eye_init:
			fov_cur=base_fov
			prev_look=raw_look
			prev_land_shake=p.land_shake
			if car:prev_car_speed=car.speed
		_eye_init=true
		_snap=false
	elif inside_car:
		var lt:Vector3=car.to_local(target_eye)
		var hk:=1.0-exp(-dt*30.0)
		_car_eye_local.x=lerpf(_car_eye_local.x,lt.x,hk)
		_car_eye_local.z=lerpf(_car_eye_local.z,lt.z,hk)
		var cdy:=absf(lt.y-_car_eye_local.y)
		var cvk:=1.0-exp(-dt*(24.0 if cdy<0.14 else 13.0))
		_car_eye_local.y=lerpf(_car_eye_local.y,lt.y,cvk)
		eye_pos=car.to_global(_car_eye_local)
	else:
		var fk:=58.0 if p.dodge_t>0.0 else 30.0
		var hk:=1.0-exp(-dt*fk)
		eye_pos.x=lerpf(eye_pos.x,target_eye.x,hk)
		eye_pos.z=lerpf(eye_pos.z,target_eye.z,hk)
		var dy:=absf(target_eye.y-eye_pos.y)
		var vk:=1.0-exp(-dt*(24.0 if dy<0.14 else 13.0))
		eye_pos.y=lerpf(eye_pos.y,target_eye.y,vk)

	# ---- landing spring (replaces mechanical sine shake) ----
	if p.land_shake>prev_land_shake+0.06:
		var imp:=clampf(p.land_shake,0.0,1.35)*shake_scale
		if imp>0.02:
			land_vy-=imp*1.35
			land_pvel+=imp*0.72
	prev_land_shake=p.land_shake
	land_vy+=(-land_y*150.0-land_vy*17.0)*dt
	land_y+=land_vy*dt
	land_pvel+=(-land_pitch*190.0-land_pvel*19.0)*dt
	land_pitch+=land_pvel*dt

	# ---- driving body motion ----
	var speedf:=0.0
	if driving and car:
		var cspeed:=absf(car.speed)
		speedf=clampf(cspeed/18.0,0.0,1.0)
		var steer_z:=0.0
		if car.steer!=null:steer_z=car.steer.rotation.z
		var lean_t:=clampf(steer_z*0.055*speedf,-0.016,0.016)
		drive_lean=lerpf(drive_lean,lean_t,1.0-exp(-dt*6.0))
		var acc:=0.0
		if dt>0.0001:acc=clampf((car.speed-prev_car_speed)/dt,-18.0,18.0)
		prev_car_speed=car.speed
		var pitch_t:=clampf(acc*0.0010,-0.010,0.010)
		drive_pitch=lerpf(drive_pitch,pitch_t,1.0-exp(-dt*5.0))
	else:
		drive_lean=lerpf(drive_lean,0.0,1.0-exp(-dt*8.0))
		drive_pitch=lerpf(drive_pitch,0.0,1.0-exp(-dt*8.0))
		if car:prev_car_speed=car.speed

	# ---- dodge camera feel (subtle lean / dip / FOV pulse, no aim change) ----
	var dodging_now:bool=!p.inside and !driving and p.dodge_t>0.0
	if p.dodge_serial!=_dodge_serial:
		_dodge_serial=p.dodge_serial
		if dodging_now:
			var ld0:Vector3=p.dodge_dir.rotated(Vector3.UP,-float(p.yaw))
			dodge_side_s=clampf(ld0.x,-1.0,1.0)*0.35
			dodge_fwd_s=clampf(-ld0.z,-1.0,1.0)*0.35
	var env_target:=1.0 if dodging_now else 0.0
	dodge_env=lerpf(dodge_env,env_target,1.0-exp(-dt*(18.0 if env_target>dodge_env else 7.2)))
	if dodging_now:
		var ld:Vector3=p.dodge_dir.rotated(Vector3.UP,-float(p.yaw))
		var sk:=1.0-exp(-dt*16.0)
		dodge_side_s=lerpf(dodge_side_s,clampf(ld.x,-1.0,1.0),sk)
		dodge_fwd_s=lerpf(dodge_fwd_s,clampf(-ld.z,-1.0,1.0),sk)
	else:
		var rk:=1.0-exp(-dt*7.5)
		dodge_side_s=lerpf(dodge_side_s,0.0,rk)
		dodge_fwd_s=lerpf(dodge_fwd_s,0.0,rk)
	var dodge_bob_damp:=1.0-0.78*dodge_env

	# ---- head bob / idle breathing ----
	var hv:=Vector2(p.velocity.x,p.velocity.z)
	var move_speed:=hv.length()
	var moving:bool=!driving and !p.sleeping and bool(p.grounded) and move_speed>0.25
	if moving:
		var sprinting:bool=bool(p.running) and move_speed>4.6
		var stride:=5.2+move_speed*0.55+(1.05 if sprinting else 0.0)
		bob_phase+=dt*stride
		var amp_t:=clampf(move_speed/4.15,0.0,1.6)*(0.85 if sprinting else 0.62)
		if p.hammer or p.gear>=0 or p.wire_tool or p.held>=0:amp_t*=0.60
		if p.inside:amp_t*=0.72
		bob_amp=lerpf(bob_amp,amp_t,1.0-exp(-dt*8.0))
	else:
		bob_amp=lerpf(bob_amp,0.0,1.0-exp(-dt*9.0))
	var bs:=bob_scale
	var bob_y:=sin(bob_phase*2.0)*0.015*bob_amp*bs*dodge_bob_damp
	var bob_side:=cos(bob_phase)*0.009*bob_amp*bs*dodge_bob_damp
	var bob_roll:=cos(bob_phase)*0.0032*bob_amp*bs*dodge_bob_damp
	var bob_pitch:=sin(bob_phase*2.0)*0.0014*bob_amp*bs*dodge_bob_damp
	var breath:=0.0
	var breath_roll:=0.0
	if !driving and !moving and !p.sleeping and p.grounded:
		breath=sin(time_acc*1.25)*0.0030*bs
		breath_roll=sin(time_acc*0.65)*0.0010*bs
	var drive_bob:=0.0
	var drive_roll:=0.0
	if driving:
		drive_bob=(sin(time_acc*7.6)*0.0030+sin(time_acc*3.2)*0.0020)*speedf*bs
		drive_roll=sin(time_acc*2.1)*0.0009*speedf*bs

	# ---- dynamic FOV ----
	var target_fov:=base_fov
	if !driving and p.running and move_speed>4.6 and !p.inside:target_fov+=2.3
	if !driving and !p.inside:target_fov+=dodge_env*2.4
	if driving:target_fov+=speedf*2.0
	# Scale the projected image by the displayed magnification at any base FOV.
	var ratio=lerpf(1.,ads_zoom,clampf(ads_blend,0.,1.))
	target_fov=rad_to_deg(2.*atan(tan(deg_to_rad(target_fov)*.5)*ratio))
	var rate=16. if ads_blend>0. or fov_cur<base_fov-1. or dodge_env>0.02 else 4.2
	fov_cur=lerpf(fov_cur,target_fov,1.0-exp(-dt*rate))
	camera.fov=fov_cur

	# ---- look delta sway (viewmodel lag) ----
	var dl:=raw_look-prev_look
	dl.x=wrapf(dl.x,-PI,PI)
	if absf(dl.x)>0.6 or absf(dl.y)>0.6:dl=Vector2.ZERO
	prev_look=raw_look
	var sdt:=maxf(dt,0.001)
	var st:=Vector2(clampf(-dl.x/sdt*0.030,-1.3,1.3),clampf(-dl.y/sdt*0.030,-1.3,1.3))
	sway=sway.lerp(st,1.0-exp(-dt*11.0))

	# ---- wall proximity for viewmodel (keep tools from poking into walls/glass) ----
	var wall_target:=0.0
	if DisplayServer.get_name()!="headless":
		var yaw0:float=float(raw_look.x)+(float(car.rotation.y) if (p.inside and car) else 0.0)
		var forward:=Vector3(-sin(yaw0)*cos(raw_look.y),sin(raw_look.y),-cos(yaw0)*cos(raw_look.y))
		var world:=camera.get_world_3d()
		if world!=null:
			var q:=PhysicsRayQueryParameters3D.create(eye_pos,eye_pos+forward*0.95,1|2|32)
			var hit:=world.direct_space_state.intersect_ray(q)
			if !hit.is_empty():
				var distv:float=eye_pos.distance_to(hit.position as Vector3)
				wall_target=clampf((0.85-distv)/0.72,0.0,1.0)
	wall_push=lerpf(wall_push,wall_target,1.0-exp(-dt*9.0))

	# ---- base camera transform ----
	var yaw:float=float(raw_look.x)+(float(car.rotation.y) if (p.inside and car) else 0.0)
	var land_roll:=sin(time_acc*13.0)*0.0022*clampf(p.land_shake,0.0,1.0)*shake_scale
	var dodge_roll:float=-dodge_side_s*0.040*dodge_env
	var dodge_pitch:float=0.010*dodge_fwd_s*dodge_env
	var pitch_off:=land_pitch+drive_pitch+bob_pitch+dodge_pitch
	var roll_off:=bob_roll+breath_roll+drive_lean+drive_roll+land_roll+dodge_roll
	if inside_car and car:
		var tilt_inh:=0.82 if driving else 0.45
		pitch_off+=float(car.rotation.x)*tilt_inh
		roll_off+=float(car.rotation.z)*tilt_inh
	# combat recoil spring (zero unless a weapon kicked the view)
	recoil_pitch=lerpf(recoil_pitch,0.0,1.0-exp(-dt*14.0))
	recoil_yaw=lerpf(recoil_yaw,0.0,1.0-exp(-dt*15.0))
	camera.rotation=Vector3(raw_look.y+pitch_off+recoil_pitch,yaw+recoil_yaw,roll_off)+_shot_offset(dt)
	if main_node.combat and main_node.combat.cannon_active:
		camera.rotation+=main_node.combat.handling.camera_turn*shake_scale
	var dodge_pos:=camera.basis.x*(dodge_side_s*0.085*dodge_env)+Vector3(0.0,-0.032*dodge_env,0.0)-camera.basis.z*(dodge_fwd_s*0.055*dodge_env)
	camera.position=eye_pos+camera.basis.x*bob_side+Vector3(0.0,bob_y+land_y+breath+drive_bob,0.0)+dodge_pos

	# ---- viewmodel transforms ----
	var t:=time_acc
	var sw_s:=sway_scale
	var s_pos:=Vector3(sway.x*0.020,sway.y*0.016,0.0)*sw_s
	s_pos+=Vector3(-dodge_side_s*0.022*dodge_env,-0.010*dodge_env,0.012*dodge_fwd_s*dodge_env)*sw_s
	var s_rot:=Vector3(sway.y*0.030,-sway.x*0.038,-sway.x*0.022)*sw_s
	s_rot+=Vector3(0.012*dodge_fwd_s*dodge_env,0.0,-dodge_side_s*0.028*dodge_env)*sw_s
	var m_dx:=sin(bob_phase*2.0+1.1)*0.0065*bob_amp*sw_s
	var m_dy:=cos(bob_phase*2.0)*0.0045*bob_amp*sw_s
	var land_dy:=land_y*0.45
	var w_pos:=Vector3(0.0,-0.10*wall_push,0.12*wall_push)
	var w_rot:=Vector3(-0.16*wall_push,0.0,0.0)
	if gun:
		_gun_stow=_gun_stow.lerp(stow_pos,1.0-exp(-dt*18.0))
		gun.position=Vector3(_gun_stow.x+m_dx,_gun_stow.y+m_dy+land_dy,_gun_stow.z)+s_pos+w_pos
		gun.rotation=gun_base_rot+s_rot+w_rot+Vector3(sin(t*1.2)*0.004+land_pitch*0.15,0.0,sin(t*0.9)*0.002+land_pitch*0.10)
	if hammer:
		var strike_t:=clampf(p.strike/0.32,0.0,1.0)
		var sw_x:float=-sin(PI*strike_t)*1.15 if p.hammer else 0.0
		hammer.position=Vector3(hammer_base_pos.x+m_dx*0.9,hammer_base_pos.y+m_dy*0.9+land_dy,hammer_base_pos.z)+s_pos*0.9+w_pos
		hammer.rotation=hammer_base_rot+Vector3(sw_x+s_rot.x+w_rot.x,s_rot.y,s_rot.z+sin(t*1.1)*0.004+land_pitch*0.10)
	if welder:
		var welding:bool=p.gear==main_node.rig.WELD
		var vib:=Vector3(sin(t*68.0)*0.0014,cos(t*57.0)*0.0012,0.0) if welding else Vector3.ZERO
		var wr:=Vector3(cos(t*60.0)*0.0008,0.0,sin(t*53.0)*0.0006) if welding else Vector3.ZERO
		welder.position=Vector3(welder_base_pos.x+m_dx,welder_base_pos.y+m_dy+land_dy,welder_base_pos.z)+s_pos+w_pos+vib
		welder.rotation=welder_base_rot+s_rot+w_rot+wr+Vector3(land_pitch*0.12,0.0,land_pitch*0.08)
