extends Node3D
## Forest placements come from MapNZ. A stand shares a climate and palette,
## but individual trees use different silhouettes, scale and orientation.
const Art=preload("res://scripts/VegetationArt.gd")
const TILE=144.
const FAR=1220.
const TYPES=14
# Overlap windows mirror VegetationArt near/far shader dither crossfade constants.
const DECI_NEAR_END=86.0
const DECI_LOD_BEGIN=54.0
const FIR_NEAR_END=64.0
const FIR_LOD_BEGIN=38.0
const DECI_SHADOW_START=78.0
const FIR_SHADOW_START=56.0
const SHADOW_END=220.0
var tiles={}
var batches:Array[MultiMesh]=[]
var shadow_batches:Array[MultiMesh]=[]
var shadow_local=[]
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

func _shadow_batch(mesh:Mesh,label:String):
	var node=MultiMeshInstance3D.new()
	node.name=label
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	node.multimesh=mm
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.extra_cull_margin=1.0
	add_child(node)
	shadow_batches.append(mm)

func _proxy_local_xf(kind:int)->Transform3D:
	var entry=Art._get_fir(kind-8) if kind>=8 else Art._get_deciduous(kind,false)
	var aabb:=(entry.mesh as Mesh).get_aabb()
	if kind>=8:
		var w:=maxf(aabb.size.x,aabb.size.z)*0.78
		var hh:=aabb.size.y*0.80
		var cy:=aabb.position.y+aabb.size.y*0.48
		return Transform3D(Basis.from_scale(Vector3(w,hh,w)),Vector3((aabb.position.x+aabb.end.x)*.5,cy,(aabb.position.z+aabb.end.z)*.5))
	var w:=maxf(aabb.size.x,aabb.size.z)*0.80
	var hh:=aabb.size.y*0.56
	var cy:=aabb.position.y+aabb.size.y*0.68
	return Transform3D(Basis.from_scale(Vector3(w,hh,w)),Vector3((aabb.position.x+aabb.end.x)*.5,cy,(aabb.position.z+aabb.end.z)*.5))

func setup(groups:Dictionary,shore):
	name="MeadowGrove"
	for i in TYPES:
		var tree=Art._get_fir(i-8) if i>=8 else Art._get_deciduous(i,false)
		heights.append(tree.height)
		shadow_local.append(_proxy_local_xf(i))
		_batch(tree.mesh,"Tree%d"%i,true)
	for i in TYPES:
		_batch(Art._tree_lod_mesh(i-8 if i>=8 else i,i>=8),"Horizon%d"%i,false)
	# cheap shadow-only proxies extend distant tree shadows to the shadow cascade limit
	var canopy:=SphereMesh.new()
	canopy.radius=.5;canopy.height=1.0;canopy.radial_segments=10;canopy.rings=5
	_shadow_batch(canopy,"ShadowCanopy")
	var cone:=CylinderMesh.new()
	cone.top_radius=.035;cone.bottom_radius=.5;cone.height=1.0;cone.radial_segments=8;cone.rings=1
	_shadow_batch(cone,"ShadowCone")
	var rng=RandomNumberGenerator.new()
	rng.seed=73157
	for key in groups:
		for item in groups[key]:
			var p=Vector3(item.x,item.y,item.z)
			if shore.replaces(p) or shore.map.is_lido_paved(p.x,p.z):continue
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
	var shadow_vis=[[],[]]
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
				var near_end=64.0 if kind>=8 else 86.0
				var lod_begin=38.0 if kind>=8 else 54.0
				if d<near_end*near_end:visible[kind].append(pose)
				if d>lod_begin*lod_begin:visible[kind+TYPES].append(pose)
				if d<SHADOW_END*SHADOW_END:
					var sh_start=FIR_SHADOW_START if kind>=8 else DECI_SHADOW_START
					if d>sh_start*sh_start:
						shadow_vis[1 if kind>=8 else 0].append(pose*shadow_local[kind])
	for i in batches.size():
		var mm=batches[i]
		var list=visible[i]
		if mm.instance_count<list.size():mm.instance_count=list.size()+24
		for j in list.size():mm.set_instance_transform(j,list[j])
		mm.visible_instance_count=list.size()
	for i in shadow_batches.size():
		var smm=shadow_batches[i]
		var slist=shadow_vis[i]
		if smm.instance_count<slist.size():smm.instance_count=slist.size()+16
		for j in slist.size():smm.set_instance_transform(j,slist[j])
		smm.visible_instance_count=slist.size()
