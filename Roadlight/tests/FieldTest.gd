extends Node3D
const G=preload("res://scripts/Geo.gd")
const FX=preload("res://scripts/FieldEffects.gd")
var player=preload("res://scripts/PlayerController.gd").new()
var combat=preload("res://scripts/CombatSystem.gd").new()
var players={}
var audio
var ui
var paused=false
var failures=0

func check(ok,msg):
	if !ok:failures+=1
	print("PASS " if ok else "FAIL ",msg)

func tick(n):
	for i in n:await get_tree().physics_frame

func unit(id,at):
	var e=combat.spawn_enemy_at(at,id)
	e.visual_yaw=PI
	e.tactics.target=player
	e.attack_cd=0.
	return e

func _ready():
	add_child(combat)
	combat.w=self
	add_child(player)
	player.inside=false
	player.position=Vector3.ZERO
	players[1]=player
	G.wall(self,Vector3.DOWN*.25,Vector3(60,.5,60))
	var e=unit("prism",Vector3(0,0,-9))
	await tick(70)
	check(e.tactics.state==e.tactics.SNIPE and e.tactics.hint.visible and player.life.hp==90.,"beam locks before firing")
	player.position.x=2.
	await tick(34)
	check(player.life.hp==90. and e.tactics.state==e.tactics.RECOVER,"sidestep after lock")
	combat.clear_world()
	player.position=Vector3.ZERO
	e=unit("prism",Vector3(0,0,-9))
	await tick(101)
	check(player.life.hp==76.,"hit exactly once along final aim")
	combat.clear_world()
	player.life.hp=90.
	e=unit("chime",Vector3(0,0,-3))
	await tick(40)
	check(e.tactics.state==e.tactics.PULSE and e.tactics.dial.visible,"pulse expands before damage")
	player.position.y=1.
	await tick(45)
	check(player.life.hp==90.,"jump counters pulse")
	combat.clear_world()
	player.position=Vector3.ZERO
	e=unit("chime",Vector3(0,0,-3))
	await tick(86)
	check(player.life.hp==80.,"grounded pulse connects once")
	combat.clear_world()
	player.life.hp=90.
	e=unit("chime",Vector3(0,0,-3))
	await tick(75)
	player.dodge_t=.18
	await tick(11)
	check(player.life.hp==90.,"dodge window negates pulse")
	player.dodge_t=0.
	combat.clear_world()
	var bots=[]
	for i in 4:
		var bot=unit("prism",Vector3(i*2,0,-8))
		bots.append(bot)
	await tick(8)
	check(bots[0].tactics.pressure(player)==1 and bots[3].tactics.pressure(player)==2,"at most two committed attacks")
	for bot in bots:
		bot.freeze=true
		bot.set_physics_process(false)
	var barrier=G.wall(self,Vector3(3,1,-8),Vector3(.2,3,7))
	await tick(2)
	FX.chain(combat,bots[0],20.)
	check(bots[1].hp<94. and bots[2].hp==94.,"electrical hops respect cover")
	barrier.queue_free()
	await tick(2)
	FX.chain(combat,bots[0],20.)
	check(bots[2].hp<94. and bots[3].hp==94.,"chain has a strict two-hop limit")
	for bot in bots:bot.pending_impulses.clear()
	FX.pull(combat,bots[0].global_position,1.)
	check(bots[1].pending_impulses[0][0].x<0. and bots[3].pending_impulses.is_empty(),"vortex pulls in range only")
	combat.clear_world()
	await tick(4)
	print("FIELD DONE failures=",failures)
	get_tree().quit(int(failures>0))
