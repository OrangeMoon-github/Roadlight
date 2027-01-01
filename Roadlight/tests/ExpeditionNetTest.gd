extends Node
## Two-process co-op scavenging expedition test (new loop: entry driver, physical cargo, exit zone, mouse gacha).
## host : godot --headless --fixed-fps 60 --path <proj> res://tests/ExpeditionNetTest.tscn -- host
## client: godot --headless --fixed-fps 60 --path <proj> res://tests/ExpeditionNetTest.tscn -- client
var w
var e
var host=false
var failed=false
const Inventory=preload("res://scripts/Inventory.gd")

func check(ok,msg):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",msg," [",("host" if host else "client"),"]")

func tick(n=1):
	for i in n:await get_tree().physics_frame

func wait_until(cond:Callable,ms:int=12000)->bool:
	var t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<ms:
		if cond.call():return true
		await tick(1)
	return bool(cond.call())

func keep_calm(p2=null,pin_pos=null,keep_time:=true):
	if is_instance_valid(p2) and pin_pos!=null:
		p2.inside=false
		p2.roof=false
		p2.climb=0.0
		p2.global_position=pin_pos
		p2.velocity=Vector3.ZERO
		p2.axes=Vector2.ZERO
		p2.update_pose()
	for pp in w.players.values():
		if !is_instance_valid(pp) or pp.downed:continue
		pp.life.hp=90.0
	if keep_time and e!=null and e.active and e.phase==e.COMBAT and !e.hunter_active and e.time_left<120.0:
		e.time_left=1200.0
	for en in w.combat.enemies:
		if is_instance_valid(en) and !en.dead:en.attack_cd=maxf(en.attack_cd,.6)

func add_host_cargo(kind:String,value:int,local:Vector3)->void:
	var l=e._make_loot(kind,Vector3.ZERO,value,"cargo")
	l.id=e.next_loot_id;e.next_loot_id+=1
	l.local=local
	l.pos=w.car.to_global(local)
	l.rot=Vector3.ZERO
	e.loot[l.id]=l
	e.loot_order.append(l.id)
	e.loot_nodes[l.id]=e._spawn_loot_node(kind,l.pos,l.rot)
	e._apply_node_state(l,e.loot_nodes[l.id])

func _ready():
	host="host" in OS.get_cmdline_user_args()
	SaveSystem.path="user://expnet3_%s_%d.json"%[("host" if host else "client"),OS.get_process_id()]
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	if host:await run_host()
	else:await run_client()
	print("EXPEDITION NET TEST DONE role=",("host" if host else "client")," failed=",failed)
	get_tree().quit(1 if failed else 0)

