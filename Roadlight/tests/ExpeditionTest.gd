extends Node
var w
var e
var p
var failed=false
var keep_time=true

func check(ok,msg):
	if ok:print("PASS ",msg)
	else:
		failed=true
		print("FAIL ",msg," phase=",e.phase if e else -1," stage=",e.stage if e else -1)

func tick(n=1):
	for i in n:
		await get_tree().physics_frame
		if keep_time and e!=null and e.active:
			if e.phase==e.COMBAT and e.time_left<110.0 and (not e.hunter_active):
				e.time_left=1200.0
			elif e.phase!=e.COMBAT:
				e.time_left=maxf(e.time_left,100.0)

func lift(l):
	var axis=p.eye().direction_to(l.pos+Vector3.UP*e.SIZES[l.kind].y*.5)
	w.look=Vector2(atan2(-axis.x,-axis.z),asin(axis.y))
	w.input_state(p,Vector2.ZERO,w.look,false)
	await press(KEY_E)
	await tick(2)

func press(key):
	var ev=InputEventKey.new()
	ev.keycode=key
	ev.pressed=true
	w._unhandled_input(ev)
	await tick(2)

func place_outside(pos:Vector3,yaw:=0.0):
	p.inside=false;p.roof=false;p.sleeping=false;p.climb=0.0;p.held=-1;p.hammer=false;p.wire_tool=false;p.gear=-1;p.cook=[]
	if w.car.driver==p.peer:w.car.driver=0
	p.velocity=Vector3.ZERO;p.axes=Vector2.ZERO;p.running=false
	p.position=pos;p.yaw=yaw;p.pitch=-.02;p.grounded=true
	p.update_pose()

func add_loot(kind:String,pos:Vector3,value:=-1,state:String="world")->Dictionary:
	var def:Dictionary=e.LOOT_DEFS[kind]
	var v=value if value>=0 else (int(def.value) if String(def.size)=="small" else int(round((int(def.vmin)+int(def.vmax))*.5)))
	var id=e.next_loot_id
	e.next_loot_id+=1
	var l=e._make_loot(kind,pos,v,state)
	l.id=id
	if state=="cargo":
		l.local=w.car.to_local(pos) if pos.y<2.2 else pos
		pos=w.car.to_global(l.local)
		l.pos=pos
	loot_add(l)
	return l

func loot_add(l):
	e.loot[l.id]=l
	e.loot_order.append(l.id)
	e.loot_nodes[l.id]=e._spawn_loot_node(l.kind,l.pos,l.rot)
	e._apply_node_state(l,e.loot_nodes[l.id])

func add_cargo(kind:String,value:int,local:Vector3)->Dictionary:
	var l=e._make_loot(kind,Vector3.ZERO,value,"cargo")
	l.id=e.next_loot_id;e.next_loot_id+=1
	l.local=local
	l.pos=w.car.to_global(local)
	l.rot=Vector3.ZERO
	e.loot[l.id]=l
	e.loot_order.append(l.id)
	e.loot_nodes[l.id]=e._spawn_loot_node(kind,l.pos,l.rot)
	e._apply_node_state(l,e.loot_nodes[l.id])
	return l

func add_item(kind:int)->bool:
	return p.life.add(int(kind))

func find_card(id:String)->Dictionary:
	for c in preload("res://scripts/ExpeditionRewards.gd").ITEM_CARDS:
		if c.id==id:return c.duplicate(true)
	for c in preload("res://scripts/ExpeditionRewards.gd").VEHICLE_CARDS:
		if c.id==id:return c.duplicate(true)
	for c in preload("res://scripts/ExpeditionRewards.gd").FURNITURE_CARDS:
		if c.id==id:return c.duplicate(true)
	return {}

func screen_pos(v:Control,overlay_pt:Vector2)->Vector2:
	var sc=minf(v.size.x/1130.,v.size.y/650.)
	return v.size*.5+overlay_pt*sc

func mouse_click(v:Control,overlay_pt:Vector2):
	var sp=screen_pos(v,overlay_pt)
	var mm=InputEventMouseMotion.new();mm.position=sp
	v._gui_input(mm)
	var mb=InputEventMouseButton.new();mb.button_index=MOUSE_BUTTON_LEFT;mb.pressed=true;mb.position=sp
	v._gui_input(mb)

