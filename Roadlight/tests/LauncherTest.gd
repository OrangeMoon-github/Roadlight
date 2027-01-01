extends Node
const DB=preload("res://scripts/Installables.gd")
const Parts=preload("res://scripts/WeaponParts.gd")
const Pack=preload("res://scripts/Packing.gd")
const Cargo=preload("res://scripts/CargoSystem.gd")
var failed=0
var combinations=0
func check(ok,label):
	if !ok:failed+=1
	print("PASS " if ok else "FAIL ",label)

func enumerate_parts(i,kit):
	if i==Parts.SLOTS.size():
		var stats=Parts.assemble(kit)
		combinations+=1
		if stats.volley>stats.capacity or stats.kick<=0 or stats.damage<=0 or !is_finite(stats.ads_time):failed+=1
		return
	var slot=Parts.SLOTS[i]
	for id in Parts.ids(slot):
		kit[slot]=id
		enumerate_parts(i+1,kit)

func tick(n=1):
	for i in n:await get_tree().physics_frame

func _ready():
	var base=Parts.assemble(Parts.DEFAULTS)
	check(is_equal_approx(maxf(base.reload,base.fire_delay),.56),"single chamber cycle is 560 ms")
	check(is_equal_approx(Parts.assemble({"body":"body_auto","mag":"mag_tube"}).fire_delay,.2),"automatic cycle is 200 ms")
	enumerate_parts(0,{})
	check(combinations==46080 and failed==0,"all 46080 builds resolve")
	check(Parts.normalize({"body":"body_auto","finish":"unknown"}).body=="body_auto" and Parts.normalize({}).sight=="iron","old configs retain valid slots")
	var k=DB.furniture_index("launcher_bench")
	check(Pack.cargo_id(k)==26 and Pack.piece_id(26)==k and Cargo.weight(26)==29.,"bench crate maps to furniture 20")
	check(!Pack.is_package(23) and Cargo.TYPES[23].title=="旅行引擎" and Cargo.TYPES[25].title=="动力电池","old engine and battery IDs stay intact")
	SaveSystem.path="user://launcher_test_%d.json"%OS.get_process_id()
	var w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	await tick(6)
	var p=w.players[1]
	var c=w.combat
	equipment_test(p,c)
	var room=w.car.cabin
	var panel=w.ui.weapon_panel
	c.config_path="user://launcher_test_%d.cfg"%OS.get_process_id()
	c.parts=Parts.DEFAULTS.duplicate()
	c._on_parts_changed()
	w.pause_game(true)
	w.menu("weapon_open")
	check(!panel.visible,"travel pause cannot modify launcher")
	w.pause_game(false)
	var spot={}
	for surface in w.car.rig.surfaces():
		if surface.key!="cabin:floor":continue
		for z in [2.96,2.51,1.95,.65,3.25]:
			var delta=Vector3(.18,.72,z)-surface.origin
			spot={"surface":surface,"uv":Vector2(delta.dot(surface.u_axis),delta.dot(surface.v_axis)),"angle":0.}
			if room.install_piece(p,k,spot):break
	check(room.pieces[k].placed,"bench fits a standard cabin")
	if !room.pieces[k].placed:
		get_tree().quit(1)
		return
	p.offset=room.pieces[k].pos+Vector3(0,-.58,-1.05)
	p.update_pose()
	var dir=(w.car.to_global(room.pieces[k].pos)-p.eye()).normalized()
	p.pitch=asin(dir.y)
	p.yaw=atan2(-dir.x,-dir.z)-w.car.rotation.y
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)
	check(room.hit(p)==k and w.bench_access(p,k),"eye ray grants local access")
	var original=c.parts.duplicate()
	room.action(p,"use")
	check(panel.visible and w.paused,"bench enters work order")
	panel._preset(1)
	check(c.parts==original and panel.draft!=original,"preview is separate")
	w.menu("weapon_close")
	check(!w.paused and c.parts==original,"cancel leaves gun alone")
	w.open_bench(p,k)
	panel._preset(1)
	room.pieces[k].hp=0
	w.menu("weapon_apply")
	check(panel.visible and c.parts==original,"broken furniture refuses commit")
	room.pieces[k].hp=99
	w.menu("weapon_apply")
	var disk=ConfigFile.new()
	check(!w.paused and c.parts.payload=="rubber" and disk.load(c.config_path)==OK and disk.get_value("weapon","stock")=="spring","confirm persists all choices")
	c.ammo_in_mag=2
	w.act(p,"favorite",p.life.LAUNCHER*4+2)
	w.act(p,"slot",2)
	check(c.cannon_active and p.life.has_kind(p.life.LAUNCHER) and w.utility.tool(p)==p.life.LAUNCHER,"favorite equips without freeing tiles")
	w.act(p,"slot",1)
	check(!c.cannon_active and p.hammer,"regular tool replaces weapon")
	w.act(p,"slot",2)
	c.enter_arena(p)
	await tick(3)
	if c.arena_active:
		var saved=c.parts.duplicate()
		check(c.hands.sleeves.size()==2 and c.hands.cradle.get_parent()==c.cannon and c.hands.glove.get_parent()==c.cannon,"both gloves and sleeves belong to the held gun")
		check(c.hands.cradle.position.z<-.2 and c.hands.glove.position.z>.1,"support hand forward, trigger hand at grip")
		check(p.courier.limbs.size()==2 and p.courier.local and p.courier.head==p.head,"local courier has articulated legs and head")
		var bits=c.presentation(p)
		check(bits&1 and ((bits>>1)&7)==1,"equipped multi-barrel pose")
		var audio_set=w.audio.sfx_streams
		check(audio_set.fire0.mix_rate==44100 and audio_set.fire0.data!=audio_set.fire1.data and audio_set.fire1.data!=audio_set.fire2.data,"three distinct 44.1 kHz air reports")
		check(c.fire(p) and c.ammo_in_mag==3 and c.projectiles.size()==3,"triple launcher fires three rounds")
		check(c.muzzle_flash.visible and c.muzzle_flash.get_child_count()==8 and (c.presentation(p)>>5)!=(bits>>5),"shot serial and radial flash on discharge")
		var camera_fx=w.fps_view
		var shake=camera_fx.shake_scale
		camera_fx.shake_scale=1.
		var initial=camera_fx._shot_offset(.033)
		var rebound=camera_fx._shot_offset(.033)
		check(initial.length()>.001 and initial.length()<.006 and rebound.dot(initial)<0.,"one bounded impulse per volley with fast reversal")
		var age=camera_fx.shot_age
		check(!c.fire(p) and camera_fx.shot_age==age,"cooldown does not restart shake")
		camera_fx.shake_scale=shake
		await tick(24)
		check(camera_fx._shot_offset(0.)==Vector3.ZERO,"pulse stops between shots")
		check(c.rig.rotor.rotation.x>2.5 and c.fire(p) and c.reloading and c.ammo_in_mag==0,"drum indexes and begins empty reload")
		await tick(3)
		check(c.presentation(p)&16,"reload flag shared with character model")
		check(c.rig.rounds.all(func(m):return !m.visible),"empty glass barrels hide payloads")
		await tick(117)
		check(!c.reloading and c.ammo_in_mag==6 and c.rig.rounds.all(func(m):return m.visible),"reload refills drum and chamber models")
		w.pause_game(true)
		w.menu("weapon_open")
		panel._preset(2)
		w.menu("weapon_apply")
		check(c.parts.payload=="mash","sandbox can preview an alternative")
		c.aim_test=true
		await tick(18)
		check(c.ads_blend>.9 and w.fps_view.ads_zoom==c.stats().zoom,"sight controls aiming")
		var view=w.fps_view
		check(absf(view.look_input(Vector2.ZERO,Vector2(100,0)).x)<view.sensitivity*100.,"aim scales mouse sensitivity")
		check(c.fire(p) and c.ammo_in_mag==3 and !c.fire(p),"one shot debits ammo, cooldown prevents double fire")
		check(view.shot_age==0. and view.shot_strength<=.75,"aimed shot triggers reduced shake")
		var old_shake=view.shake_scale
		view.shake_scale=0.
		check(view._shot_offset(0.)==Vector3.ZERO,"camera shake preference respected")
		view.shake_scale=old_shake
		var enemy=c.enemies[0]
		var shot=c.projectiles.back()
		check(absf(w.camera.to_local(shot.global_position).x)<.002,"aimed shot starts on sight axis")
		var point=enemy.global_position+Vector3(0,.4,.15)
		shot._handle_impact(enemy,point,Vector3.BACK)
		check(enemy.hp<90. and enemy.sticky>2. and enemy.stagger>0.,"sticky round transfers momentum and slows")
		await tick(3)
		enemy.take_hit(enemy.global_position+Vector3.UP*.42,Vector3.RIGHT,Vector3.RIGHT*75.,48.,150.,1.55,true)
		await tick(5)
		check(enemy.dead and enemy.pending_impulses.is_empty() and enemy.linear_velocity.x>1.,"fatal impulse survives death")
		head_test(w,p,c)
		c.cycle_drill(p)
		check(c.arena_mode==3 and c.enemies.map(func(e):return e.tactics.kind)==c.CONVOY,"convoy drill deploys four specialists")
		var scout=c.enemies[2]
		scout.tactics.radar.contact(p)
		check("红隼定位中" in c.drill_title(),"HUD shows live scout lock")
		for unit in c.enemies:
			unit.tactics.radar.pause_left=0.
			unit.tactics.radar.observe(.1)
		check(c.enemies[0].tactics.radar.visible,"convoy pulses render at arena coordinates")
		c.cycle_drill(p)
		check(c.arena_mode==1 and c.alive_enemies()==1 and c.enemies[0].tactics.kind=="runner","single duel starts clean")
		c.enemies[0].dead=true
		c._arena_update_keep(.05,p)
		c._arena_update_keep(2.5,p)
		check(c.alive_enemies()==1 and c.enemies.back().tactics.kind=="ram","duel rotates opponent")
		c.cycle_drill(p)
		check(c.arena_mode==2 and c.alive_enemies()==2,"wave drill starts in pairs")
		for count in [3,4,2]:
			for e in c.enemies:e.dead=true
			c._arena_update_keep(.05,p)
			c._arena_update_keep(2.5,p)
			check(c.alive_enemies()==count,"wave advances to %d"%count)
		c.cycle_drill(p)
		check(c.arena_mode==0 and c.alive_enemies()==4,"cycle back to mixed")
		c.enemies[2].dead=true
		c._arena_update_keep(3.,p)
		check(c.enemies.back().tactics.kind=="lobber" and c.alive_enemies()==4,"respawn preserves missing role")
		await throw_test(c,p)
		c.exit_arena()
		check(c.parts==saved and c.ammo_in_mag==2,"leaving arena restores road build and ammo")
	else:check(false,"enter arena")
	print("LAUNCHER DONE failed=",failed)
	get_tree().quit(1 if failed else 0)

