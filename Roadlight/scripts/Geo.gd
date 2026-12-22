extends RefCounted
static var paints := {}
static var meshes := {}

static func paint(c: String) -> StandardMaterial3D:
	if !paints.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c)
		m.roughness = 0.78
		paints[c] = m
	return paints[c]

static func group(parent, pos:=Vector3.ZERO):
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	return n

static func shape(parent, mesh, pos, size, c):
	var o := MeshInstance3D.new()
	parent.add_child(o)
	o.position = pos
	o.mesh = mesh
	o.scale = size
	o.material_override = paint(c)
	return o

static func box(parent,pos,size,c):
	if !meshes.has("box"):
		meshes.box = BoxMesh.new()
	return shape(parent,meshes.box,pos,size,c)

static func cyl(parent,pos,r,h,c,top:=1.0,sides:=20):
	var k = Vector2(top,sides)
	if !meshes.has(k):
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = 1
		mesh.height = 1
		mesh.radial_segments = sides
		meshes[k] = mesh
	return shape(parent,meshes[k],pos,Vector3(r,h,r),c)

static func oval(parent,pos,size,c):
	if !meshes.has("oval"):
		var m = SphereMesh.new()
		m.radial_segments = 16
		m.rings = 8
		meshes.oval = m
	return shape(parent,meshes.oval,pos,size,c)

static func collider(parent,pos,size):
	var s = CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	s.shape.size = size
	parent.add_child(s)
	s.position = pos
	return s

static func wall(parent,pos,size):
	var body = StaticBody3D.new()
	parent.add_child(body)
	collider(body,pos,size)
	return body

static func sign_text(parent,pos,words,color,pixels,angle:=0.0):
	var l := Label3D.new()
	parent.add_child(l)
	l.text = words
	l.font_size = 72
	l.pixel_size = pixels / 72.0
	l.modulate = Color(color)
	l.outline_size = 0
	l.position = pos
	l.rotation.y = angle
	l.double_sided = false
	return l
