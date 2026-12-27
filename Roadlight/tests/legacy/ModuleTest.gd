extends Node
var w
var p
var car
var failed=false

func check(ok,label):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",label)

func tick(count):
	for i in count:await get_tree().physics_frame

func point(at):
	var dir=(at-p.eye()).normalized()
	p.yaw=atan2(-dir.x,-dir.z)
	p.pitch=asin(dir.y)
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)

func act(action):
	w.act(p,action,0)

func _ready():
	SaveSystem.path="user://module_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	car=w.car
	p.inside=false
	var rig=w.rig
	var skin=rig.skin
	var room=car.cabin
	aim(4.,1.72,-.51)
	car.operate("side")
	car.operate("rear")
	await tick(45)
	act("hammer")
	act("rig")
	check(!p.hammer and p.gear==1,"equip assembly gun")
	for i in 4:act("next")
	check(p.gear==5,"wheel selects door")
	aim(4.,1.72,-.51)
	act("throw")
	await tick(2)
	check(rig.doors[0]==-1 and car.leaf_hits[0].disabled and !skin.frames[0].visible and !car.fittings[0].visible,"remove complete door assembly")
	check(wall(),"plain wall has real collision at former entry")
	car.operate("side")
	check(!car.opened[0],"removed door has no remote switch")
	aim(4.,1.75,-.62)
	act("rotate")
	install()
	await tick(3)
	check(rig.doors[0]==9 and rig.armor[0].visible and skin.frames[0].visible and !car.leaf_hits[0].disabled,"install armored door on plain wall")
	check(absf(car.leaf_hits[0].position.z+.62)<.03,"hinge follows cursor")
	act("next")
	aim(-4.,2.13,.225)
	act("throw")
	await tick(2)
	check(!skin.lights[2][0] and !room.curtains[2].get_parent().visible and wall(),"window removal restores wall and removes blind")
	aim(-4.,2.19,.012)
	install()
	await tick(2)
	check(rig.target(p).id==13 and room.curtains[2].get_parent().visible and absf(room.WINDOWS[2].z-.012)<.02,"refit window and blind off original center")
	aim(-4.,2.14,-2.11)
	act("throw")
	await tick(2)
	check(!skin.lights[1][0] and skin.plugs[1].visible and !skin.cab_glass[1][0].visible,"cab side window plug")
	install()
	check(skin.lights[1][0]==-1 and !skin.plugs[1].visible,"refit cab glass")
	await tick(2)
	aim(-4.65,1.83,2.12)
	p.gear=1
	room.lockers[7].items=[[2,1,1]]
	install()
	await tick(2)
	check(rig.parts.has(1) and rig.mass>290 and rig.moment.x<0 and rig.overhang.x>1.2,"side room mass and footprint")
	if !rig.parts.has(1):
		get_tree().quit(1)
		return
	print("Stored ",rig.stored)
	rig.interact(1)
	await tick(60)
	check(rig.parts[1].fold and !rig.bay() and !rig.grids.has(1),"retracted side room restores wall")
	rig.interact(1)
	await tick(60)
	check(rig.grids.has(1) and !rig.parts[1].fold,"restore the extending room")
	check(rig.stored.has(1) and rig.stored.has(7) and !room.pieces[1].placed and room.lockers[7].items.size()==1,"portal stores bed and full cabinet")
	p.inside=true
	p.offset=Vector3(0,.72,2.12)
	p.axes=Vector2.LEFT
	w.look=Vector2.ZERO
	p.yaw=0.
	p.pitch=0.
	p.update_pose()
	await tick(48)
	print("Walk ",p.offset)
	check(p.offset.x< -1.82 and p.inside and rig.locked(1)!="","walk through real portal and block removal")
	p.axes=Vector2.ZERO
	p.gear=6
	aim(-5.,2.13,2.12)
	act("throw")
	await tick(2)
	check(!skin.bay_glass and rig.target(p).id==1,"remove annex glazing independently")
	install()
	await tick(2)
	check(skin.bay_glass and rig.target(p).id==16,"refit annex glazing")
	aim(-5.,1.02,2.12)
	p.gear=3
	install()
	await tick(3)
	check(rig.parts.has(4) and rig.parts[4].parent==1 and rig.locked(1)!="","nested cooler blocks parent removal")
	check(rig.plan(p,{"id":16,"side":-1,"leaf":-1,"at":Vector3(-2.8,2.,2.1)}).why!="","cooler cannot cover glass")
	act("drop")
	act("use")
	check(!rig.parts[4].on,"unpowered cooler stays off")
	w.utility.wire(p,0)
	w.utility.wire(p,24)
	act("use")
	check(rig.parts.has(4) and rig.parts[4].on,"local mechanical control")
	var fuel=GameState.fuel
	var energy=w.utility.charge
	for i in 60:
		w.utility.tick(.2)
		rig.tick(.2)
	check(GameState.fuel==fuel and w.utility.charge<energy and rig.thermal.degrees<room.zone.degrees,"independent cooling consumes electricity")
	rig.impact(16.)
	var old=rig.hp[4]
	act("weld")
	act("grab")
	check(p.gear==rig.WELD and old<100 and rig.hp[4]==mini(100,old+25),"impact and targeted welding")
	check(rig.grids[1].put(0,1,1,76),"secure cargo in bay")
	p.gear=5
	p.position=car.to_global(Vector3(0,0,8.85))
	point(car.to_global(Vector3(0,1.71,5.7)))
	act("throw")
	await tick(2)
	check(rig.doors[1]<0 and !skin.frames[1].visible and rig.target(p).leaf<0,"rear wall sealed on removal")
	install()
	await tick(2)
	check(rig.doors[1]==8 and rig.target(p).leaf==1,"rear door refit")
	p.gear=4
	p.position=car.to_global(Vector3(1.15,0,8.85))
	point(car.to_global(Vector3(1.15,1.53,5.7)))
	install()
	await tick(2)
	check(rig.coach==6 and car.shell.find_child("CoachAlpine",true,false).visible and !car.shell.find_child("CoachTour",true,false).visible,"swap real coach mesh")
	check(rig.grids[1].loads.has(0) and rig.grids[1].loads[0].hp==76,"preserve mounted cargo")
	var data=SaveSystem.read_station()
	check(data.has("rig"),"read serialized build")
	if data.has("rig"):
		rig.reset()
		SaveSystem.restore(data,w.grid,w.cargo)
		await tick(3)
		check(rig.coach==6 and rig.stored.has(7) and room.lockers[7].items.size()==1 and rig.parts.has(4) and rig.grids[1].loads.has(0) and rig.doors[0]==9,"persist build, fittings, cargo and stored items")
	aim(-5.,1.02,2.12)
	p.gear=0
	act("throw")
	await tick(3)
	check(!rig.parts.has(4) and rig.locked(1)!="","cargo prevents loss of loaded module")
	rig.grids[1].clear_all()
	act("drop")
	p.inside=true
	p.offset=Vector3(-1.2,.72,2.12)
	p.update_pose()
	act("hammer")
	act("next")
	act("next")
	point(car.to_global(Vector3(-2.34,.72,2.70)))
	act("use")
	room.work.step(p,5.)
	check(room.pieces[5].placed and room.pieces[5].pos.x< -2.2,"free placement inside annex")
	check(!rig.grids[1].fits(12,0,0),"furniture excludes overlapping cases")
	act("hammer")
	aim(-5.,1.02,2.12)
	p.gear=0
	await tick(3)
	act("throw")
	await tick(3)
	check(!rig.bay() and rig.stored.has(7) and rig.stored.has(5),"annex removal retains warehouse")
	p.gear=2
	aim(4.52,1.49,3.24)
	install()
	await tick(3)
	check(rig.grids.has(2),"side deck accepts cargo")
	act("drop")
	act("use")
	await tick(3)
	check(rig.parts.has(2) and rig.parts[2].fold and !rig.grids.has(2),"retract empty side deck")
	act("use")
	await tick(3)
	check(rig.grids.has(2),"redeploy deck")
	p.gear=5
	aim(4.,1.72,-.62)
	act("throw")
	await tick(2)
	aim(-4.,1.72,2.12)
	install()
	await tick(2)
	check(skin.side==-1 and absf(skin.center-2.12)<.02 and rig.doors[0]==7,"move entrance to opposite wall")
	car.operate("side")
	await tick(45)
	check(skin.side_pass(Vector3(-1.48,.72,2.12)) and car.leaf_hits[0].position.x< -1.5,"opening follows new hinge")
	p.gear=2
	p.inside=true
	p.roof=true
	p.offset=Vector3(-.69,3.04,-.11)
	p.update_pose()
	p.spin=true
	rig.store_furniture([12])
	await tick(2)
	point(car.to_global(Vector3(.88,3.015,-.16)))
	install()
	await tick(2)
	check(rig.parts.has(3) and !rig.parts[3].side and rig.parts[3].turn,"rotated roof deck")
	var rack=rig.parts.get(2)
	if rack:
		rig.damage(2,100)
		await tick(3)
		check(!rig.parts.has(2) and rig.hp[2]==0,"broken empty platform separates without repair")
	check(rig.valid(JSON.parse_string(JSON.stringify(rig.pack()))),"save round trip including occupied roof")
	var old_build=SaveSystem.read_station()
	old_build.erase("rig")
	car.reset_car()
	SaveSystem.restore(old_build,w.grid,w.cargo)
	check(rig.coach==0 and rig.doors==[7,8] and !rig.parts and skin.side==1 and skin.lights[2][0]==-1,"legacy build defaults")
	var bad=rig.pack()
	bad[5]=[[1,1,1,-1,0,0,0,false,false,false,[]]]
	check(!rig.valid(bad),"reject invalid parent cycle")
	get_tree().quit(1 if failed else 0)

func aim(x,y,z):
	p.inside=false
	p.position=car.to_global(Vector3(x,0,z))
	point(car.to_global(Vector3(signf(x)*1.5,y,z)))

func wall():
	var hit=w.rig.target(p)
	return hit and hit.id==0 and hit.leaf==-1 and absf(hit.at.x)>1.42

func install():
	var hit=w.rig.target(p)
	print("Target ",hit," ",w.rig.plan(p,hit).why)
	act("grab")
