extends RigidBody3D
## The host simulates loose parts. Remote copies only support picking. Only an intentional throw
## arms it, and the very first contact consumes that throw, including walls.
const PICK_LAYER=1<<20
const FIRST_ID=1000000
const ROBOTS=64
const G=preload("res://scripts/Geo.gd")
var source_id=-1
var piece_index=-1
var replica_id=-1
var target=Transform3D.IDENTITY
var lifetime=12.
var thrower=0
var incoming=Vector3.ZERO

func build(part):
	var hull=CollisionShape3D.new()
	hull.shape=SphereShape3D.new()
	hull.shape.radius=.18
	add_child(hull)
	if !is_instance_valid(part):
		# Late join after the original robot has despawned.
		var hub=G.group(self)
		for band in [[0.,.15,.16,"273946"],[.08,.13,.034,"da8239"],[.11,.08,.05,"809199"],[-.1,.12,.06,"475764"]]:
			G.cyl(hub,Vector3.UP*band[0],band[1],band[2],band[3])
		for i in 8:
			var fin=G.group(hub)
			fin.rotation.y=i*TAU/8.
			G.part(fin,Vector3(0,0,.146),Vector3(.058,.14,.025),"4d626c","alloy",.005)
		return
	var copy=part.duplicate(0)
	add_child(copy)
	copy.show()
	copy.transform=Transform3D.IDENTITY
	for flow in copy.find_children("Exhaust","Node3D",true,false):flow.hide()
	for mesh in copy.find_children("*","MeshInstance3D",true,false):mesh.material_overlay=null

static func pack_rows(c):
	var rows=[]
	if !c:return rows
	for part in c.debris:
		if !is_instance_valid(part) or !part.is_inside_tree() or part.is_queued_for_deletion():continue
		rows.append([part.get_meta("pid"),part.source_id,part.piece_index,part.global_position,
			part.global_basis.orthonormalized().get_rotation_quaternion(),part.get_meta("holder"),minf(part.lifetime/.35,1.)])
	return rows

static func sync_rows(c,rows):
	if !c:return
	var old={}
	for part in c.debris:
		if is_instance_valid(part):old[part.get_meta("pid")]=part
	c.debris.clear()
	for row in rows:
		var id=row[0]
		var part=old.get(id)
		var pose=Transform3D(Basis(row[4]),row[3])
		if !is_instance_valid(part):
			var bot=c.w.expedition.ghosts.get(row[1])
			var piece=null
			if is_instance_valid(bot):
				var pieces=bot.kit.wheels if bot.tactics.vehicle else bot.arm_roots
				if row[2]>=0 and row[2]<pieces.size():piece=pieces[row[2]]
			part=new()
			part.replica_id=id
			part.build(piece)
			c.w.add_child(part)
			part.global_transform=pose
		old.erase(id)
		part.target=pose
		part.set_meta("holder",row[5])
		part.collision_layer=PICK_LAYER if row[6]>=1. else 0
		part.get_child(1).scale=Vector3.ONE*maxf(.001,row[6])
		c.debris.append(part)
	for part in old.values():
		part.collision_layer=0
		part.queue_free()

func _ready():
	set_meta("pid",FIRST_ID+get_instance_id())
	set_meta("title","机器人残件")
	set_meta("holder",0)
	mass=2.6
	collision_layer=PICK_LAYER
	if replica_id>=0:
		set_meta("pid",replica_id)
		freeze=true
		collision_mask=0
		return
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
	if replica_id>=0:
		global_transform=global_transform.interpolate_with(target,1.-exp(-dt*35.))
		return
	if w.paused and !NetworkManager.online:return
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
	if bot.invincible:return
	if peer==1:
		combat.register_hit(bot,point,damage,false,bot.dead)
	else:
		var w=get_parent()
		if w.expedition:w.expedition.on_hit(bot,damage,false,peer)
		if w.players.has(peer):w.wreck_confirm.rpc_id(peer,damage,bot.dead,point)
