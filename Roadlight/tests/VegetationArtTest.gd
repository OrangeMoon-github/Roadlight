extends SceneTree
## godot --headless --script res://tests/VegetationArtTest.gd
const Art=preload("res://scripts/VegetationArt.gd")
var failed=false

func check(ok:bool,message:String):
	if not ok:
		push_error(message)
		failed=true

func check_mesh(mesh:ArrayMesh):
	for s in mesh.get_surface_count():
		var arrays=mesh.surface_get_arrays(s)
		var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		check(points.size()>0 and points.size()==normals.size(),"Missing vertices or normals")
		check(mesh.surface_get_material(s)!=null,"Missing plant material")
		for i in points.size():
			if not points[i].is_finite() or not normals[i].is_normalized():
				check(false,"Invalid plant vertex %d"%i)
				break

func check_bark(mesh:ArrayMesh):
	var data=mesh.surface_get_arrays(0)
	var tangents=data[Mesh.ARRAY_TANGENT]
	check(tangents!=null and tangents.size()==data[Mesh.ARRAY_VERTEX].size()*4,"Bark follows UV frame")
	var mat=mesh.surface_get_material(0)
	var relief=mat.get_shader_parameter("bark_nor")
	check(relief!=null and relief.get_width()==512,"Painted bark relief")

func check_crown(mesh:ArrayMesh):
	var data=mesh.surface_get_arrays(1)
	var tex=mesh.surface_get_material(1).get_shader_parameter("leaf_tex")
	check(tex.get_width()*3==tex.get_height()*4,"4 by 3 foliage atlas")
	var uv=data[Mesh.ARRAY_TEX_UV]
	for i in range(0,uv.size(),6):
		var tile=(uv[i]*Vector2(4,3)).floor()
		for j in 6:
			var local=uv[i+j]*Vector2(4,3)-tile
			if local.x<.01 or local.x>.99 or local.y<.01 or local.y>.99:
				check(false,"Branch crosses a neighbouring atlas cell")
				return

func _initialize():
	var parent=Node3D.new()
	for i in 8:
		var wild=Art._get_deciduous(i,false).mesh
		var street=Art._get_deciduous(i,true).mesh
		check_mesh(wild)
		check_bark(wild)
		check_crown(wild)
		check_mesh(street)
		check(wild.get_surface_count()==2 and street.get_surface_count()==3,"Planter surfaces")
		check(wild==Art._get_deciduous(i,false).mesh,"Wild mesh cache")
		var bounds=wild.get_aabb()
		var frame=Art._get_deci_lod_mesh(i).get_aabb()
		check(frame.encloses(bounds),"Clipped tree in atlas %d"%i)
		check(bounds.position.y<0 and bounds.end.y>5.0,"Root contact and canopy height")
		check(wild.surface_get_array_index_len(1)<=4500*3,"Canopy triangle budget")
	for i in 6:
		var fir=Art.conifer(parent,Vector3.ZERO,6.0,i)
		check(fir.mesh==Art._get_fir(i).mesh,"Conifer variant %d"%i)
		check_mesh(fir.mesh)
		check_bark(fir.mesh)
		check(fir.get_child_count()==1 and fir.get_child(0).mesh==Art._tree_lod_mesh(i,true),"Fir LOD %d"%i)
		check(fir.get_child(0).mesh.get_aabb().encloses(fir.mesh.get_aabb()),"Fir atlas frame %d"%i)
	for cell in [-1,3,4,5,6]:
		for i in 3:check_mesh(Art._get_shrub_mesh(i,cell))
		if cell<3:continue
		var flowers=Art.wildflowers(cell,true)
		check_mesh(flowers)
		check(flowers==Art.wildflowers(cell,true),"Meadow mesh cache")
		check(flowers.surface_get_array_index_len(0)<=350*3,"Drift triangle budget")
		check_mesh(Art.wildflowers(cell))
	check_mesh(Art._build_planter_foliage(0.65,0.6,100))
	check_mesh(Art.flower_clump(parent,Vector3.ZERO).mesh)
	parent.free()
	print("VEGETATION ART TEST DONE failed=",failed)
	quit(1 if failed else 0)
