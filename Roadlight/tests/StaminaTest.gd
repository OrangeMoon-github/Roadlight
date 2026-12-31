extends Node
var w
var p
var failed=false

func check(ok,msg):
	if ok:print("PASS ",msg)
	else:
		failed=true
		print("FAIL ",msg," stamina=",p.stamina," food=",p.life.food," bar=",w.ui.stamina_bar.visible," hold=",w.ui.stamina_hold)

func tick(n=1):
	for i in n:await get_tree().physics_frame

func pframes(n=1):
	for i in n:await get_tree().process_frame

func _ready():
	SaveSystem.path="user://stamina_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	await tick(16)
	await pframes(6)
	# clean minimal HUD
	check(!w.ui.left_panel.visible and !w.ui.stats_panel.visible and !w.ui.haul_label.visible,"persistent location/fuel/weight clutter is hidden")
	check(w.ui.clock_panel.visible,"only the compact clock remains top-right in free road")
	check(!w.ui.prompt.visible,"idle control-hint bar stays hidden")
	check(!w.ui.stamina_bar.visible,"stamina gauge starts hidden while full")
	# place on foot outside
	p.inside=false;p.roof=false;p.sleeping=false;p.climb=0;p.held=-1;p.hammer=false;p.gear=-1;p.wire_tool=false
	p.velocity=Vector3.ZERO
	p.position=Vector3(0.0,float(w.desert.height_at(0.0,60.0))+0.22,60.0)
	p.yaw=0.0;p.pitch=0.0;p.grounded=true;p.update_pose()
	w.look=Vector2.ZERO
	await tick(10)
	# sprint drains stamina (not food) and shows the bottom-centre bar
	var food0=p.life.food
	p.axes=Vector2(0.0,-1.0)
	p.running=true
	await tick(42)
	await pframes(4)
	check(p.stamina<90.0 and p.stamina>20.0,"sprinting drains the stamina gauge (%.1f)"%p.stamina)
	check(is_equal_approx(p.life.food,food0) and is_equal_approx(p.life.food,90.0),"food/体力 value no longer drains or costs stamina")
	check(w.ui.stamina_bar.visible and w.ui.stamina_bar.alpha>0.2,"stamina gauge appears while consuming stamina")
	check(w.ui.stamina_bar.ratio<p.stamina/100.0+0.02 and w.ui.stamina_bar.ratio<0.95,"gauge tracks current stamina proportion")
	var low=p.stamina
	# release: recovers, bar stays through recovery then fades out when full
	p.axes=Vector2.ZERO
	p.running=false
	await tick(30)
	await pframes(3)
	check(p.stamina>low+2.5,"stamina recovers after sprinting stops (%.1f -> %.1f)"%[low,p.stamina])
	check(w.ui.stamina_bar.visible,"gauge stays visible while recovering")
	for i in 420:
		await tick(1)
		if p.stamina>=99.9:break
	await tick(12)
	await pframes(4)
	check(p.stamina>=99.9,"stamina returns to full")
	var still_visible=w.ui.stamina_bar.visible
	await tick(110)
	await pframes(4)
	check(!w.ui.stamina_bar.visible and w.ui.stamina_hold<=0.0,"gauge fades out after stamina is full again")
	# jump costs stamina only
	p.stamina=100.0;p.stamina_exhausted=false;p.stamina_recover_delay=0.0
	p.grounded=true;p.was_grounded=true;p.coyote=0.14
	var food_before=p.life.food
	p.jump()
	await tick(4)
	check(p.stamina<93.0 and p.stamina>80.0,"jump spends stamina (%.1f)"%p.stamina)
	check(is_equal_approx(p.life.food,food_before),"jump no longer spends food")
	await tick(80)
	# dodge costs stamina
	p.stamina=80.0;p.stamina_exhausted=false;p.stamina_recover_delay=0.0;p.dodge_cd=0.0;p.dodge_t=0.0;p.grounded=true
	var ok=p.start_dodge_local(Vector3(-1,0,0))
	check(ok and p.stamina<=65.0,"dodge spends stamina (%.1f)"%p.stamina)
	await tick(10)
	p.velocity=Vector3.ZERO;p.axes=Vector2.ZERO;p.running=false
	# exhaustion blocks sprint until recovered threshold
	p.stamina=2.0;p.stamina_exhausted=false;p.stamina_recover_delay=0.0;p.grounded=true
	p.axes=Vector2(0,-1);p.running=true
	await tick(16)
	check(p.stamina_exhausted and p.stamina<=0.1,"stamina exhaustion triggers at zero")
	p.axes=Vector2.ZERO;p.running=false
	await tick(80)
	check(!p.stamina_exhausted and p.stamina>=25.0,"exhaustion clears after recovering past threshold (%.1f)"%p.stamina)
	p.inside=true;p.roof=false;p.stamina=40.0;p.stamina_exhausted=false;p.stamina_recover_delay=0.5;p.offset=Vector3(.22,.72,-.18);p.update_pose()
	await tick(45)
	await pframes(3)
	check(p.stamina>55.0 and w.ui.stamina_bar.visible,"stamina recovers inside the RV and keeps the bottom gauge visible while refilling (%.1f)"%p.stamina)
	p.inside=false
	print("STAMINA TEST ","FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)
