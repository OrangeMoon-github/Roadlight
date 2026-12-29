extends Node3D
## Streaming hand-painted field grass around the active camera.
## Dense 3D tufts layered over the painted pasture ground, in large swathes:
## wind waves, backlit translucency and golden leaf sheen. Headless tests skip generation.
const CHUNK := 16.0             # larger stream chunks: ~3x fewer draw calls / MultiMesh nodes
const VIEW_RADIUS := 135.0      # far grass-card streaming radius (m)
const NEAR_RADIUS := 32.0       # only chunks this close need dense animated tufts
const DENSITY := 11.0           # lush dense meadow: more fine blades near camera, cards fill gaps from 5 m
const LOD_BEGIN := [0.0, 0.0, 8.0]
const LOD_END := [34.0, 34.0, 135.0]
const CARD_DENSITY := 2.20      # dense overlapping cards -> continuous lush carpet, still far fewer nodes
const FAR_VIEW_RADIUS := 260.0   # sparse huge-card skirt out to 260 m so the field reaches the horizon haze
const FAR_CHUNK := 40.0
const FAR_CARD_DENSITY := 0.50
const FAR_LOD_BEGIN := 112.0
const FAR_LOD_END := 304.0
const HORIZON_VIEW_RADIUS := 620.0  # ultra-sparse horizon skirt so grass reaches hills / horizon
const HORIZON_CHUNK := 120.0
const HORIZON_CARD_DENSITY := 0.115
const HORIZON_LOD_BEGIN := 240.0
const HORIZON_LOD_END := 700.0
const MAX_BUILD_COST := 12.0
const NEAR_COST := 4.0
const FAR_COST := 1.0
const SKIRT_COST := 1.0
const HORIZON_COST := 0.8
const UP := Vector3.UP
# hand-painted grass palette (sRGB) matching the painted ground texture
const PALETTE := [Color("6e8137"), Color("73863a"), Color("788b3d"), Color("7d8f40"), Color("829343"), Color("889847"), Color("8d9c4a")]

var map
var mat:ShaderMaterial
var card_mat:ShaderMaterial
var far_mat:ShaderMaterial
var horizon_mat:ShaderMaterial
var meshes:Array=[]
var chunks:Dictionary={}
var pending:Array=[]
var pending_set:Dictionary={}
var far_chunks:Dictionary={}
var far_pending:Array=[]
var far_pending_set:Dictionary={}
var horizon_chunks:Dictionary={}
var horizon_pending:Array=[]
var horizon_pending_set:Dictionary={}
var last_center:=Vector2(1e9,1e9)
var ready_ok:=false
var headless:=false
var town_masks:Array=[]
var exclude_rects:Array=[]
var ground_data:PackedByteArray
var ground_w:=0
var ground_h:=0
var ground_ref:=Color(0.5,0.6,0.5)
var grass_mask:=PackedByteArray()        # legacy 8 m binary fallback
var grass_mask_soft:=PackedByteArray()   # 4 m soft terrain-material grass weight (0..255)
# 4 m soft terrain-material weight grid derived from Terrain3D control map
const GRASS_MASK_W:=4096
const GRASS_MASK_H:=3072
const GRASS_MASK_X0:=-8192.0
const GRASS_MASK_Z0:=-4096.0
const GRASS_MASK_CELL:=4.0
const GRASS_SOFT_CUTOFF:=0.30
# legacy 8 m binary mask constants (fallback when soft mask is unavailable)
const GRASS_OLD_W:=2048
const GRASS_OLD_H:=1536
const GRASS_OLD_CELL:=8.0
# ---- natural edge transition (option A v2): wider gradient + slight dry/soil tone + pioneer tufts ----
const EDGE_WIDTH:=2.6          # base metres from boundary until grass reaches full height/density
const EDGE_WIDTH_VAR:=0.9      # noise variation (+/-) so transition band is not a straight ruler line
const EDGE_MIN_HEIGHT:=0.30    # grass at the boundary = 30% of normal height
const EDGE_MIN_WIDTH:=0.66     # ... 66% of normal blade/card width
const EDGE_MIN_DENSITY:=0.42   # ... keep ~42% of tufts/cards (rest skipped)
const EDGE_DRY_TINT:=Color("b5a05f")   # faint dry-grass / soil warmth blended in near edges
const PIONEER_CHANCE:=0.055    # sparse tiny pioneer tufts just outside soft boundaries

func setup(m):
	map=m
	if DisplayServer.get_name()=="headless":
		headless=true
		set_process(false)
		return
	_build_material()
	_build_meshes()
	_load_masks()
	for i in 4:
		mat.set_shader_parameter("bender%d"%i,Vector4.ZERO)
		mat.set_shader_parameter("bender_s%d"%i,0.0)
	ready_ok=true
	set_process(true)

func _ready():
	set_process(true)

func _build_material():
	mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/grass.gdshader")
	mat.set_shader_parameter("grass_fade",Vector2(29.5,32.5))
	mat.set_shader_parameter("wind_dir",Vector2(0.844,-0.537))
	mat.set_shader_parameter("wind_strength",1.0)
	card_mat=ShaderMaterial.new()
	card_mat.shader=preload("res://shaders/grass_card.gdshader")
	card_mat.set_shader_parameter("card_tex",load("res://assets/textures/ground/grass_card_tuft.png"))
	# far cards stay visible across the whole field; they shrink into the ground near the outer edge
	card_mat.set_shader_parameter("grass_fade",Vector2(VIEW_RADIUS-30.0,VIEW_RADIUS-3.0))
	# start cards close to the camera: they overlap the near tufts into one continuous grass carpet
	card_mat.set_shader_parameter("card_appear",Vector2(2.0,7.0))
	card_mat.set_shader_parameter("far_scale",Vector2(36.0,VIEW_RADIUS))
	card_mat.set_shader_parameter("far_scale_boost",0.92)
	card_mat.set_shader_parameter("far_height_ratio",0.04)
	# outer skirt material: sparse, larger cards from ~126 m out to 300 m, cross-fading with the main field
	far_mat=ShaderMaterial.new()
	far_mat.shader=card_mat.shader
	far_mat.set_shader_parameter("card_tex",card_mat.get_shader_parameter("card_tex"))
	far_mat.set_shader_parameter("grass_fade",Vector2(FAR_VIEW_RADIUS-28.0,FAR_VIEW_RADIUS-3.0))
	far_mat.set_shader_parameter("card_appear",Vector2(FAR_LOD_BEGIN+2.0,FAR_LOD_BEGIN+16.0))
	far_mat.set_shader_parameter("far_scale",Vector2(110.0,FAR_VIEW_RADIUS))
	far_mat.set_shader_parameter("far_scale_boost",2.10)
	far_mat.set_shader_parameter("far_height_ratio",0.08)
	# horizon material: ultra-sparse broad low cards from ~280 m to 560 m
	horizon_mat=ShaderMaterial.new()
	horizon_mat.shader=card_mat.shader
	horizon_mat.set_shader_parameter("card_tex",card_mat.get_shader_parameter("card_tex"))
	horizon_mat.set_shader_parameter("grass_fade",Vector2(HORIZON_VIEW_RADIUS-30.0,HORIZON_VIEW_RADIUS-4.0))
	horizon_mat.set_shader_parameter("card_appear",Vector2(HORIZON_LOD_BEGIN+2.0,HORIZON_LOD_BEGIN+18.0))
	horizon_mat.set_shader_parameter("far_scale",Vector2(230.0,HORIZON_VIEW_RADIUS))
	horizon_mat.set_shader_parameter("far_scale_boost",3.05)
	horizon_mat.set_shader_parameter("far_height_ratio",0.05)
	if map and map.has_method("cloud_receiver"):
		map.cloud_receiver(mat)
		map.cloud_receiver(card_mat)
		map.cloud_receiver(far_mat)
		map.cloud_receiver(horizon_mat)