func run_host():
	w.menu("expedition_host")
	e=w.expedition
	await wait_until(func():return w.players.size()>=2,15000)
	check(w.players.size()>=2,"host opened co-op scavenging room and client joined")
	if w.players.size()<2:return
	await wait_until(func():return e.active and e.phase==e.ROUTE,6000)
	var p1=w.players[1]
	var p2=null
	for id in w.players.keys():
		if id!=1:p2=w.players[id]
	check(p1!=null and p2!=null and p1.driving() and p1.inside and p2.inside and !p2.driving(),"briefing seats host as driver and client inside the RV at the entrance")
	check(absf(w.car.global_position.z-e.ENTRY_Z)<.5,"RV starts at the entrance road")
	check(p1.life.items.size()==3 and p1.life.has_kind(5) and p1.life.launcher_ready(37) and p1.life.launcher_ready(30) and p2.life.items.size()==3 and p2.life.has_kind(5) and p2.life.launcher_ready(37) and p2.life.launcher_ready(30),"both crew start with both starter weapons")
	w.issue("exp_vote",0)
	await wait_until(func():return e.phase==e.COMBAT and e.loot.size()>=1 and e.enemy_ids.size()>=1,8000)
	check(e.phase==e.COMBAT and e.loot.size()==int(e.profile(0).loot),"host starts instance with %d loot piles"%e.loot.size())
	check(p1.driving() and p1.inside and p2.inside,"instance entry keeps host driving and client as passenger inside RV")
	var motion=w._motion_state()
	var size=var_to_bytes(motion).compress(FileAccess.COMPRESSION_DEFLATE).size()
	var full=var_to_bytes(e.pack_state()).compress(FileAccess.COMPRESSION_DEFLATE).size()
	check(w.ground_stock.size()==88 and motion.loot.is_empty() and size<full,"ground stock split off motion stream (%d vs %d bytes)"%[size,full])
	var entry_hold=Time.get_ticks_msec()
	while Time.get_ticks_msec()-entry_hold<650 or (!p2.field_active and Time.get_ticks_msec()-entry_hold<15000):
		keep_calm(p2,null)
		await tick(1)
	check(p2.field_active and p2.life.has_kind(5),"host authorizes remote field glove at RV")
	# Client sends intent. The host finds the victim and resolves the strike.
	var practice=e._ground(Vector2(0.,22.))
	var dummy=e._spawn_host_enemy("ram",practice+Vector3.FORWARD*1.45,false,0,2,false)
	dummy.freeze=true
	dummy.set_physics_process(false)
	var until=Time.get_ticks_msec()+6000
	while Time.get_ticks_msec()<until and dummy.hp==dummy.max_hp:
		keep_calm(p2,practice+Vector3.UP*.04)
		await tick(1)
	check(dummy.max_hp-dummy.hp==32. and dummy.get_meta("exp_attacker")==p2.peer,"host resolves remote stock strike once")
	until=Time.get_ticks_msec()+5500
	while Time.get_ticks_msec()<until and dummy.sticky<=0.:
		keep_calm(p2,practice+Vector3.UP*.04)
		await tick(1)
	check(dummy.sticky>0. and dummy.max_hp-dummy.hp>32.,"host resolves remote gel paint on the same target")
	check(e.district.packets.size()==5,"lakeside starts with five side contracts")
	dummy.global_position=p2.eye()+Vector3.FORWARD*4.4+Vector3.UP*.1
	dummy.break_side(false,Vector3.FORWARD)
	await tick(3)
	var body=w.combat.debris.back()
	body.freeze=true
	body.linear_velocity=Vector3.ZERO
	body.angular_velocity=Vector3.ZERO
	body.global_position=p2.eye()+p2.aim()*1.7
	until=Time.get_ticks_msec()+7000
	while Time.get_ticks_msec()<until and p2.held<0:
		keep_calm(p2,practice+Vector3.UP*.04)
		await tick(1)
	check(p2.held==body.get_meta("pid") and body.get_meta("holder")==p2.peer,"host locks detached part to client")
	body.freeze=false
	await tick(3)
	var hand=p2.courier.field_hand
	check(is_instance_valid(hand) and hand.visible and hand.tips.size()==5,"teammate sees five-finger glove holding the wreck")
	var hp=dummy.hp
	until=Time.get_ticks_msec()+4500
	while Time.get_ticks_msec()<until and dummy.hp==hp:
		keep_calm(p2,practice+Vector3.UP*.04)
		await tick(1)
	check(dummy.hp<hp and body.thrower==0 and dummy.get_meta("exp_attacker")==p2.peer and p2.held<0,"remote wreck throw deals host-authoritative damage")
	p2.field_active=false
	dummy.queue_free()
	# ---- small item pickup via client action queue ----
	var small=null
	for id in e.loot_order:
		if e.loot[id]!=null and String(e.loot[id].size)=="small":small=e.loot[id];break
	check(small!=null,"host has a small world item")
	var small_kind=String(small.kind)
	var small_inv=int(e.LOOT_DEFS[small_kind].inv)
	var small_pos=small.approach+Vector3.UP*.04
	var got_small=false
	var t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<16000:
		keep_calm(p2,small_pos)
		if !e.loot.has(small.id) and p2.life.has_kind(small_inv):got_small=true;break
		await tick(1)
	check(p2.crouched and p2.stance_hit.shape.height<1.3,"server validates crouching pickup")
	check(got_small and e._cargo_count()==0 and e.coins==0,"client picks a small item into backpack; it is not counted as car cargo")
	# ---- client discards small item inside RV -> becomes cargo, still unsettled ----
	p2.inside=true;p2.roof=false;p2.climb=0.0;p2.offset=Vector3(.2,.72,.5);p2.velocity=Vector3.ZERO;p2.update_pose()
	var dropped=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<14000:
		keep_calm(p2,null)
		if e._cargo_count()>=1 and !p2.life.has_kind(small_inv):dropped=true;break
		await tick(1)
	check(!p2.crouched,"vehicle entry resets stance")
	check(dropped and e.coins==0 and e.banked==0,"client discarding inside RV places small item on cargo floor without live settlement")
	# ---- large item: client carry and throw into RV ----
	var large=null
	for id in e.loot_order:
		if e.loot[id]!=null and String(e.loot[id].state)=="world" and String(e.loot[id].size)=="large":large=e.loot[id];break
	check(large!=null,"host has a large world item")
	var large_id=int(large.id)
	var large_val=int(large.value)
	var large_pos=large.approach+Vector3.UP*.04
	var carried=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<16000:
		keep_calm(p2,large_pos)
		if e.loot.has(large_id) and String(e.loot[large_id].state)=="carried" and int(e.loot[large_id].grabbed)==p2.peer:
			carried=true;break
		await tick(1)
	check(carried,"client glove lifts large item on host")
	var rv_spot=w.car.global_position+Vector3(3.4,float(w.desert.height_at(w.car.global_position.x+3.4,w.car.global_position.z))+0.15,0.0)
	large.pos=rv_spot+Vector3(0,.8,-1.1)
	e.movers[large_id].global_position=large.pos
	large.vel=Vector3.ZERO
	var tossed=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<16000:
		keep_calm(p2,rv_spot)
		if e.loot.has(large_id) and String(e.loot[large_id].state)=="cargo" and e.loot_nodes[large_id].get_parent()==w.car:
			tossed=true;break
		await tick(1)
	check(tossed and e._cargo_count()>=2 and e._cargo_total()>=large_val+int(Inventory.SMALL_VALUE[small_inv]),"client tosses large item into RV; cargo accumulates without settling")
	# ---- client manual scan ----
	var scan_loot=null
	for id in e.loot_order:
		if e.loot[id]!=null and String(e.loot[id].state)=="world":scan_loot=e.loot[id];break
	var scan_pos=scan_loot.approach+Vector3.UP*.04
	# guarantee at least one world item stays inside the scan radius even if queued early use actions pick something up
	var mark_lid=e.next_loot_id;e.next_loot_id+=1
	var mark_loot=e._make_loot("coil",scan_pos+Vector3(1.6,0.2,0.4),58,"world")
	mark_loot.id=mark_lid;mark_loot.rot=Vector3.ZERO
	e.loot[mark_lid]=mark_loot;e.loot_order.append(mark_lid)
	e.loot_nodes[mark_lid]=e._spawn_loot_node("coil",mark_loot.pos,mark_loot.rot)
	e.scan_cds.clear();e.scan_marks.clear()
	var scanned=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<14000:
		keep_calm(p2,scan_pos)
		if e.scan_marks.size()>0 and float(e.scan_cds.get(p2.peer,0.0))>0.0:scanned=true;break
		await tick(1)
	check(scanned,"client manual scan marks nearby items and starts cooldown on host")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<500:
		keep_calm(p2,scan_pos)
		await tick(1)
	# ---- tyrant spawn + ghost sync ----
	e.time_left=e.hunter_spawn_time()+.2
	await wait_until(func():return e.hunter_active,6000)
	var hunter=e.enemy_ids.get(e.hunter_id)
	check(e.hunter_active and hunter!=null and is_instance_valid(hunter) and hunter.invincible and hunter.tactics.kind=="tyrant","host spawns invincible tyrant in the final minute")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<900:
		keep_calm(p2,scan_pos,false)
		if is_instance_valid(hunter):hunter.attack_cd=.9
		await tick(1)
	await wait_until(func():return is_instance_valid(hunter) and hunter.tyrant_stagger>0.,5500)
	check(is_instance_valid(hunter) and hunter.tyrant_stagger>0.,"client projectile builds stagger on authority")
	# ---- host fills stagger threshold -> tyrant knocked down, synced to client ----
	if is_instance_valid(hunter):
		hunter.take_hit(hunter.global_position+Vector3(0,1,0),Vector3(0,0,-1),Vector3.ZERO,5.0,200.0,1.0,false)
	check(is_instance_valid(hunter) and hunter.tyrant_down_t>1.5,"host focused damage fills stagger and knocks the tyrant down")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<750:
		keep_calm(p2,scan_pos,false)
		if is_instance_valid(hunter):hunter.attack_cd=.9
		await tick(1)
	# ---- host sticky bomb lands by client, syncs puddle + slow debuff ----
	# Keep the blast ray off random dock walls. Wait in simulation ticks so the
	# trajectory is independent of the headless worker's wall-clock frame rate.
	scan_pos=e._ground(Vector2(0.,22.))+Vector3.UP*.1
	keep_calm(p2,scan_pos,false)
	var sb=preload("res://scripts/StickyBomb.gd").new()
	w.add_child(sb)
	var sgy=float(w.desert.height_at(scan_pos.x+.6,scan_pos.z+.6))
	sb.launch(w,p2.global_position+Vector3(0,2.0,0),Vector3(scan_pos.x+.6,sgy,scan_pos.z+.6))
	var sticky_synced=false
	for frame in 95:
		keep_calm(p2,scan_pos,false)
		if is_instance_valid(hunter):hunter.attack_cd=.9
		if p2.stick_t>0.0 and !e.sticky_bombs.is_empty():
			if is_instance_valid(sb) and sb.stage==1:sticky_synced=true;break
		await tick(1)
	check(sticky_synced and p2.stick_t>=3.0,"host sticky bomb lands near the client and applies slowing debuff")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<650:
		keep_calm(p2,scan_pos,false)
		if is_instance_valid(hunter):hunter.attack_cd=.9
		await tick(1)
	e._clear_sticky_all()
	e.time_left=1200.0
	# ---- downed host, client proximity revive ----
	p1.life.hp=0.0
	await wait_until(func():return p1.downed,5000)
	check(p1.downed and e.lives==2,"host down consumes one shared life")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<12000:
		keep_calm(p2,p1.global_position+Vector3(.45,0,0))
		if !p1.downed:break
		await tick(1)
	check(!p1.downed and e.lives==2,"client proximity revives the host")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<500:
		keep_calm(p2,null)
		await tick(1)
	# ---- exit settlement -> card draw offer ----
	add_host_cargo("heavy",e.quota+200,Vector3(0,.95,3.0))
	var expected_total=e._cargo_total()
	var expected_bonus=expected_total-e.quota
	w.car.global_position=e._exit_pos()
	for pp in [p1,p2]:
		pp.inside=true;pp.roof=false;pp.climb=0.0;pp.offset=Vector3(.22,.72,-.18);pp.velocity=Vector3.ZERO;pp.update_pose()
	await wait_until(func():return e.phase==e.DOCK,20000)
	check(e.phase==e.DOCK and e._cargo_total()==expected_total,"server holds cargo until sale")
	expected_bonus=e.stock_value()-e.quota
	var hold=Time.get_ticks_msec()
	while Time.get_ticks_msec()-hold<1100:await tick()
	w.issue("exp_service",0)
	w.issue("exp_service",30)
	await wait_until(func():return e.phase==e.REWARD,8000)
	check(e.phase==e.REWARD and e.last_settled==expected_total and e.coins==expected_bonus and e.offer.size()==3,"exit extraction settles cargo and draws three cards on host")
	check(e.view.mouse_filter==Control.MOUSE_FILTER_STOP,"host overlay switches to mouse selection during card draw")
	# wait client reroll
	var coins0=e.coins
	var offer0=str(e.offer[0].get("id",""))+str(e.offer[1].get("id",""))+str(e.offer[2].get("id",""))
	await wait_until(func():return e.phase==e.REWARD and e.coins==coins0-e.REROLL_COST and e.reward_picked==-1 and e.offer.size()==3,12000)
	var offer1=str(e.offer[0].get("id",""))+str(e.offer[1].get("id",""))+str(e.offer[2].get("id",""))
	check(e.coins==coins0-e.REROLL_COST and e.reward_picked==-1,"client mouse reroll refreshes the card offer on host")
	var card=e.offer[0].duplicate(true)
	await wait_until(func():return e.phase==e.REWARD and e.reward_picked==0,12000)
	check(e.reward_picked==0,"client mouse card click selects card 0 on host")
	var applied=false
	match String(card.get("cat","")):
		"item":
			applied=p2.life.has_kind(int(card.get("kind",31)))
		"weapon":
			applied=String(w.combat.parts.get(card.get("slot"),""))==String(card.get("part",""))
		"vehicle":
			applied=card.id in e.vehicles
		"furniture":
			applied=card.id in e.furniture
	check(applied,"selected card reward applies on host (%s · %s)"%[card.get("cat_label"),card.get("name")])
	await tick(24)
	await wait_until(func():return e.phase==e.ROUTE and e.trip==2 and e.quota==1500,12000)
	check(e.phase==e.ROUTE and e.trip==2 and e.quota==1500 and p1.driving() and p2.inside,"client mouse continue advances host to chapter 2 briefing at the entrance")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<700:await tick(1)
	w.issue("exp_leave",0)
	await wait_until(func():return !e.active,4000)
	check(!e.active and e.phase==e.OFF and e.loot.is_empty() and e.enemy_ids.is_empty(),"host ends run and clears loot/enemies")
	check(w.car.exp_turbo==1.0 and e.exit_node==null and e.reward_vis.is_empty(),"host cleans exit beacon, reward visuals and turbo")
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<500:await tick(1)
	check(w.desert.day_cycle_enabled,"host restored day cycle after leaving")

