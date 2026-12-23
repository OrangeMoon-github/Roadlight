extends RigidBody3D

func _integrate_forces(state:PhysicsDirectBodyState3D):
	if !multiplayer.is_server():return
	for i in state.get_contact_count():
		var other=state.get_contact_collider_object(i)
		if !(other is CharacterBody3D) or !other.has_method("suspend"):continue
		var owner_id=other.shape_find_owner(state.get_contact_collider_shape(i))
		var shape=other.shape_owner_get_owner(owner_id)
		if shape and shape.has_meta("leaf"):
			other.hinges[shape.get_meta("leaf")].impact(state.get_contact_collider_position(i),-state.get_contact_impulse(i))
