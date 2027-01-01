extends RigidBody3D
## Offline debris stays physical until it fades. Only an intentional throw
## arms it, and the very first contact consumes that throw, including walls.
const PICK_LAYER=1<<20
const FIRST_ID=1000000
const ROBOTS=64
var lifetime=12.
var thrower=0
var incoming=Vector3.ZERO

func _ready():
	set_meta("pid",FIRST_ID+get_instance_id())
	set_meta("title","机器人残件")
	set_meta("holder",0)
	mass=2.6
	collision_layer=PICK_LAYER
	continuous_cd=true
	contact_monitor=true
	max_contacts_reported=3
	body_entered.connect(_impact)

func lift():
	thrower=0
	collision_mask&=~ROBOTS
	lifetime=12.

func toss(peer,velocity):
	thrower=peer
	incoming=velocity
	collision_mask|=ROBOTS

func _physics_process(dt):
	var w=get_parent()
	if w.paused:return
	var holder=get_meta("holder",0)
	if holder:
		var p=w.players.get(holder)
		if is_instance_valid(p) and p.held==get_meta("pid"):return
		if is_instance_valid(p):p.remove_collision_exception_with(self)
		set_meta("holder",0)
		gravity_scale=1.
	if thrower and linear_velocity.length_squared()>1.:incoming=linear_velocity
	lifetime-=dt
	if lifetime<=.35:
		collision_layer=0
		get_child(1).scale=Vector3.ONE*maxf(.001,lifetime/.35)
	if lifetime<=0.:queue_free()

func _impact(other):
	if !thrower:return
	var peer=thrower
	thrower=0
	set_deferred("collision_mask",collision_mask&~ROBOTS)
	if incoming.length()<4. or !(other is RigidBody3D) or !(other.collision_layer&ROBOTS):return
	if other.has_method("take_hit"):_resolve.call_deferred(other,peer,incoming,global_position)

func _resolve(bot,peer,velocity,point):
	if is_queued_for_deletion() or !is_instance_valid(bot) or bot.is_queued_for_deletion() or bot.dead:return
	var combat=get_parent().combat
	var damage=clampf(velocity.length()*mass*1.25,8.,55.)
	bot.set_meta("exp_attacker",peer)
	bot.take_hit(point,velocity.normalized(),velocity*mass*.78,velocity.length(),damage,mass,false)
	combat.impact_fx(point,velocity.length(),false,-velocity.normalized())
	combat.ink.audio.cue(get_parent(),"strike",point,.76,3)
	if !bot.invincible:combat.register_hit(bot,point,damage,false,bot.dead)