func _ready():
	SaveSystem.path="user://expedition3_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	var block=PackedByteArray()
	block.resize(w.MOTION_BLOCK)
	block.fill(17)
	var tail=PackedByteArray([2,4])
	check(w._join_motion(3,1,2,tail).is_empty() and w._join_motion(3,1,2,tail).is_empty(),"a duplicate fragment cannot complete a tick")
	w._join_motion(2,0,2,block)
	check(w._join_motion(3,0,2,block)==block+tail and w.inflight.is_empty(),"reverse assembly drops older incomplete ticks")
	w.snapshot_id=3
	check(w._join_motion(3,0,1,tail).is_empty(),"stale snapshot ignored")
	w.snapshot_id=-1
	await get_tree().process_frame
	check(w.ui.exp_options.size()==2,"title exposes solo/host night-tide expedition buttons")
	var before_tod=w.desert.day_hour
	var before_cycle=w.desert.day_cycle_enabled
	w.menu("expedition_solo")
	e=w.expedition
	p=w.players[1]
	await tick(10)
	check(e.active and e.phase==e.ROUTE,"expedition opens on the briefing screen")
	check(e.quota==1500 and is_equal_approx(e.time_limit,1800.0) and e.lives==3,"cycle 1 sets quota $1500, 1800s and 3 lives")
	check(absf(w.desert.day_hour-21.6)<.05 and !w.desert.day_cycle_enabled,"expedition switches to cold night")
	check(!w.ui.left_panel.visible and !w.ui.stats_panel.visible and !w.ui.haul_label.visible and !w.ui.clock_panel.visible,"cluttered free-road HUD hidden during expedition")
	# entry: one driver, everyone in RV; basic launcher only; basic weapon parts
	check(absf(w.car.global_position.z-e.ENTRY_Z)<.5 and p.driving() and p.inside,"briefing places RV at the entrance with host in the driver seat")
	check(p.life.items.size()==3 and p.life.has_kind(5) and p.life.launcher_ready(37) and p.life.launcher_ready(30),"backpack starts with paint and potato weapons")
	check(w.combat.parts==preload("res://scripts/WeaponParts.gd").DEFAULTS,"launcher starts from the default basic configuration")
	await press(KEY_TAB)
	check(!w.tablet.opened and !w.world_map.can_open(),"briefing modal captures keys and locks the map")
	await press(KEY_1)
	await tick(6)
	check(e.phase==e.COMBAT,"pressing 1 starts the scavenging run")
	check(e.edge_info(Vector3(-445,0,-133),5.).x>26.,"harbour inside playable area")
	check_access()
	var map_key=InputEventKey.new()
	map_key.keycode=KEY_M
	map_key.pressed=true
	Input.parse_input_event(map_key)
	await tick(5)
	check(e.view._chart().get_width()>100,"local map samples terrain")
	map_key.pressed=false
	Input.parse_input_event(map_key)
	await tick(2)
	var before=w.car.position
	var pos=e.CENTERS[0]+e.HALF[0]
	w.car.position=Vector3(pos.x+50.,0.,pos.y+20.)
	w.car.speed=-10.
	e.enforce_bounds()
	check(e.edge_info(w.car.position,5.).x>=-.001 and w.car.speed==0.,"clamp vehicle at corner and stop outward speed")
	w.car.speed=4.
	e.enforce_bounds()
	check(w.car.speed==4.,"inward motion remains possible")
	w.car.speed=0.
	w.car.position=before
	p.inside=false
	p.position=Vector3(pos.x+2.,0.,before.z)
	p.velocity=Vector3(7.,1.,4.)
	e.enforce_bounds()
	e._boundary_frame()
	check(e.edge_info(p.position,.48).x>=-.001 and p.velocity.is_equal_approx(Vector3(0.,1.,4.)) and is_instance_valid(e.boundary_node),"on foot the edge blocks only outward travel and shows markers")
	p.inside=true
	p.velocity=Vector3.ZERO
	p.update_pose()
	e._boundary_frame()
	check(e.boundary_node==null,"edge markers disappear after returning")
	var info=e.edge_info(before,5.)
	check(info.x>30.,"no warning at entry")
	check(p.inside and p.driving() and absf(w.car.global_position.z-e.ENTRY_Z)<.5,"instance starts with RV at the entrance and host still driving")
	check(!w.combat.cannon_active,"weapon stays stowed while driving")
	check(e.exit_node!=null and is_instance_valid(e.exit_node),"exit zone beacon is created at the exit")
	check(e.loot.size()==int(e.profile(0).loot),"map scatters dozens of loot piles (%d)"%e.loot.size())
	var small_n=0;var large_n=0;var no_highlight=true;var models_ok=true;var kinds={}
	for id in e.loot_order:
		var l=e.loot[id]
		if String(l.size)=="small":small_n+=1
		else:large_n+=1
		kinds[l.kind]=true
		var node=e.loot_nodes[id]
		if !is_instance_valid(node) or node.get_child_count()==0:models_ok=false
		if node.has_meta("ring") or node.has_meta("beam") or node.has_meta("core"):no_highlight=false
	check(small_n>0 and large_n>0,"loot includes both small backpack items and large hand-carried items (%d/%d)"%[small_n,large_n])
	check(kinds.size()>=6,"loot spreads across many value/effect types")
	check(no_highlight and models_ok,"loot has plain models with no highlight ring/beam/core markers")
	check(e.risk(0)==2 and e.risk(1)==0 and e.risk(2)==1 and e.profile(0).yield_pct==165,"area determines tier, reward, and largest map")
	var sites={}
	for item in e.loot.values():sites[item.get("site","")]=true
	check(!sites.has("") and sites.size()>=10 and sites.has("clinic") and sites.has("boat"),"authored supply sites "+str(sites.keys()))
	var deliveries={}
	for l in e.loot.values():
		if l.has("block"):deliveries[l.block]=deliveries.get(l.block,0)+1
	check(deliveries.size()>=10,"lakeside delivery blocks "+str(deliveries))
	var first=e.loot.values()[0]
	check(e._bearing(first.pos,16.)==Vector2.ZERO,"nearby stock suppresses directional echo")
	var void_pt=first.pos+Vector3.RIGHT*44.
	for item in e.loot.values():
		if item.pos.x+44.>void_pt.x:void_pt=item.pos+Vector3.RIGHT*44.
	check(e._bearing(void_pt,16.).x<-.8 and e._bearing(void_pt+Vector3.RIGHT*60.,16.)==Vector2.ZERO,"empty scans offer only a short-range bearing")
	var patrol_ok=e.enemy_ids.size()>=33
	var launch_ready=false
	var flanker=false
	for id in e.enemy_ids.keys():
		var en=e.enemy_ids[id]
		if !is_instance_valid(en) or en.tactics.patrol_points.is_empty():patrol_ok=false
		if en.tactics.vehicle and en.tactics._can_launch():launch_ready=true
		if en.tactics.kind=="runner":flanker=en.move_speed_max>4. and en.move_speed_max<4.6 and en.tactics.damage_mult>1.6 and en.max_hp<90.
	check(launch_ready and flanker,"transport can deploy above eight enemies and runners hit harder without spongy HP")
	check(patrol_ok,"patrol squads spawn on the map (%d enemies)"%e.enemy_ids.size())
	await tick(20)
	var idle_scan=false
	for id in e.enemy_ids.keys():
		var en=e.enemy_ids[id]
		if is_instance_valid(en) and en.tactics.radar.moving:idle_scan=true
	check(!idle_scan,"idle patrols do not project search scan cones")
	# isolate functional tests from wandering squads
	e._clear_host_world()
	await tick(2)
	await check_battle()
	await check_bash()
	await check_paint()
	await check_stealth()
	# ---------- small item: pick into backpack, drop from backpack, throw into RV ----------
	var small=null
	for id in e.loot_order:
		if e.loot[id]!=null and String(e.loot[id].size)=="small":small=e.loot[id];break
	check(small!=null,"found a small world item")
	var small_inv=int(e.LOOT_DEFS[small.kind].inv)
	place_outside(small.approach+Vector3.UP*.04)
	await tick(3)
	await press(KEY_E)
	await tick(3)
	check(!e.loot.has(small.id) and p.life.has_kind(small_inv),"E puts a small item into the backpack")
	check(e._cargo_count()==0 and e._cargo_total()==0 and e.banked==0,"items in the backpack do not count as car cargo")
	# discard outside far from RV -> world drop
	place_outside(Vector3(0.0,float(w.desert.height_at(0.0,30.0))+0.1,30.0))
	await tick(3)
	var idx=-1
	for i in p.life.items.size():
		if p.life.items[i][0]==small_inv:idx=i;break
	var code=preload("res://scripts/Inventory.gd").command(0,0,0,p.life.items[idx],0,0)
	w.item_command(p,"discard",code)
	await tick(3)
	var dropped=null
	for id in e.loot_order:
		var l=e.loot[id]
		if l!=null and String(l.state)=="world" and String(l.kind)==small.kind:dropped=l
	check(dropped!=null and !p.life.has_kind(small_inv),"backpack discard drops a small item in front of the player")
	if dropped!=null:
		place_outside(dropped.pos+Vector3(0.9,0.05,0))
		await tick(3)
		await press(KEY_E)
		await tick(3)
		check(p.life.has_kind(small_inv),"dropped small item can be picked back into the backpack")
	# discard inside RV -> cargo on floor (counts at settlement, not live)
	w.car.driver=0
	p.inside=true;p.roof=false;p.climb=0.0;p.offset=Vector3(.2,.72,.5);p.velocity=Vector3.ZERO;p.update_pose()
	await tick(3)
	var idx2=-1
	for i in p.life.items.size():
		if p.life.items[i][0]==small_inv:idx2=i;break
	var code2=preload("res://scripts/Inventory.gd").command(0,0,0,p.life.items[idx2],0,0)
	w.item_command(p,"discard",code2)
	await tick(4)
	check(!p.life.has_kind(small_inv) and e._cargo_count()==1,"discarding small item inside RV places it as car cargo")
	check(e._cargo_total()==int(preload("res://scripts/Inventory.gd").SMALL_VALUE[small_inv]) and e.banked==0 and e.coins==0,"car cargo value is not settled immediately (banked/coins stay 0)")
	# ---------- large item: carry, drop, pick, toss into RV ----------
	var large=null
	for id in e.loot_order:
		if e.loot[id]!=null and String(e.loot[id].state)=="world" and String(e.loot[id].size)=="large":large=e.loot[id];break
	check(large!=null,"found a large world item")
	if large!=null:
		var lvid=large.id
		var lv=int(large.value)
		place_outside(large.approach+Vector3.UP*.04)
		await tick(3)
		w.combat.set_cannon(true)
		check(!p.field_active and !w.gun.visible,"glove stays stowed before contextual reach")
		await lift(large)
		check(w.direct_field and w.gun.visible and !w.combat.cannon_active and w.flux.lens.visible,"hold E pulls salvage with refraction and stows weapon")
		check(e.carried_id(p.peer)==lvid and String(e.loot[lvid].state)=="carried","aim and hold E to lift salvage")
		check(e.loot_nodes[lvid].visible and e.movers.has(lvid) and p.hauling,"held prop has real swept volume")
		# Teleport the player AND body together to an unobstructed test strip.
		var clear=e._ground(Vector2(0.,30.))
		place_outside(clear)
		large.pos=clear+Vector3(0.,.74,-1.15)
		large.vel=Vector3.ZERO
		e.movers[lvid].global_position=large.pos
		var before_n=e._cargo_count()
		var release=InputEventKey.new()
		release.keycode=KEY_E
		release.pressed=false
		w._unhandled_input(release)
		await tick(3)
		check(!p.hauling and large.state=="loose" and large.vel.y<0.,"release E lets gravity take over")
		await tick(44)
		check(large.state=="world" and large.hp==100 and !e.movers.has(lvid),"normal drop settles without damage")
		place_outside(e.loot[lvid].pos+Vector3(0.9,0.05,0))
		await tick(3)
		await lift(large)
		check(e.carried_id(p.peer)==lvid,"large item picked up again")
		var near=w.car.global_position+Vector3(3.4,float(w.desert.height_at(w.car.global_position.x+3.4,w.car.global_position.z)+.15),0.0)
		place_outside(near)
		large.pos=near+Vector3(0.,.74,-1.15)
		large.vel=Vector3.ZERO
		e.movers[lvid].global_position=large.pos
		await tick(3)
		var mouse=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.pressed=true
		w._unhandled_input(mouse)
		await tick(3)
		check(String(e.loot[lvid].state)=="flying","left click near the RV tosses the large item in a short arc")
		await tick(55)
		check(!w.direct_field and !w.gun.visible and w.combat.cannon_active,"toss restores the previous weapon")
		check(String(e.loot[lvid].state)=="cargo" and e.loot_nodes[lvid].get_parent()==w.car,"tossed item lands inside the RV and becomes car cargo")
		check(e._cargo_count()==before_n+1 and e._cargo_total()>=lv+int(preload("res://scripts/Inventory.gd").SMALL_VALUE[small_inv])-1 and e.banked==0,"thrown cargo adds to car total only (not settled yet)")
		# high friction: resting cargo does not damage itself
		var v_before=int(e.loot[lvid].value)
		await tick(70)
		var cargo_l=e.loot[lvid]
		check(int(cargo_l.value)==v_before,"high-friction floor keeps resting cargo from self-damaging")
		# strong car impact causes real collision damage
		keep_time=false
		e.time_left=1200.0
		e.on_car_impact(1.8)
		await tick(125)
		check(int(cargo_l.value)<v_before,"hard vehicle impact still causes cargo collision damage")
		v_before=int(cargo_l.value)
		await tick(55)
		check(int(cargo_l.value)==v_before,"cargo settles again with friction after impact (no repeated damage)")
		keep_time=true
	# ---------- special item effects ----------
	var base=Vector3(0.0,float(w.desert.height_at(0.0,34.0))+0.1,34.0)
	place_outside(base)
	await tick(3)
	var falling=add_loot("medkit",base+Vector3(-1.,3.,0.),48)
	e._pickup_large(p,falling)
	e._drop_carry(p)
	await tick(60)
	check(falling.hp<100 and falling.state=="world","high drops incur durability loss")
	var wall=preload("res://scripts/Geo.gd").wall(w,base+Vector3(.72,.72,-1.2),Vector3(.1,2.,2.))
	var test_load=add_loot("heavy",base+Vector3(.3,.65,-1.2),200)
	e._pickup_large(p,test_load)
	test_load.vel=Vector3.RIGHT*8.
	await tick(3)
	check(test_load.hp<100 and test_load.value<200 and test_load.pos.x<.5,"swept load stops at wall and loses condition and price")
	test_load.hp=1
	test_load.hit_cd=0.
	e._damage_cargo(test_load,10.,"test")
	await tick(2)
	check(!e.loot.has(test_load.id) and !p.hauling and !e.movers.has(test_load.id),"broken load releases carrier and collider")
	wall.queue_free()
	var med=add_loot("medkit",base+Vector3(1.5,0,0),50)
	p.life.hp=40.0
	e._pickup_large(p,med)
	check(p.life.hp>=60.0 and med.used,"medkit heals its carrier 20 on pickup")
	e._drop_carry(p)
	var batt=add_loot("battery",base+Vector3(1.5,0,0),120)
	e._pickup_large(p,batt)
	var hp0=p.life.hp
	e._loot_effects_tick(2.5)
	check(p.life.hp<=hp0-4.0,"unstable battery shocks its carrier while hand-carried")
	e._drop_carry(p)
	var frag=add_loot("fragile",base+Vector3(1.5,0,0),100)
	e._pickup_large(p,frag)
	e.on_player_hurt(p,8.0)
	check(int(frag.value)==75,"fragile item loses 25% value when carrier is hurt")
	e._drop_carry(p)
	# controlled enemy for siren / beacon alert tests
	var ex=base+Vector3(7,0,0)
	var feet=Vector3(ex.x,float(w.desert.height_at(ex.x,ex.z)),ex.z)
	var guard=e._spawn_host_enemy("runner",feet,false,0,1,false)
	guard.attack_cd=99.0
	guard.tactics.memory=0.0;guard.tactics.target=null
	if guard.tactics.radar!=null:
		guard.tactics.radar.moving=false;guard.tactics.radar.visible=false
	guard.tactics.radar.alert_cd=0.0
	var siren=add_loot("siren",base+Vector3(1.5,0,0),180)
	e._pickup_large(p,siren)
	check(guard.tactics.memory>0.0,"siren totem alerts nearby guards on pickup")
	e._drop_carry(p)
	guard.tactics.memory=0.0;guard.tactics.radar.alert_cd=0.0
	var beacon=add_loot("beacon",base+Vector3(1.5,0,0),130)
	e._pickup_large(p,beacon)
	e._loot_effects_tick(4.7)
	check(guard.tactics.memory>0.0,"resonance beacon lures patrols while carried")
	e._drop_carry(p)
	var heavy=add_loot("heavy",base+Vector3(1.5,0,0),200)
	e._pickup_large(p,heavy)
	check(p.exp_speed_mult<0.7,"heavy safe slows the carrier strongly")
	e._drop_carry(p)
	# small consumables: spray heal, flare scan pulse
	p.life.hp=50.0
	add_item(35)
	var spray_i=-1
	for i in p.life.items.size():
		if p.life.items[i][0]==35:spray_i=i
	if spray_i>=0:
		var scode=preload("res://scripts/Inventory.gd").command(0,0,0,p.life.items[spray_i],0,0)
		w.item_command(p,"consume",scode)
	check(p.life.hp>=75.0 and !p.life.has_kind(35),"small first-aid spray is consumed from backpack to heal 25")
	# manual scan: creates markers/cooldown only for nearby items; no permanent highlight
	e.scan_marks.clear();e.scan_cds.clear();e.scan_pulses.clear()
	var near_l=add_loot("coil",base+Vector3(2.5,0,0),58)
	var far_l=add_loot("lens",base+Vector3(20.5,0,0),82)
	await tick(2)
	e.player_action(p,"scan",0)
	check(e.scan_marks.has(near_l.id) and !e.scan_marks.has(far_l.id),"manual F scan marks items inside scan radius only")
	check(float(e.scan_cds.get(p.peer,0.0))>0.0,"manual scan starts its cooldown")
	var seq0=e.scan_seq
	e.player_action(p,"scan",0)
	check(e.scan_seq==seq0,"manual scan cannot fire again during cooldown")
	add_item(36)
	var flare_i=-1
	for i in p.life.items.size():
		if p.life.items[i][0]==36:flare_i=i
	if flare_i>=0:
		var fcode=preload("res://scripts/Inventory.gd").command(0,0,0,p.life.items[flare_i],0,0)
		w.item_command(p,"consume",fcode)
	check(e.scan_marks.has(far_l.id),"signal flare consumable emits a 24m scan wave ignoring cooldown")
	# cleanup scan test items
	for lid in [near_l.id,far_l.id]:
		e.loot.erase(lid);e.loot_order.erase(lid);e._remove_loot_visual(lid);e.scan_marks.erase(lid)
	e._clear_host_world()
	await tick(2)
	# ---------- AI: vision, hearing, search-only scan, ally reporting ----------
	var ai_base=Vector3(0.0,float(w.desert.height_at(0.0,22.0)),22.0)
	var ea=e._spawn_host_enemy("runner",ai_base,false,0,1,false)
	var eb=e._spawn_host_enemy("runner",ai_base+Vector3(4.0,0,0),false,1,1,false)
	for g in [ea,eb]:
		g.attack_cd=99.0;g.tactics.memory=0.0;g.tactics.target=null
		g.tactics.radar.moving=false;g.tactics.radar.visible=false;g.tactics.radar.alert_cd=0.0;g.tactics.radar.pause_left=0.0
		g.visual_yaw=0.0
	place_outside(ai_base+Vector3(0,0.05,-7.0))
	p.life.hp=90.0
	await tick(24)
	check(ea.tactics.target==p,"enemy vision acquires a player in front with clear line of sight")
	check(eb.tactics.memory>0.0 or eb.tactics.radar.received>0.0 or eb.tactics.target==p,"spotting enemy reports to a nearby ally")
	check(!ea.tactics.radar.moving,"chasing enemy does not show the search scan cone")
	# reset for hearing test
	for g in [ea,eb]:
		g.tactics.memory=0.0;g.tactics.target=null;g.tactics.radar.moving=false;g.tactics.radar.visible=false;g.tactics.radar.alert_cd=0.0;g.tactics.radar.pause_left=0.0
		g.visual_yaw=0.0;g.attack_cd=99.0
	# remove old enemies from world and spawn fresh pair
	for g in [ea,eb]:
		e.enemy_ids.erase(int(g.get_meta("exp_id")))
		if g in w.combat.enemies:w.combat.enemies.erase(g)
		g.queue_free()
	await tick(2)
	ea=e._spawn_host_enemy("runner",ai_base,false,0,1,false)
	eb=e._spawn_host_enemy("runner",ai_base+Vector3(4.0,0,0),false,1,1,false)
	for g in [ea,eb]:
		g.attack_cd=99.0;g.visual_yaw=0.0
		g.tactics.memory=0.0;g.tactics.target=null;g.tactics.radar.moving=false;g.tactics.radar.visible=false;g.tactics.radar.alert_cd=0.0;g.tactics.radar.pause_left=0.0
	# player runs behind them (outside front vision cone)
	place_outside(ai_base+Vector3(0,0.05,9.0))
	p.running=true;p.axes=Vector2(0,-1);p.life.hp=90.0
	var search_scan=false
	for i in 90:
		await get_tree().physics_frame
		if ea.tactics.radar.moving and ea.tactics.target==null:
			search_scan=true
			break
	var hearing_ok=ea.tactics.memory>0.0 or ea.tactics.radar.moving or search_scan
	var ally_heard=eb.tactics.memory>0.0 or eb.tactics.radar.moving or eb.tactics.radar.received>0.0
	p.running=false;p.axes=Vector2.ZERO;p.velocity=Vector3.ZERO
	check(hearing_ok,"running is heard even outside the enemy's vision cone")
	check(search_scan,"hearing triggers search mode with the radar scan animation before contact")
	check(ally_heard,"hearing enemy reports the noise to a nearby ally")
	# gunshot noise event
	for g in [ea,eb]:
		g.tactics.memory=0.0;g.tactics.target=null;g.tactics.radar.alert_cd=0.0
	e.on_noise(ai_base+Vector3(0,0,2),46.0,"gun")
	check(ea.tactics.memory>0.0,"gunshot noise alerts enemies in range")
	e._clear_host_world()
	await tick(2)
	# ---------- tyrant timing, invincibility and relentless tracking ----------
	place_outside(base)
	p.life.hp=90.0
	keep_time=false
	e.time_left=e.hunter_spawn_time()+.12
	await tick(22)
	check(e.hunter_active and e.enemy_ids.has(e.hunter_id),"invincible tyrant wakes when the final-minute threshold is reached")
	var hunter=e.enemy_ids.get(e.hunter_id)
	if hunter!=null:
		var hh=hunter.max_hp
		var shot=preload("res://scripts/PotatoProjectile.gd").new()
		shot.setup(w)
		w.add_child(shot)
		shot.incoming=Vector3.FORWARD*35.
		shot._handle_impact(hunter,hunter.global_position,Vector3.UP)
		check(hunter.tyrant_stagger>0. and hunter.hp==hh,"physical potato impacts count towards tyrant stagger")
		hunter.take_hit(hunter.global_position+Vector3(0,0,-1),Vector3(0,0,1),Vector3(0,0,-2),5.0,500.0,1.0,false)
		e.host_client_hit(p.peer,int(hunter.get_meta("exp_id")),hunter.global_position,Vector3.FORWARD,Vector3.UP,5.0,500.0,1.0,false,"open","hand","plain","")
		check(!hunter.dead and is_equal_approx(hunter.hp,hh),"hunter ignores direct and forwarded damage")
		p.life.hp=90.0
		hunter.tactics._hurt(p,10.0,1.0)
		check(p.life.hp<=65.0,"hunter hits for high damage")
		await tick(4)
		check(hunter.tactics.radar.reach>33. and hunter.tactics.radar.sweep_angle>PI*.4,"tyrant has longer wider search")
		hunter.tactics.target=p
		hunter.tactics.last_seen=p.global_position
		var reported=hunter.tactics.last_seen
		place_outside(hunter.global_position+Vector3(70,0,0))
		hunter.tactics.vision_cd=0.
		hunter.tactics._perceive(.12)
		check(hunter.tactics.target==null and hunter.tactics.last_seen==reported,"escaping does not disclose new position")
		place_outside(base)
	e.time_left=1200.0
	e._clear_host_world()
	await tick(4)
	e.hunter_active=false;e.hunter_id=-1
	keep_time=true
	# ---------- enemy attack feedback: light melee shove vs ram knockdown ----------
	e._clear_host_world()
	await tick(2)
	var fb_spot=Vector3(0.0,float(w.desert.height_at(0.0,34.0)),34.0)
	var fb=e._spawn_host_enemy("runner",fb_spot+Vector3(3,0,0),false,0,1,false)
	fb.attack_cd=99.0;fb.tactics.memory=0.0;fb.tactics.target=null;fb.tactics.patrol_points=[]
	if fb.tactics.radar!=null:
		fb.tactics.radar.disable();fb.tactics.radar.pause_left=99.0
	fb.tactics.locked=Vector3(1,0,0)
	place_outside(fb_spot)
	p.life.hp=90.0;p.knockdown_t=0.0;p.stick_t=0.0;p.velocity=Vector3.ZERO
	fb.tactics._hurt(p,6.0,4.0,"melee")
	check(p.life.hp<=84.5 and p.knockdown_t<=0.0 and p.velocity.x>1.5,"ordinary melee hit deals damage, lightly shoves the player and does not knock them down")
	var kb_x=p.global_position.x
	await tick(10)
	check(p.global_position.x>kb_x+0.01 and p.global_position.x<kb_x+1.0 and p.knockdown_t<=0.0 and !p.downed,"melee shove moves the player only slightly and leaves them in control")
	place_outside(fb_spot)
	p.life.hp=90.0;p.knockdown_t=0.0;p.stick_t=0.0;p.velocity=Vector3.ZERO
	fb.tactics.locked=Vector3(1,0,0)
	fb.tactics._hurt(p,12.0,9.0,"ram")
	check(p.knockdown_t>=.8 and p.eye().y<.8,"ram/charge hit knocks the player down and drops the camera")
	check(!p.can_dodge(),"knocked-down player cannot dodge while getting up")
	var down_x=p.global_position.x
	p.axes=Vector2(-1,0)
	await tick(16)
	check(p.knockdown_t>0.0 and p.global_position.x>down_x+0.08,"knocked player slides slightly away from the hit and cannot steer")
	p.axes=Vector2.ZERO
	await tick(70)
	check(p.knockdown_t<=0.0 and p.eye().y>1.4 and !p.downed,"knockdown recovers automatically after a short time with normal camera height")
	p.life.hp=90.0
	# ---------- upgraded tyrant: model/lights, point-blank claws and ranged sticky bomb ----------
	e._clear_host_world()
	await tick(2)
	place_outside(fb_spot)
	p.life.hp=90.0;p.knockdown_t=0.0;p.stick_t=0.0;p.velocity=Vector3.ZERO
	keep_time=false
	e.time_left=e.hunter_spawn_time()+.12
	await tick(18)
	var th=e.enemy_ids.get(e.hunter_id)
	check(th!=null and th.tactics.kind=="tyrant","tyrant spawns for attack tests")
	if th!=null:
		check(th.tyrant_light!=null and th.tyrant_light_back!=null and th.tyrant_halo!=null and th.tyrant_halo_mat!=null,"upgraded tyrant carries furnace/front lights, rear ember light and additive core halo")
		check(th.tyrant_eyes.size()>=2 and th.tyrant_coat.size()>=7 and th.visual.scale.x>=1.8,"upgraded tyrant has glowing eyes, layered coat tails and a taller, broader silhouette")
		check(th.tyrant_core_mat!=null and th.tyrant_core_mat.emission_enabled and th.tyrant_core_mat.metallic>.2 and th.tyrant_core_mat.metallic<.8,"tyrant furnace uses a metallic glow material")
		# point-blank claw swipe
		place_outside(fb_spot)
		p.life.hp=90.0;p.knockdown_t=0.0;p.stick_t=0.0;p.velocity=Vector3.ZERO
		th.global_position=fb_spot+Vector3(0,0,-2.4)
		th.linear_velocity=Vector3.ZERO;th.angular_velocity=Vector3.ZERO
		th.attack_cd=0.0;th.attack_anim=0.0
		th.tactics.state=th.tactics.SEEK;th.tactics.timer=0.0
		th.tactics.target=p;th.tactics.last_seen=p.global_position;th.tactics.memory=5.0;th.tactics.locked=Vector3(0,0,1)
		var saw_swing=false
		var hp_before=p.life.hp
		for i in 70:
			await get_tree().physics_frame
			if !is_instance_valid(th):break
			if th.tactics.state==th.tactics.SWING:saw_swing=true
			if p.life.hp<hp_before:break
		check(saw_swing and p.life.hp<=hp_before-15.0,"tyrant immediately attacks with its claws when the player is in melee reach")
		check(p.knockdown_t<=0.0,"tyrant claw swipe uses light melee shove feedback, not a knockdown")
		# ranged sticky bomb on a clear street stretch
		var ps=Vector3(0.0,float(w.desert.height_at(0.0,44.0))+0.08,44.0)
		var hs=Vector3(0.0,float(w.desert.height_at(0.0,33.0)),33.0)
		place_outside(ps)
		p.life.hp=90.0;p.knockdown_t=0.0;p.stick_t=0.0;p.axes=Vector2.ZERO;p.velocity=Vector3.ZERO
		th.global_position=hs+Vector3(0,0.02,0);th.linear_velocity=Vector3.ZERO;th.angular_velocity=Vector3.ZERO
		th.attack_cd=0.0;th.attack_anim=0.0;th.tactics.sticky_cd=0.0;th.tactics.state=th.tactics.SEEK;th.tactics.timer=0.0
		th.tactics.target=p;th.tactics.last_seen=p.global_position;th.tactics.memory=5.0;th.tactics.locked=Vector3(0,0,1)
		var saw_throw=false
		var sticky_seen=false
		var sticky_hp0=p.life.hp
		for i in 170:
			await get_tree().physics_frame
			if !is_instance_valid(th):break
			if th.tactics.state==th.tactics.THROW:saw_throw=true
			if e.sticky_bombs.size()>0:sticky_seen=true
			if p.stick_t>0.0:break
		check(saw_throw and sticky_seen,"tyrant winds up and launches a sticky bomb at mid range")
		check(p.stick_t>=3.0 and p.life.hp<sticky_hp0,"sticky bomb bursts near the player, dealing damage and applying sticky slow")
		check(p.knockdown_t<=0.0,"sticky blast slows instead of knocking the player down")
		var bomb_node=null
		for sid in e.sticky_bombs.keys():
			if is_instance_valid(e.sticky_bombs[sid]):bomb_node=e.sticky_bombs[sid]
		check(bomb_node!=null and bomb_node.stage==1 and bomb_node.puddle.visible and bomb_node.radius>=3.0,"sticky bomb leaves a slowing puddle with visible blob/ring visuals")
		if is_instance_valid(th):th.attack_cd=99.0
		e._clear_sticky_all()
		await tick(2)
		# sticky slow movement check
		place_outside(ps)
		p.life.hp=90.0;p.knockdown_t=0.0;p.velocity=Vector3.ZERO;p.axes=Vector2(0,-1);p.running=false;p.stick_t=5.0
		await tick(30)
		var d_slow=p.global_position.distance_to(ps)
		place_outside(ps)
		p.stick_t=0.0;p.axes=Vector2(0,-1);p.running=false;p.velocity=Vector3.ZERO
		await tick(30)
		var d_free=p.global_position.distance_to(ps)
		p.axes=Vector2.ZERO
		check(d_slow>0.2 and d_free>d_slow*1.35,"sticky slow noticeably reduces movement speed until it wears off")
	e._clear_host_world()
	e.hunter_active=false;e.hunter_id=-1
	await tick(3)
	e.time_left=1200.0
	keep_time=true
	# ---------- invincible tyrant super armor + stagger knockdown ----------
	e._clear_host_world()
	await tick(2)
	place_outside(fb_spot)
	p.life.hp=90.0;p.knockdown_t=0.0;p.stick_t=0.0;p.velocity=Vector3.ZERO
	keep_time=false
	e.time_left=e.hunter_spawn_time()+.12
	await tick(18)
	var ts=e.enemy_ids.get(e.hunter_id)
	check(ts!=null and ts.tactics.kind=="tyrant" and is_equal_approx(ts.TYRANT_STAGGER_NEED,200.0),"tyrant spawns with a 200-point stagger threshold")
	if ts!=null:
		ts.attack_cd=99.0;ts.tactics.sticky_cd=99.0
		var ts_id=int(ts.get_meta("exp_id"))
		var ts_hp=ts.hp
		ts.global_position=fb_spot+Vector3(0,0,-11.0);ts.linear_velocity=Vector3.ZERO
		var ts_pos=ts.global_position
		await tick(1)
		ts.attack_cd=99.0;ts.tactics.sticky_cd=99.0
		ts_pos=ts.global_position
		ts.take_hit(ts_pos+Vector3(0,1,-.5),Vector3(0,0,1),Vector3(0,0,40),10.0,70.0,1.0,false)
		await tick(2)
		check(ts.hp==ts_hp and ts.tyrant_down_t<=0.0 and ts.tyrant_stagger_ratio()>.33 and ts.tyrant_stagger_ratio()<.37,"partial damage only fills the tyrant's stagger meter; it stays invincible")
		check(ts.global_position.distance_to(ts_pos)<0.5 and ts.pending_impulses.is_empty() and ts.stagger<=.02,"tyrant keeps super armor and ignores knockback impulses")
		check(absf(float(e.tyrant_break_info().get("ratio",0.0))-ts.tyrant_stagger_ratio())<.02,"HUD break info exposes the tyrant's current stagger buildup")
		e.host_client_hit(p.peer,ts_id,ts.global_position,Vector3(0,0,1),Vector3(0,0,40),10.0,60.0,1.0,false,"open","hand","plain","")
		check(absf(ts.tyrant_stagger_ratio()-.65)<.03,"forwarded client damage also accumulates into the tyrant's stagger meter")
		ts.take_hit(ts.global_position,Vector3(0,0,1),Vector3.ZERO,8.0,69.0,1.0,false)
		check(ts.tyrant_down_t<=0.0,"staying below the stagger threshold does not knock the tyrant down")
		ts.take_hit(ts.global_position,Vector3(0,0,1),Vector3.ZERO,8.0,1.5,1.0,false)
		check(ts.tyrant_down_t>=2.0 and ts.tyrant_down_t<=2.45,"filling the stagger threshold knocks the invincible tyrant down for a few seconds")
		check(ts.hp==ts_hp,"stagger knockdown still deals no damage to the invincible tyrant")
		check("失衡倒地" in str(e.events),"tyrant knockdown is announced in the event feed")
		# while down: cannot attack/chase/scan; slumped pose and dimmed furnace
		place_outside(fb_spot)
		p.life.hp=90.0;p.knockdown_t=0.0;p.stick_t=0.0;p.axes=Vector2.ZERO;p.velocity=Vector3.ZERO
		ts.global_position=Vector3(fb_spot.x,fb_spot.y+1.0,fb_spot.z-2.2);ts.linear_velocity=Vector3.ZERO
		ts.attack_cd=0.0;ts.tactics.sticky_cd=0.0;ts.tactics.target=p;ts.tactics.last_seen=p.global_position;ts.tactics.memory=5.0
		ts.tactics.state=ts.tactics.SEEK;ts.tactics.timer=0.0
		var down_pos=ts.global_position
		var down_hp=p.life.hp
		await tick(32)
		check(ts.tyrant_down_t>1.0 and p.life.hp>=down_hp and p.knockdown_t<=0.0 and ts.tactics.state==ts.tactics.SEEK,"knocked-down tyrant cannot attack or retaliate")
		var down_move=Vector2(ts.global_position.x-down_pos.x,ts.global_position.z-down_pos.z).length()
		check(down_move<0.55 and !ts.tactics.radar.moving,"knocked-down tyrant stops chasing and does not scan")
		check(ts.visual.rotation.x<-.35 and ts.tyrant_light.light_energy<.36,"knocked-down pose slumps forward while the furnace lights dim")
		check(float(e.tyrant_break_info().get("down",0.0))>1.0,"HUD break info reports the knockdown countdown")
		# get back up: brief grace, standing pose, resumes attacking, can be broken again later
		for i in 170:
			await get_tree().physics_frame
			p.life.hp=90.0
			if ts.tyrant_down_t<=0.0:break
		check(ts.tyrant_down_t<=0.0 and ts.tyrant_stagger_grace>0.0,"tyrant gets back up after the knockdown and gains a brief stagger grace")
		check(ts.visual.rotation.x>-.5,"tyrant returns to its standing pose after getting up")
		ts.take_hit(ts.global_position+Vector3(0,1,0),Vector3(0,0,1),Vector3.ZERO,5.0,200.0,1.0,false)
		check(ts.tyrant_down_t<=0.0,"brief post-knockdown grace prevents instant chain knockdowns")
		place_outside(fb_spot)
		p.life.hp=90.0;p.knockdown_t=0.0;p.velocity=Vector3.ZERO
		ts.global_position=fb_spot+Vector3(0,0,-2.2);ts.linear_velocity=Vector3.ZERO
		ts.attack_cd=0.0;ts.tactics.sticky_cd=4.0;ts.tactics.state=ts.tactics.SEEK;ts.tactics.timer=0.0
		ts.tactics.target=p;ts.tactics.last_seen=p.global_position;ts.tactics.memory=5.0
		var resumed=false
		for i in 75:
			await get_tree().physics_frame
			if p.life.hp<90.0:resumed=true;break
		check(resumed,"after getting up the tyrant immediately resumes attacking")
		if ts.tyrant_stagger_grace<=0.0:
			p.life.hp=90.0
			ts.take_hit(ts.global_position+Vector3(0,1,0),Vector3(0,0,1),Vector3.ZERO,5.0,200.0,1.0,false)
			check(ts.tyrant_down_t>1.0,"after the grace window the tyrant can be knocked down again by focused damage")
	e._clear_host_world()
	e.hunter_active=false;e.hunter_id=-1
	await tick(3)
	e.time_left=1200.0
	keep_time=true
	# ---------- limited lives ----------
	p.inside=false;place_outside(base);p.life.hp=0.0
	await tick(6)
	check(p.downed and e.lives==2,"1st down consumes a team life")
	await tick(150)
	check(!p.downed and p.inside,"solo crew redeploys inside the RV after a short delay")
	e.lives=1
	place_outside(base);p.life.hp=0.0
	await tick(8)
	check(e.phase==e.DEFEAT and "余命" in e.defeat_reason,"last down ends the run when lives reach zero")
	await press(KEY_ENTER)
	await tick(10)
	check(e.active and e.phase==e.ROUTE and e.lives==3 and e.coins==0 and e.vehicles.is_empty() and e.furniture.is_empty(),"Enter restarts a clean run")
	check(p.life.items.size()==3 and p.life.has_kind(5) and p.life.launcher_ready(37) and p.life.launcher_ready(30),"restart resets the backpack to both starter weapons")
	# ---------- extract fail when cargo under quota ----------
	await press(KEY_1)
	await tick(6)
	add_cargo("fragile",50,w.car.to_local(w.car.global_position)+Vector3(0,.95,3.0))
	w.car.global_position=e._exit_pos()
	p.inside=true;p.offset=Vector3(.22,.72,-.18);p.velocity=Vector3.ZERO;p.update_pose()
	await tick(105)
	check(e.phase==e.DOCK and e.stock_value()>=50 and e.sales==0,"early return under quota retains inventory")
	e.service(p,30)
	e.player_choice(p,0)
	e.player_continue(p)
	check(e.trip==2 and e._cargo_total()==50,"untraded goods survive card draw and ballot")
	w.car.wheels.LF.tire.hp=57
	e.vote(p,1)
	check(w.car.wheels.LF.tire.hp==57,"changing maps preserves tyre wear")
	check_access()
	check(e.enemy_ids.size()>=19 and e.enemy_ids.size()<=21,"smallest map patrol density")
	check(e.stage==1 and e._cargo_total()==50 and w.car.position.distance_to(e._entry_pos())<2.,"Tussock keeps cargo at its own start")
	e._settle_chapter()
	e.coins=100
	e.service(p,20)
	check(w.car.wheels.LF.tire.hp==100 and e.coins==40,"repair charges once and restores tyre")
	e.coins=0
	e.service(p,0)
	var first_sale=e.sales
	e.service(p,0)
	check(first_sale>=50 and e.sales==first_sale and e._cargo_count()==0,"selling is idempotent; proceeds go to quota")
	e.service(p,30)
	e.player_choice(p,0)
	e.player_continue(p)
	e.vote(p,2)
	check_access()
	check(e.enemy_ids.size()>=24 and e.enemy_ids.size()<=27,"mid-size map patrol density")
	check(e.stage==2 and e.trip==3 and e.sales==first_sale and e._exit_pos().y<-10.,"Southfield retains sales below sea level")
	e._settle_chapter()
	e.service(p,30)
	check(e.phase==e.DEFEAT and "配额" in e.defeat_reason,"shortfall ends run only on third settlement")
	await press(KEY_ENTER)
	await tick(10)
	await press(KEY_1)
	await tick(6)
	check(e.phase==e.COMBAT,"restarted run enters chapter 1 again")
	# ---------- successful extraction -> mouse gacha card draw ----------
	var v1=add_cargo("heavy",e.quota,Vector3(-.3,.95,2.8))
	var v2=add_cargo("siren",130,w.car.to_local(w.car.global_position)+Vector3(.3,.95,3.4))
	v2.local=Vector3(.3,.95,3.4)
	v2.pos=w.car.to_global(v2.local);e._apply_node_state(v2,e.loot_nodes[v2.id])
	var total_expected=int(v1.value)+int(v2.value)
	add_item(32)
	check(e.coins==0 and e.banked==0 and e._cargo_total()==total_expected,"cargo total is ready but nothing is settled before evacuation")
	w.car.global_position=e._exit_pos()
	p.inside=true;p.offset=Vector3(.22,.72,-.18);p.velocity=Vector3.ZERO;p.update_pose()
	await tick(105)
	check(e.phase==e.DOCK and e.last_settled==total_expected,"cargo unloaded into station ledger")
	var priced=e.stock_value()
	var lens=add_cargo("lens",82,Vector3(0,1,1))
	var chip=add_cargo("chip",108,Vector3(0,1,2))
	var extra=add_cargo("chip",108,Vector3(0,1,3))
	var pair=e.bundle_quote()
	check(pair.ids.size()==2 and pair.bonus>0 and e.stock_value()==priced+pair.subtotal+pair.bonus+e.quote(extra),"sets use each item once and keep demand bonus")
	mouse_click(e.view,e.view._service_button(23).get_center())
	await tick(3)
	check(e.sales==pair.subtotal+pair.bonus and e._cargo_count()==3 and e.bundle_quote().bonus==0,"sell pairs alone, leave spare and unrelated cargo")
	priced=e.sales+e.stock_value()
	mouse_click(e.view,e.view._service_button(0).get_center())
	await tick(3)
	mouse_click(e.view,e.view._service_button(30).get_center())
	await tick(3)
	check(e.phase==e.REWARD and e.sales==priced and e.coins==e.last_bonus and e.last_bonus==priced-e.quota,"exit-zone extraction settles cargo once and converts surplus into draw currency")
	check(e.offer.size()==3 and e.reward_picked==-1,"settlement offers three gacha cards")
	check(e.view.mouse_filter==Control.MOUSE_FILTER_STOP,"card draw releases the mouse cursor for selection")
	await tick(24)
	check(e.view.size.x>0 and e.view.size.y>0,"overlay has a render rect for mouse picking")
	var coins_before=e.coins
	var offer_before=str(e.offer[0].get("id",""))+str(e.offer[1].get("id",""))+str(e.offer[2].get("id",""))
	var rr=e.view._reroll_rect().get_center()
	mouse_click(e.view,rr)
	await tick(6)
	check(e.coins==coins_before-e.REROLL_COST and e.reward_picked==-1,"mouse click on reroll button refreshes the offer for $50")
	var offer_after=str(e.offer[0].get("id",""))+str(e.offer[1].get("id",""))+str(e.offer[2].get("id",""))
	check(offer_after!=offer_before or e.coins==coins_before-e.REROLL_COST,"reroll redraws the card offer")
	var picked_card=e.offer[0].duplicate(true)
	var c0=e.view._card_rect(0).get_center()
	var mm=InputEventMouseMotion.new();mm.position=screen_pos(e.view,c0);e.view._gui_input(mm)
	check(e.view.hover_card==0,"mouse hover highlights a card")
	mouse_click(e.view,c0)
	await tick(6)
	check(e.reward_picked==0,"mouse click selects a gacha card")
	var applied=false
	match String(picked_card.get("cat","")):
		"item":
			applied=p.life.has_kind(int(picked_card.get("kind",31)))
		"weapon":
			applied=String(w.combat.parts.get(picked_card.get("slot"),""))==String(picked_card.get("part",""))
		"vehicle":
			applied=picked_card.id in e.vehicles
		"furniture":
			applied=picked_card.id in e.furniture
	check(applied,"selected card applies its reward (%s · %s)"%[picked_card.get("cat_label"),picked_card.get("name")])
	mouse_click(e.view,e.view._continue_rect().get_center())
	await tick(8)
	check(e.phase==e.ROUTE and e.trip==2 and e.sales==priced and e.quota==1500 and is_equal_approx(e.time_limit,1800.0),"mouse continue advances to chapter 2 briefing")
	check(w.car.driver==p.peer and p.inside and absf(w.car.global_position.z-e.ENTRY_Z)<.5,"next chapter resets to entrance with host driving again")
	# ---------- reward pool & functional effects ----------
	var RR=preload("res://scripts/ExpeditionRewards.gd")
	var rng=RandomNumberGenerator.new();rng.seed=12345
	var cats={}
	var seen_ids={}
	for i in 160:
		var st={"parts":preload("res://scripts/WeaponParts.gd").DEFAULTS,"vehicles":[],"furniture":[]}
		for c in RR.roll_offer(rng,st,.4):
			cats[c.cat]=true
			seen_ids[c.id]=true
	check(cats.has("item") and cats.has("weapon") and cats.has("vehicle") and cats.has("furniture"),"gacha pool covers items, weapon parts, vehicle accessories and functional furniture")
	check(seen_ids.has("veh_scanner") and seen_ids.has("fur_stove") and seen_ids.has("fur_cot") and seen_ids.has("item_spray"),"pool contains functional scanner, furniture and consumable item cards")
	p.life.favorites=[p.life.LAUNCHER,p.life.LAUNCHER,p.life.LAUNCHER,p.life.LAUNCHER]
	var saved_offer=e.offer.duplicate(true)
	var saved_pick=e.reward_picked
	for cid in ["veh_scanner","veh_turbo","veh_pad","veh_silencer","fur_cot","fur_stove","fur_radio","fur_cooler","fur_med"]:
		e.offer=[find_card(cid)]
		e.reward_picked=-1
		e._apply_reward(0,p)
	check(e.vehicles.has("veh_scanner") and e.vehicles.has("veh_turbo") and e.vehicles.has("veh_pad") and e.vehicles.has("veh_silencer"),"vehicle accessories are acquired from cards")
	check(is_equal_approx(w.car.exp_turbo,1.25),"turbo accessory raises RV speed multiplier")
	check(is_equal_approx(p.exp_stamina_drain_mult,.75) and is_equal_approx(p.exp_stamina_regen_mult,1.25),"stove furniture improves stamina economy")
	check(is_equal_approx(e.scan_radius(p),e.SCAN_RADIUS+10.0),"scanner accessory widens manual scan radius")
	check(e.furniture.has("fur_cot") and e.furniture.has("fur_stove") and e.furniture.has("fur_radio") and e.furniture.has("fur_cooler") and e.furniture.has("fur_med"),"functional furniture cards install into the run")
	check(e.lives==4,"med cabinet furniture adds a team life")
	check(e.reward_vis.size()>=8,"acquired vehicle/furniture rewards attach visible models to the RV")
	# radio scan cooldown/duration
	e.scan_cds.clear();e.scan_marks.clear();e.scan_pulses.clear()
	await tick(3)
	e._trigger_scan(p)
	check(e.scan_cds.get(p.peer,0.0)<=e.SCAN_COOLDOWN*.65+.01,"radio furniture shortens scan cooldown")
	# cooler reduces fragile loss
	var f2=add_loot("fragile",base+Vector3(1,0,0),100)
	e._pickup_large(p,f2)
	e.on_player_hurt(p,5)
	check(int(f2.value)>=84,"cooler furniture reduces fragile value loss")
	e._drop_carry(p)
	e.offer=saved_offer;e.reward_picked=saved_pick
	# ---------- timeout defeat & final chapter draw -> victory -> leave cleanup ----------
	await press(KEY_1)
	await tick(6)
	keep_time=false
	e.time_left=0.05
	await tick(6)
	check(e.phase==e.DEFEAT and "时间" in e.defeat_reason,"timer expiring before evacuation fails the run")
	keep_time=true
	await press(KEY_ENTER)
	await tick(10)
	e.trip=e.TRIPS
	e.time_left=e.time_limit
	e._start_instance()
	await tick(6)
	add_cargo("heavy",e.quota+80,Vector3(0,.95,3.0))
	w.car.global_position=e._exit_pos()
	p.inside=true;p.offset=Vector3(.22,.72,-.18);p.update_pose()
	await tick(105)
	e.service(p,30)
	check(e.phase==e.DOCK,"cannot end funded cycle with unpaid stock")
	e.service(p,0)
	e.service(p,30)
	check(e.phase==e.REWARD and e.trip==3,"final chapter also goes to the card draw screen")
	await tick(18)
	mouse_click(e.view,e.view._card_rect(0).get_center())
	await tick(6)
	check(e.reward_picked==0,"final card draw can be selected with the mouse")
	mouse_click(e.view,e.view._continue_rect().get_center())
	await tick(8)
	check(e.phase==e.ROUTE and e.cycle==2 and e.quota==2800 and e.sales==0 and e.trip==1 and e.coins>=80,"new cycle retains surplus and resets quota ledger")
	await tick(12)
	# leave & cleanup/restore
	await press(KEY_P)
	await tick(10)
	check(!e.active and e.phase==e.OFF and !e.view.visible,"P leaves the expedition and hides the overlay")
	check(e.loot.is_empty() and e.enemy_ids.is_empty(),"leaving clears loot and enemies")
	check(w.combat.enemies.is_empty() and w.car.exp_turbo==1.0,"leaving clears threats and resets vehicle turbo")
	check(w.desert.day_cycle_enabled==before_cycle and absf(w.desert.day_hour-before_tod)<.05,"leaving restores original day cycle and time")
	check(e.exit_node==null and e.reward_vis.is_empty(),"leaving removes exit beacon and reward visuals")
	check(p.life.items.size()>1,"leaving restores the pre-expedition backpack")
	check(!e.parts_saved and !e.bags_saved,"leaving restores weapon config snapshot flags")
	check(e.view.mouse_filter==Control.MOUSE_FILTER_IGNORE,"leaving releases modal mouse input")
	print("EXPEDITION TEST ","FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)

func check_access():
	var sourced=0
	for item in e.loot.values():
		if item.has("site"):sourced+=1
	check(sourced==e.profile(e.stage).loot,"map %d site inventory %d"%[e.stage,sourced])
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=w.car.obstacle_box
	q.collision_mask=32
	for pt in [e._entry_pos(),e._exit_pos()]:
		q.transform=Transform3D(Basis.IDENTITY,pt+Vector3.UP*1.5)
		check(!GameState.is_deep_water(pt) and w.car.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty(),"RV access %s"%pt)

func check_battle():
	var at=e._ground(Vector2(0,25))
	var seed_before=e.rng.state
	e.rng.seed=93077
	e.on_noise(at,46.,"gun")
	check(e.response_in<=7. and !e._screened(p.position),"gunfire accelerates first response with a safe player radius")
	e.response_in=0.
	e._response_tick(.01)
	var valid_wave=e.enemy_ids.size()==3
	for bot in e.enemy_ids.values():
		valid_wave=valid_wave and bot.tactics.memory>0. and bot.tactics.target==null and bot.global_position.distance_to(p.position)>24.
	check(valid_wave and e.waves==1,"reinforcements investigate last shot without targeting hidden crew")
	e._clear_host_world()
	var target=e._spawn_host_enemy("ram",at+Vector3.RIGHT*2.,false,0,1,false)
	var before=e.loot.size()
	for i in 3:
		var victim=e._spawn_host_enemy("runner",at+Vector3.FORWARD*i,false,0,1,false)
		victim.take_hit(victim.global_position,Vector3.FORWARD,Vector3.ZERO,15.,200.,1.,false)
	check(e.streak==3 and target.stagger>.7 and target.hp==target.max_hp and !e.pack_state().arc.is_empty(),"triple kill vents a non-lethal EMP")
	check(e.loot.size()==before+1 and e.salvage_count==1,"kill salvage enters normal loot system")
	if e.loot.size()>before:
		var lid=e.loot_order.pop_back()
		e.loot.erase(lid)
		e._remove_loot_visual(lid)
	e.response_in=INF
	e._response_tick(7.1)
	check(e.streak==0 and e.pack_state().arc.is_empty(),"streak expires and stale arcs are not retransmitted")
	e._clear_host_world()
	e.rng.state=seed_before
	await tick(2)

func check_bash():
	var c=w.combat
	var at=e._ground(Vector2(0.,22.))
	place_outside(at+Vector3.UP*.04)
	w.look=Vector2(0.,-.02)
	c.set_cannon(true)
	var front=e._spawn_host_enemy("ram",at+Vector3.FORWARD*1.45,false,0,1,false)
	var behind=e._spawn_host_enemy("ram",at+Vector3.BACK*1.22,false,0,1,false)
	for bot in [front,behind]:
		bot.freeze=true
		bot.set_physics_process(false)
	await tick(16)
	var rounds=c.ammo_in_mag
	var hp=front.hp
	check(c.cannon_active and c.cannon.rotation.z>.09,"hip carry canted")
	c.aim_test=true
	await tick(22)
	check(c.ads_blend>.99 and absf(c.cannon.rotation.z)<.01,"ADS levels sights")
	await press(KEY_V)
	check(c.bash_age<.1 and !c.fire(p) and !c.bash(p) and front.hp==hp,"V winds up with shot and repeat lock")
	await tick(9)
	check(c.handling.catch_at>=0.,"confirmed melee catches on contact")
	check(front.hp==hp-32. and front.stagger>0. and behind.hp==behind.max_hp and c.ammo_in_mag==rounds,"stock hits only forward target without ammo cost")
	c.aim_test=false
	await tick(32)
	check(front.hp==hp-32. and c.ready(),"recovery never repeats contact")
	var wall=preload("res://scripts/Geo.gd").wall(w,at+Vector3(0.,1.,-.81),Vector3(2.,2.,.1))
	await tick(2)
	c.ammo_in_mag=0
	c.start_reload()
	await press(KEY_V)
	check(!c.reloading and c.resume_reload,"melee interrupts reload")
	await tick(25)
	check(c.handling.catch_at<0.,"blocked swing follows through")
	check(front.hp==hp-32. and c.reloading and c.ammo_in_mag==0,"no strike through wall, no instant ammo")
	wall.queue_free()
	await tick(16)
	front.chill()
	await press(KEY_V)
	await tick(13)
	check(front.frost==0. and front.hp==hp-88.,"frost shatter bonus on stock impact")
	c._on_parts_changed()
	e._clear_host_world()
	await tick(3)

func check_stealth():
	var at=e._ground(Vector2(0.,22.))
	place_outside(at+Vector3.UP*.04)
	await tick(3)
	await press(KEY_C)
	await tick(12)
	check(p.crouched and p.stance_hit.shape.height<1.23 and p.eye().y-p.position.y<1.12,"C lowers eyes and collision capsule")
	var roof=preload("res://scripts/Geo.gd").wall(w,at+Vector3.UP*1.47,Vector3(2.,.12,2.))
	await tick(2)
	await press(KEY_C)
	check(p.crouched and p.headroom_blocked>0.,"low overhead blocks standing")
	roof.queue_free()
	await tick(2)
	var guard=e._spawn_host_enemy("runner",at+Vector3.BACK*18.,false,0,1,false)
	guard.set_physics_process(false)
	guard.visual_yaw=0.
	check(!guard.tactics._sees(p),"lower profile reduces passive detection range")
	guard.global_position=at+Vector3(0.,1.,7.)
	guard.tactics._perceive(.12)
	check(p.exposure>0. and guard.tactics.target==null,"brief sighting builds suspicion before detection")
	for i in 8:guard.tactics._perceive(.12)
	check(guard.tactics.target==p,"lingering in view exposes a crouched player")
	guard.tactics.target=null
	guard.tactics.memory=0.
	guard.tactics.radar.alert_cd=0.
	guard.global_position=at+Vector3(0,1,4)
	p.velocity=Vector3.RIGHT*1.8
	e._noise_tick(.13)
	check(guard.tactics.memory==0.,"sneaking is quiet beyond four metres")
	p.velocity=Vector3.ZERO
	await press(KEY_C)
	await tick(12)
	check(!p.crouched and p.stance_hit.shape.height>1.7 and p.eye().y-p.position.y>1.57,"standing restores capsule and camera")
	p.velocity=Vector3.RIGHT*1.8
	e._noise_tick(.13)
	check(guard.tactics.memory>0.,"standing footsteps reach the same guard")
	p.velocity=Vector3.ZERO
	e._clear_host_world()
	await tick(2)

func check_paint():
	var c=w.combat
	var ink=c.ink
	var at=e._ground(Vector2(0.,22.))
	place_outside(at+Vector3.UP*.04)
	c.switch_to(37,true)
	c.set_cannon(true)
	var bot=e._spawn_host_enemy("ram",at+Vector3.FORWARD*4.,false,0,1,false)
	bot.freeze=true
	bot.set_physics_process(false)
	await tick(4)
	check(c.weapon_id==37 and c.stats().capacity==32 and c.stats().full_auto,"32-round automatic paint frame")
	ink.show_menu(c)
	check(ink.opened(),"rack opens")
	ink.menu.choose(37,5,0,0)
	check(ink.menu.sample.has_node("ValvePack") and ink.menu.stage.own_world_3d,"turntable uses equipped geometry and independent lighting")
	await tick(1)
	check(ink.menu.get_global_rect().has_point(w.get_viewport().get_visible_rect().get_center()),"rack centered on display")
	ink.menu.hide()
	var aim=w.camera.global_position.direction_to(bot.global_position)
	var before=bot.hp
	ink.trace(c,p,w.camera.global_position,aim,37,2,true,1)
	check(bot.hp<before and bot.sticky>0. and ink.surface.stamps.size()>0,"gel hit slows and attaches pigment")
	if ink.surface.stamps:
		var mark=ink.surface.stamps.back()[0]
		var prev=mark.global_position
		bot.position.x+=.15
		check(is_equal_approx(mark.global_position.x-prev.x,.15),"paint travels with the host")
		bot.position.x-=.15
	await tick(2)
	ink.trace(c,p,w.camera.global_position,aim,37,4,true,2)
	check(bot.frost>0.,"ice hit")
	before=bot.hp
	ink.trace(c,p,w.camera.global_position,aim,37,0,true,3)
	check(bot.frost==0. and bot.hp<before-24.,"switch paint to shatter")
	bot.hp=bot.max_hp*.5
	bot.take_hit(bot.global_position,Vector3.FORWARD,Vector3.ZERO,85.,10.,.045,true)
	check(bot.damage_flags()>=5 and !bot.mast.visible and bot.breached,"radio breaks and side damage packs for peers")
	var save=p.life.pack()
	for id in range(37,42):
		if !p.life.has_kind(id):p.life.add(id)
		p.life.favorites[0]=id
		p.life.valves[id-37]=id-36
		c.switch_to(id,true)
		c.cooldown=0.
		c.reloading=false
		c.ammo_in_mag=c.stats().capacity
		var rounds=c.ammo_in_mag
		if id in [37,38]:
			var shell=c.rig.mag.get_node("MagazineShell")
			check(shell.get_aabb().size.x<=.041 and !c.rig.has("needle"),"slim cassette and gauge-free paint frame %d"%id)
			var mount=c.rig.pod
			check(!c.rig.has("bolt") and mount.get_child(0).position.y<=.099,"sealed receiver and close-mounted hopper %d"%id)
			var clear=true
			for piece in mount.find_children("*","MeshInstance3D",true,false):
				var xform=c.cannon.global_transform.affine_inverse()*piece.global_transform
				for j in 8:
					var pt=xform*piece.get_aabb().get_endpoint(j)
					if pt.x<.040 and pt.y>c.rig.sight_y-.028:clear=false
			check(is_equal_approx(mount.rotation.z,-PI*.25) and clear,"45 degree pod clears sight aperture %d"%id)
			check(c.hands.sport_mag==c.rig.mag and c.rig.mag.has_meta("palm"),"reload follows curved cassette %d"%id)
		# Measure the weapon relative to a locked camera so head shake cannot
		# satisfy these tests. Let the draw pose settle before sampling.
		c.draw_progress=1.
		c.update(0.)
		var resting=c.cannon.transform
		var view=w.camera.global_transform
		check(c.fire(p) and !c.fire(p) and c.ammo_in_mag==rounds-1,"one charge per trigger + cadence %d"%id)
		check(c.handling.climb>0. and c.recoil_speed>0.,"shot kicks and lifts muzzle %d"%id)
		c.queue_time=0.
		c.update(1./30.)
		c.jets.step(w.camera,1./60.)
		var slide=c.cannon.position.z-resting.origin.z
		var pitch=c.cannon.rotation.x-resting.basis.orthonormalized().get_euler().x
		print("MARKER ",id," travel_mm=",roundi(slide*1000.)," pitch_deg=",snappedf(rad_to_deg(pitch),.1))
		check(w.camera.global_transform.is_equal_approx(view) and slide>.044 and pitch>.068,"marker physically moves in camera space %d"%id)
		check(c.jets.shots.size()==(2 if id==39 else 1) and c.jets.mesh.get_surface_count()==1,"paint vent and liquid share a single surface %d"%id)
		if id in [37,38]:
			check(c.rig.valve.position.z>.016,"relief sleeve opens %d"%id)
			if !c.jets.shots.is_empty():
				check(c.jets.shots.front().start.distance_to(c.cannon.to_global(Vector3(0.,0.,c.muzzle_z)))<.001,"flash follows visible bore %d"%id)
		c.update(.32)
		c.jets.step(w.camera,.32)
		c.jets.step(w.camera,.016)
		check(absf(c.cannon.position.z-resting.origin.z)<.004 and !c.jets.visible and c.jets.shots.is_empty(),"marker settles and pressure dissipates %d"%id)
		if id in [37,39]:
			c.queue_time=0.
			c.start_reload()
			var duration=c.reload_t
			check(is_equal_approx(duration,c.stats().reload*.84) and !c.handling.empty,"partial swap is faster %d"%id)
			c.update(duration*.43)
			check(c.handling.spare.visible and c.handling.feed.visible and c.handling.hand_target!=null,"two feeds follow support hand %d"%id)
			c.update(duration*.6)
			check(!c.handling.spare.visible and c.ammo_in_mag==rounds,"reload credits one magazine %d"%id)
			c.ammo_in_mag=0
			c.start_reload()
			c.update(c.reload_t*.6)
			check(c.handling.empty and !c.handling.feed.visible and c.handling.spare.visible,"empty feed drops %d"%id)
			c.set_cannon(false)
			check(c.ammo_in_mag==0 and !c.reloading and !c.handling.spare.visible,"stowing interrupts reload %d"%id)
			c.set_cannon(true)
			c.update(c.stats().reload+.01)
			check(c.ammo_in_mag==rounds and !c.reloading,"returning from stow reloads empty gun %d"%id)
		check(preload("res://scripts/Tablet.gd").read_icon("",id)!=null,"inventory icon %d"%id)
		if id!=37:
			for j in p.life.items.size():
				if p.life.items[j][0]==id:
					p.life.erase_item(j)
					break
		await tick(2)
	check(ink.surface.shards.size()<=260 and ink.surface.stamps.size()<=180,"bounded FX")
	p.life.sync(save)
	ink.reset()
	c.switch_to(37,true)
	e._clear_host_world()
	await tick(2)
