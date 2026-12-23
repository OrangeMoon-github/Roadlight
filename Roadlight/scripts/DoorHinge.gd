extends RefCounted
# A single angular degree of freedom in the moving frame of the camper.
# Use the same pivot and recessed panel for picking, sweep tests and drawing.
const RECESS=.137
const GAP=.007
var car
var index:int
var width:float
var arc:float
var base_angle=0.
var speed=0.
var holder=0
var powered=true
var blocked=false
var probe=BoxShape3D.new()

func _init(vehicle,i):
	car=vehicle
	index=i
	arc=car.CLOSED_ANGLES[i]-car.OPEN_ANGLES[i]
	width=(1.62 if i else 1.02)-2.*GAP
	var hit=car.leaf_hits[i]
	hit.shape.size=Vector3(width,2.106,.102)
	hit.set_meta("leaf",i)
	probe.size=hit.shape.size-Vector3(.022,.038,.004)

func reset():
	speed=0.
	holder=0
	powered=true
	blocked=false

func pose(fraction):
	var angle=base_angle+car.CLOSED_ANGLES[index]-fraction*arc
	var rot=Basis(Vector3.UP,angle)
	return Transform3D(rot,car.doors[index].position+rot*Vector3(width*.5+GAP,0,-RECESS))

func take(peer):
	if holder:return false
	holder=peer
	powered=false
	speed=0.
	return true

func let_go():
	holder=0
	car.opened[index]=car.opening[index]>.5

func command():
	if holder:return
	powered=true
	car.opened[index]=!car.opened[index]

func impact(at,impulse):
	# Only unsecured leaves can be moved by a glancing blow.
	if powered or holder:return
	var arm=at-car.doors[index].global_position
	speed=clampf(speed-arm.cross(impulse).dot(car.global_basis.y)/(5.*width*width),-4.,4.)

func obstruction(next,delta):
	var test=PhysicsShapeQueryParameters3D.new()
	test.transform=car.global_transform*pose(next)
	test.shape=probe
	test.collision_mask=1|4|8
	test.margin=.0005
	var tangent=test.transform.basis.z*signf(delta)
	# Ignore contacts on the trailing face so reversing always frees a jam.
	for hit in car.get_world_3d().direct_space_state.intersect_shape(test,12):
		var obj=hit.collider
		if obj is RigidBody3D:
			var d=obj.global_position-test.transform.origin
			if d.dot(tangent)<-.015:continue
			if obj.get_meta("holder",0)==0:
				obj.apply_central_impulse(tangent*minf(1.3,obj.mass*.24))
		return true
	for p in car.get_parent().players.values():
		if p.inside:continue
		var center=test.transform.affine_inverse()*(p.position+Vector3.UP*1.04)
		var closest=clampf(center.x,-width*.5,width*.5)
		if absf(center.y)<1.52 and Vector2(center.x-closest,center.z).length()<.326 and center.z*signf(delta)>0.:
			return true
	return false

func step(dt):
	var f=car.opening[index]
	if holder:
		var p=car.get_parent().players.get(holder)
		if !p or p.held!=256+index:
			let_go()
		else:
			var pin=car.doors[index].to_global(p.pin)
			var offset=pin-car.doors[index].global_position
			var axis=-car.global_basis.y
			var tangent=axis.cross(offset)
			var error=p.eye()+p.aim()*p.reach-pin
			# Pulling close to the pin produces much less torque than the handle.
			var torque=tangent.dot(error.limit_length(1.65))*148./width
			speed+=clampf(torque-15.*speed,-72.,72.)*dt
			speed=clampf(speed,-4.8,4.8)
	if powered:
		var goal=1. if car.opened[index] else 0.
		var rate=arc*2.7
		speed=move_toward(speed,signf(goal-f)*rate,dt*rate*15.)
	elif !holder:
		speed=move_toward(speed,0.,dt*(2.5+5.8*absf(speed)))
		if f<.047 or f>.953:
			powered=true
			car.opened[index]=f>.5
	blocked=false
	var motion=speed*dt/arc
	if absf(motion)<.000001:return
	# Check smaller increments than the door thickness at the outer corner.
	var count=maxi(1,ceili(absf(speed*dt)*width/.043))
	for j in count:
		var next=clampf(f+motion/count,0.,1.)
		if next==f:break
		if obstruction(next,motion):
			blocked=true
			speed=0.
			break
		f=next
	car.opening[index]=f
	if !powered:car.opened[index]=f>.5
	if f<=0. or f>=1.:speed=0.
