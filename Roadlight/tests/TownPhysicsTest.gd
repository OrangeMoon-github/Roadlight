extends Node
## Verifies that the Lakeside inn & tavern (actual GLB meshes, no air-wall boxes)
## can be entered on foot and their external stairs climbed.
var w
class Probe extends CharacterBody3D:
	var path=[];var idx=0;var t=0;var done=false;var log=[]
	func _ready():
		collision_layer=0;collision_mask=39
		var cap=CapsuleShape3D.new();cap.height=1.73;cap.radius=.29
		var cs=CollisionShape3D.new();cs.shape=cap;cs.position.y=.88;add_child(cs)
	func setup(start,waypts):
		position=start;path=waypts;idx=0;done=false;t=0;log=[]
	func _physics_process(dt):
		if done:return
		t+=1
		if idx>=path.size():done=true;return
		var target=path[idx];var d=target-position;d.y=0
		if d.length()<0.30:
			idx+=1
			if idx>=path.size():done=true;return
			target=path[idx];d=target-position;d.y=0
		if t>950:done=true;return
		var dir=d.normalized() if d.length()>0.01 else Vector3.ZERO
		velocity.x=dir.x*4.75;velocity.z=dir.z*4.75;velocity.y-=16.0*dt
		move_and_slide()
var checks=[]
func add_probe(name,start,waypts,pass_fn):
	var p=Probe.new();add_child(p);p.setup(start,waypts);checks.append({"n":name,"p":p,"ok":pass_fn})
func _ready():
	SaveSystem.path="user://townphys_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate();add_child(w);w.auto_test=true;w.menu("solo")
	for i in 30:await get_tree().process_frame
	w.set_process(false);w.set_physics_process(false);w.car.set_physics_process(false)
	# 1. Tavern: sidewalk -> front deck step ramp -> deck -> open glass door -> interior
	add_probe("tavern interior enterable",Vector3(7.5,0.2,-2.36),[Vector3(9.8,0.3,-2.36),Vector3(11.0,0.3,-2.36),Vector3(11.0,0.3,3.0),Vector3(13.8,0.3,6.4),Vector3(17.2,0.3,6.4)],
		func(p): return p.x>16.0 and p.z>5.5 and p.y>0.15 and p.y<0.6)
	# 2. Tavern: external stairs -> roof terrace
	add_probe("tavern external stairs -> roof terrace",Vector3(13.4,0.15,10.535),[Vector3(16.5,1.6,10.535),Vector3(20.45,3.9,10.55),Vector3(20.45,3.9,7.0)],
		func(p): return p.y>3.6 and p.z<8.0)
	# 3. Inn: ground front door -> lobby
	add_probe("inn ground floor enterable",Vector3(13.5,0.2,-78.7),[Vector3(15.4,0.2,-78.7),Vector3(18.8,0.2,-78.7),Vector3(19.2,0.2,-77.0)],
		func(p): return p.x>17.6 and p.y<0.35)
	# 4. Inn: external stairs -> veranda -> 2F open door -> 2F lounge
	add_probe("inn external stairs -> 2F lounge",Vector3(15.22,0.2,-68.2),[Vector3(15.22,0.05,-69.0),Vector3(15.22,1.7,-72.8),Vector3(15.22,3.3,-75.9),Vector3(15.22,3.3,-78.7),Vector3(17.8,3.3,-78.7),Vector3(18.8,3.3,-76.5)],
		func(p): return p.x>17.6 and p.y>3.0 and p.y<3.6)
	for i in 1250:
		await get_tree().physics_frame
		var all_done=true
		for r in checks:
			if not r.p.done:all_done=false
		if all_done:break
	var fails=0
	for r in checks:
		var p=r.p
		var ok=bool(r.ok.call(p.position))
		if not ok:fails+=1
		print(("PASS " if ok else "FAIL ")+r["n"]+"  final="+str(p.position.snapped(Vector3(.01,.01,.01))))
	print("SUMMARY pass=%d fail=%d" % [checks.size()-fails,fails])
	get_tree().quit(1 if fails>0 else 0)
