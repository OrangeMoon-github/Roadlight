extends "res://scripts/Movable.gd"
# Physics contacts are evaluated by the host. A resting load should not wear.
signal damaged(id,kind,at,previous,current)
var hp:=100
var cooldown:=0.
var last_velocity=Vector3.ZERO
var prior_velocity=Vector3.ZERO

func _integrate_forces(state:PhysicsDirectBodyState3D):
	if !multiplayer.is_server():return
	super(state)
	cooldown=maxf(0.,cooldown-state.step)
	var severity=0.
	for i in state.get_contact_count():
		var normal=state.get_contact_local_normal(i)
		var other=state.get_contact_collider_velocity_at_position(i)
		var hit=state.get_contact_collider_object(i)
		if hit is CharacterBody3D and hit.has_method("suspend"):
			other=Vector3.FORWARD.rotated(Vector3.UP,hit.rotation.y)*hit.speed
		# The engine may already have resolved the normal velocity this tick.
		# With CCD the first contact can arrive one step after deceleration.
		var approach=maxf((other-last_velocity).dot(normal),(other-prior_velocity).dot(normal))
		var impulse=state.get_contact_impulse(i).length()/mass
		severity=maxf(severity,maxf(approach,impulse))
	if cooldown<=0 and severity>2.85:
		var before=hp
		hp=preload("res://scripts/Packing.gd").strike(get_parent().get_parent().car.cabin,get_meta("kind"),hp,ceili((severity-2.85)*5.))
		if hp!=before:damaged.emit(get_meta("cid"),get_meta("kind"),state.transform.origin,before,hp)
		cooldown=.32
	prior_velocity=last_velocity
	last_velocity=state.linear_velocity
