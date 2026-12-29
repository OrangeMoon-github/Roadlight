extends Node3D
## Static clearance on the baked route (no map scatter or vehicle suspension required).
var failed=0
func check(ok:bool,label:String):
	if not ok:failed+=1
	print(("PASS " if ok else "FAIL ")+label)

func _ready():
	var district=preload("res://scripts/Quay.gd").build(self)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space=district.get_world_3d().direct_space_state
	var box=BoxShape3D.new()
	box.size=Vector3(3.25,3.84,7.6)
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=box
	q.collision_mask=32
	var gaps=[]
	var blocked=[]
	var prev=0.
	for i in range(38,394):
		var t=float(i)
		var z=-66.-28.*smoothstep(88.,156.,t)+21.*smoothstep(181.,281.,t)-7.*smoothstep(284.,355.,t)
		var p=Vector3(-t,0,z)
		var ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*7.,p-Vector3.UP*12.,1))
		if ground.is_empty():
			gaps.append(i)
			continue
		p.y=ground.position.y
		if absf(p.y-prev)>.22:gaps.append(i)
		prev=p.y
		q.transform=Transform3D(Basis(Vector3.UP,PI/2),p+Vector3.UP*2.26)
		if not space.intersect_shape(q,1).is_empty():blocked.append(i)
	check(gaps.is_empty(),"continuous road 356 samples, gaps="+str(gaps))
	check(blocked.is_empty(),"RV body clearance, obstructions="+str(blocked))
	blocked.clear()
	for i in 36:
		var angle=i*PI/18.
		q.transform=Transform3D(Basis(Vector3.UP,-angle-PI/2),Vector3(-381.+9.*sin(angle),-4.11,-80.+9.*cos(angle)))
		if not space.intersect_shape(q,1).is_empty():blocked.append(i)
	check(blocked.is_empty(),"18 m diameter turning circle")
	check(district.find_children("parallax","MeshInstance3D",true,false).size()>=38,"recessed window batches")
	check(district.get_node("LakesideInnModel/wick").material_override==district.get_meta("lamp_wick_mat"),"shared lighting")
	check(district.get_node("Pontile/lampglass").material_override==district.get_meta("lamp_glass_mat"),"shared glass")
	get_tree().quit(1 if failed else 0)