func equipment_test(p,c):
	var bag=p.life
	var kind=bag.LAUNCHER
	var row=[kind,16,0]
	var index=bag.items.find(row)
	check(index>=0 and bag.bounds(row).size==Vector2i(3,2) and bag.fits(row,index),"physical launcher starts inside pack")
	check(!bag.consume(index) and !bag.drink(kind),"launcher is equipment, not a bottle")
	c.set_cannon(true)
	check(!c.cannon_active,"cannot draw without a favorite")
	var locker=preload("res://scripts/Inventory.gd").new()
	var code=bag.command(0,0,1,row,0,1)
	check(bag.transfer(bag,locker,code) and locker.bounds(locker.items[0]).size==Vector2i(2,3),"rotate into cabinet")
	var again=preload("res://scripts/Survival.gd").new()
	again.sync(bag.pack())
	check(!again.has_kind(kind) and !again.launcher_pending,"save with stowed weapon never duplicates it")
	var legacy=bag.pack().slice(0,12)
	again.sync(legacy)
	check(again.has_kind(kind) and !again.launcher_ready(),"legacy inventory gains one unfavorited weapon")
	legacy[3]=PackedByteArray([254,0])
	for i in 40:legacy[3].append_array(PackedByteArray([9,i,0,100]))
	again.sync(legacy)
	check(again.launcher_pending and again.items.size()==40,"migration never deletes items from a full bag")
	for i in [10,9,8,2,1,0]:again.erase_item(i)
	again.deliver_launcher()
	check(again.has_kind(kind) and !again.launcher_pending,"pending weapon delivered after space clears")
	check(bag.transfer(bag,locker,bag.command(0,1,0,[kind,0,1],16,0)),"inventory transfer round trip")
	var supplies=c.w.supplies
	bag.erase_item(bag.items.find(row))
	supplies.sync_drops([[kind,0,0.,3.,0.]])
	check(supplies.loose.size()==1 and supplies.loose[0].find_child("Barrel",true,false)!=null,"dropped launcher has world geometry")
	supplies.recover(p,0)
	check(bag.has_kind(kind) and supplies.loose.is_empty(),"launcher can be picked back up")

