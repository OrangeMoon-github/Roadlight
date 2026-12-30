extends RefCounted
# Loft closed cross sections. Adjacent rings share vertices for smooth enamel highlights.
static func loft(parent,sections,material,layer=1):
	var verts=PackedVector3Array()
	var indices=PackedInt32Array()
	var count=sections[0].size()
	for row in sections:
		var offset=verts.size()
		verts.append_array(row)
		if offset==0:continue
		for j in count:
			var a=offset+j
			var b=offset+(j+1)%count
			indices.append_array([a-count,a,b,b,b-count,a-count])
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:surface.add_vertex(v)
	for i in indices:surface.add_index(i)
	surface.generate_normals()
	var out=MeshInstance3D.new()
	out.mesh=surface.commit()
	out.material_override=material
	out.layers=layer
	parent.add_child(out)
	return out

# Vertical profile in ascending height, from the bottom rim to the crown.
static func lathe(parent,profile,material,layer=1,sides=48):
	var rings=[]
	for p in profile:
		var row=PackedVector3Array()
		for j in sides:
			var a=TAU*j/sides
			row.append(Vector3(p[1]*cos(a),p[0],-p[1]*sin(a)))
		rings.append(row)
	return loft(parent,rings,material,layer)

# Along +X, tuples are x, y, z, thickness radius and chord radius.
static func foil(parent,profile,material,layer=1):
	var rows=[]
	for p in profile:
		var row=PackedVector3Array()
		for j in 20:
			var a=TAU*j/20.
			row.append(Vector3(p[0],p[1]+p[3]*cos(a),p[2]+p[4]*sin(a)))
		rows.append(row)
	return loft(parent,rows,material,layer)

static func hose(parent,points,radius,material,layer=1):
	var rings=[]
	var up=Vector3.UP
	for i in points.size():
		var tangent=(points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)]).normalized()
		if absf(tangent.dot(up))>.98:up=Vector3.RIGHT if absf(tangent.x)<.9 else Vector3.BACK
		var side=tangent.cross(up).normalized()
		up=side.cross(tangent)
		var row=PackedVector3Array()
		for j in 10:
			var a=TAU*j/10.
			row.append(points[i]+radius*(up*cos(a)+side*sin(a)))
		rings.append(row)
	return loft(parent,rings,material,layer)