func _build_meshes():
	# One chunky near tuft mesh (wider cartoon blades, 2 rows). No second near LOD mesh: cards now
	# overlap from 8 m and carry the mid/far field, halving near draw calls and vertex work.
	var tuft=_make_tuft(18,2,1.20,1207); tuft.surface_set_material(0,mat)
	var card=_make_card_mesh(); card.surface_set_material(0,card_mat)
	meshes=[tuft,card]

func _make_card_mesh()->ArrayMesh:
	# bottom-origin quad; the card shader billboards it around Y using instance origin & scale.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(UP)
	st.set_uv(Vector2(0,0));st.add_vertex(Vector3(-0.5,0.0,0.0))
	st.set_uv(Vector2(1,0));st.add_vertex(Vector3(0.5,0.0,0.0))
	st.set_uv(Vector2(1,1));st.add_vertex(Vector3(0.5,1.0,0.0))
	st.set_uv(Vector2(0,0));st.add_vertex(Vector3(-0.5,0.0,0.0))
	st.set_uv(Vector2(1,1));st.add_vertex(Vector3(0.5,1.0,0.0))
	st.set_uv(Vector2(0,1));st.add_vertex(Vector3(-0.5,1.0,0.0))
	return st.commit()

func _make_tuft(count:int,rows:int,wide:float,seed_:int)->ArrayMesh:
	# Radiating clump of tapered painted blades leaning outward and drooping at the tips.
	# UV.y = height along the blade, UV.x = per-blade random phase. LODs share blade layout.
	var gen=RandomNumberGenerator.new()
	gen.seed=seed_
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ts:Array=[0.0,0.36,0.7] if rows==3 else ([0.0,0.5] if rows==2 else [0.0])
	for i in 16:
		var ang=i*2.39996+gen.randf_range(-.3,.3)
		var away=Vector3(cos(ang),0,sin(ang))
		var rad=gen.randf_range(0.,1.)*gen.randf_range(.5,1.)*.24
		var h=gen.randf_range(.66,1.0)*(1.-rad*1.05)*(gen.randf_range(.74,.88) if i<5 else 1.0)
		var lean=gen.randf_range(.12,.34)*h*(.5+rad*2.2)
		var yaw=gen.randf_range(-1.05,1.05)
		var face=Vector3(cos(ang+yaw),0,sin(ang+yaw))
		var side=Vector3(-face.z,0,face.x)
		var hw=gen.randf_range(.010,.0155)*wide*(1.20 if i<5 else 1.0)
		var phase=gen.randf_range(0.,1.)
		if i>=count:continue
		# soft upward-biased normal gives the leaf a painted, readable lighting response
		var nrm=(UP*.62+face*.38).normalized()
		var base=away*rad
		for t in ts:
			var c=base+UP*h*t+away*lean*t*t
			var w=hw*(1.-.82*t)
			for sgn in [-1.,1.]:
				st.set_normal(nrm)
				st.set_uv(Vector2(phase,t))
				st.add_vertex(c+side*w*sgn)
		st.set_normal(nrm)
		st.set_uv(Vector2(phase,1.0))
		st.add_vertex(base+UP*h+away*lean)
		var o=i*(rows*2+1)
		for k in rows-1:
			var a=o+k*2
			for q in [a,a+1,a+2,a+1,a+3,a+2]:
				st.add_index(q)
		var e=o+(rows-1)*2
		for q in [e,e+1,e+2]:
			st.add_index(q)
	return st.commit()

func _load_masks():
	var base="res://data/map/"
	for t in map.towns:
		var gf=str(t.get("ground_file",""))
		if gf=="":
			town_masks.append(null);continue
		var img=Image.load_from_file(ProjectSettings.globalize_path(base+gf))
		if img==null:
			town_masks.append(null);continue
		img.convert(Image.FORMAT_RGBA8)
		town_masks.append({"data":img.get_data(),"w":img.get_width(),"h":img.get_height(),"x":float(t.x),"z":float(t.z)})
	# flat decks / yards that are geometry-only (not baked into the ground decal)
	exclude_rects=[
		# Lakeside existing paved decks / yards
		Rect2(8.2,-37.7,29.2,16.2),   # cafe terrace
		Rect2(11.3,42.0,14.4,13.8),   # market deck
		Rect2(55.5,-169.0,25.0,24.0), # yard containers / bins
		Rect2(7.45,-66.5,30.55,18.0), # raised terracotta plaza
		# Lakeside new parks / lawns / yards (kept as tidy mowed lawns)
		Rect2(-60.0,42.0,20.0,22.0),  # west-south meadow
		Rect2(44.0,26.0,30.0,34.0),   # east pocket park
		Rect2(-68.0,-100.0,20.0,22.0),# northwest pocket lawn
		Rect2(40.2,-95.0,19.8,24.0),  # bakery yard
		Rect2(-53.5,8.0,19.5,21.0),   # florist yard
		Rect2(41.0,-68.0,35.0,23.0),  # east lawn
		Rect2(-31.0,3.0,20.0,35.0),   # community garden
		Rect2(-58.0,-164.0,50.0,36.0),# west pocket park
		# Tussock Creek compact core (town plan -> world: x=3915+lx, z=1600-ly)
		Rect2(4108,1484,79,54),       # orchard lawn
		Rect2(3943,1428,50,54),       # west meadow (old camp)
		Rect2(4109,1410,54,58),       # east paddock (old garage pad)
		Rect2(3997,1486,24,28),       # west back lawn south
		Rect2(3997,1412,24,58),       # west back lawn north
		Rect2(4009,1396,22,16),       # north-west strip
		Rect2(4052.5,1492,6,20),      # front yards
		Rect2(4054.3,1450,5.5,28),
		Rect2(4052.5,1422,6,22),
		Rect2(4071.5,1490,3,22),
		Rect2(4071.5,1414,3,18),
		Rect2(4021,1516,36,26),       # raised marble plaza
		Rect2(4075,1520,30,38),       # RV pad
		# Southfield compact core (town plan -> world: x=3415+lx, z=5475-ly)
		Rect2(3497,5351,24,38),       # west back lawn south
		Rect2(3497,5289,24,50),       # west back lawn north
		Rect2(3487,5391,44,26),       # old far-west pad lawn
		Rect2(3497,5269,58,18),       # old coop north-west lawn
		Rect2(3609,5297,54,40),       # old recycling yard lawn
		Rect2(3607,5405,46,36),       # old ferry pads lawn
		Rect2(3611,5257,38,30),       # old vet pad lawn
		Rect2(3663,5317,68,54),       # old camp meadow
		Rect2(3551,5361,7.5,26),      # front yards
		Rect2(3554.5,5291,4,18),
		Rect2(3571.5,5401,3,18),
		Rect2(3571.5,5317,3,18),
		Rect2(3571.5,5293,3,18),
		Rect2(3521,5315,35,22),       # raised marble plaza
		Rect2(3531,5391,26,28),       # RV pad
	]
	# terrain-info proxy: the painted grass ground texture gives local colour so blades & cards match the ground
	var gi=Image.load_from_file(ProjectSettings.globalize_path("res://assets/textures/ground/painted_grass_albedo.png"))
	if gi!=null:
		gi.convert(Image.FORMAT_RGBA8)
		ground_w=gi.get_width();ground_h=gi.get_height()
		ground_data=gi.get_data()
		var sr:=0.0;var sg:=0.0;var sb:=0.0;var cnt:=0
		for py in range(0,ground_h,16):
			for px in range(0,ground_w,16):
				var idx:=(py*ground_w+px)*4
				sr+=float(ground_data[idx]);sg+=float(ground_data[idx+1]);sb+=float(ground_data[idx+2]);cnt+=1
		if cnt>0:ground_ref=Color(sr/255.0/float(cnt),sg/255.0/float(cnt),sb/255.0/float(cnt))
	# terrain-material grass mask: prefer the 4 m soft weight grid (terrain layer blend aware)
	var soft_bytes=FileAccess.get_file_as_bytes("res://data/map/grass_mask_soft.bin")
	if soft_bytes.size()>=GRASS_MASK_W*GRASS_MASK_H:
		grass_mask_soft=soft_bytes
	else:
		var gm_bytes=FileAccess.get_file_as_bytes("res://data/map/grass_mask.bin")
		if gm_bytes.size()>=GRASS_OLD_W*GRASS_OLD_H:
			grass_mask=gm_bytes