func head_test(w,p,c):
	var target=c.enemies[1]
	c.parts=Parts.normalize({"head":"brine","mag":"mag_drum"})
	c._on_parts_changed()
	check(c.fire(p),"ice shot")
	var pt=target.global_position
	c.projectiles.back()._handle_impact(target,pt,Vector3.UP)
	check(target.frost>2. and target.crystals.visible,"frozen shell")
	var health=target.hp
	c.cooldown=0.
	c.fire(p)
	c.projectiles.back()._handle_impact(target,pt,Vector3.UP)
	check(target.frost==0. and !target.crystals.visible and health-target.hp>45.,"second shot breaks shell")
	c.parts=Parts.normalize({"head":"fries","mag":"mag_drum"})
	c._on_parts_changed()
	var total=c.projectiles.size()
	c.ads_blend=0.
	c.fire(p)
	var horiz=c.projectiles[-1].linear_velocity-c.projectiles[-5].linear_velocity
	check(c.projectiles.size()==total+5 and c.ammo_in_mag==5 and is_equal_approx(c.projectiles[-1].mass*5.,.8),"five slices share one potato")
	c.ads_blend=1.
	c.cooldown=0.
	c.fire(p)
	var vert=c.projectiles[-1].linear_velocity-c.projectiles[-5].linear_velocity
	check(absf(horiz.normalized().dot(vert.normalized()))<.04,"ADS rotates fan by a quarter turn")
	c.parts=Parts.normalize({"head":"kettle","body":"bellows","mag":"mag_tube"})
	c._on_parts_changed()
	c.trigger(p)
	c.update(.52)
	check(c.charging and c.compression>.5 and c.ammo_in_mag==4 and c.rig.bellows.scale.z<.7,"bellows stores pressure without spending ammo")
	w.pause_game(true)
	w.pause_game(false)
	check(!c.release_trigger(p) and c.ammo_in_mag==4,"pause cancels charge")
	c.trigger(p)
	c.update(.97)
	check(c.release_trigger(p) and c.ammo_in_mag==3 and c.projectiles.back().linear_velocity.length()>39.,"release consumes one charged round")
	var jet=c.projectiles.back()
	var nearby=c.enemies[2]
	var count=nearby.pending_impulses.size()
	jet._handle_impact(null,nearby.global_position+Vector3.UP*.4,Vector3.UP)
	jet._handle_impact(null,nearby.global_position+Vector3.UP*.4,Vector3.UP)
	check(jet.vented and nearby.pending_impulses.size()==count+1,"steam impulse once per projectile")

