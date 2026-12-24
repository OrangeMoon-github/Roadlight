extends Node
var w
var p
var grid
var failed=false

func check(ok,label):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",label)

func ticks(n):
	for i in n:await get_tree().physics_frame

func aim(at):
	p.update_pose()
	var ray=(w.car.to_global(at)-p.eye()).normalized()
	p.pitch=asin(ray.y)
	p.yaw=atan2(-ray.x,-ray.z)-w.car.rotation.y
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)

func _ready():
	SaveSystem.path="user://deck_test_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	grid=w.grid
	await ticks(15)
	check(grid.COUNT==64 and !grid.area.visible and !grid.selection.visible,"empty deck starts hidden")
	p.offset=Vector3(0,.72,1.89)
	var point=grid.center(27,1,1)
	point.y=grid.FLOOR
	aim(point)
	var b=w.cargo.create(50,1,p.eye()+Vector3(0,-.77,.82))
	b.set_meta("holder",1)
	p.held=50
	p.turn=1
	b.gravity_scale=0
	await ticks(30)
	check(grid.preview(p,w.cargo.goods)==27 and grid.area.visible and grid.selection.visible,"one continuous center preview")
	check(grid.selection.position.x==0. and grid.fits(27,2,0),"2x2 can cross centerline")
	check(grid.aim(p,1,1)==27 and !grid.fits(7,1,1) and !grid.fits(56,1,0),"no row wrap or overhang")
	check(b.position.x>.40 and b.hp==100,"carried coil leaves reticle clear")
	w.act(p,"use",0)
	await ticks(4)
	check(grid.cells[27]==27 and grid.cells[28]==27 and !grid.area.visible and !grid.selection.visible,"guide disappears after install")
	check(!grid.fits(20,2,0) and grid.fits(29,2,0),"overlap across former aisle")
	aim(grid.center(27,1,1))
	w.act(p,"grab",0)
	await ticks(3)
	check(p.held>=0 and grid.area.visible and grid.cells[28]<0,"unfastening restores guide")
	w.act(p,"drop",0)
	await ticks(4)
	check(!grid.area.visible and !grid.selection.visible,"drop clears guide")
	w.cargo.clear_all()
	grid.put(27,1,1)
	grid.put(0,0)
	await ticks(4)
	aim(grid.center(27,1,1))
	w.act(p,"fuel",0)
	check(grid.loads.has(0) and grid.loads.has(27),"no compression through obsolete command")
	grid.clear_all()
	p.offset=Vector3(0,.72,3.43)
	p.yaw=0.
	p.axes=Vector2.RIGHT
	await ticks(19)
	check(p.offset.x>.68,"walk beyond old center aisle")
	p.axes=Vector2.ZERO
	p.offset=Vector3(0,.72,-.2)
	var cabin=w.car.cabin
	var bed=cabin.pieces[1]
	check(cabin.MODE[1]==0 and is_equal_approx(bed.pos.y-cabin.SIZE[1].y*.5,.72),"bed sits on floor")
	aim(bed.pos)
	w.act(p,"hammer",0)
	w.act(p,"grab",0)
	cabin.work.step(p,5.)
	await ticks(20)
	check(!bed.placed,"reclaim floor bed")
	var found=false
	for parcel in w.cargo.goods.values():
		if parcel.get_meta("kind")!=3+1:continue
		aim(w.car.to_local(parcel.position))
		w.act(p,"use",0)
		found=p.plan==1
		break
	check(found,"recover furniture from physical box")
	aim(Vector3(-.982,.72,.94))
	w.act(p,"use",0)
	cabin.work.step(p,5.)
	check(bed.placed and absf(bed.pos.z-.94)<.001,"free bed installation")
	w.act(p,"hammer",0)
	var old=cabin.pack()
	old[3]=[1.015,1.195,1.31,0,false,1,true,0]
	old[4]=[-1.125,1.17,1.32,0,false,0,true,0]
	old[7]=[1.39,1.94,.32,2,false,0,true,0]
	old[6]=[1.305,2.15,1.44,2,true,0,true,0]
	var racks=[]
	for k in 8:racks.append_array([4*k,2+4*(k%4),70+k])
	var legacy={"version":4,"state":GameState.pack(),"grid":racks,"cabin":old,
		"car":[0,0,0,0],"switches":[false,true,true],"stations":1,"loose":[]}
	SaveSystem.restore(legacy,grid,w.cargo)
	check(grid.loads.size()==8 and grid.cells[63]==54 and grid.loads[54].hp==77 and grid.loads[54].turn==3,"M3 full dual racks retain all cases, turns and wear")
	check(cabin.pieces[0].hp==cabin.Spec.SPECS[0].hp and cabin.pieces[1].placed and cabin.pieces[1].pos.y==Vector3(0,1.11,0).y and cabin.pieces[3].on and cabin.pieces[4].placed,"M3 legacy furniture and switches")
	grid.clear_all()
	for i in 64:grid.put(i,0,0,99-i)
	var state=grid.pack()
	grid.clear_all()
	grid.sync(state)
	check(grid.loads.size()==64 and grid.loads[63].hp==36,"full 64-cell network round trip")
	w.finish("")
	await ticks(4)
	w.menu("load")
	check(grid.loads.size()==64 and grid.cells[63]==63,"full deck disk round trip")
	get_tree().quit(1 if failed else 0)
