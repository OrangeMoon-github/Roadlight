extends Node3D
const G=preload("res://scripts/Geo.gd")
const FX=preload("res://scripts/FieldEffects.gd")
var player=preload("res://scripts/PlayerController.gd").new()
var combat=preload("res://scripts/CombatSystem.gd").new()
var players={}
var audio
var ui
var fps_view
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
	player.position.z=18.
	for i in 3:
		var bot=unit(["prism","chime","scout"][i],Vector3((i-1)*4.,0,0))
		bot.freeze=true
		bot.set_physics_process(false)
		bot.hull.animate(.016)
		check(bot.hull.jets.size()==[2,4,0][i] and bot.hull.pods.size()==[0,0,2][i],"drive set %s"%bot.tactics.kind)
	await tick(3)
	for bot in combat.enemies:
		var at=bot.hull.ports[0][0].global_position
		var q=PhysicsRayQueryParameters3D.create(at+Vector3.BACK,at+Vector3.FORWARD,1<<22)
		q.collide_with_areas=true
		var impact=get_world_3d().direct_space_state.intersect_ray(q)
		check(impact and impact.collider.get_meta("hull")==bot,"moving port ray %s"%bot.tactics.kind)
	var scout=combat.enemies[2]
	var before=scout.hull.pods[0].rotation.y
	scout.hull.animate(.1)
	check(before!=scout.hull.pods[0].rotation.y and scout.hull.pods[0].rotation.y*scout.hull.pods[1].rotation.y<0.,"counter-rotating fan pair")
	var bot=combat.enemies[0]
	bot.tactics.state=bot.tactics.SNIPE
	bot.tactics.timer=.15
	bot.tactics.total=1.5
	bot.hull.animate(.24)
	check(bot.hull.charge>.8 and bot.visual.position.y>.07,"wings lift on beam lock")
	await tick(2)
	var shot=combat.PotatoProjectile.new()
	shot.setup(self)
	add_child(shot)
	shot.set_physics_process(false)
	var drive_at=bot.hull.ports[0][0].global_position
	shot.last_pos=drive_at+Vector3.BACK
	shot.global_position=drive_at+Vector3.FORWARD
	shot.linear_velocity=Vector3.FORWARD*21.
	shot._physics_process(.016)
	check(shot.splatted and bot.hp<bot.max_hp and bot.hull.drives[0].cut>0.,"swept projectile reaches wing engine")
	bot.hull.animate(.17)
	check(!bot.hull.jets[0][1].visible and bot.hull.jets[1][1].visible and bot.hull.lift_factor<.6 and bot.hull.list_angle>.16,"single motor loss reduces lift and banks toward hit")
	for step in 60:bot.hull.animate(1./60.)
	check(bot.hull.jets[0][1].visible and bot.hull.lift_factor==1. and absf(bot.hull.list_angle)<.02,"motor restarts and trim settles")
	bot.take_hit(bot.hull.ports[0][0].global_position,Vector3.FORWARD,Vector3.ZERO,20.,64.,.25,false)
	bot.hull.animate(.016)
	await tick(3)
	check(!bot.arm_roots[0].visible and bot.hull.ports[0][0].collision_layer==0,"lost wing stops intercepting shots")
	var dark=true
	for chunk in combat.debris:
		for jet in chunk.find_children("Exhaust","Node3D",true,false):dark=dark and !jet.visible
	check(dark and combat.debris.size()==1,"wreck has no thrust")
	combat.clear_world()
	await tick(3)
	var e=unit("prism",Vector3.ZERO)
	e.freeze=true
	e.set_physics_process(false)
	var a=Vector3(-2,.08,0)
	var b=Vector3(2,.08,0)
	var wall=G.wall(self,Vector3(1,1,0),Vector3(.1,2.,4.))
	await tick(2)
	combat.place_field("arc",a)
	combat.place_field("arc",b)
	check(!combat.fields.arc.wired,"no wire through masonry")
	wall.queue_free()
	await tick(3)
	combat.place_field("arc",a)
	await tick(8)
	check(combat.fields.arc.wired and e.hp==e.max_hp-34. and e.stagger>1.,"one wire hit per target")
	var can=preload("res://scripts/ScrapLob.gd").new()
	add_child(can)
	combat.hazards.append(can)
	can.launch(self,Vector3(2,1,0),Vector3(5,0,0))
	combat.place_field("tide",b)
	await tick(4)
	check(combat.fields.tide.captured.size()==1 and !is_instance_valid(can),"capture cancels incoming blast")
	await tick(35)
	check(combat.fields.tide.captured.is_empty() and e.hp==e.max_hp-86.,"return hits once")
	combat.clear_world()
	await tick(3)
	check(combat.fields.is_empty() and combat.hazards.is_empty(),"reset clears both fields")
	# Exercise real body_entered contacts in addition to direct placement.
	for x in [-2.,2.]:
		var bolt=combat.PotatoProjectile.new()
		bolt.setup(self)
		bolt.platform="arc"
		add_child(bolt)
		bolt.global_position=Vector3(x,1.25,1.)
		bolt.linear_velocity=Vector3.DOWN*12.
		combat.projectiles.append(bolt)
		await tick(12)
	check(combat.fields.has("arc") and combat.fields.arc.wired,"two projectile contacts lay a live wire")
	combat.clear_world()
	await tick(3)
	print("SIGNAL DONE failures=",failures)
	get_tree().quit(int(failures>0))
