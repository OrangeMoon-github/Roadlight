extends RefCounted
const SECURED_LAYER=16
const RAIL_LAYER=8
const INTERACT_MASK=1|2|4|RAIL_LAYER
# Trees sit on their own render layer: the cabin reflection probe skips them.
const TREE_LAYER=4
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

# One seamless mipmapped height field shared by road, wood, hide and metals.
static var grain_map:Texture2D
static func grain():
	if !grain_map:
		var noise=FastNoiseLite.new()
		noise.seed=4821
		noise.frequency=.143
		noise.fractal_octaves=4
		var pixels=noise.get_seamless_image(256,256)
		pixels.generate_mipmaps()
		grain_map=ImageTexture.create_from_image(pixels)
	return grain_map

const FINISHES={
	"rubber":[0.,.82,.00038,0],
	"steel":[.78,.33,.00015,1],
	"hide":[0.,.63,.00063,2],
	"maple":[0.,.42,.00016,5],
	"oak":[0.,.49,.00035,3],
	"enamel":[.23,.34,.000095,4],
	"alloy":[.58,.41,.00019,1],
	"chrome":[1.,.15,.00002,6],
	"planks":[0.,.13,.0009,7]
}
static func finish(c,mode):
	var key=mode+c
	if !paints.has(key):
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://shaders/finish.gdshader")
		var spec=FINISHES[mode]
		mat.set_shader_parameter("grain",grain())
		mat.set_shader_parameter("tint",Color(c))
		for i in 4:
			mat.set_shader_parameter(["metalness","matte","relief","surface_type"][i],spec[i])
		paints[key]=mat
	return paints[key]

# Six inset faces with rounded edge strips. Cache each part at its true size
# so the bevel radius and the physical scale of the grain stay consistent.
static func rounded(size:Vector3,radius:float):
	var key=[size,radius]
	if meshes.has(key):return meshes[key]
	var half=size*.5
	var r=minf(radius,half[half.min_axis_index()]*.96)
	var inner=half-Vector3.ONE*r
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u=(axis+1)%3
		var v=(axis+2)%3
		for side in [-1,1]:
			var base=(axis*2+int(side>0))*36
			for y in 6:
				for x in 6:
					var p=Vector3.ZERO
					p[axis]=half[axis]*side
					p[u]=[-half[u],-half[u]+r*.45,-inner[u],inner[u],half[u]-r*.45,half[u]][x]
					p[v]=[-half[v],-half[v]+r*.45,-inner[v],inner[v],half[v]-r*.45,half[v]][y]
					var center=p.clamp(-inner,inner)
					var n=(p-center).normalized()
					st.set_normal(n)
					st.add_vertex(center+n*r)
			for y in 5:
				for x in 5:
					var i=base+y*6+x
					for j in ([0,6,1,1,6,7] if side==1 else [0,1,6,1,7,6]):
						st.add_index(i+j)
	meshes[key]=st.commit()
	return meshes[key]

static func part(parent,pos,size,c,mode="enamel",radius=.016):
	var node=MeshInstance3D.new()
	node.mesh=rounded(size,radius)
	node.material_override=finish(c,mode)
	node.position=pos
	parent.add_child(node)
	return node