func _grass_weight_at(x:float,z:float)->float:
	if grass_mask_soft.is_empty():
		return 1.0 if _grass_mask_ok(x,z) else 0.0
	var fx:float=(x-GRASS_MASK_X0)/GRASS_MASK_CELL-0.5
	var fz:float=(z-GRASS_MASK_Z0)/GRASS_MASK_CELL-0.5
	if fx<0.0 or fz<0.0 or fx>=float(GRASS_MASK_W-1) or fz>=float(GRASS_MASK_H-1):return 0.0
	var ix:=int(floor(fx));var iz:=int(floor(fz))
	var tx:=fx-float(ix);var tz:=fz-float(iz)
	var i0:=iz*GRASS_MASK_W+ix
	var i1:=i0+GRASS_MASK_W
	var a:=float(grass_mask_soft[i0])*(1.0-tx)+float(grass_mask_soft[i0+1])*tx
	var b:=float(grass_mask_soft[i1])*(1.0-tx)+float(grass_mask_soft[i1+1])*tx
	return lerpf(a,b,tz)/255.0

func _grass_mask_ok(x:float,z:float)->bool:
	# legacy 8 m binary fallback
	var gx:=int(floor((x-GRASS_MASK_X0)/GRASS_OLD_CELL))
	var gz:=int(floor((z-GRASS_MASK_Z0)/GRASS_OLD_CELL))
	if gx<0 or gz<0 or gx>=GRASS_OLD_W or gz>=GRASS_OLD_H:return false
	return grass_mask[gz*GRASS_OLD_W+gx]!=0

func _ground_ratio(x:float,z:float)->Color:
	if ground_w<=0:return Color(1,1,1)
	var u:=fposmod(x*0.24,1.0);var v:=fposmod(z*0.24,1.0)
	var px:=clampi(int(u*float(ground_w)),0,ground_w-1);var py:=clampi(int(v*float(ground_h)),0,ground_h-1)
	var idx:=(py*ground_w+px)*4
	var r:=float(ground_data[idx])/255.0;var g:=float(ground_data[idx+1])/255.0;var b:=float(ground_data[idx+2])/255.0
	return Color(clampf(r/maxf(ground_ref.r,0.01),0.94,1.06),clampf(g/maxf(ground_ref.g,0.01),0.94,1.06),clampf(b/maxf(ground_ref.b,0.01),0.94,1.06))

func _alpha_at(mask:Dictionary,x:float,z:float)->int:
	var u=(x-float(mask.x))/360.0+0.5
	var v=(z-float(mask.z))/300.0+0.5
	if u<0.0 or u>=1.0 or v<0.0 or v>=1.0:return -1
	var w=int(mask.w);var h=int(mask.h)
	var px=clampi(int(u*float(w)),0,w-1);var py=clampi(int(v*float(h)),0,h-1)
	var data:PackedByteArray=mask.data
	return int(data[(py*w+px)*4+3])

# Hard obstacles (no grass at all): water, paved/built ground, decks, roads, town built masks, steep slopes.
func _ground_clear(x:float,z:float,road_extra:float)->bool:
	if map.is_water_any(x,z):return false
	if map.has_method("is_paved_ground"):
		if map.is_paved_ground(x,z):return false
	for r in exclude_rects:
		if r.has_point(Vector2(x,z)):return false
	if map.near_road(x,z,road_extra):return false
	for i in map.towns.size():
		var t=map.towns[i]
		var dx=absf(x-float(t.x));var dz=absf(z-float(t.z))
		if dx<181.0 and dz<151.0:
			if i<town_masks.size() and town_masks[i]!=null:
				var m:Dictionary=town_masks[i]
				# dilate built-surface mask a little so blades never sprout on painted curb edges
				for o in [Vector2.ZERO,Vector2(0.55,0),Vector2(-0.55,0),Vector2(0,0.55),Vector2(0,-0.55),Vector2(0.4,0.4),Vector2(-0.4,0.4),Vector2(0.4,-0.4),Vector2(-0.4,-0.4)]:
					if _alpha_at(m,x+o.x,z+o.y)>26:return false
	if grass_mask_soft.is_empty() and grass_mask.is_empty():
		var hy=map.height_at(x,z)
		if hy>150.0:return false
	var sx=map.height_at(x+1.2,z)-map.height_at(x-1.2,z)
	var sz=map.height_at(x,z+1.2)-map.height_at(x,z-1.2)
	if sx*sx+sz*sz>2.3:return false
	return true

