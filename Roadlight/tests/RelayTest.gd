extends Node
var failed=0
var w
var c
var p
var run

func check(ok,msg):
	if !ok:failed+=1
	print("PASS " if ok else "FAIL ",msg)

func tick(n=2):
	for j in n:await get_tree().physics_frame

func press(key):
	var e=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	w._unhandled_input(e)

func _ready():
	SaveSystem.path="user://relay_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	await tick(6)
	c=w.combat
	run=c.relay
	p=w.players[1]
	var original=p.life
	original.hp=49.
	var old=c.parts.duplicate()
	var ammo=c.ammo_in_mag
	press(KEY_K)
	await tick(4)
	check(run.phase==run.ARMORY and c.arena_active and p.life!=original,"K opens a sandbox with separate player data")
	press(KEY_1)
	await tick(4)
	check(run.phase==run.FIGHT and c.cannon_active and c.parts.barrel=="arc" and c.rig.feeds.size()==8,"arc loadout and live ammo counter")
	SaveSystem.save_station(w.grid,w.cargo)
	check(SaveSystem.read_station().survivor[0]==49.,"autosave retains travel health")
	check(c.fire(p) and c.projectiles.back().platform=="arc","weapon action travels with shot")
	c.cooldown=0.
	c.ammo_in_mag=1
	c.ads_blend=1.
	check(c.fire(p) and c.projectiles.back().precision and is_equal_approx(c.projectiles.back().damage_scale,c.stats().damage_coeff*1.4),"iris and final cell effects are attached at fire time")
	run.chips=["boost","refund","heart","ice"]
	p.dodge_serial+=1
	run.tick(.016,p)
	check(run.stored>0.,"dodge charges the capacitor")
	run.on_kill()
	check(c.ammo_in_mag==1 and !c.reloading,"kill refund cancels empty reload")
	p.life.hp=70.
	run.on_hit(c.enemies[0],10.,true)
	run.on_hit(c.enemies[0],10.,true)
	check(p.life.hp==75.,"healing respects cooldown")
	run.chips.clear()
	run.kills=0
	run.stored=0.
	var bot=c.enemies[0]
	bot.take_hit(bot.position,Vector3.RIGHT,Vector3.ZERO,20.,52.,.8,false)
	check(bot.breached and c.debris.size()==1 and bot.hp>0.,"nonlethal rupture launches real part")
	for wave in 4:
		if wave==3:
			var boss=run.boss
			boss.take_hit(boss.position,Vector3.RIGHT,Vector3.ZERO,10.,210.,.8,false)
			await tick(3)
			check(run.enraged and boss.tactics.cargo.front()=="burner","boss half health changes cargo")
		for e in c.enemies:
			e.take_hit(e.position,Vector3.RIGHT,Vector3.ZERO,20.,500.,1.,false)
		await tick(35)
		if wave<3:
			check(run.phase==run.SALVAGE and run.options.size()==3 and run.options.all(func(id):return id not in run.chips),"unique choices %d"%wave)
			press(KEY_2)
			await tick(3)
			check(run.phase==run.FIGHT and run.chips.size()==wave+1,"advance %d"%wave)
	check(run.phase==run.WON and run.kills==12,"four-wave victory")
	press(KEY_K)
	press(KEY_2)
	await tick(4)
	check(c.parts.barrel=="tide" and run.kills==0 and run.chips.is_empty(),"restart clears perks and changes weapon")
	p.life.hp=0.
	await tick(4)
	check(run.phase==run.LOST and !p.inside,"failure stays in arena")
	press(KEY_P)
	check(!run.active() and !c.arena_active and p.life==original and p.life.hp==49. and c.parts==old and c.ammo_in_mag==ammo,"exit restores player, ammo and configuration")
	press(KEY_K)
	press(KEY_3)
	await tick(3)
	check(c.parts==old and c.cannon_active,"own workbench build supported")
	press(KEY_P)
	check(!run.active() and c.debris.is_empty() and c.enemies.is_empty() and p.life==original,"mid-run exit also restores player")
	print("RELAY DONE failed=",failed)
	get_tree().quit(int(failed>0))
