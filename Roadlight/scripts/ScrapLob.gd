extends Node3D
# The landing point is fixed at wind-up. Sweep the arc against solid scenery
# and check the blast against player capsules (players have collision layer 0).
const G=preload("res://scripts/Geo.gd")
const RADIUS=2.05
const SOLIDS=1|2|4|32
var world
var start:Vector3
var landing:Vector3
var elapsed=0.
var duration=1.
var shell:Node3D
var marker:Node3D
var spent=false
var damage_scale=1.

static func ring(root,r,color):
	var mesh=TorusMesh.new()
	mesh.inner_radius=r-.036
	mesh.outer_radius=r+.036
	mesh.rings=48
	mesh.ring_segments=6
	var band=G.shape(root,mesh,Vector3.ZERO,Vector3.ONE,color)
	var mat=G.paint(color).duplicate()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	band.material_override=mat
	band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return band

func launch(w,origin:Vector3,goal:Vector3):
	world=w
	start=origin
	landing=goal
	duration=clampf(.58+start.distance_to(goal)*.047,.82,1.48)
	shell=G.group(self)
	shell.global_position=start
	G.cyl(shell,Vector3.ZERO,.144,.32,"d85829")
	for sign_y in [-1,1]:
		G.cyl(shell,Vector3.UP*.15*sign_y,.156,.05,"ffd071")
		G.cyl(shell,Vector3.UP*.18*sign_y,.105,.02,"2b3949")
	G.cyl(shell,Vector3.ZERO,.152,.07,"ffe4a1")
	marker=G.group(self)
	marker.global_position=goal+Vector3.UP*.035
	ring(marker,RADIUS,"ff6935")
	ring(marker,RADIUS,"ffe394")

func _physics_process(dt):
	if is_queued_for_deletion():return
	if spent or (world.paused and !NetworkManager.online):return
	elapsed+=dt
	var t=clampf(elapsed/duration,0.,1.)
	var pos=start.lerp(landing,t)+Vector3.UP*(.5*12.*duration*duration*t*(1.-t))
	var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(shell.global_position,pos,SOLIDS))
	if hit or t>=1.:
		detonate(hit.position+hit.normal*.06 if hit else pos)
		return
	pose(pos,t)

func pose(pos:Vector3,t:float):
	shell.global_position=pos
	shell.rotation.x=t*TAU*1.5
	shell.rotation.z=t*PI
	marker.get_child(1).scale=Vector3.ONE*maxf(.02,1.-t)

func detonate(at):
	if spent:return
	spent=true
	world.combat.impact_fx(at,26.,true,Vector3.UP,Color("ff8136"))
	for p in world.players.values():
		if !is_instance_valid(p) or p.sleeping or p.inside or p.life.hp<=0. or p.dodge_t>.075:continue
		var delta=p.global_position+Vector3.UP*.3-at
		if delta.length()>=RADIUS:continue
		var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.09,p.global_position+Vector3.UP*.85,SOLIDS)
		if get_world_3d().direct_space_state.intersect_ray(ray):continue
		var amount=lerpf(9.,3.,delta.length()/RADIUS)*damage_scale
		p.life.hurt(amount)
		if world.expedition and world.expedition.active_run():world.expedition.on_player_hurt(p,amount)
		if p.has_method("hit_feedback"):p.hit_feedback(delta.normalized(),2.9,0.0,0.0)
		else:p.velocity+=delta.normalized()*3.4+Vector3.UP*1.9
		world.combat.enemy_attacked(null,p,amount)
	queue_free()