func _allowed(x:float,z:float)->bool:
	# 1) Bind grass to the actual ground material everywhere (town + countryside):
	#    4 m soft Terrain3D weight (pasture/tussock/soil/bush); rock, snow, shingle, scree never grow grass.
	if not grass_mask_soft.is_empty():
		if _grass_weight_at(x,z)<GRASS_SOFT_CUTOFF:return false
	elif not grass_mask.is_empty():
		if not _grass_mask_ok(x,z):return false
	# 2-7) water, paved, decks, road setback (1.4m lets edge-falloff grass tuck near shoulder), town masks, slope
	return _ground_clear(x,z,1.4)

# Sparse tiny pioneer tufts are allowed slightly further out than main grass (0.55m road clearance),
# but still never on water, pavement, decks or town built surfaces.
func _pioneer_allowed(x:float,z:float)->bool:
	if not grass_mask_soft.is_empty() and _grass_weight_at(x,z)<0.08:return false
	return _ground_clear(x,z,0.55)

# conservative spot test on the fine per-chunk occupancy grid: cells touching a disallowed
# neighbour (road/pavement/lake edge) are re-validated at the exact spot so no blade/card
# can ever cross onto a road or pavement.
func _spot_ok(ag:PackedByteArray,gs:int,x0:float,z0:float,csz:float,x:float,z:float)->bool:
	var gx=clampi(int((x-x0)/csz),0,gs-1);var gz=clampi(int((z-z0)/csz),0,gs-1)
	var gi=gz*gs+gx
	if ag[gi]==0:return false
	var edge:bool=(gx==0 or gz==0 or gx==gs-1 or gz==gs-1)
	if not edge:
		if ag[gi-1]==0 or ag[gi+1]==0 or ag[gi-gs]==0 or ag[gi+gs]==0:edge=true
	if edge:return _allowed(x,z)
	return true

# Extended occupancy grid (with margin outside the chunk) + distance-to-disallowed field.
# One pass serves both exact spot validation and the natural edge falloff profile.
func _build_edge_grid(x0:float,z0:float,gs:int,csz:float)->Dictionary:
	var margin:=int(ceil(3.0/csz))
	var gw:=gs+margin*2
	var ox:=x0-float(margin)*csz
	var oz:=z0-float(margin)*csz
	var occ:=PackedByteArray();occ.resize(gw*gw)
	var dist:=PackedFloat32Array();dist.resize(gw*gw)
	var INF:=1e6
	for gz in gw:
		var wz:float=oz+(float(gz)+0.5)*csz
		for gx in gw:
			var wx:float=ox+(float(gx)+0.5)*csz
			var i:=gz*gw+gx
			if _allowed(wx,wz):
				occ[i]=1;dist[i]=INF
			else:
				occ[i]=0;dist[i]=0.0
	# two-pass chamfer distance to nearest disallowed cell (cells)
	for gz in gw:
		for gx in gw:
			var i:=gz*gw+gx
			var d:=dist[i]
			if d<=0.0:continue
			if gx>0:d=minf(d,dist[i-1]+1.0)
			if gz>0:
				d=minf(d,dist[i-gw]+1.0)
				if gx>0:d=minf(d,dist[i-gw-1]+1.41421356)
				if gx<gw-1:d=minf(d,dist[i-gw+1]+1.41421356)
			dist[i]=d
	for gz in range(gw-1,-1,-1):
		for gx in range(gw-1,-1,-1):
			var i:=gz*gw+gx
			var d:=dist[i]
			if d<=0.0:continue
			if gx<gw-1:d=minf(d,dist[i+1]+1.0)
			if gz<gw-1:
				d=minf(d,dist[i+gw]+1.0)
				if gx<gw-1:d=minf(d,dist[i+gw+1]+1.41421356)
				if gx>0:d=minf(d,dist[i+gw-1]+1.41421356)
			dist[i]=d
	return {"occ":occ,"dist":dist,"gw":gw,"csz":csz,"ox":ox,"oz":oz}

func _spot_ok_grid(grid:Dictionary,x:float,z:float)->bool:
	var gw:int=int(grid.gw);var csz:float=float(grid.csz)
	var gx:int=clampi(int((x-float(grid.ox))/csz),0,gw-1)
	var gz:int=clampi(int((z-float(grid.oz))/csz),0,gw-1)
	var occ:PackedByteArray=grid.occ
	var i:=gz*gw+gx
	if occ[i]==0:return false
	var edge:bool=(gx==0 or gz==0 or gx==gw-1 or gz==gw-1)
	if not edge:
		if occ[i-1]==0 or occ[i+1]==0 or occ[i-gw]==0 or occ[i+gw]==0:edge=true
	if edge:return _allowed(x,z)
	return true

func _pioneer_grid_ok(grid:Dictionary,x:float,z:float)->bool:
	var gw:int=int(grid.gw);var csz:float=float(grid.csz)
	var gx:int=clampi(int((x-float(grid.ox))/csz),0,gw-1)
	var gz:int=clampi(int((z-float(grid.oz))/csz),0,gw-1)
	var occ:PackedByteArray=grid.occ
	if occ[gz*gw+gx]!=0:return false
	var near:=false
	for oz in range(-1,2):
		for ox in range(-1,2):
			if ox==0 and oz==0:continue
			var xx:=clampi(gx+ox,0,gw-1);var zz:=clampi(gz+oz,0,gw-1)
			if occ[zz*gw+xx]!=0:near=true;break
		if near:break
	if !near:return false
	return _pioneer_allowed(x,z)

# Returns Vector3(height_mul, width_mul, density_keep) for a world position.
# Height drops first/hardest, width and density taper more gently; a low-frequency noise perturbs
# the band so edges break up organically instead of forming a uniform "mown" stripe.
func _edge_profile(grid:Dictionary,x:float,z:float)->Vector3:
	var gw:int=int(grid.gw);var csz:float=float(grid.csz)
	var fx:float=(x-float(grid.ox))/csz-0.5
	var fz:float=(z-float(grid.oz))/csz-0.5
	var x0i:=clampi(int(floor(fx)),0,gw-2)
	var z0i:=clampi(int(floor(fz)),0,gw-2)
	var tx:=clampf(fx-float(x0i),0.0,1.0)
	var tz:=clampf(fz-float(z0i),0.0,1.0)
	var dist:PackedFloat32Array=grid.dist
	var i:=z0i*gw+x0i
	var d:=lerpf(lerpf(dist[i],dist[i+1],tx),lerpf(dist[i+gw],dist[i+gw+1],tx),tz)
	var dist_m:=maxf(0.0,(d-0.5)*csz)
	var n1:=sin(x*0.37+z*0.27+sin(z*0.17+1.3)*1.7)
	var n2:=sin(x*0.83-z*0.61+2.1)
	var noise:=clampf(0.5+0.36*n1+0.14*n2,0.0,1.0)
	var hi:=EDGE_WIDTH+EDGE_WIDTH_VAR*noise
	var t_dist:=smoothstep(0.05,hi,dist_m)
	# Terrain-material blend alignment: in mixed soil/rock/grass zones (soft weight 0.30..0.86)
	# grass also shrinks proportionally to how much actual grass material is under it.
	var t:=t_dist
	if not grass_mask_soft.is_empty():
		var mat_t:=smoothstep(GRASS_SOFT_CUTOFF,0.86,_grass_weight_at(x,z))
		t=minf(t_dist,mat_t)
	return Vector3(lerpf(EDGE_MIN_HEIGHT,1.0,t),lerpf(EDGE_MIN_WIDTH,1.0,t),lerpf(EDGE_MIN_DENSITY,1.0,t))

