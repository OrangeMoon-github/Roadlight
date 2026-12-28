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
	enumerate_parts(0,{})
	check(combinations==2916 and failed==0,"all 2916 builds resolve")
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
	c.enter_arena(p)
	await tick(3)
	if c.arena_active:
		var saved=c.parts.duplicate()
		check(c.fire(p) and c.ammo_in_mag==3 and c.projectiles.size()==3,"triple launcher fires three rounds")
		await tick(24)
		check(c.rig.rotor.rotation.x>2.5 and c.fire(p) and c.reloading and c.ammo_in_mag==0,"drum indexes and begins empty reload")
		await tick(3)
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
		c.exit_arena()
		check(c.parts==saved and c.ammo_in_mag==2,"leaving arena restores road build and ammo")
	else:check(false,"enter arena")
	print("LAUNCHER DONE failed=",failed)
	get_tree().quit(1 if failed else 0)
