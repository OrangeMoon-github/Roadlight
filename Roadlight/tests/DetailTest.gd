extends Node
var w
var p
var room
var failed=false

func check(value,description):
	if !value:failed=true
	print("PASS " if value else "FAIL ",description)

func ticks(n):
	for i in n:await get_tree().physics_frame

func aim(local):
	p.update_pose()
	var dir=(w.car.to_global(local)-p.eye()).normalized()
	p.pitch=asin(dir.y)
	p.yaw=atan2(-dir.x,-dir.z)-w.car.rotation.y
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)

func act(action="use"):
	w.act(p,action,0)

func check_fan():
	var climate=room.zone
	var air={"fan":false,"cool":0.,"heat":0.}
	for k in [3,14]:
		var limit=room.Spec.SPECS[k].cool
		var fan={"fan":true,"cool":limit,"heat":0.}
		for outside in [-12.,22.]:
			climate.simulate(300.,outside,[],true,air)
			var natural=climate.degrees
			climate.simulate(1.,outside,[],true,fan)
			check(climate.degrees<natural and climate.degrees>natural-limit,"gradual cooling")
			climate.simulate(300.,outside,[],true,fan)
			check(is_equal_approx(natural-climate.degrees,limit),"design cooling limit")
	var fuel=GameState.fuel
	GameState.fuel=0.
	room.pieces[3].on=true
	climate.degrees=22.
	room.tick(1.,w.grid)
	check(room.pieces[3].on and climate.degrees<22.,"electric fan independent of fuel tank")
	w.utility.charge=0
	w.utility.tick(.01)
	check(!room.pieces[3].on,"empty battery cuts fan power")
	w.utility.charge=800.
	GameState.fuel=fuel

func check_cards():
	var ui=w.ui.inspector
	p.offset=Vector3(0,.72,-.2)
	for k in 5:
		aim(room.pieces[k].pos if k else Vector3(.788,1.15,.62))
		await ticks(3)
		var card=ui.card.get("fixture",{})
		check(card.get("title")==room.LABEL[k] and card.get("grade")=="三级","inspect "+room.LABEL[k])
		check(room.highlighted==null and !room.corners.visible and "三级" not in w.ui.detail.text,"no idle border or grade footer "+str(k))
	aim(room.pieces[3].pos)
	await ticks(3)
	act("hammer")
	await ticks(3)
	check(room.corners.visible and room.highlighted==room.models[3] and ui.card.has("fixture"),"hammer outline with card")
	act("grab")
	await ticks(3)
	check(p.work and p.work[2]>0.,"hammer progress")
	act("hammer")
	await ticks(3)
	check(room.highlighted==null and !room.corners.visible and ui.card.has("fixture"),"unequip clears outline immediately")
	room.pieces[3].grade=2
	act()
	await ticks(3)
	var fan=ui.card.get("fixture",{})
	check(fan.get("grade")=="一级" and fan.info=="运行" and not "°C" in "".join(fan.rows) and room.effects(0).cool==3.,"live quality and fan status")
	act()
	aim(Vector3(0,.72,.62))
	await ticks(3)
	check(ui.card.is_empty(),"unfocus clears furniture card")

func check_ladder():
	p.offset=Vector3(0,.72,.35)
	p.yaw=0.
	aim(room.HATCH)
	act()
	await ticks(20)
	check(!room.ladder_hit.disabled and room.ladder_hit.shape.size.y>0. and room.ladder_hit.shape.size.y<2.,"collision follows deployment")
	await ticks(36)
	check(room.open and room.ladder.visible and room.ladder_hit.position.is_equal_approx(room.ladder_bounds(1.).get_center()),"ladder fully deployed")
	var ray=PhysicsRayQueryParameters3D.create(w.car.to_global(Vector3(0,1.35,1.)),w.car.to_global(Vector3(0,1.35,2.4)),2)
	var hit=w.get_world_3d().direct_space_state.intersect_ray(ray)
	check(!hit.is_empty() and hit.collider==w.car and w.car.shape_owner_get_owner(w.car.shape_find_owner(hit.shape))==room.ladder_hit,"physics hits ladder")
	var b=w.cargo.create(51,0,w.car.to_global(Vector3(0,1.34,1.04)))
	b.gravity_scale=0
	b.linear_velocity=Vector3(0,0,3.)
	p.yaw=0.
	p.axes=Vector2.DOWN
	await ticks(44)
	check(w.car.to_local(b.position).z<1.68,"crate stopped by deployed ladder")
	w.cargo.remove(51)
	check(p.offset.z>1.30 and p.offset.z<1.48,"front walking blocked")
	p.jump()
	await ticks(23)
	check(p.offset.z<1.48,"cannot jump through ladder")
	p.offset=Vector3(0,.72,2.52)
	p.axes=Vector2.UP
	await ticks(28)
	p.axes=Vector2.ZERO
	check(p.offset.z>1.97 and p.offset.z<2.09,"rear walking blocked")
	aim(Vector3(0,1.55,1.72))
	act()
	await ticks(55)
	check(!room.open and room.ladder_hit.disabled and !room.ladder.visible,"rear interaction retracts ladder")
	p.yaw=0.
	p.axes=Vector2.UP
	await ticks(14)
	p.axes=Vector2.ZERO
	check(p.offset.z<1.45,"passage reopens")
	p.offset=Vector3(0,.72,1.72)
	room.open=true
	await ticks(55)
	check(!room.open and room.ladder_hit.disabled,"safety retracts above occupant")

func _ready():
	SaveSystem.path="user://details_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	room=w.car.cabin
	await ticks(16)
	check_fan()
	await check_cards()
	await check_ladder()
	get_tree().quit(1 if failed else 0)