func _edge_hash(x:float,z:float)->float:
	return fposmod(sin(x*12.9898+z*78.233)*43758.5453,1.0)

func _card_edge_keep(ep:Vector3)->float:
	# Cards have a solid root band in their texture: keep fewer of them near the very edge so short
	# cards never read as isolated boxy clumps; near 3D blades still carry the boundary.
	var k:=clampf((ep.x-EDGE_MIN_HEIGHT)/(1.0-EDGE_MIN_HEIGHT),0.0,1.0)
	return ep.z*lerpf(0.30,1.0,k)

func _edge_dry(c:Color,edge_h:float)->Color:
	# Near boundaries blend a faint warm dry-grass / soil tone so short edge grass ties into dirt & shingle.
	var t:=clampf((edge_h-EDGE_MIN_HEIGHT)/(1.0-EDGE_MIN_HEIGHT),0.0,1.0)
	return c.lerp(EDGE_DRY_TINT,(1.0-t)*0.22)

func _tint_for(x:float,z:float,rng:RandomNumberGenerator,edge_h:=1.0)->Color:
	# One unified meadow hue: only gentle swathe warmth & tiny per-tuft brightness variation,
	# so the mass of grass reads as one sunlit field instead of separate coloured tufts.
	var sw=sin(x*0.055+z*0.036+sin(z*0.028+1.1)*1.6)*0.5+0.5
	var c=PALETTE[2].lerp(PALETTE[4],sw*0.55+rng.randf()*0.20)
	var b=rng.randf_range(0.965,1.035)
	var gr=_ground_ratio(x,z)
	c=Color(c.r*b*gr.r,c.g*b*gr.g,c.b*b*gr.b,1.0)
	return _edge_dry(c,edge_h)

func _chunk_dist(cx:int,cz:int,center:Vector2)->float:
	var x0=float(cx)*CHUNK;var z0=float(cz)*CHUNK
	var nx=clampf(center.x,x0,x0+CHUNK);var nz=clampf(center.y,z0,z0+CHUNK)
	return Vector2(nx-center.x,nz-center.y).length()

func _stream(center:Vector2):
	var rng_c:=int(ceil((VIEW_RADIUS+CHUNK)/CHUNK))+1
	var ccx:=int(floor(center.x/CHUNK));var ccz:=int(floor(center.y/CHUNK))
	var wanted:Dictionary={}
	for dz in range(-rng_c,rng_c+1):
		for dx in range(-rng_c,rng_c+1):
			var key=Vector2i(ccx+dx,ccz+dz)
			var d=_chunk_dist(key.x,key.y,center)
			if d<=VIEW_RADIUS+1.0:wanted[key]=d
	for key in chunks.keys():
		if !wanted.has(key):_free_chunk(key)
	pending.clear();pending_set.clear()
	for key in wanted:
		var need_near:bool=float(wanted[key])<=NEAR_RADIUS+1.5
		if chunks.has(key):
			if need_near and not bool(chunks[key].get("near",false)):
				# upgrade far-only chunk to dense tufts. Keep the old cards visible;
				# _build_chunk swaps in the new nodes and frees the old ones in the same frame.
				pending.append(key);pending_set[key]=true
		else:
			pending.append(key);pending_set[key]=true
	pending.sort_custom(func(a,b):
		var an:bool=float(wanted[a])<=NEAR_RADIUS+1.5
		var bn:bool=float(wanted[b])<=NEAR_RADIUS+1.5
		if an!=bn:return an
		return float(wanted[a])<float(wanted[b]))
	# wide sparse outer skirt (large far chunks) reaching 300 m toward the horizon
	var frng:=int(ceil((FAR_VIEW_RADIUS+FAR_CHUNK)/FAR_CHUNK))+1
	var fcx:=int(floor(center.x/FAR_CHUNK));var fcz:=int(floor(center.y/FAR_CHUNK))
	var fwanted:Dictionary={}
	for dz in range(-frng,frng+1):
		for dx in range(-frng,frng+1):
			var fkey=Vector2i(fcx+dx,fcz+dz)
			var fd=_far_chunk_dist(fkey.x,fkey.y,center)
			if fd<=FAR_VIEW_RADIUS+1.0:fwanted[fkey]=fd
	for fkey in far_chunks.keys():
		if !fwanted.has(fkey):_free_far_chunk(fkey)
	far_pending.clear();far_pending_set.clear()
	for fkey in fwanted:
		if !far_chunks.has(fkey):
			far_pending.append(fkey);far_pending_set[fkey]=true
	far_pending.sort_custom(func(a,b):return float(fwanted[a])<float(fwanted[b]))
	# horizon skirt
	var hrng:=int(ceil((HORIZON_VIEW_RADIUS+HORIZON_CHUNK)/HORIZON_CHUNK))+1
	var hcx:=int(floor(center.x/HORIZON_CHUNK));var hcz:=int(floor(center.y/HORIZON_CHUNK))
	var hwanted:Dictionary={}
	for dz in range(-hrng,hrng+1):
		for dx in range(-hrng,hrng+1):
			var hkey=Vector2i(hcx+dx,hcz+dz)
			var hd=_horizon_chunk_dist(hkey.x,hkey.y,center)
			if hd<=HORIZON_VIEW_RADIUS+1.0:hwanted[hkey]=hd
	for hkey in horizon_chunks.keys():
		if !hwanted.has(hkey):_free_horizon_chunk(hkey)
	horizon_pending.clear();horizon_pending_set.clear()
	for hkey in hwanted:
		if !horizon_chunks.has(hkey):
			horizon_pending.append(hkey);horizon_pending_set[hkey]=true
	horizon_pending.sort_custom(func(a,b):return float(hwanted[a])<float(hwanted[b]))

func _free_chunk(key:Vector2i):
	if !chunks.has(key):return
	var entry=chunks[key]
	for n in entry.get("nodes",[]):
		if is_instance_valid(n):n.queue_free()
	chunks.erase(key)

func _free_far_chunk(key:Vector2i):
	if !far_chunks.has(key):return
	for n in far_chunks[key]:
		if is_instance_valid(n):n.queue_free()
	far_chunks.erase(key)

func _free_horizon_chunk(key:Vector2i):
	if !horizon_chunks.has(key):return
	for n in horizon_chunks[key]:
		if is_instance_valid(n):n.queue_free()
	horizon_chunks.erase(key)

