extends Node3D
const G=preload("res://scripts/Geo.gd")
var combat=preload("res://scripts/CombatSystem.gd").new()
var players={}
var paused=false
var ui
var expedition
var audio
var failures=0
var player=preload("res://scripts/PlayerController.gd").new()

func check(ok,text):
	if !ok:failures+=1
	print("PASS " if ok else "FAIL ",text)

func tick(frames):
	for i in frames:await get_tree().physics_frame

func reset(kind,distance,yaw=0.):
	combat.clear_world()
	player.inside=false
	player.life.hp=90.
	player.life.burning=0.
	player.position=Vector3.ZERO
	player.velocity=Vector3.ZERO
	var unit=combat.spawn_enemy_at(Vector3(0.,0.,distance),kind)
	unit.tactics.radar.pause_left=0.
	unit.visual_yaw=yaw
	return unit

func listener(at):
	var buddy=combat.spawn_enemy_at(at,"runner")
	buddy.set_physics_process(false)
	buddy.freeze=true
	return buddy

func _ready():
	add_child(combat)
	combat.w=self
	add_child(player)
	players[1]=player
	G.wall(self,Vector3.DOWN*.25,Vector3(100,.5,100))
	await tick(2)
	var e=reset("runner",6.,PI)
	await tick(84)
	check(!e.tactics.target and e.tactics.radar.broadcast_count==0,"rear blind spot")
	e=reset("runner",6.)
	# Isolate the search wave from passive sight; idle patrols no longer sweep.
	e.tactics.vision_cd=.65
	e.tactics.radar.receive(Vector3.ZERO)
	var close=listener(Vector3(6,0,6))
	var far=listener(Vector3(16,0,6))
	await tick(14)
	var radar=e.tactics.radar
	check(radar.global_position.distance_to(radar.origin())<.001 and radar.global_position.y>1.2,"wave follows eye rather than floor")
	var bounds=radar.mesh.get_aabb()
	check(bounds.position.y<-.5 and bounds.end.y>.5,"scan has upper and lower lobes")
	var pupil=radar.eyes[0][0]
	var eye_at=pupil.position
	check(e.tactics.radar.visible and !e.tactics.target,"wave must reach player before contact")
	await tick(25)
	check(e.tactics.target==player and e.tactics.radar.reporting>0. and e.tactics.state==0,"reports before attacking")
	check(close.tactics.memory>0. and !close.tactics.target and far.tactics.memory==0.,"ordinary radio limits range and shares a snapshot")
	player.position.x=1.5
	await tick(14)
	check(eye_at.distance_to(pupil.position)>.001 and radar.focus>.96,"pupil tracks moving target and contracts")
	check(close.tactics.last_seen.x==0.,"ordinary alert cannot track behind walls")
	await tick(46)
	check(e.position.z<5.2,"pursuit starts after radio delay")
	var wall=G.wall(self,Vector3(0,1.5,2.),Vector3(8,3,.3))
	e=reset("scout",7.,PI)
	e.tactics.vision_cd=.53
	e.tactics.radar.receive(Vector3.ZERO)
	await tick(80)
	check(!e.tactics.target,"opaque cover occludes circular scan")
	wall.queue_free()
	await tick(2)
	e=reset("scout",7.,PI)
	e.tactics.vision_cd=.53
	e.tactics.radar.receive(Vector3.ZERO)
	far=listener(Vector3(22,0,6))
	await tick(31)
	check(e.tactics.target==player and far.tactics.memory>0.,"rear detection and long range broadcast")
	player.position.x=2.
	await tick(19)
	check(far.tactics.last_seen.x==2. and e.tactics.radar.broadcast_count>=3,"scout transmits moving position")
	wall=G.wall(self,Vector3(0,1.5,3.),Vector3(9,3,.3))
	await tick(5)
	player.position.x=-1.
	await tick(20)
	check(!e.tactics.target and far.tactics.last_seen.x==2.,"loss of line of sight stops updates")
	wall.queue_free()
	await tick(2)
	e.tactics.radar.contact(player)
	e.chill()
	player.position.x=3.
	await tick(24)
	check(far.tactics.last_seen.x==-1. and !e.tactics.radar.visible,"frozen scout cannot relay")
	e=reset("burner",4.)
	await tick(72)
	check(e.tactics.state==e.tactics.IGNITE and player.life.hp==90.,"burner preheats")
	await tick(50)
	check(e.tactics.state==e.tactics.BURN and player.life.burning>0. and player.life.hp<90.,"jet sets survivor on fire")
	var hp=player.life.hp
	player.position.x=4.
	await tick(28)
	check(hp==player.life.hp,"locked cone can be dodged")
	e.chill()
	check(!e.tactics.hint.visible,"freeze extinguishes stream")
	e=reset("burner",4.)
	await tick(70)
	wall=G.wall(self,Vector3(0,1,2.),Vector3(4,2,.3))
	await tick(104)
	check(player.life.hp==90.,"cover blocks heat during sweep")
	wall.queue_free()
	await tick(2)
	e=reset("carrier",9.)
	await tick(92)
	check(e.tactics.state==e.tactics.DEPLOY and !e.plume,"wheeled transport starts unloading")
	e.take_hit(e.position,Vector3.UP,Vector3.ZERO,10.,1.,1.,false)
	await tick(43)
	check(e.tactics.cargo.size()==2 and combat.alive_enemies()==1,"interrupted deployment preserves seats")
	e=reset("carrier",9.)
	await tick(155)
	check(e.tactics.cargo.size()==1 and combat.alive_enemies()==2,"carrier releases ground escort")
	await tick(230)
	check(e.tactics.cargo.is_empty() and combat.alive_enemies()==3,"two seats limit reinforcements")
	e=reset("crawler",11.)
	await tick(164)
	check(e.tactics.cargo.size()==1 and combat.enemies.size()==2 and combat.enemies.back().flight>0.,"tracked launcher tosses a live unit")
	await tick(62)
	check(combat.enemies.back().flight==0. and combat.enemies.back().position.z<8.,"airborne unit lands forward")
	await tick(55)
	check(!combat.hazards.is_empty(),"crawler alternates deployment and long-range shell")
	combat.clear_world()
	await tick(2)
	check(combat.enemies.is_empty() and combat.hazards.is_empty(),"teardown clears drops and artillery")
	print("PULSE DONE failures=",failures)
	get_tree().quit(1 if failures else 0)
