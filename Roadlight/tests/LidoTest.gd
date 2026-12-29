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
	var marina=district.get_node("WakaMarina")
	check(marina.get_node("wick").material_override==district.get_meta("lamp_wick_mat"),"pier lantern cores use the town dimmer")
	check(district.get_meta("orrery")==district.get_node("Ephemeris"),"time-driven armillary is registered")
	check(district.find_children("Oriel*","Node3D",true,false).size()==21,"all oriels instantiated")
	var boat=district.get_node("Alba")
	var start=boat.get_node("shell").transform
	for tick in 6:await get_tree().process_frame
	check(not boat.get_node("shell").transform.is_equal_approx(start),"moored boat moves on its own")
	check(boat.get_node("shell").transform==boat.get_node("glass").transform,"glazing follows the hull")
	var attached=true
	for id in ["Alba","Nora","Brio"]:
		var craft=district.get_node(id)
		if craft.lines.size()!=2:attached=false
		for i in craft.lines.size():
			var line=craft.lines[i].transform
			var anchor=craft.anchors[i]
			var cleat=craft.cleats[i]
			if (line*anchor).distance_to(anchor)>.001:attached=false
			if (line*cleat).distance_to(craft.get_node("shell").transform*cleat)>.001:attached=false
	check(attached,"all six lines stay on both dock and moving deck")
	var samples=0
	var valid=true
	for part in ["Alba/shell","villa12/shell","villa13/shell","Brio/shell","Oriel0/shell"]:
		var arr=district.get_node(part).mesh.surface_get_arrays(0)
		var indices=arr[Mesh.ARRAY_INDEX]
		var ns=arr[Mesh.ARRAY_NORMAL]
		for i in range(0,indices.size(),3):
			var n=ns[indices[i]]
			if not n.is_finite() or absf(n.length()-1.)>.005:valid=false
			var cosine=n.dot(ns[indices[i+1]])
			if cosine>.83 and cosine<.9998:samples+=1
	check(valid and samples>1000,"smooth curved surfaces with finite unit normals (%d samples)"%samples)
	get_tree().quit(1 if failed else 0)