func _far_chunk_dist(cx:int,cz:int,center:Vector2)->float:
	var x0=float(cx)*FAR_CHUNK;var z0=float(cz)*FAR_CHUNK
	var nx=clampf(center.x,x0,x0+FAR_CHUNK);var nz=clampf(center.y,z0,z0+FAR_CHUNK)
	return Vector2(nx-center.x,nz-center.y).length()

func _horizon_chunk_dist(cx:int,cz:int,center:Vector2)->float:
	var x0=float(cx)*HORIZON_CHUNK;var z0=float(cz)*HORIZON_CHUNK
	var nx=clampf(center.x,x0,x0+HORIZON_CHUNK);var nz=clampf(center.y,z0,z0+HORIZON_CHUNK)
	return Vector2(nx-center.x,nz-center.y).length()

func _pump(max_cost:float):
	var cost:=0.0
	var main_built:=0
	while cost<max_cost:
		if !pending.is_empty():
			var key:Vector2i=pending.pop_front()
			pending_set.erase(key)
			if chunks.has(key) and bool(chunks[key].get("near",false)):continue
			var near:bool=_chunk_dist(key.x,key.y,last_center)<=NEAR_RADIUS+1.5
			_build_chunk(key,near)
			cost+=NEAR_COST if near else FAR_COST
			main_built+=1
			if main_built%4==0 and !far_pending.is_empty() and cost<max_cost:
				var fkey:Vector2i=far_pending.pop_front()
				far_pending_set.erase(fkey)
				if !far_chunks.has(fkey):
					_build_far_chunk(fkey)
					cost+=SKIRT_COST
			if main_built%8==0 and !horizon_pending.is_empty() and cost<max_cost:
				var hkey0:Vector2i=horizon_pending.pop_front()
				horizon_pending_set.erase(hkey0)
				if !horizon_chunks.has(hkey0):
					_build_horizon_chunk(hkey0)
					cost+=HORIZON_COST
			continue
		if !far_pending.is_empty():
			var fk:Vector2i=far_pending.pop_front()
			far_pending_set.erase(fk)
			if far_chunks.has(fk):continue
			_build_far_chunk(fk)
			cost+=SKIRT_COST
			continue
		if !horizon_pending.is_empty():
			var hk:Vector2i=horizon_pending.pop_front()
			horizon_pending_set.erase(hk)
			if horizon_chunks.has(hk):continue
			_build_horizon_chunk(hk)
			cost+=HORIZON_COST
			continue
		break

var _benders:Array=[]

func _update_benders():
	_benders.clear()
	var host=get_parent().get_parent() if get_parent()!=null else null
	if host!=null:
		if host.get("players")!=null:
			for id in host.players:
				var pl=host.players[id]
				if is_instance_valid(pl) and pl.has_method("eye"):
					var gp:Vector3=pl.global_position
					_benders.append([Vector3(gp.x,gp.y+0.2,gp.z),1.45,0.85])
		if host.get("car")!=null and is_instance_valid(host.car):
			var cp:Vector3=host.car.global_position
			# only push grass when the RV is near grass level (town / fields)
			_benders.append([Vector3(cp.x,cp.y+0.2,cp.z),3.6,1.25])
	for i in 4:
		if i<_benders.size():
			var b:Array=_benders[i]
			var pos:Vector3=b[0]
			mat.set_shader_parameter("bender%d"%i,Vector4(pos.x,pos.y,pos.z,float(b[1])))
			mat.set_shader_parameter("bender_s%d"%i,float(b[2]))
		else:
			mat.set_shader_parameter("bender_s%d"%i,0.0)

func snap_to(pos:Vector3):
	if headless or !ready_ok:return
	_update_benders()
	last_center=Vector2(pos.x,pos.z)
	_stream(last_center)
	var guard:=0
	while (!pending.is_empty() or !far_pending.is_empty() or !horizon_pending.is_empty()) and guard<4000:
		_pump(MAX_BUILD_COST);guard+=1

func _process(dt:float):
	if !ready_ok or headless:return
	_update_benders()
	var cam=get_viewport().get_camera_3d()
	if cam!=null:
		var p=cam.global_position
		var c=Vector2(p.x,p.z)
		if c.distance_to(last_center)>3.0:
			last_center=c
			_stream(c)
	# build every frame with a small cost budget so the outer ring fills in quickly
	_pump(MAX_BUILD_COST)

# Per-chunk seed independent of both grass LODs. Sweeps cross tile boundaries;
# compact plants only occupy the interior of the actual grass mask.
const MeadowArt=preload("res://scripts/VegetationArt.gd")
func _drift_poses(key:Vector2i,grid:Dictionary,cx:float,cz:float)->Dictionary:
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(key)^0x477BA8
	var flowers=[]
	var bushes=[]
	var palette=sin(cx*.041+cz*.084+1.7*sin(cx*.056))
	var species=6 if palette>.26 else (3 if palette>-.49 else (5 if palette>-.93 else 4))
	for i in 46:
		var x=cx+rng.randf_range(-8.,8.)
		var z=cz+rng.randf_range(-8.,8.)
		var band=sin(.153*x+.307*z+1.53*sin(.16*x)+.83*sin(.061*z))
		var field=band*.63+.37*sin(.29*x-.116*z+sin(.071*x))
		if field<.4:continue
		var shape=1.+field
		for j in rng.randi_range(2,5):
			var px=x+rng.randf_range(-1.48,1.48)
			var pz=z+rng.randf_range(-.68,.68)-.39*(px-x)
			if absf(px-cx)>8. or absf(pz-cz)>8.:continue
			if not _spot_ok_grid(grid,px,pz) or _edge_profile(grid,px,pz).x<.78:continue
			if not _allowed(px,pz):continue
			var s=shape*rng.randf_range(.53,.81)
			var rot=Basis(UP,rng.randf()*TAU).scaled(Vector3.ONE*s)
			flowers.append(Transform3D(rot,Vector3(px-cx,map.height_at(px,pz)-.044,pz-cz)))
	# Looser arcs of woody plants. Avoid tall sight blockers next to built lots.
	var cover=sin(cx*.079+.84*sin(cz*.11))+sin(cz*.101+cx*.05)
	if cover>.51 and not map.near_town(cx,cz,155.):
		var a=cx+rng.randf_range(-4.,4.)
		var b=cz+rng.randf_range(-4.,4.)
		for i in rng.randi_range(3,7):
			var x=a+cos(i*2.4)*i*.62
			var z=b+sin(i*2.4)*i*.46
			if not _spot_ok_grid(grid,x,z) or not _allowed(x,z) or map.near_road(x,z,3.2):continue
			var s=rng.randf_range(.88,1.82)*(1.-i*.089)
			var rot=Basis(UP,rng.randf()*TAU).scaled(Vector3.ONE*s)
			bushes.append(Transform3D(rot,Vector3(x-cx,map.height_at(x,z)-.086,z-cz)))
	return {"flowers":flowers,"species":species,"bushes":bushes,"bloom":3 if cover>1.05 else -1}

