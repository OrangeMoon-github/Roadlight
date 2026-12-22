extends RefCounted
const G=preload("res://scripts/Geo.gd")
const DARK="213440"
const STEEL="a6b7bd"
const BLACK="14242e"
static var cache={}
var batches={}
var accent:String
var half:Vector3

# Build a single shared mesh per kind. Merge all parts of the same finish
# into one surface instead of maintaining one scene node per screw or fin.
static func instance(parent,k,dimensions,color):
	if !cache.has(k):
		var builder=new()
		cache[k]=builder.build(k,dimensions,color)
	var node=MeshInstance3D.new()
	node.mesh=cache[k]
	node.visibility_range_end=60.
	parent.add_child(node)
	return node

func add(mesh,transform,material):
	if !batches.has(material):
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material)
		batches[material]=st
	batches[material].append_from(mesh,0,transform)

func block(p,size,c,mode="enamel",radius=.009,angle=0.):
	add(G.rounded(size,radius),Transform3D(Basis(Vector3.UP,angle),p),G.finish(c,mode))

func disk(p,r,h,c,mode="steel",sides=32):
	var mesh=CylinderMesh.new()
	mesh.height=h
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.radial_segments=sides
	mesh.rings=0
	add(mesh,Transform3D(Basis.IDENTITY,p),G.finish(c,mode))

func frame():
	var x=half.x
	var y=half.y
	var z=half.z
	for side in [-1,1]:
		block(Vector3(0,side*(y-.038),0),Vector3(x*2,.047,z*2),accent,"enamel",.015)
		block(Vector3(0,side*(y-.066),0),Vector3(x*2-.012,.013,z*2-.012),BLACK,"rubber")
		for end in [-1,1]:
			var at=Vector3(side*(x-.029),0,end*(z-.029))
			block(at,Vector3(.044,2*y-.062,.044),STEEL,"steel")
			for signum in [-1,1]:
				block(at+Vector3.UP*signum*(y-.037),Vector3(.058,.068,.058),DARK,"alloy",.012)
			disk(at+Vector3.UP*(y-.004),.013,.008,STEEL,"steel",6)
			disk(at+Vector3.UP*(y-.001),.006,.002,BLACK,"rubber",6)

func alloy():
	block(Vector3.ZERO,Vector3(.213,.21,.213),DARK,"alloy")
	for i in 4:
		block(Vector3(0,-.071+i*.047,0),Vector3(.232,.03,.232),STEEL,"steel")
	disk(Vector3(0,.145,0),.083,.016,DARK,"alloy",8)
	disk(Vector3(0,.154,0),.058,.01,STEEL,"steel",8)
	block(Vector3(0,.159,0),Vector3(.056,.002,.056),accent,"enamel",.001,PI/4)

func cell():
	for side in [-1,1]:
		var p=Vector3(0,0,side*.129)
		disk(p,.108,.31,DARK,"alloy")
		for i in 8:
			disk(p+Vector3.UP*(-.108+i*.031),.119,.019,"ef8945","alloy")
		disk(p+Vector3.UP*.19,.092,.016,BLACK,"rubber")
		disk(p+Vector3.UP*.198,.068,.012,"ef8945","alloy",12)
		disk(p+Vector3.UP*.204,.039,.002,DARK,"alloy",8)
		block(Vector3(.118*side,0,0),Vector3(.026,.296,.052),STEEL,"steel")
		block(Vector3(0,0,.262*side),Vector3(.093,.278,.022),DARK,"alloy")
		for i in 3:
			block(Vector3(0,(i-1)*.043,.275*side),Vector3(.059,.021,.007),accent)
	block(Vector3.ZERO,Vector3(.193,.367,.046),BLACK,"rubber")

func motor():
	disk(Vector3.ZERO,.221,.38,DARK,"alloy")
	for i in 8:
		disk(Vector3(0,(i-3.5)*.041,0),.247,.016,STEEL)
	for i in 4:
		var a=i*PI/2
		var direction=Vector3.BACK.rotated(Vector3.UP,a)
		block(direction*.25,Vector3(.15,.395,.046),DARK,"alloy",.015,a)
		for j in [-1,0,1]:
			block(direction*.275+Vector3.UP*j*.047,Vector3(.103,.021,.01),accent,"enamel",.005,a)
	disk(Vector3(0,.224,0),.213,.02,STEEL)
	disk(Vector3(0,.234,0),.191,.008,BLACK,"rubber")
	for i in 10:
		var a=i*TAU/10.
		block(Vector3(0,.24,.121).rotated(Vector3.UP,a),Vector3(.04,.009,.118),STEEL,"steel",.004,a+.38)
	disk(Vector3(0,.238,0),.07,.014,accent,"enamel",12)

func build(k,dimensions,color):
	half=dimensions*.5
	accent=color.to_html(false)
	frame()
	match k:
		0:alloy()
		1:cell()
		2:motor()
	var result=ArrayMesh.new()
	for st in batches.values():st.commit(result)
	return result
