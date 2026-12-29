extends Node3D
## Forest placements come from MapNZ. A stand shares a climate and palette,
## but individual trees use different silhouettes, scale and orientation.
const Art=preload("res://scripts/VegetationArt.gd")
const TILE=144.
const FAR=1220.
const TYPES=14
var tiles={}
var batches:Array[MultiMesh]=[]
var heights=[]
var last_eye=Vector3.INF

func _batch(mesh:Mesh,label:String,shadow:bool):
	var node=MultiMeshInstance3D.new()
	node.name=label
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	node.multimesh=mm
	node.cast_shadow=1 if shadow else 0
	node.extra_cull_margin=1.
	add_child(node)
	batches.append(mm)

func setup(groups:Dictionary,shore):
	name="MeadowGrove"
	for i in TYPES:
		var tree=Art._get_fir(i-8) if i>=8 else Art._get_deciduous(i,false)
		heights.append(tree.height)
		_batch(tree.mesh,"Tree%d"%i,true)
	for i in TYPES:
		_batch(Art._tree_lod_mesh(i-8 if i>=8 else i,i>=8),"Horizon%d"%i,false)
	var rng=RandomNumberGenerator.new()
	rng.seed=73157
	for key in groups:
		for item in groups[key]:
			var p=Vector3(item.x,item.y,item.z)
			if shore.replaces(p):continue
			# Retain the high mountain and western needle forests.
			var belt=sin(p.x*.037+sin(p.z*.021)*2.6)+.47*sin(p.z*.043)
			var cold=smoothstep(112.,354.,p.y)+.49*(1.-smoothstep(-2200.,-700.,p.x))
			var kind:int
			if rng.randf()<clampf(.14+cold+.18*belt,.04,.99):
				kind=rng.randi_range(8,13)
			else:
				kind=rng.randi_range(0,7)
				if belt<-.25 and rng.randf()<.52:kind=2+4*(kind%2)
			var h=item.w
			if kind<8:h=minf(h,9.7+.8*belt)
			var scale_factor=h/heights[kind]
			var pose=Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_factor),p)
			var tile=Vector2i(floori(p.x/TILE),floori(p.z/TILE))
			if not tiles.has(tile):tiles[tile]=[]
			tiles[tile].append([kind,pose])
	var camera=get_viewport().get_camera_3d()
	_update(camera.global_position if camera else Vector3.ZERO)

func _process(_dt:float):
	var camera=get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(last_eye)>64.:
		_update(camera.global_position)

func _update(eye:Vector3):
	last_eye=eye
	var origin=Vector2(eye.x,eye.z)
	var center=Vector2i((origin/TILE).floor())
	var span=ceili(FAR/TILE)
	var visible=[]
	for i in batches.size():visible.append([])
	for x in range(center.x-span,center.x+span+1):
		for z in range(center.y-span,center.y+span+1):
			var cell=Vector2i(x,z)
			if not tiles.has(cell):continue
			if origin.distance_squared_to((Vector2(cell)+Vector2(.5,.5))*TILE)>(FAR+TILE)*(FAR+TILE):continue
			for item in tiles[cell]:
				var kind:int=item[0]
				var pose:Transform3D=item[1]
				var d=eye.distance_squared_to(pose.origin)
				if d>FAR*FAR:continue
				var limit=58. if kind>=8 else 78.
				visible[kind if d<limit*limit else kind+TYPES].append(pose)
	for i in batches.size():
		var mm=batches[i]
		var list=visible[i]
		if mm.instance_count<list.size():mm.instance_count=list.size()+24
		for j in list.size():mm.set_instance_transform(j,list[j])
		mm.visible_instance_count=list.size()
