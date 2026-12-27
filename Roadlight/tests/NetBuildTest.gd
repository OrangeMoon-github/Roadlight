extends Node
## Two-process host/client test for the rebuilt build + furniture sync.
## Run:  godot --headless res://tests/NetBuildTest.tscn -- host
##       godot --headless res://tests/NetBuildTest.tscn -- client
var w
var host=false
var failed=false

func check(ok,msg):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",msg)

func ticks(n):
	for i in n:await get_tree().physics_frame

func _ready():
	SaveSystem.path="user://netbuild_%s_%d.json"%["host" if "host" in OS.get_cmdline_user_args() else "client",OS.get_process_id()]
	host="host" in OS.get_cmdline_user_args()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	if host:await run_host()
	else:await run_client()
	print("NET BUILD TEST DONE role=",("host" if host else "client")," failed=",failed)
	get_tree().quit(1 if failed else 0)

func run_host():
	w.menu("host")
	for i in 240:
		await ticks(1)
		if w.players.size()>=2:break
	check(w.players.size()>=2,"host got client")
	if w.players.size()<2:return
	var p=w.players[1]
	var b=w.car.rig
	var room=w.car.cabin
	GameState.parked=true
	await ticks(5)
	var st=b.add_structure("struct_partition",Vector3(0,1.76,2.9),Vector3(2.0,2.08,.06))
	check(st.get("ok",false),"host adds structure")
	var door=b.install_extension("door_side","cabin","x-",Vector2(-1.87,0))
	check(door.get("ok",false),"host installs arbitrary door")
	var surf={}
	for s in b.surfaces():
		if s.key=="cabin:floor":surf=s
	var uv=Vector2((Vector3(.35,.72,3.45)-surf.origin).dot(surf.u_axis),(Vector3(.35,.72,3.45)-surf.origin).dot(surf.v_axis))
	var val=room._validate_at(5,surf,uv,deg_to_rad(33.),true)
	check(val.get("ok",false),"host validates stool placement")
	if val.get("ok",false):room.install_piece(p,5,val)
	b.toggle_door_group("side",false)
	for i in 260:await ticks(1)
	w.finish("")
	await ticks(2)

func run_client():
	w.menu("join")
	for i in 360:
		await ticks(1)
		if w.active and w.players.get(multiplayer.get_unique_id())!=null:break
	check(w.active,"client joined and started")
	if !w.active:return
	var found=false
	for i in 260:
		await ticks(1)
		var b=w.car.rig
		var room=w.car.cabin
		if b and b.structures.size()==1 and room.pieces[5].placed:
			found=true
			break
	var b=w.car.rig
	var room=w.car.cabin
	check(found,"client received structure + furniture build snapshot")
	check(b.structures.size()==1 and b.structures[0].def=="struct_partition","structure replicated")
	check(b.extensions.any(func(e):return e.def=="door_side" and e.face=="x-"),"new arbitrary door replicated")
	check(room.pieces[5].placed and absf(room.pieces[5].angle-deg_to_rad(33.))<.05,"furniture placement and 33 degree angle replicated")
	var side_closed=true
	for e in b.extensions:
		if b.ext_def(e).get("opens",false) and absf(b.face_normal(e.face).x)>.9 and e.open:side_closed=false
	check(side_closed,"door toggle state replicated")
	for i in 30:await ticks(1)