func _drifts(key:Vector2i,grid:Dictionary,nodes:Array,cx:float,cz:float):
	var patch=_drift_poses(key,grid,cx,cz)
	if not patch.flowers.is_empty():
		_plant_batch("Drift",MeadowArt.wildflowers(patch.species,true),patch.flowers,cx,cz,nodes,47.)
	if not patch.bushes.is_empty():
		_plant_batch("Briar",MeadowArt._get_shrub_mesh(posmod(key.x+key.y,3),patch.bloom),patch.bushes,cx,cz,nodes,103.)

func _plant_batch(label:String,mesh:Mesh,poses:Array,cx:float,cz:float,nodes:Array,limit:float):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=poses.size()
	for i in poses.size():mm.set_instance_transform(i,poses[i])
	var node=MultiMeshInstance3D.new()
	node.name=label
	node.position=Vector3(cx,0,cz)
	node.multimesh=mm
	node.extra_cull_margin=.25
	node.cast_shadow=1 if label=="Briar" else 0
	node.visibility_range_end=limit
	node.visibility_range_end_margin=3.
	add_child(node)
	nodes.append(node)

func _build_chunk(key:Vector2i, near:bool):
	var x0=float(key.x)*CHUNK;var z0=float(key.y)*CHUNK
	var cx=x0+CHUNK*0.5;var cz=z0+CHUNK*0.5
	# pre-sample placement mask + distance-to-edge field once per chunk (avoids thousands of per-tuft lookups)
	var gs:int=16 if near else 12
	var csz:=CHUNK/float(gs)
	var grid:=_build_edge_grid(x0,z0,gs,csz)
	var xf:Array[Transform3D]=[]
	var tint:Array[Color]=[]
	var ymin:=1e9
	var ymax:=-1e9
	if near:
		# dense animated tufts only for chunks near the camera (hidden beyond ~32 m by LOD ranges)
		var rng=RandomNumberGenerator.new()
		rng.seed=hash(key)^0x51f15e
		var count:=int(round(CHUNK*CHUNK*DENSITY*1.42))
		for i in count:
			var x=x0+rng.randf()*CHUNK
			var z=z0+rng.randf()*CHUNK
			if not _spot_ok_grid(grid,x,z):
				# sparse tiny pioneer tufts just outside soft boundaries (never road/pavement/water/built ground)
				if not _pioneer_grid_ok(grid,x,z):continue
				if _edge_hash(x*0.71+1.3,z*0.83+4.7)>PIONEER_CHANCE:continue
				var py=float(map.height_at(x,z))
				var psc=rng.randf_range(0.18,0.30)
				var pwr=rng.randf_range(0.72,0.98)
				var prot=Basis(UP,rng.randf()*TAU)*Basis.from_scale(Vector3(pwr,psc,pwr))
				xf.append(Transform3D(prot,Vector3(x-cx,py-0.025,z-cz)))
				tint.append(_tint_for(x,z,rng,0.22))
				ymin=minf(ymin,py-0.2);ymax=maxf(ymax,py+0.6)
				continue
			# natural clumping: denser, taller tufts in drifts with softer thinner pockets between them
			var clump=sin(x*0.24+z*0.16+sin(z*0.085+0.9)*1.9)*0.5+0.5
			var clump2=sin(x*0.47-z*0.39+1.1)*0.5+0.5
			var cl=clampf(clump*0.62+clump2*0.38,0.0,1.0)
			# more even fill: only 28% of attempts skipped in thin pockets (was 50%) so the meadow reads as one carpet
			if rng.randf()>0.72+0.28*cl:continue
			var ep:=_edge_profile(grid,x,z)
			if ep.z<0.999 and _edge_hash(x*1.13+3.7,z*1.07+8.1)>ep.z:continue
			var y=float(map.height_at(x,z))
			var sw=sin(x*0.16+z*0.11+sin(z*0.07)*1.8)*0.5+0.5
			var sc=rng.randf_range(0.66,0.94)*(0.86+0.22*sw)*(0.90+0.20*cl)
			var wr=rng.randf_range(0.9,1.1)*ep.y
			var rot=Basis(UP,rng.randf()*TAU)*Basis.from_scale(Vector3(wr,sc*ep.x,rng.randf_range(0.9,1.1)*ep.y))
			xf.append(Transform3D(rot,Vector3(x-cx,y-0.025,z-cz)))
			tint.append(_tint_for(x,z,rng,ep.x))
			ymin=minf(ymin,y-0.2);ymax=maxf(ymax,y+1.4)
	# static billboard cards for mid/far LOD (no wind; colours match near blades & terrain)
	# separate RNG so card placement is identical whether a chunk is built near or far
	var card_xf:Array[Transform3D]=[]
	var card_tint:Array[Color]=[]
	var rng_c=RandomNumberGenerator.new()
	rng_c.seed=hash(key)^0x9e3779b
	var ncard:=int(round(CHUNK*CHUNK*CARD_DENSITY))
	for i in ncard:
		var x=x0+rng_c.randf()*CHUNK
		var z=z0+rng_c.randf()*CHUNK
		if not _spot_ok_grid(grid,x,z):continue
		var ep:=_edge_profile(grid,x,z)
		var ck:=_card_edge_keep(ep)
		if ck<0.999 and _edge_hash(x*1.31+7.7,z*1.17+3.1)>ck:continue
		var y=float(map.height_at(x,z))
		var clump=sin(x*0.24+z*0.16+sin(z*0.085+0.9)*1.9)*0.5+0.5
		var sc=rng_c.randf_range(0.94,1.24)*(0.90+0.20*clump)
		var gr=_ground_ratio(x,z)
		var b=rng_c.randf_range(0.975,1.025)
		card_xf.append(Transform3D(Basis.from_scale(Vector3(sc*1.46*ep.x*ep.x,sc*0.72*ep.x,sc*ep.x*ep.x)),Vector3(x-cx,y-0.02,z-cz)))
		card_tint.append(_edge_dry(Color(gr.r*b,gr.g*b,gr.b*b,1.0),ep.x))
		ymin=minf(ymin,y-0.2);ymax=maxf(ymax,y+1.2)
	if xf.is_empty() and card_xf.is_empty():
		var prev_empty=chunks.get(key,null)
		chunks[key]={"nodes":[],"near":near}
		if prev_empty!=null:
			for n in prev_empty.get("nodes",[]):
				if is_instance_valid(n):n.queue_free()
		return
	var ab:=AABB(Vector3(-CHUNK*0.75,ymin-2.0,-CHUNK*0.75),Vector3(CHUNK*1.5,(ymax-ymin)+4.0,CHUNK*1.5))
	var nodes:Array=[]
	if !xf.is_empty():
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes[0]
		mm.instance_count=xf.size()
		for i in xf.size():
			mm.set_instance_transform(i,xf[i])
			mm.set_instance_color(i,tint[i])
		mm.custom_aabb=ab
		var node:=MultiMeshInstance3D.new()
		node.name="Grass_%d_%d"%[key.x,key.y]
		node.position=Vector3(cx,0.0,cz)
		node.multimesh=mm
		node.cast_shadow=0
		node.layers=1
		node.visibility_range_begin=0.0
		node.visibility_range_end=34.0
		node.visibility_range_begin_margin=2.0
		node.visibility_range_end_margin=3.0
		add_child(node)
		nodes.append(node)
	if !card_xf.is_empty():
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes[1]
		mm.instance_count=card_xf.size()
		for i in card_xf.size():
			mm.set_instance_transform(i,card_xf[i])
			mm.set_instance_color(i,card_tint[i])
		mm.custom_aabb=ab
		var node:=MultiMeshInstance3D.new()
		node.name="GrassCard_%d_%d"%[key.x,key.y]
		node.position=Vector3(cx,0.0,cz)
		node.multimesh=mm
		node.cast_shadow=0
		node.layers=1
		add_child(node)
		nodes.append(node)
	# swap: add new nodes first, then release previous chunk nodes (no missing-frame square flash)
	var prev=chunks.get(key,null)
	_drifts(key,grid,nodes,cx,cz)
	chunks[key]={"nodes":nodes,"near":near}
	if prev!=null:
		for n in prev.get("nodes",[]):
			if is_instance_valid(n):n.queue_free()


