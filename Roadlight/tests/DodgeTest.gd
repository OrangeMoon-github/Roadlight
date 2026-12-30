extends Node
var w
var p
var car
var failed=false

func check(ok,msg):
	if ok:print("PASS ",msg)
	else:
		failed=true
		print("FAIL ",msg," pos ",p.position," dodge_t ",p.dodge_t," cd ",p.dodge_cd," env ",w.fps_view.dodge_env)

func wait_ticks(n):
	for i in n:await get_tree().physics_frame

func key(code,down):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	await wait_ticks(2)

func tap(code):
	await key(code,true)
	await key(code,false)

func double_tap(code):
	await tap(code)
	await tap(code)

func sample_dodge(label:String,start_override=null)->Dictionary:
	var start:Vector3=p.position if start_override==null else start_override
	var triggered=false
	var max_env=0.0
	var max_roll=0.0
	var max_fov_extra=0.0
	for i in 28:
		await get_tree().physics_frame
		if p.dodge_t>0.0:triggered=true
		max_env=maxf(max_env,w.fps_view.dodge_env)
		max_roll=maxf(max_roll,absf(w.camera.rotation.z))
		max_fov_extra=maxf(max_fov_extra,w.fps_view.fov_cur-w.fps_view.base_fov)
	return {"delta":p.position-start,"triggered":triggered,"env":max_env,"roll":max_roll,"fov":max_fov_extra,"start":start}

func _ready():
	SaveSystem.path="user://dodgetest_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	await get_tree().process_frame
	w.ui.options[0].pressed.emit()
	p=w.players[1]
	car=w.car
	await wait_ticks(24)
	# place the local player on the flat Lakeside main street, on foot, looking -Z
	p.inside=false
	p.roof=false
	p.sleeping=false
	p.climb=0
	p.held=-1
	p.hammer=false
	p.gear=-1
	p.wire_tool=false
	p.velocity=Vector3.ZERO
	p.position=Vector3(0.0,float(w.desert.height_at(0.0,55.0))+0.25,55.0)
	p.yaw=0.0
	p.pitch=0.0
	p.grounded=true
	p.update_pose()
	w.look=Vector2(0.0,0.0)
	await wait_ticks(8)
	# 1) double-tap A -> ~2.5m left dash + subtle camera lean / FOV pulse
	var start_a=p.position
	await double_tap(KEY_A)
	var r=await sample_dodge("left",start_a)
	var d:Vector3=r.delta
	check(r.triggered,"double-tap A starts a dodge")
	check(d.x<-2.15 and d.x>-3.0 and absf(d.z)<0.45,"double-tap A dodges left ~2.5m (%.2f, %.2f)"%[d.x,d.z])
	check(r.env>0.25,"dodge drives camera lean envelope (%.2f)"%r.env)
	check(r.roll>0.004,"dodge gives a subtle camera roll (%.3f rad)"%r.roll)
	check(r.fov>0.4 and r.fov<4.0,"dodge adds a restrained FOV pulse (+%.2f deg)"%r.fov)
	# 2) cooldown blocks an immediate second dodge
	var before=p.position
	await double_tap(KEY_A)
	await wait_ticks(10)
	var cd_delta=p.position-before
	check(cd_delta.x>-0.65,"dodge cooldown prevents immediate spam (%.2f)"%cd_delta.x)
	await wait_ticks(40)
	# 3) direction is relative to camera yaw: looking -X, double-tap W dashes forward (-X)
	w.look=Vector2(PI*0.5,0.0)
	await wait_ticks(4)
	var start_w=p.position
	await double_tap(KEY_W)
	var r2=await sample_dodge("forward",start_w)
	var d2:Vector3=r2.delta
	check(r2.triggered and d2.x<-2.15 and d2.x>-3.0 and absf(d2.z)<0.5,"double-tap W dodges forward relative to camera yaw (%.2f, %.2f)"%[d2.x,d2.z])
	await wait_ticks(45)
	# 3b) double-tap Shift also triggers a dodge (idle -> forward; held WASD -> that direction)
	p.yaw=0.0
	p.pitch=0.0
	w.look=Vector2(0.0,0.0)
	await wait_ticks(4)
	var before_shift=p.position
	var shift_trig=false
	var shift_env=0.0
	await double_tap(KEY_SHIFT)
	for i in 28:
		await get_tree().physics_frame
		if p.dodge_t>0.0:shift_trig=true
		shift_env=maxf(shift_env,w.fps_view.dodge_env)
	var dshift=p.position-before_shift
	check(shift_trig and dshift.z<-2.1 and dshift.z>-2.95 and absf(dshift.x)<0.5,"double-tap Shift dodges forward ~2.5m (%.2f, %.2f)"%[dshift.x,dshift.z])
	check(shift_env>0.25,"Shift dodge drives the same camera lean envelope (%.2f)"%shift_env)
	await wait_ticks(45)
	# holding A + double-tap Shift dashes left
	var before_sa=p.position
	await key(KEY_A,true)
	await double_tap(KEY_SHIFT)
	await key(KEY_A,false)
	for i in 26:await get_tree().physics_frame
	var dsa=p.position-before_sa
	check(dsa.x<-2.15 and dsa.x>-3.2 and absf(dsa.z)<0.6,"Shift double-tap while holding A dodges left (%.2f, %.2f)"%[dsa.x,dsa.z])
	await wait_ticks(45)
	# 4) no dodge while inside the RV / driving
	p.inside=true
	p.offset=Vector3(.24,.72,-1.16)
	p.velocity=Vector3.ZERO
	p.update_pose()
	await wait_ticks(4)
	var inside_start=p.position
	var started=p.start_dodge(0)
	await wait_ticks(8)
	check(!started and p.position.distance_to(inside_start)<0.08,"no dodge while inside the RV")
	# 5) can_dodge rejects while cooldown is active after a fresh dash
	p.inside=false
	p.position=Vector3(0.0,float(w.desert.height_at(0.0,55.0))+0.25,55.0)
	p.velocity=Vector3.ZERO
	p.grounded=true
	p.yaw=0.0
	p.update_pose()
	w.look=Vector2(0.0,0.0)
	p.dodge_cd=0.0
	await wait_ticks(6)
	var s1=p.start_dodge(1)
	var s2=p.start_dodge(0)
	check(s1 and !s2 and p.dodge_dir.x>0.9,"dodge right works and rejects a second dash during cooldown/active")
	print("DODGE TEST ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)
