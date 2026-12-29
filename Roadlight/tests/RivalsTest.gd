extends Node3D
const G=preload("res://scripts/Geo.gd")
const Tablet=preload("res://scripts/Tablet.gd")
var combat=preload("res://scripts/CombatSystem.gd").new()
var players={}
var paused=false
var ui
var audio
var failures=0
var player=preload("res://scripts/PlayerController.gd").new()

func check(ok,text):
	if !ok:failures+=1
	print("PASS " if ok else "FAIL ",text)

func tick(frames):
	for i in frames:await get_tree().physics_frame

func fresh(kind,distance):
	combat.clear_world()
	player.inside=false
	player.life.hp=90.
	player.position=Vector3.ZERO
	player.velocity=Vector3.ZERO
	var e=combat.spawn_enemy_at(Vector3(0.,0.,-distance),kind)
	# These checks exercise already-alert combat. PulseTest covers acquisition.
	e.visual_yaw=PI
	e.tactics.target=player
	e.attack_cd=.07
	return e

func _ready():
	var ui_test=Tablet.new()
	add_child(ui_test)
	var texture=ui_test.item_icon(30)
	check(texture!=null and texture.get_size()==Vector2(480,320),"backpack texture without editor import")
	var backup=Tablet.read_icon("res://assets/ui/items/missing.png",30)
	check(backup!=null and backup.get_image().get_pixel(200,140).a>.9,"absent weapon art has a drawn fallback")
	ui_test.free()
	add_child(combat)
	combat.w=self
	add_child(player)
	players[1]=player
	G.wall(self,Vector3.DOWN*.25,Vector3(60,.5,60))
	var e=fresh("runner",1.44)
	await tick(14)
	check(e.tactics.state==e.tactics.SWING and player.life.hp==90.,"swing telegraphs before contact")
	player.position.x=3.
	await tick(25)
	check(player.life.hp==90.,"sidestep avoids locked melee arc")
	e=fresh("runner",1.44)
	await tick(46)
	check(player.life.hp==86.,"only one contact per swing")
	var wall=G.wall(self,Vector3(0,1,-.68),Vector3(6,2,.1))
	e=fresh("runner",1.45)
	await tick(45)
	check(player.life.hp==90. and !e.tactics.target,"wall blocks acquisition and melee")
	wall.queue_free()
	await tick(2)
	e=fresh("ram",6.)
	await tick(26)
	check(e.tactics.state==e.tactics.WIND_UP and e.tactics.hint.visible,"charge shows a lane")
	player.position.x=3.
	await tick(80)
	check(player.life.hp==90. and e.global_position.z>-2.,"charge commits to original lane")
	e=fresh("ram",5.)
	await tick(104)
	check(player.life.hp==78. and player.velocity.z>7.,"ram knocks back once")
	e=fresh("ram",5.)
	await tick(22)
	e.chill()
	await tick(88)
	check(!e.tactics.hint.visible and player.life.hp==90.,"freeze interrupts charge")
	check(!e.plume.visible and e.position.y<.66,"ice stops lift during freeze")
	e=fresh("lobber",9.)
	await tick(55)
	check(combat.hazards.size()==1,"ranged attacker launches one marked can")
	player.position.x=4.
	await tick(90)
	check(player.life.hp==90.,"dodge marked landing point")
	e=fresh("lobber",9.)
	await tick(120)
	check(player.life.hp<90. and player.life.hp>80.,"can lands and detonates once")
	e=fresh("lobber",9.)
	await tick(50)
	wall=G.wall(self,Vector3(0.,2.5,-4.),Vector3(6.,5.,.25))
	await tick(90)
	check(player.life.hp==90.,"solid obstruction intercepts airborne can")
	wall.queue_free()
	await tick(2)
	e=fresh("repair",7.)
	var other=combat.spawn_enemy_at(Vector3(1.,0.,-7.),"ram")
	other.hp=45.
	other.freeze=true
	other.set_physics_process(false)
	await tick(17)
	check(e.tactics.state==e.tactics.MEND,"medic links to wounded ally")
	e.take_hit(e.position,Vector3.UP,Vector3.ZERO,8.,2.,.3,false)
	await tick(80)
	check(other.hp==45.,"hit cancels repair")
	await tick(145)
	check(other.hp==71.,"repair channels once and respects cooldown")
	player.inside=true
	await tick(18)
	check(!is_instance_valid(e.tactics.target),"cabin occupant is not a target")
	e=fresh("runner",5.)
	player.inside=true
	await tick(70)
	check(e.grounded and e.position.y>.92 and e.position.y<1.11 and e.plume.visible,"hover spring holds clearance")
	var ray=PhysicsRayQueryParameters3D.create(Vector3(0,.27,-7.),Vector3(0,.27,-3.),64)
	check(get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"shots pass under nozzle")
	e.take_hit(e.position-Vector3.UP*.39,Vector3.UP,Vector3.ZERO,8.,2.,.3,false)
	await tick(29)
	check(!e.plume.visible and e.position.y<.62,"jet hit cuts thrust and drops hull")
	await tick(74)
	check(e.plume.visible and e.position.y>.89,"thruster relights after disruption")
	e.take_hit(e.position,Vector3.UP,Vector3.ZERO,8.,200.,.3,false)
	await tick(32)
	check(e.dead and !e.plume.visible and e.position.y<.7,"wreck stays grounded")
	combat.clear_world()
	print("RIVALS DONE failures=",failures)
	get_tree().quit(1 if failures else 0)