func _build_far_chunk(key:Vector2i):
	var x0=float(key.x)*FAR_CHUNK;var z0=float(key.y)*FAR_CHUNK
	var cx=x0+FAR_CHUNK*0.5;var cz=z0+FAR_CHUNK*0.5
	var gs:=20
	var csz:=FAR_CHUNK/float(gs)
	var grid:=_build_edge_grid(x0,z0,gs,csz)
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(key)^0x77aa11
	var card_xf:Array[Transform3D]=[]
	var card_tint:Array[Color]=[]
	var ncard:=int(round(FAR_CHUNK*FAR_CHUNK*FAR_CARD_DENSITY))
	var ymin:=1e9;var ymax:=-1e9
	for i in ncard:
		var x=x0+rng.randf()*FAR_CHUNK
		var z=z0+rng.randf()*FAR_CHUNK
		if not _spot_ok_grid(grid,x,z):continue
		var ep:=_edge_profile(grid,x,z)
		var ck:=_card_edge_keep(ep)
		if ck<0.999 and _edge_hash(x*1.21+5.3,z*1.33+1.9)>ck:continue
		var y=float(map.height_at(x,z))
		var clump=sin(x*0.24+z*0.16+sin(z*0.085+0.9)*1.9)*0.5+0.5
		var sc=rng.randf_range(0.78,1.04)*(0.90+0.20*clump)
		var gr=_ground_ratio(x,z)
		var b=rng.randf_range(0.975,1.025)
		card_xf.append(Transform3D(Basis.from_scale(Vector3(sc*1.38*ep.x*ep.x,sc*0.80*ep.x,sc*ep.x*ep.x)),Vector3(x-cx,y-0.02,z-cz)))
		card_tint.append(_edge_dry(Color(gr.r*b,gr.g*b,gr.b*b,1.0),ep.x))
		ymin=minf(ymin,y-0.2);ymax=maxf(ymax,y+1.4)
	if card_xf.is_empty():
		far_chunks[key]=[]
		return
	var ab:=AABB(Vector3(-FAR_CHUNK*0.75,ymin-2.0,-FAR_CHUNK*0.75),Vector3(FAR_CHUNK*1.5,(ymax-ymin)+4.0,FAR_CHUNK*1.5))
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=meshes[1]
	mm.instance_count=card_xf.size()
	for i in card_xf.size():
		mm.set_instance_transform(i,card_xf[i])
		mm.set_instance_color(i,card_tint[i])
	mm.custom_aabb=ab
	var node:=MultiMeshInstance3D.new()
	node.name="GrassFar_%d_%d"%[key.x,key.y]
	node.position=Vector3(cx,0.0,cz)
	node.multimesh=mm
	node.material_override=far_mat
	node.cast_shadow=0
	node.layers=1
	add_child(node)
	far_chunks[key]=[node]


func _build_horizon_chunk(key:Vector2i):
	var x0=float(key.x)*HORIZON_CHUNK;var z0=float(key.y)*HORIZON_CHUNK
	var cx=x0+HORIZON_CHUNK*0.5;var cz=z0+HORIZON_CHUNK*0.5
	var gs:=30
	var csz:=HORIZON_CHUNK/float(gs)
	var grid:=_build_edge_grid(x0,z0,gs,csz)
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(key)^0x5b1f03
	var card_xf:Array[Transform3D]=[]
	var card_tint:Array[Color]=[]
	var ncard:=int(round(HORIZON_CHUNK*HORIZON_CHUNK*HORIZON_CARD_DENSITY))
	var ymin:=1e9;var ymax:=-1e9
	for i in ncard:
		var x=x0+rng.randf()*HORIZON_CHUNK
		var z=z0+rng.randf()*HORIZON_CHUNK
		if not _spot_ok_grid(grid,x,z):continue
		var ep:=_edge_profile(grid,x,z)
		var ck:=_card_edge_keep(ep)
		if ck<0.999 and _edge_hash(x*1.41+2.9,z*1.27+6.1)>ck:continue
		var y=float(map.height_at(x,z))
		var clump=sin(x*0.24+z*0.16+sin(z*0.085+0.9)*1.9)*0.5+0.5
		var sc=rng.randf_range(1.04,1.34)*(0.92+0.16*clump)
		var gr=_ground_ratio(x,z)
		var b=rng.randf_range(0.97,1.03)
		card_xf.append(Transform3D(Basis.from_scale(Vector3(sc*1.38*ep.x*ep.x,sc*0.62*ep.x,sc*ep.x*ep.x)),Vector3(x-cx,y-0.02,z-cz)))
		card_tint.append(_edge_dry(Color(gr.r*b,gr.g*b,gr.b*b,1.0),ep.x))
		ymin=minf(ymin,y-0.2);ymax=maxf(ymax,y+2.0)
	if card_xf.is_empty():
		horizon_chunks[key]=[]
		return
	var ab:=AABB(Vector3(-HORIZON_CHUNK*0.75,ymin-2.0,-HORIZON_CHUNK*0.75),Vector3(HORIZON_CHUNK*1.5,(ymax-ymin)+4.0,HORIZON_CHUNK*1.5))
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=meshes[1]
	mm.instance_count=card_xf.size()
	for i in card_xf.size():
		mm.set_instance_transform(i,card_xf[i])
		mm.set_instance_color(i,card_tint[i])
	mm.custom_aabb=ab
	var node:=MultiMeshInstance3D.new()
	node.name="GrassHorizon_%d_%d"%[key.x,key.y]
	node.position=Vector3(cx,0.0,cz)
	node.multimesh=mm
	node.material_override=horizon_mat
	node.cast_shadow=0
	node.layers=1
	add_child(node)
	horizon_chunks[key]=[node]
