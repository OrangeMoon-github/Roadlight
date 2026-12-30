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
	var edge_probe=PhysicsShapeQueryParameters3D.new()
	var edge_box=BoxShape3D.new()
	edge_box.size=Vector3(.34,3.62,.38)
	edge_probe.shape=edge_box
	edge_probe.collision_mask=32
	var verge_hits=[]
	var edge_samples=0
	var widths=JSON.parse_string(FileAccess.get_file_as_string("res://assets/borgo/plan.json")).half_widths
	var samples_road=0
	var lanes=district.get_meta("lanes")
	for route in lanes.size():
		var lane=lanes[route]
		var prev=INF
		for i in range(1,lane.size()):
			var start_pt=Vector3(lane[i-1][0],0,lane[i-1][1])
			var end_pt=Vector3(lane[i][0],0,lane[i][1])
			var count=ceili(start_pt.distance_to(end_pt))
			for j in count:
				var p=start_pt.lerp(end_pt,float(j)/count)
				var ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*7.,p-Vector3.UP*12.,1))
				if ground.is_empty():
					gaps.append(p)
					continue
				p.y=ground.position.y
				if prev!=INF and absf(p.y-prev)>.22:gaps.append(p)
				prev=p.y
				samples_road+=1
				var axis=Basis.looking_at(end_pt-start_pt)
				for side in [-1.,1.]:
					var shoulder=p+axis.x*side*(widths[route]-.29)
					edge_probe.transform=Transform3D(axis,shoulder+Vector3.UP*1.89)
					if not space.intersect_shape(edge_probe,1).is_empty():verge_hits.append(shoulder)
					edge_samples+=1
				q.transform=Transform3D(Basis.looking_at(end_pt-start_pt),p+Vector3.UP*2.26)
				if !space.intersect_shape(q,1).is_empty():blocked.append(p)
	check(lanes.size()==12 and samples_road>1400 and gaps.is_empty(),"continuous roads %d samples, gaps="%samples_road+str(gaps.slice(0,6)))
	check(blocked.is_empty(),"RV body clearance, obstructions="+str(blocked.slice(0,6)))
	check(edge_samples==2*samples_road and verge_hits.is_empty(),"both road edges %d samples, obstructions="%edge_samples+str(verge_hits.slice(0,5)))
	blocked.clear()
	for i in 36:
		var angle=i*PI/18.
		q.transform=Transform3D(Basis(Vector3.UP,-angle-PI/2),Vector3(-381.+9.*sin(angle),-4.11,-80.+9.*cos(angle)))
		if not space.intersect_shape(q,1).is_empty():blocked.append(i)
	check(blocked.is_empty(),"18 m diameter turning circle")
	check(district.find_children("parallax","MeshInstance3D",true,false).size()>=38,"recessed window batches")
	check(district.get_node("LakesideInnModel/wick").material_override==district.get_meta("lamp_wick_mat"),"shared lighting")
	check(district.get_node("Pontile/lampglass").material_override==district.get_meta("lamp_glass_mat"),"shared glass")
	# The industrial family uses the same material/batch as the townhouses.
	var glazing_ok=true
	for id in ["Fonderia","Officina","Oliva","Rame","LakesideInnModel"]:
		var panes=district.get_node(id+"/parallax").mesh.surface_get_arrays(0)
		var works=id in ["Fonderia","Officina"]
		for col in panes[Mesh.ARRAY_COLOR]:
			if (col.a<.5)!=works:glazing_ok=false
	check(glazing_ok,"workshop windows show service galleries and residential windows keep room interiors")
	var inn=district.get_node("LakesideInnModel")
	var covered={}
	for vertex in inn.get_node("shell").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		# The hem must project beyond the facade in each bay on both sides.
		if absf(vertex.x)>9.60 and vertex.y>1.93 and vertex.y<2.39:
			var bay=roundi((vertex.z+4.5)/3.)
			if abs(bay)<=1:covered[Vector2i(signi(roundi(vertex.x)),bay)]=true
	check(covered.size()==6,"each side window of the inn has its own awning")
	var rail_ray=PhysicsRayQueryParameters3D.create(inn.to_global(Vector3(-7.9,3.91,1.3)),inn.to_global(Vector3(-9.,3.91,1.3)),32)
	check(not space.intersect_ray(rail_ray).is_empty(),"inn gallery west end has a physical guardrail")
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
	for part in ["Alba/shell","villa12/shell","villa13/shell","Brio/shell","Oriel0/shell","Rame/detail","Oliva/detail","Fico/detail","Fonderia/detail","LakesideInnModel/detail"]:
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