func throw_test(c,p):
	var gun=preload("res://scripts/GravityGun.gd")
	var w=c.w
	c.ink.show_menu(c)
	var key=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_G
	c.ink.input(c,p,key)
	check(!c.cannon_active and p.life.has_kind(5),"rack equips the field glove")
	check(w.gun.tips.size()==5 and w.gun.digits.all(func(d):return d.size()==3),"five independently articulated digits")
	check(preload("res://scripts/Tablet.gd").read_icon("",5)!=null,"field glove has its own inventory icon")
	var victim=c.enemies[0]
	victim.freeze=true
	victim.set_physics_process(false)
	var previous=victim.hp
	victim.break_side(false,Vector3.FORWARD)
	await tick(3)
	var part=c.debris.back()
	var forward=p.aim()
	part.global_position=p.eye()+forward*1.7
	part.linear_velocity=Vector3.ZERO
	part.angular_velocity=Vector3.ZERO
	victim.global_position=p.eye()+forward*4.4+Vector3.UP*.18
	await tick(2)
	check(gun.grab(p) and gun.resolve(p,w.cargo.goods)==part,"gravity ray picks up detached robot arm")
	w.gun.pose(.07,true,true,.85)
	check(w.gun.extend>.5 and w.gun.tension>.2 and w.gun.halos[0].modulate.a>.5,"fingers extend and brighten on grip")
	w.gun.intent("throw",true)
	check(w.gun.launch==0.,"forward gesture on throw")
	gun.release(p,w.cargo.goods,true)
	await tick(24)
	check(victim.hp<previous and part.thrower==0 and p.held<0,"throw deals one physical impact then disarms")
	c.set_cannon(true)