func run_client():
	w.menu("join")
	await wait_until(func():return w.active and w.players.get(multiplayer.get_unique_id())!=null,15000)
	var my_id=multiplayer.get_unique_id()
	check(w.active and w.players.get(my_id)!=null,"client joined scavenging room")
	if !w.active:return
	e=w.expedition
	await wait_until(func():return e.active and e.phase==e.ROUTE,12000)
	var p=w.players.get(my_id)
	check(e.active and e.phase==e.ROUTE and e.quota==1500 and e.lives==3,"client receives briefing state and quota")
	check(p.inside and !p.driving() and absf(w.car.global_position.z-e.ENTRY_Z)<.5,"client sits inside the RV at the entrance while host drives")
	check(p.life.items.size()==3 and p.life.has_kind(5) and p.life.launcher_ready(37) and p.life.launcher_ready(30),"client backpack starts with both starter weapons")
	check(!w.ui.clock_panel.visible and !w.desert.day_cycle_enabled,"client switches to expedition night UI")
	w.issue("exp_vote",1)
	await wait_until(func():return e.phase==e.COMBAT and !e.loot.is_empty() and !e.ghosts.is_empty(),12000)
	check(e.phase==e.COMBAT and e.stage==0 and e.loot.size()==int(e.profile(0).loot),"tie follows host vote, client spawns synced loot visuals (%d)"%e.loot.size())
	check(e.exit_node!=null and is_instance_valid(e.exit_node),"client builds the exit zone beacon")
	check(p.inside and !p.driving() and !w.combat.cannon_active,"client stays inside the RV with weapon stowed at entry")
	var no_hl=true
	for id in e.loot_nodes.keys():
		var n=e.loot_nodes[id]
		if n.has_meta("ring") or n.has_meta("beam") or n.has_meta("core"):no_hl=false
	check(no_hl,"client loot models have no highlight markers")
	var input=InputEventKey.new()
	input.pressed=true
	input.keycode=KEY_J
	w.combat.ink.input(w.combat,p,input)
	check(w.combat.ink.opened(),"client opens rack in parked RV")
	input.keycode=KEY_G
	w.combat.ink.input(w.combat,p,input)
	await wait_until(func():return p.life.has_kind(5),8000)
	check(p.life.has_kind(5),"client gets field glove from rack")
	await wait_until(func():return !p.inside,6000)
	w.look=Vector2(0.,-.03)
	w.combat.set_cannon(true)
	await wait_until(func():return w.combat.cannon_active,2500)
	check(w.combat.bash(p),"client starts predicted stock animation")
	await wait_until(func():return w.combat.bash_impact>0.,4000)
	check(w.combat.bash_impact>0.,"client receives confirmed melee impact")
	w.paint_request.rpc_id(1,Vector3(0.,-.35,-1.).normalized(),37,2,true)
	await wait_until(func():return !w.combat.ink.surface.stamps.is_empty(),3000)
	check(!w.combat.ink.surface.stamps.is_empty(),"client sees paint confirmed by host")
	check(e.district.packets.size()==5,"client receives five lakeside contracts")
	await wait_until(func():return !w.combat.debris.is_empty(),4000)
	# The replica initially appears at the detached shoulder. Wait for the
	# host's placement, then aim just like normal client input (disabled in auto_test).
	await wait_until(func():return w.combat.debris.any(func(b):return b.global_position.distance_to(p.eye())<2. and b.global_position.distance_to(b.target.origin)<.04),3500)
	if !w.combat.debris.is_empty():
		var to_part=p.eye().direction_to(w.combat.debris.back().global_position)
		w.look=Vector2(atan2(-to_part.x,-to_part.z),asin(to_part.y))
		w.input_state(p,Vector2.ZERO,w.look,false)
	var wreck_hit=preload("res://scripts/GravityGun.gd").pick(p)
	check(wreck_hit.get("id",-1)>=1000000,"client reticle intersects the synced wreck")
	input.keycode=KEY_E
	w._unhandled_input(input)
	check(w.direct_field,"E reaches for wreck directly from weapon")
	await wait_until(func():return p.held>=1000000,5000)
	check(p.held>=1000000 and w.combat.debris.any(func(b):return b.get_meta("pid")==p.held and b.get_meta("holder")==p.peer and b.freeze),"client sees own grab of frozen replica")
	await tick(12)
	check(w.direct_field and w.gun.visible and w.gun.tension>.25 and w.flux.visible,"replica grip drives the local hand and trails")
	w.issue("throw",0)
	await wait_until(func():return p.held<0 and !w.direct_field and w.combat.cannon_active,6000)
	check(p.held<0 and !w.direct_field and w.combat.cannon_active,"client releases wreck and resumes weapon")
	w.issue("crouch",0)
	await wait_until(func():return p.crouched and p.duck>.9,5000)
	check(p.crouched and p.eye().y-p.global_position.y<1.2,"client receives lowered camera and capsule")
	# small item pickup via E action queue (host may already have removed the target before we poll)
	var small_inv=0
	var next_use=0
	var picked=false
	var t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<16000:
		if p.life.items.size()>3:
			for row in p.life.items:
				if int(row[0]) in range(31,37):small_inv=int(row[0])
			if small_inv>0:
				picked=true;break
		if Time.get_ticks_msec()>=next_use and !e.nearest_pickup(my_id).is_empty():
			w.issue("use",0)
			next_use=Time.get_ticks_msec()+300
		await tick(1)
	check(picked and small_inv>0 and e._cargo_count()==0 and e.coins==0,"client picks small item into backpack through host action queue")
	# client discards it inside RV via inventory command
	next_use=0
	var dropped=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<16000:
		var idx=-1
		for i in p.life.items.size():
			if int(p.life.items[i][0])==small_inv:idx=i;break
		if idx>=0 and Time.get_ticks_msec()>=next_use:
			var code=Inventory.command(0,0,0,p.life.items[idx],0,0)
			w.issue("discard",code)
			next_use=Time.get_ticks_msec()+120
		if e._cargo_count()>=1 and !p.life.has_kind(small_inv):
			dropped=true;break
		await tick(1)
	check(!p.crouched,"vehicle entry resets stance")
	check(dropped and e.coins==0 and e.banked==0,"client discards backpack item into RV cargo without immediate settlement")
	# large item carried + tossed
	var large_id=-1;var large_inv_kind=""
	for id in e.loot_order:
		var l=e.loot[id]
		if l!=null and String(l.state)=="world" and String(l.size)=="large":
			large_id=int(id);large_inv_kind=String(l.kind);break
	check(large_id>=0,"client sees a large loot target")
	next_use=0
	var carried=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<16000:
		if e.loot.has(large_id) and String(e.loot[large_id].state)=="carried" and int(e.loot[large_id].grabbed)==my_id:
			carried=true;break
		if Time.get_ticks_msec()>=next_use and e.nearest_pickup(my_id).get("id",-1)==large_id:
			var item=e.loot[large_id]
			var axis=p.eye().direction_to(item.pos+Vector3.UP*e.SIZES[item.kind].y*.5)
			w.look=Vector2(atan2(-axis.x,-axis.z),asin(axis.y))
			w.input_state(p,Vector2.ZERO,w.look,false)
			input.keycode=KEY_E
			w._unhandled_input(input)
			w._unhandled_input(input) # duplicate lift cannot release or throw
			next_use=Time.get_ticks_msec()+300
		await tick(1)
	check(carried and e.carried_id(my_id)==large_id and p.hauling and e.loot_nodes[large_id].visible,"client sees carried prop and synchronized stance")
	next_use=0
	var in_car=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<16000:
		if e.loot.has(large_id) and String(e.loot[large_id].state)=="cargo" and e.loot_nodes.has(large_id) and e.loot_nodes[large_id].get_parent()==w.car:
			in_car=true;break
		if Time.get_ticks_msec()>=next_use and e._near_rv(p) and p.hauling:
			var stow=InputEventMouseButton.new()
			stow.button_index=MOUSE_BUTTON_LEFT
			stow.pressed=true
			w._unhandled_input(stow)
			next_use=Time.get_ticks_msec()+300
		await tick(1)
	check(in_car and e._cargo_count()>=2,"client toss into RV syncs as car cargo attached under the RV")
	# manual scan
	next_use=0
	var scan_ok=false
	t0=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<14000:
		if e.scan_marks.size()>0 and float(e.scan_cds.get(my_id,0.0))>0.0:
			scan_ok=true;break
		if Time.get_ticks_msec()>=next_use:
			w.issue("scan",0)
			next_use=Time.get_ticks_msec()+160
		await tick(1)
	check(scan_ok,"client scan action syncs scan marks, pulse and cooldown")
	# tyrant ghost
	await wait_until(func():return e.hunter_active,12000)
	var hg=false
	for id in e.ghosts.keys():
		var g=e.ghosts[id]
		if is_instance_valid(g) and g.invincible and g.tactics.kind=="tyrant":hg=true
	check(e.hunter_active and hg,"client receives invincible tyrant ghost and warning state")
	if hg:
		var tyrant=e.ghosts[e.hunter_id]
		e.client_fire_hit(tyrant,tyrant.global_position,Vector3.UP,Vector3.FORWARD,Vector3.ZERO,30.,30.,1.,false,"open","hand","plain","")
	# synced tyrant knockdown state + collapsed pose
	var down_sync=false
	var down_deadline=Time.get_ticks_msec()+6500
	while Time.get_ticks_msec()<down_deadline:
		for id in e.ghosts.keys():
			var g=e.ghosts[id]
			if is_instance_valid(g) and g.invincible and g.tyrant_down_t>0.0 and g.visual!=null and g.visual.rotation.x<-.3:
				down_sync=true
				break
		if down_sync:break
		await tick(1)
	check(down_sync,"client sees synced tyrant knockdown timer and collapsed pose")
	# synced sticky puddle + slow debuff
	var sticky_client=false
	var sticky_deadline=Time.get_ticks_msec()+12500
	while Time.get_ticks_msec()<sticky_deadline:
		if p.stick_t>0.0:
			for sid in e.remote_sticky.keys():
				var rb=e.remote_sticky[sid]
				if is_instance_valid(rb) and rb.stage==1 and rb.puddle.visible and !rb.orb.visible:
					sticky_client=true
					break
		if sticky_client:break
		await tick(1)
	check(sticky_client and p.stick_t>0.0,"client sees synced sticky puddle visuals and its own sticky slow debuff")
	# host down / revive sync
	var p1=w.players.get(1)
	await wait_until(func():return p1!=null and p1.downed and e.lives==2,12000)
	check(p1!=null and p1.downed and e.lives==2,"client sees host downed and shared life decremented")
	await wait_until(func():return p1!=null and !p1.downed,12000)
	check(p1!=null and !p1.downed,"client sees host revived by proximity")
	# reward offer synced + mouse reroll / pick / continue
	await wait_until(func():return e.phase==e.DOCK,23000)
	check(e.phase==e.DOCK and e._cargo_count()>0 and e.sales==0,"client sees dock before sale")
	await wait_until(func():return e.phase==e.REWARD and e.offer.size()==3,14000)
	check(e.phase==e.REWARD and e.reward_picked==-1 and e.coins==e.last_bonus and e.sales-e.quota==e.last_bonus,"client receives settlement result, wallet and three-card offer")
	check(e.view.mouse_filter==Control.MOUSE_FILTER_STOP,"client card draw enables mouse selection layer")
	await tick(20)
	var sc=minf(e.view.size.x/1130.,e.view.size.y/650.)
	var coins0=e.coins
	var offer0=str(e.offer[0].get("id",""))+str(e.offer[1].get("id",""))+str(e.offer[2].get("id",""))
	var rr=e.view._reroll_rect().get_center()
	var rp=e.view.size*.5+rr*sc
	var mm=InputEventMouseMotion.new();mm.position=rp;e.view._gui_input(mm)
	var mb=InputEventMouseButton.new();mb.button_index=MOUSE_BUTTON_LEFT;mb.pressed=true;mb.position=rp;e.view._gui_input(mb)
	await wait_until(func():return e.coins==coins0-e.REROLL_COST and e.reward_picked==-1,12000)
	var offer1=str(e.offer[0].get("id",""))+str(e.offer[1].get("id",""))+str(e.offer[2].get("id",""))
	check(e.coins==coins0-e.REROLL_COST and e.reward_picked==-1,"client mouse reroll works via action queue")
	var hold_r=Time.get_ticks_msec()
	while Time.get_ticks_msec()-hold_r<350:await tick(1)
	var card=e.offer[0].duplicate(true)
	var c0=e.view._card_rect(0).get_center()
	var cp=e.view.size*.5+c0*sc
	var mm2=InputEventMouseMotion.new();mm2.position=cp;e.view._gui_input(mm2)
	check(e.view.hover_card==0,"client mouse hover highlights a card")
	var mb2=InputEventMouseButton.new();mb2.button_index=MOUSE_BUTTON_LEFT;mb2.pressed=true;mb2.position=cp;e.view._gui_input(mb2)
	await wait_until(func():return e.reward_picked==0,12000)
	check(e.reward_picked==0,"client mouse click selects a card")
	await tick(6)
	var applied=false
	for wait_i in 12:
		match String(card.get("cat","")):
			"item":
				applied=p.life.has_kind(int(card.get("kind",31)))
			"weapon":
				applied=String(w.combat.parts.get(card.get("slot"),""))==String(card.get("part",""))
			"vehicle":
				applied=card.id in e.vehicles
			"furniture":
				applied=card.id in e.furniture
		if applied:break
		await tick(2)
	check(applied,"client sees selected reward applied (%s · %s)"%[card.get("cat_label"),card.get("name")])
	var hold_p=Time.get_ticks_msec()
	while Time.get_ticks_msec()-hold_p<350:await tick(1)
	var cont=e.view._continue_rect().get_center()
	var csp=e.view.size*.5+cont*sc
	var mm3=InputEventMouseMotion.new();mm3.position=csp;e.view._gui_input(mm3)
	var mb3=InputEventMouseButton.new();mb3.button_index=MOUSE_BUTTON_LEFT;mb3.pressed=true;mb3.position=csp;e.view._gui_input(mb3)
	await wait_until(func():return e.phase==e.ROUTE and e.trip==2 and e.quota==1500,12000)
	check(e.phase==e.ROUTE and e.trip==2 and e.quota==1500 and p.inside and !p.driving(),"client mouse continue enters chapter 2 briefing at the entrance")
	await wait_until(func():return !e.active,12000)
	var settle=Time.get_ticks_msec()
	while Time.get_ticks_msec()-settle<180:await tick(1)
	check(!e.active and !e.view.visible,"client exits overlay when host ends run")
	check(e.loot.is_empty() and e.loot_nodes.is_empty() and e.ghosts.is_empty() and e.exit_node==null and e.reward_vis.is_empty(),"client clears loot, ghosts, exit beacon and reward visuals")
	check(e.view.mouse_filter==Control.MOUSE_FILTER_IGNORE,"client releases modal mouse input on exit")
