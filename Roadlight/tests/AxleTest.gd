extends Node
var w
var p
var car
var failed=false

func check(ok,description):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",description)


func _test_hump(at:Vector3,sign_:float=1.0):
	var body=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0
	add_child(body);body.position=at
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands=[-.84,-.67,-.56,-.41,.41,.56,.67,.84]
	var heights=[0.,1.,1.,1.,1.,1.,1.,0.]
	for i in 24:
		var a=-1.32+i*.11
		var h0=.005+.153*pow(sin(PI*i/24.),2.)*sign_
		var h1=.005+.153*pow(sin(PI*(i+1)/24.),2.)*sign_
		for j in bands.size()-1:
			var p=Vector3(bands[j],h0*heights[j],a)
			var q=Vector3(bands[j+1],h0*heights[j+1],a)
			var r=Vector3(bands[j],h1*heights[j],a+.11)
			var s=Vector3(bands[j+1],h1*heights[j+1],a+.11)
			for v in [p,q,r,r,q,s]:st.add_vertex(v)
	st.generate_normals()
	var mesh=MeshInstance3D.new();mesh.mesh=st.commit()
	var mat=StandardMaterial3D.new();mat.roughness=.87;mat.albedo_color=Color("303944")
	mesh.material_override=mat;body.add_child(mesh)
	var shape=CollisionShape3D.new();shape.shape=mesh.mesh.create_trimesh_shape();body.add_child(shape)

func ticks(n):
	for i in n:await get_tree().physics_frame

func aim(point):
	var d=(point-p.eye()).normalized()
	p.yaw=atan2(-d.x,-d.z)
	p.pitch=asin(d.y)
	w.look=Vector2(p.yaw,p.pitch)
	p.update_pose()

func _ready():
	SaveSystem.path="user://axles_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	# test-only humps (kept out of the game world; old Lakeside leftover was removed)
	_test_hump(Vector3(1.41,0.,-11.))
	_test_hump(Vector3(-1.41,0.,-15.),-.153)
	car=w.car
	p=w.players[1]
	await ticks(25)
	check(car.contacts==4 and absf(car.position.y)<.005,"four loaded wheels on level ground")
	p.inside=false
	for key in car.SLOTS:
		var u=car.wheels[key]
		p.position=Vector3(3.65*signf(u.mount.x),.02,u.mount.z)
		aim(u.hub.global_position)
		await ticks(5)
		var info=w.ui.inspector.card.get("tire",{})
		check(info.get("slot")==key and info.get("grade")=="三级" and info.get("hp")==100,"inspect "+key)
		check(u.collider.global_position.distance_to(u.hub.global_position)<.001,"collider follows "+key)
	aim(Vector3(5.,2.,5.))
	await ticks(4)
	check(!w.ui.inspector.card.has("tire"),"wheel card fades on unfocus")
	var spare=preload("res://scripts/TireItem.gd").new()
	spare.hp=72
	spare.grade=1
	var old=car.exchange_tire("RF",spare)
	check(old and old.hp==100 and car.wheels.RF.tire==spare,"return old tire when exchanging by slot")
	check(!car.exchange_tire("LF",spare) and car.wheels.LF.tire.hp==100,"no duplicate mounting")
	SaveSystem.save_station(w.grid,w.cargo)
	var save=SaveSystem.read_station()
	check(save.get("tires",{}).size()==4,"four tires stored")
	car.reset_car()
	car.restore_tires(save.get("tires",{}))
	check(car.wheels.RF.tire.hp==72 and car.wheels.RF.tire.grade==1 and car.wheels.RB.tire.hp==100,"per-tire condition and grade saved")
	save.erase("tires")
	save.survivor[3]=Array(save.survivor[3])
	var f=FileAccess.open(SaveSystem.path,FileAccess.WRITE)
	f.store_string(JSON.stringify(save))
	f.close()
	check(SaveSystem.read_station().has("state"),"M4.1 save with no tires accepted")
	car.reset_car()
	p.inside=true
	p.offset=Vector3(.22,.72,-.18)
	p.seat()
	p.axes=Vector2(.68,0.)
	await ticks(14)
	check(car.wheels.LF.steer<-.1 and absf(car.wheels.RF.steer)>absf(car.wheels.LF.steer) and car.wheels.LB.steer==0.,"inside front wheel steers more")
	p.axes=Vector2.ZERO
	await ticks(55)
	p.axes=Vector2(0,-.35)
	var bump=0.
	var rebound=0.
	var opposite=0.
	var moved=0.
	var tilt=0.
	var saved_pose=[]
	var tested=false
	for i in 196:
		await ticks(1)
		if !tested and car.speed>2.:
			check(!car.exchange_tire("RF",old),"no swap in motion")
			tested=true
		var rf=car.wheels.RF
		if car.position.z< -6. and car.position.z> -11.46:
			if rf.travel>bump:
				bump=rf.travel
				opposite=car.wheels.LF.travel
				saved_pose=car.wheel_snapshot()
			rebound=minf(rebound,rf.travel)
			tilt=maxf(tilt,absf(car.rotation.z))
			moved=maxf(moved,rf.hub.global_position.y-.52)
	print("Right bump ",bump," left ",opposite," rebound ",rebound," wheel rise ",moved," tilt ",tilt)
	check(bump>.045 and bump-opposite>.046 and moved>.11,"one tire climbs independently")
	check(rebound<-.025 and tilt>.006,"damper rebounds and chassis rolls")
	check(car.wheels.RF.tire.hp==100,"ordinary bumps do not damage tires")
	if saved_pose:
		car.sync_wheels(saved_pose)
		check(absf(car.wheels.RF.travel-bump)<.001 and car.wheels.RF.coil.scale.y<1.,"replicated travel drives actual coil")
	p.axes=Vector2.ZERO
	p.seat()
	car.reset_car()
	car.position.y=3.
	await ticks(17)
	check(car.contacts==0 and car.wheels.LF.travel<-.065 and car.wheels.LF.coil.scale.y>1.3,"airborne suspension extends")
	await ticks(108)
	check(car.contacts==4 and absf(car.position.y)<.01,"hard touchdown and settle")
	check(car.wheels.RF.tire.hp<100,"hard touchdown affects tire condition")
	get_tree().quit(1 if failed else 0)
