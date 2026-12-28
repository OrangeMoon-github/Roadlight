extends Node3D
## The Waka mask identifies the lake, but the visible bank is the intersection
## of lake level with the height field, often several metres outside that mask.
const Art=preload("res://scripts/VegetationArt.gd")
const Flora=preload("res://scripts/WakaFlora.gd")
const Bank=preload("res://shaders/waka_bank.gdshader")
const TILE=96.0
const TREE_DISTANCE=84.0
const FAR_DISTANCE=900.0
const RANGES={"slate":290.,"shingle":80.,"driftwood":145.,"raupo":150.,"toetoe":175.,"sedge":95.,"shrub":155.}
var lake_level:float
var map:Node3D
var rng=RandomNumberGenerator.new()
var stands=FastNoiseLite.new()
var tiles={}
var batches={}
var tree_heights=[]
var occupied={}
var bank_cells={}
var last_eye=Vector3.INF
var mouth:Vector2
var inland:Vector2
var samples=0

func _cell(p:Vector2)->Vector2i:
	return Vector2i(floori(p.x/TILE),floori(p.y/TILE))

func _h(p:Vector2)->float:
	return map.height_at(p.x,p.y)

func _batch(key:String,mesh:Mesh,shadow:bool,material:Material=null):
	var node=MultiMeshInstance3D.new()
	node.name=key
	node.multimesh=MultiMesh.new()
	node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	node.multimesh.mesh=mesh
	node.material_override=material
	node.cast_shadow=1 if shadow else 0
	node.extra_cull_margin=1.
	add_child(node)
	batches[key]=node.multimesh

func setup(world:Node3D):
	map=world
	name="WakaShore"
	rng.seed=84719
	stands.seed=944
	stands.frequency=.008
	stands.fractal_octaves=2
	var w=map.meta.water.lakes.filter(func(l):return l.id=="waka")[0]
	lake_level=w.level
	var c=Vector2(w.pts[0][0],w.pts[0][1])
	inland=(Vector2(w.pts[1][0],w.pts[1][1])-c).normalized().orthogonal()
	if inland.x<0:inland=-inland
	mouth=c+inland*(w.widths[0]+18.)
	var mat=ShaderMaterial.new()
	mat.shader=Bank
	mat.set_shader_parameter("lake_level",lake_level)
	for key in RANGES:
		if key=="shrub":
			_batch(key,Art._get_shrub_mesh(1,5),true)
		else:
			_batch(key,Flora.new().make(key,rng.randi()),key!="shingle",mat)
	for i in 8:
		var tree=Art._get_deciduous(i,false)
		tree_heights.append(tree.height)
		_batch("tree%d"%i,tree.mesh,true)
		_batch("far%d"%i,Art._get_deci_lod_mesh(i),false)
	_trace(w.bbox)
	occupied.clear()
	var cam=get_viewport().get_camera_3d()
	if cam:_update(cam.global_position)

func mouth_to_world()->Vector3:
	return Vector3(mouth.x,lake_level,mouth.y)

func _trace(bounds:Array):
	var dx=map.width_m/(map.gw-1.)
	var dz=map.height_m/(map.gh-1.)
	for j in range(floori((bounds[2]-map.min_z)/dz),ceili((bounds[3]-map.min_z)/dz)):
		for i in range(floori((bounds[0]-map.min_x)/dx),ceili((bounds[1]-map.min_x)/dx)):
			if map.water_img.get_pixel(i,j).g<.5:continue
			for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if map.water_img.get_pixel(i+offset.x,j+offset.y).g>.5:continue
				var p=Vector2(map.min_x+i*dx,map.min_z+j*dz)
				var grad=Vector2(_h(p+Vector2(8,0))-_h(p-Vector2(8,0)),_h(p+Vector2(0,8))-_h(p-Vector2(0,8)))
				var out=grad.normalized()
				if out.dot(Vector2(offset))<.17:continue
				var lo=p-out*30.
				var hi=p+out*38.
				if _h(lo)>lake_level or _h(hi)<lake_level:continue
				for k in 8:
					var mid=(lo+hi)*.5
					if _h(mid)>lake_level:hi=mid
					else:lo=mid
				_patch(hi,out,grad.length()/16.)

func _clear(p:Vector2,extra:float)->bool:
	# Reserve a clear landing and an uninterrupted view down the jetty.
	var delta=p-mouth
	if absf(delta.dot(inland.orthogonal()))<3.3+extra and delta.dot(inland)<92. and delta.dot(inland)>-46.:return false
	return !map.near_road(p.x,p.y,extra+1.5) and !map.is_paved_ground(p.x,p.y)

func _place(kind:String,p:Vector2,y:float,scale:Vector3,yaw:float):
	var cell=_cell(p)
	if !tiles.has(cell):tiles[cell]={}
	var tile=tiles[cell]
	if !tile.has(kind):tile[kind]=[]
	tile[kind].append(Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(scale),Vector3(p.x,y,p.y)))

func _grove(p:Vector2,species:int,scale:float):
	var y=_h(p)
	if y<lake_level+.36 or map.is_water_any(p.x,p.y) or !_clear(p,2.6):return
	var slot=Vector2i((p/3.7).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			var nearby=slot+Vector2i(x,z)
			if occupied.has(nearby) and p.distance_squared_to(occupied[nearby])<13.7:return
	occupied[slot]=p
	var variant=species+4*rng.randi_range(0,1)
	var height=rng.randf_range(5.2,10.6)*scale
	_place("tree%d"%variant,p,y-.115,Vector3.ONE*(height/tree_heights[variant]),rng.randf()*TAU)

func _patch(p:Vector2,out:Vector2,slope:float):
	samples+=1
	# Buffer both sides of tile boundaries. The coarse forest mask must not
	# leave a conifer card a metre from the water in an adjacent tile.
	var center=_cell(p)
	for i in range(-1,2):
		for j in range(-1,2):
			var key=center+Vector2i(i,j)
			if !bank_cells.has(key):bank_cells[key]=[]
			bank_cells[key].append(p)
	var tangent=out.orthogonal()
	var grove=stands.get_noise_2dv(p)
	var wet=stands.get_noise_2dv(p*2.15+Vector2(57,64))
	var rocky=slope>.163 or wet<-.18
	var rushes=!rocky and wet>.04
	var bank_angle=atan2(-tangent.y,tangent.x)
	# Small protected reed beds, wider shingle fans and occasional exposed ledges.
	for j in (13 if rushes else 7):
		var q=p+tangent*rng.randf_range(-5.6,5.6)+out*rng.randf_range(-2.8,5.6)
		var y=_h(q)
		var dh=y-lake_level
		if dh<-.55 or !_clear(q,.4):continue
		var kind="shingle"
		var size=rng.randf_range(.55,1.16)
		if rushes and dh>-.37 and dh<.19:
			kind="raupo"
		elif rocky and rng.randf()<.36:
			kind="slate"
			size=rng.randf_range(.32,1.46)*(1.28 if wet<-.33 else 1.)
		elif dh>.14 and !rocky:
			kind="sedge"
		elif dh>.19 and j==0:
			kind="driftwood"
		_place(kind,q,y-.018,Vector3(size,size*rng.randf_range(.72,1.17),size*rng.randf_range(.73,1.24)),bank_angle+rng.randf_range(-.59,.59))
	for j in (9 if grove>-.12 else 3):
		var q=p+tangent*rng.randf_range(-7.,7.)+out*rng.randf_range(3.,24.)
		var y=_h(q)
		if y<lake_level+.14 or !_clear(q,.78):continue
		var kind="shrub" if j==0 and grove>.06 else ("toetoe" if rng.randf()<.39 else "sedge")
		_place(kind,q,y-.04,Vector3.ONE*rng.randf_range(.57,1.17),rng.randf()*TAU)
	# Dominant trees change slowly along the shoreline. Leave meadow windows.
	if grove<-.22:return
	var species=0 if rushes else (3 if rocky else (1 if grove<.17 else 2))
	var focus=p+out*rng.randf_range(9.,67.)
	for j in (6 if grove>.12 else 3):
		var q=focus+tangent*rng.randf_range(-14.,14.)+out*rng.randf_range(-11.,16.)
		_grove(q,species if rng.randf()<.71 else rng.randi_range(0,3),1.)
	if rng.randf()<.44:_grove(p+out*rng.randf_range(6.,14.),0,.84)

# Filter legacy forest cards at flush time so the RNG sequence in other regions stays intact.
func replaces(p:Vector3)->bool:
	var cell=_cell(Vector2(p.x,p.z))
	if !bank_cells.has(cell):return false
	var xz=Vector2(p.x,p.z)
	for anchor in bank_cells[cell]:
		if xz.distance_squared_to(anchor)<82.*82.:return true
	return false

func _process(_dt:float):
	var cam=get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(last_eye)>36.:
		_update(cam.global_position)

# Reuse the buffers. Each visible tree has exactly one representation, including
# in the planar reflection, which shares the main camera's selection.
func _update(eye:Vector3):
	last_eye=eye
	var visible={}
	for key in batches:visible[key]=[]
	var center=Vector2(eye.x,eye.z)
	for cell in tiles:
		var dist=center.distance_to((Vector2(cell)+Vector2(.5,.5))*TILE)
		if dist>FAR_DISTANCE+TILE:continue
		var tile=tiles[cell]
		for key in tile:
			var trees=key.begins_with("tree")
			var radius=FAR_DISTANCE if trees else float(RANGES[key])
			if dist>radius+TILE:continue
			var far_key="far"+key.substr(4) if trees else ""
			for tf in tile[key]:
				var d=eye.distance_squared_to(tf.origin)
				if d>radius*radius:continue
				visible[far_key if trees and d>TREE_DISTANCE*TREE_DISTANCE else key].append(tf)
	for key in batches:
		var mm:MultiMesh=batches[key]
		var list=visible[key]
		if mm.instance_count<list.size():mm.instance_count=list.size()+32
		for i in list.size():mm.set_instance_transform(i,list[i])
		mm.visible_instance_count=list.size()
