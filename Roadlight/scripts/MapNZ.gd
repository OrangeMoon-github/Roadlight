extends Node3D
## Open-world New Zealand South Island map v2 (16 x 10 km block).
## Terrain heightfield, lakes, graded road network, three detailed towns,
## POIs, camps, ruins and exploration layer baked from docs/design v2.
const G=preload("res://scripts/Geo.gd")
const T=preload("res://scripts/Trees.gd")
const PolyTrees=preload("res://scripts/PolyTrees.gd")
const PaintedGround=preload("res://scripts/PaintedGround.gd")
const TownBuilder=preload("res://scripts/TownBuilder.gd")
const DATA="res://data/map/"
const CHUNK_COLS=16
const CHUNK_ROWS=10
const CHUNK_HIGH_CELLS=48   # 1 km chunk -> 20.8 m triangles
const CHUNK_LOW_CELLS=16    # far LOD -> 62.5 m triangles
const LOD_DISTANCE=1900.0
const COLL_COLS=8
const COLL_ROWS=5
const COLL_CELLS=32         # 2 km collision chunk -> 62.5 m cells
const T3D_SPACING=4.0
const T3D_REGION_SIZE=1024
const T3D_ORIGIN=Vector3(-8192.0,0.0,-4096.0)
const T3D_COLS=4096
const T3D_ROWS=3072
const T3D_LAYER_FILES=[
	["pasture","res://assets/textures/ground/painted_grass_albedo.png","res://assets/textures/ground/painted_grass_normal.png"],
	["tussock","res://assets/terrain/layers/tussock_alb.png","res://assets/terrain/layers/tussock_nrm.png"],
	["rock","res://assets/terrain/layers/rock_alb.png","res://assets/terrain/layers/rock_nrm.png"],
	["snow","res://assets/terrain/layers/snow_alb.png","res://assets/terrain/layers/snow_nrm.png"],
	["shingle","res://assets/terrain/layers/shingle_alb.png","res://assets/terrain/layers/shingle_nrm.png"],
	["soil","res://assets/terrain/layers/soil_alb.png","res://assets/terrain/layers/soil_nrm.png"],
	["bush","res://assets/terrain/layers/bush_alb.png","res://assets/terrain/layers/bush_nrm.png"],
	["scree","res://assets/terrain/layers/scree_alb.png","res://assets/terrain/layers/scree_nrm.png"],
]
const T3D_LAYER_TINTS=[
	Color(1.44,1.40,1.24),Color(1.34,1.32,1.18),Color(1.0,1.0,1.0),Color(1.0,1.0,1.0),
	Color(0.80,0.75,0.62),Color(0.86,0.84,0.72),Color(0.86,0.96,0.66),Color(0.98,0.96,0.88)]
const T3D_LAYER_UV=[0.24,0.20,0.019,0.024,0.24,0.18,0.20,0.022]
const ROAD_HALF={"highway":5.8,"sealed":4.6,"gravel":3.6,"4wd":2.8,"trail":1.5}
const TOWN_STREET_HALF=4.5
const ROAD_MODE={"highway":0,"sealed":1,"gravel":2,"4wd":3,"trail":4}

var meta={}
var height_data=PackedFloat32Array()
var gw=1600
var gh=1000
var width_m=16000.0
var height_m=10000.0
var min_x=-7950.0
var max_x=8050.0
var min_z=-2912.5
var max_z=7087.5
var water_img:Image
var water_levels={"sea":-318.0,"waka":-18.0,"glacier":27.0,"mist":92.0,"tarn":294.0}
var tarn_center=Vector2.ZERO
var tarn_radius=140.0
var albedo_tex:Texture2D
var normal_tex:Texture2D
var biomes_tex:Texture2D
var shore_tex:Texture2D
var height_tex:ImageTexture
var town_texs=[]
var terrain_chunks=[]
var terrain_lod_timer=0.0
var tarn_plane_radius=420.0
var t3d:Terrain3D
var t3d_assets:Terrain3DAssets
var towns=[]
var roads=[]
var road_junctions=[]
var pois=[]
var road_points=[]
var road_buckets={}
var lakeside_paved_data:PackedByteArray=PackedByteArray()
var lakeside_paved_x0:float=0.0
var lakeside_paved_z0:float=0.0
var lakeside_paved_cell:float=0.5
var lakeside_paved_w:int=0
var lakeside_paved_h:int=0
var road_half_cache=[]
var ripples
const WAKA_WATER={"channel":1,"shallow":Color("4c9b8b"),"deep":Color("134a57"),"sand":Color("9e9988"),"depth":1.16,"tide":0.20,"tide_speed":0.36,"tide_phase":0.4,"shore_softness":0.045,"wave":1.04,"refl":0.95}
var water_mats:Array[ShaderMaterial]=[]
# Fountain water shares sky and wind, but has no terrain shore, tide,
# world contact plane or lake-height planar reflection camera.
var water_lighting:Array[ShaderMaterial]=[]
var water_surface_nodes:Array=[]
var water_disc_mesh:ArrayMesh
var water_refl_vp:SubViewport
var water_refl_cam:Camera3D
var water_refl_tex_bound=false
var water_refl_frame=0
var water_refl_cam_xf:=Transform3D.IDENTITY
var water_refl_cam_proj:=Projection.IDENTITY
var water_refl_ready=false
var water_refl_idle_tick:=0
var water_refl_hidden_by_pitch=false
var _glass_cam_xf:=Transform3D.IDENTITY
var _glass_cam_fov:=0.0
var _glass_cam_valid=false
var terrain_mat:ShaderMaterial
var road_mats={}
var cloud_tex:Texture2D
var cloud_vol:Texture3D
var cloud_detail_vol:Texture3D
var day_hour:float=9.0
var day_cycle_enabled:bool=true
var day_length:float=720.0   # real seconds for a full 24h day/night cycle (12 min)
var night_lights:Array=[]
var bounce_lights:Array=[]
var spill_lights:Array=[]
var shadow_candidates:Array=[]
var _shadow_cam:=Vector3(1e9,0.0,1e9)
var _shadow_lamp:=-1.0
var _shadow_dirty:=true
var local_shadow_max:int=4
var last_lamp_fac:=0.0
var night_strength_cache:=0.0
var pool_mat:ShaderMaterial
var pool_node:MultiMeshInstance3D
var halo_mat:ShaderMaterial
var halo_node:MultiMeshInstance3D
var volumetric_scale:float=1.0
var borgo_mask=PackedByteArray()
var room_material:ShaderMaterial
var quay_finish:ShaderMaterial
var quay_panes:ShaderMaterial
var orrery:Node3D
var lamp_glass_mat:ShaderMaterial
var lamp_wick_mat:ShaderMaterial
var ground_fog_mats:Array=[]
var ground_fog_nodes:Array=[]
var ground_fog_amount:float=0.0
var ground_fog_strength:float=1.0
var fluid_fog_mat:ShaderMaterial
var fluid_fog_overlay:MeshInstance3D
var fluid_fog_amount:float=0.0
var fluid_moon_dir:Vector3=Vector3(-0.22,0.36,-0.68)
const FLUID_SIM_W:=96
const FLUID_SIM_H:=160
var fluid_sim_origin:=Vector2(-64.0,-156.0)
var fluid_sim_size:=Vector2(132.0,236.0)
var fluid_sim_max_height:=4.2
var fluid_sim_state_vps:Array=[]
var fluid_sim_detail_vps:Array=[]
var fluid_sim_state_mats:Array=[]
var fluid_sim_detail_mats:Array=[]
var fluid_sim_read_idx:=0
var fluid_sim_state_imgtex:ImageTexture
var fluid_sim_detail_imgtex:ImageTexture
var fluid_sim_time:=0.0
var fluid_sim_accum:=0.0
var fluid_sim_initialized:=false
var fluid_sim_last_frame:=-1
var fluid_last_dt:=0.0
var fluid_player_last:=Vector3.ZERO
var fluid_car_last:=Vector3.ZERO
var fluid_player_last_valid:=false
var fluid_car_last_valid:=false
var fluid_fog_bursts:Array=[]
var godray_layer:CanvasLayer
var godray_rect:ColorRect
var godray_mat:ShaderMaterial
var godray_base_strength:float=0.0
var cloud_gap_strength:float=0.0
var cloud_shadow_params:=Vector4(0.000052,0.40,2250.0,0.72)
var cloud_sun_dir:=Vector3(0.45,0.62,0.35)
var terrain_cloud_shadow:MeshInstance3D
var terrain_cloud_shadow_mat:ShaderMaterial
var _tcs_center:=Vector2(1e9,1e9)
const TCS_CELL:=24.0
const TCS_HALF:=14
var _cloud_registered={}
const CLOUD_SHADOW_SHADERS=["res://shaders/deciduous_leaf.gdshader","res://shaders/fir_needle.gdshader","res://shaders/deciduous_tree_lod.gdshader","res://shaders/planter_foliage.gdshader","res://shaders/quay.gdshader","res://shaders/finish.gdshader"]
var sun_toward_dir=Vector3(.6,.7,-.5)
var moon_toward_dir=Vector3(-.22,.36,-.68)
var moon_godray_strength:float=0.0
var sky=ShaderMaterial.new()
var env=Environment.new()
var sun=DirectionalLight3D.new()
# Aerodynamic/aerial perspective: distance + height based atmospheric haze blended toward the sky horizon.
var aerial_perspective_enabled:=true
var aerial_perspective_strength:=1.0
var weather_time=0.
var cloud_mats=[]
var journey_active=false
var vehicle_z=0.
var meadow
var _built=false
var _batch={}
var _meshes={}
var waka_shore
const BN_SIZE:=256
var blue_noise:=PackedByteArray()
var forest_layout_stats={}
var _tree_sets=[]
var _tree_bark
var _tree_leaf
var grass_field=null
var mountain_fog_mat:ShaderMaterial
var mountain_fog_volume:FogVolume
var mountain_fog_local:Array=[]
var mountain_cloud_mat:ShaderMaterial
var mountain_cloud_overlay:MeshInstance3D
var fog_mask_tex:Texture2D
var color_filter_name="posterize"
var color_lut_cache={}
var tone_layer:CanvasLayer
var tone_rect:ColorRect
var tone_mat:ShaderMaterial
const CLOUD_SCALE := .000052
const CLOUD_COVER := .42
const CLOUD_BASE := 1300.
const CLOUD_THICK := 1900.
const CLOUD_WIND := Vector2(11.,-7.)
const CLOUD_SHADOW := .72
const CLOUD_SHAPE_NOISE := "cloud_shape_128.bin"
const CLOUD_DETAIL_NOISE := "cloud_detail_64.bin"
# Weather presets: values adapted from Godot-RealisticEnvironments CloudPreset
# (MIT, itzMeerkat), tuned for our hand-painted world.
# scale: 2D weather map sample scale; shape_scale/detail_scale: metres per noise tile.
const CLOUD_PRESETS := {
	"fair":{"scale":.000052,"cover":.38,"base":1300.,"thick":1700.,"density":1.05,"erosion":.44,"type":.55,"evolution":.004,"shadow":.72,"mood":0.0,"shape_scale":5600.,"detail_scale":900.,"cov_var":.30,"type_var":.16,"wind":Vector2(11.,-7.)},
	"clear":{"scale":.000048,"cover":.26,"base":1400.,"thick":1400.,"density":.85,"erosion":.40,"type":.45,"evolution":.003,"shadow":.45,"mood":0.0,"shape_scale":8500.,"detail_scale":1500.,"cov_var":.36,"type_var":.12,"wind":Vector2(11.,-7.)},
	"cloudy":{"scale":.00005,"cover":.60,"base":1150.,"thick":2300.,"density":1.25,"erosion":.33,"type":.62,"evolution":.005,"shadow":.64,"mood":0.08,"shape_scale":8500.,"detail_scale":1400.,"cov_var":.24,"type_var":.18,"wind":Vector2(13.,-8.)},
	"overcast":{"scale":.00005,"cover":.62,"base":1100.,"thick":1900.,"density":1.25,"erosion":.30,"type":.38,"evolution":.003,"shadow":.55,"mood":0.20,"shape_scale":7500.,"detail_scale":1100.,"cov_var":.24,"type_var":.12,"wind":Vector2(9.,-5.)},
	"storm":{"scale":.00005,"cover":.58,"base":950.,"thick":1900.,"density":1.20,"erosion":.38,"type":.72,"evolution":.006,"shadow":.82,"mood":0.42,"shape_scale":6000.,"detail_scale":900.,"cov_var":.28,"type_var":.14,"wind":Vector2(18.,-10.)},
	"golden":{"scale":.00005,"cover":.45,"base":1250.,"thick":2100.,"density":1.05,"erosion":.35,"type":.60,"evolution":.004,"shadow":.70,"mood":.05,"shape_scale":8000.,"detail_scale":1400.,"cov_var":.30,"type_var":.16,"wind":Vector2(11.,-7.)},
}
var cloud_state:Dictionary={}
var cloud_target:Dictionary={}
var cloud_from:Dictionary={}
var cloud_blend_t:float=0.0
var cloud_blend_dur:float=1.0
var cloud_preset_name:String="fair"

func _ready():
	meadow=self
	GameState.map_node=self
	if cloud_state.is_empty():
		cloud_state=CLOUD_PRESETS["fair"].duplicate(true)
		cloud_target=cloud_state.duplicate(true)
		cloud_from=cloud_state.duplicate(true)
		cloud_blend_t=cloud_blend_dur
	_load_data()
	_build_environment()
	_build_terrain()
	_build_water()
	_build_roads()
	TownBuilder.build(self)
	_collect_lamp_materials()
	_build_pois()
	waka_shore=preload("res://scripts/WakaShore.gd").new()
	add_child(waka_shore)
	waka_shore.setup(self)
	_build_vegetation()
	# streaming hand-painted 3D field grass around the active camera
	grass_field=preload("res://scripts/GrassField.gd").new()
	grass_field.name="GrassField"
	add_child(grass_field)
	grass_field.setup(self)
	_collect_night_lights()
	_build_bounce_lights()
	_register_cloud_shadow_materials()
	_built=true

func _load_data():
	var raw=FileAccess.get_file_as_string(DATA+"nz_south_world.json")
	meta=JSON.parse_string(raw)
	gw=int(meta.grid.w);gh=int(meta.grid.h);width_m=float(meta.grid.width_m);height_m=float(meta.grid.height_m)
	min_x=float(meta.world.min_x);max_x=float(meta.world.max_x);min_z=float(meta.world.min_z);max_z=float(meta.world.max_z)
	var f=FileAccess.open(DATA+meta.height_file,FileAccess.READ)
	var bytes=f.get_buffer(f.get_length())
	height_data=bytes.to_float32_array()
	borgo_mask=FileAccess.get_file_as_bytes("res://assets/borgo/paved.bin")
	var changes=JSON.parse_string(FileAccess.get_file_as_string("res://assets/lido/grade.json"))
	changes.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://assets/borgo/grade.json")))
	for edit in changes:height_data[int(edit[0])]=float(edit[1])
	bytes=height_data.to_byte_array()
	# float heightfield texture for water depth / shore blending in shaders
	var himg=Image.create_from_data(gw,gh,false,Image.FORMAT_RF,bytes)
	height_tex=ImageTexture.create_from_image(himg)
	towns=meta.towns.duplicate()
	towns.sort_custom(func(a,b):return int(a.station)<int(b.station))
	roads=meta.roads.duplicate()
	road_junctions=meta.get("road_junctions",[]).duplicate()
	pois=meta.pois.duplicate()
	var wm=Image.new()
	wm.load_png_from_buffer(FileAccess.get_file_as_bytes(DATA+meta.water_mask_file))
	wm.convert(Image.FORMAT_RGBA8)
	water_img=wm
	albedo_tex=load(DATA+meta.albedo_file)
	normal_tex=load(DATA+meta.get("normal_file","nz_south_normal.png"))
	biomes_tex=load(DATA+meta.get("biomes_file","nz_south_biomes.png"))
	shore_tex=load(DATA+meta.get("shore_file","nz_south_shore.png"))
	town_texs.clear()
	for t in towns:
		var gf=str(t.get("ground_file",""))
		if gf!="" and t.id!="lakeside": # Quay now has physical streets and paths.
			town_texs.append(load(DATA+gf))
		else:
			town_texs.append(null)
	# physical pavement / road mask baked from the new Lakeside Quay ground meshes
	var lp_meta_path=DATA+"lakeside_paved.json"
	if FileAccess.file_exists(lp_meta_path):
		var lp_meta=JSON.parse_string(FileAccess.get_file_as_string(lp_meta_path))
		if lp_meta!=null:
			lakeside_paved_x0=float(lp_meta.get("x0",-80.0));lakeside_paved_z0=float(lp_meta.get("z0",-140.0))
			lakeside_paved_cell=float(lp_meta.get("cell",0.5))
			lakeside_paved_w=int(lp_meta.get("w",0));lakeside_paved_h=int(lp_meta.get("h",0))
			if lakeside_paved_w>0 and lakeside_paved_h>0:
				var lpb=FileAccess.get_file_as_bytes(DATA+"lakeside_paved.bin")
				if lpb.size()>=lakeside_paved_w*lakeside_paved_h:lakeside_paved_data=lpb
	var w=meta.water
	water_levels["sea"]=float(w.sea_level)
	for l in w.lakes:
		water_levels[l.id]=float(l.level)
	tarn_center=Vector2(float(w.tarn.x),float(w.tarn.z))
	water_levels["tarn"]=float(w.tarn.level)
	tarn_radius=float(w.tarn.radius)
	tarn_plane_radius=float(w.tarn.get("plane_radius",tarn_radius*3.0))
	# road buckets for vegetation avoidance
	for r in roads:
		var half=float(ROAD_HALF.get(r.kind,3.0))
		for p in r.pts:
			var v=Vector3(float(p[0]),float(p[1]),float(p[2]))
			road_points.append([v,half])
	for i in road_points.size():
		var v=road_points[i][0]
		var cell=Vector2i(floori(v.x/70.0),floori(v.z/70.0))
		if !road_buckets.has(cell):road_buckets[cell]=[]
		road_buckets[cell].append(i)

func height_at(x:float,z:float)->float:
	var fx=clampf((x-min_x)/width_m,0.,1.)*float(gw-1)
	var fz=clampf((z-min_z)/height_m,0.,1.)*float(gh-1)
	var ix=int(floor(fx));var iz=int(floor(fz))
	ix=clampi(ix,0,gw-2);iz=clampi(iz,0,gh-2)
	var tx=fx-float(ix);var tz=fz-float(iz)
	var i=iz*gw+ix
	var h00=height_data[i];var h10=height_data[i+1];var h01=height_data[i+gw];var h11=height_data[i+gw+1]
	return lerpf(lerpf(h00,h10,tx),lerpf(h01,h11,tx),tz)

func mesh_height_at(x:float,z:float)->float:
	# exact height of the visual terrain chunk triangles at world x,z (matches mesh_height_at
	# of the 1 km chunk grid; used to drape road ribbons without clipping/z-fighting)
	var cw=width_m/float(CHUNK_COLS);var ch=height_m/float(CHUNK_ROWS)
	var lx=clampf(x-min_x,0.0,width_m-0.001);var lz=clampf(z-min_z,0.0,height_m-0.001)
	var cx=floori(lx/cw);var cz=floori(lz/ch)
	var x0=min_x+float(cx)*cw;var z0=min_z+float(cz)*ch
	var cell=cw/float(CHUNK_HIGH_CELLS)
	var fx=clampf((x-x0)/cell,0.0,float(CHUNK_HIGH_CELLS)-0.0001)
	var fz=clampf((z-z0)/cell,0.0,float(CHUNK_HIGH_CELLS)-0.0001)
	var ix=floori(fx);var iz=floori(fz);var tx=fx-float(ix);var tz=fz-float(iz)
	var gx0=x0+float(ix)*cell;var gz0=z0+float(iz)*cell
	var ha=height_at(gx0,gz0);var hb=height_at(gx0+cell,gz0);var hc=height_at(gx0,gz0+cell);var hd=height_at(gx0+cell,gz0+cell)
	if tx+tz<=1.0:
		return ha+tx*(hb-ha)+tz*(hc-ha)
	return hd+(1.0-tx)*(hc-hd)+(1.0-tz)*(hb-hd)

func water_at(x:float,z:float)->String:
	var ix=clampi(int(round((x-min_x)/width_m*float(gw-1))),0,gw-1)
	var iz=clampi(int(round((z-min_z)/height_m*float(gh-1))),0,gh-1)
	var c=water_img.get_pixel(ix,iz)
	if c.r>.5:return "sea"
	if c.g>.5:return "waka"
	if c.b>.5:return "glacier"
	if c.a>.5:return "mist"
	if Vector2(x,z).distance_to(tarn_center)<tarn_radius:return "tarn"
	return ""

func is_deep_water(pos:Vector3)->bool:
	var w=water_at(pos.x,pos.z)
	if w=="":return false
	return height_at(pos.x,pos.z) < float(water_levels[w])-.35

func is_water_any(x:float,z:float)->bool:
	return water_at(x,z)!=""

func town_world_pos(station:int)->Vector3:
	for t in towns:
		if int(t.station)==station:return Vector3(float(t.x),float(t.y),float(t.z))
	return Vector3.ZERO

func town_by_id(id:String)->Dictionary:
	for t in towns:
		if t.id==id:return t
	return {}

func near_town(x:float,z:float,pad:float=170.0)->bool:
	for t in towns:
		if Vector2(x-float(t.x),z-float(t.z)).length()<pad:return true
	return false

func is_lido_paved(x:float,z:float)->bool:
	if x>=-512. and x<0. and z>=-272. and z<160. and !borgo_mask.is_empty():
		if borgo_mask[(floori(z)+272)*512+floori(x)+512]!=0:return true
	if x< -150. and x> -446. and z> -85. and z< -21.:
		# Riva approach, pier and mooring finger. Reserve clearance for shore vegetation.
		if absf(x+400.)<4.1 and z>=-62. and z< -32.:return true
		if x>=-445. and x< -396. and absf(z+36.)<4.:return true
		if absf(x+436.68)<2.5 and z>=-34. and z< -22.:return true
	return false

func is_paved_ground(x:float,z:float)->bool:
	if is_lido_paved(x,z):return true
	# Cover the angled jetty, padded for the grass field's coarse placement grid.
	if waka_shore and absf(x-waka_shore.mouth.x)<46.:
		var offset=Vector2(x,z)-waka_shore.mouth
		var along=-offset.dot(waka_shore.inland)
		if along>=-22.5 and along<=42. and absf(offset.cross(waka_shore.inland))<3.45:return true
	# Grass is bound to the actual ground surface: paved / built ground from the new Quay
	# town meshes (asphalt, service lanes, kerbs/pavement blocks, courtyards, floors) is masked out.
	if not lakeside_paved_data.is_empty():
		var gx=int(floor((x-lakeside_paved_x0)/lakeside_paved_cell))
		var gz=int(floor((z-lakeside_paved_z0)/lakeside_paved_cell))
		if gx>=0 and gz>=0 and gx<lakeside_paved_w and gz<lakeside_paved_h:
			if lakeside_paved_data[gz*lakeside_paved_w+gx]!=0:return true
	# physical Lakeside main-street ribbon (extends beyond the Quay asphalt to both gateways)
	if absf(x)<=5.3 and z>=-168.8 and z<=88.8:return true
	return false

func near_road(x:float,z:float,extra:float=0.0)->bool:
	var cx=floori(x/70.0);var cz=floori(z/70.0)
	for dx in [-1,0,1]:
		for dz in [-1,0,1]:
			var cell=Vector2i(cx+dx,cz+dz)
			if !road_buckets.has(cell):continue
			for idx in road_buckets[cell]:
				var rec=road_points[idx]
				if Vector2(x-rec[0].x,z-rec[0].z).length()<float(rec[1])+extra:return true
	return false

# ---------------- environment ----------------
func cloud_texture()->Texture2D:
	var noise=FastNoiseLite.new();noise.seed=9137;noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH;noise.frequency=.021;noise.fractal_octaves=5
	var img=noise.get_seamless_image(256,256);img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _load_cloud_volume(file_name:String,size:int)->Texture3D:
	# Baked Perlin-Worley shape / Worley detail 3D noise from the MIT noise bake
	# (cloud_noise_bake.glsl, itzMeerkat/Godot-RealisticEnvironments).
	var bytes=FileAccess.get_file_as_bytes(DATA+file_name)
	if bytes.size()<size*size*size:
		push_warning("Cloud noise missing: "+file_name)
		var noise=FastNoiseLite.new();noise.seed=9137;noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH;noise.frequency=.105;noise.fractal_octaves=2
		return _fallback_cloud_volume(size)
	var imgs=[]
	var slice=size*size
	for z in size:
		var img=Image.create_from_data(size,size,false,Image.FORMAT_L8,bytes.slice(z*slice,(z+1)*slice))
		imgs.append(img)
	var tex=ImageTexture3D.new();tex.create(Image.FORMAT_L8,size,size,size,false,imgs)
	return tex

func _fallback_cloud_volume(size:int)->Texture3D:
	var imgs=[]
	for z in size:
		var img=Image.create(size,size,false,Image.FORMAT_L8);img.fill(Color(0.5,0.5,0.5));imgs.append(img)
	var tex=ImageTexture3D.new();tex.create(Image.FORMAT_L8,size,size,size,false,imgs)
	return tex

func cloud_volume()->Texture3D:
	return _load_cloud_volume(CLOUD_SHAPE_NOISE,128)

func cloud_receiver(mat:ShaderMaterial):
	mat.set_shader_parameter("cloud_noise",cloud_tex)
	mat.set_shader_parameter("cloud_wind",cloud_state.wind)
	mat.set_shader_parameter("cloud_sun",cloud_sun_dir)
	mat.set_shader_parameter("cloud_shadow",Vector4(cloud_state.scale,cloud_state.cover,cloud_state.base+cloud_state.thick*.5,cloud_state.shadow))
	cloud_mats.append(mat)

func _apply_cloud_state_to_sky():
	sky.set_shader_parameter("cloud_layer",Vector4(cloud_state.scale,cloud_state.cover,cloud_state.base,cloud_state.thick))
	sky.set_shader_parameter("cloud_style",Vector4(cloud_state.density,cloud_state.erosion,cloud_state.type,cloud_state.evolution))
	sky.set_shader_parameter("cloud_scales",Vector4(1.0/maxf(float(cloud_state.shape_scale),100.0),1.0/maxf(float(cloud_state.detail_scale),100.0),cloud_state.cov_var,cloud_state.type_var))
	sky.set_shader_parameter("cloud_wind",cloud_state.wind)
	sky.set_shader_parameter("cloud_detail_ready",1.0)

func set_time_of_day(hour:float)->void:
	day_hour=fposmod(hour,24.0)
	_light(day_hour,0.0)

func set_day_cycle_enabled(enabled:bool)->void:
	day_cycle_enabled=enabled

func set_day_length(seconds:float)->void:
	day_length=maxf(seconds,30.0)

func get_day_phase()->String:
	var h=day_hour
	if h>=5.0 and h<7.5:return "清晨"
	if h>=7.5 and h<17.5:return "白昼"
	if h>=17.5 and h<20.0:return "黄昏"
	return "夜晚"

func get_clock_text()->String:
	var hh=int(floor(day_hour))%24
	var mm=int(floor(fposmod(day_hour,1.0)*60.0))
	return "%02d:%02d  %s"%[hh,mm,get_day_phase()]

func _collect_night_lights()->void:
	night_lights.clear()
	shadow_candidates.clear()
	for n in find_children("*","OmniLight3D",true,false):
		if n is OmniLight3D:
			# store original attenuation and height above local terrain (for floor classification
			# on hilly new districts: comparing world y against 4.6 broke Lido/Riva/Borgo lights)
			var gp0=n.global_position
			var rel_h=gp0.y-float(height_at(gp0.x,gp0.z))
			night_lights.append([n,float(n.light_energy),float(n.light_volumetric_fog_energy),float(n.omni_range),n.get_meta("indoor",false),float(n.omni_attenuation),rel_h])
	# Key local-light shadow budget: only small street / prop lamps near the camera cast shadows at night.
	for rec in night_lights:
		var l:OmniLight3D=rec[0]
		if !is_instance_valid(l):continue
		if rec[4] or float(rec[1])>0.95 or float(rec[3])>8.0:continue
		l.omni_shadow_mode=0   # dual paraboloid: cheaper than cube for selective street-lamp shadows
		l.shadow_enabled=false
		l.shadow_bias=0.055
		l.shadow_normal_bias=1.4
		l.shadow_blur=1.35
		l.shadow_opacity=0.86
		shadow_candidates.append(l)

func _build_bounce_lights()->void:
	# Stylised fake GI for night scenes:
	#  - one soft warm spill OmniLight per building/shopfront group + one SpotLight pool aimed down
	#    from the ground-floor windows (directional window spill instead of a blanket fill);
	#  - a small warm bounce OmniLight for individual street lamps;
	#  - one additive MultiMesh of soft ground light pools.
	# All are shadowless, off during the day, fade in with lamp_fac, and kept deliberately restrained
	# so local key-light shadows and facade gradients can read.
	bounce_lights.clear()
	spill_lights.clear()
	if pool_node!=null and is_instance_valid(pool_node):
		pool_node.queue_free()
		pool_node=null
	pool_mat=null
	var src:Array=[]
	for rec in night_lights:
		if is_instance_valid(rec[0]):src.append(rec)
	if src.is_empty():return
	var groups={}
	for rec in src:
		var l:OmniLight3D=rec[0]
		var par=l.get_parent()
		var key=par.get_instance_id() if par!=null else 0
		if !groups.has(key):groups[key]=[]
		groups[key].append(rec)
	var pool_xf:Array=[]
	var pool_col:Array=[]
	var halo_xf:Array=[]
	var halo_col:Array=[]
	var added:=0
	for key in groups:
		var arr:Array=groups[key]
		var mn:=Vector2(1e9,1e9);var mx:=Vector2(-1e9,-1e9)
		var acc:=Vector3.ZERO;var col:=Color("ffcf90");var valid:=0
		for rec in arr:
			var l:OmniLight3D=rec[0]
			if !is_instance_valid(l):continue
			var gp:=l.global_position
			mn.x=minf(mn.x,gp.x);mn.y=minf(mn.y,gp.z);mx.x=maxf(mx.x,gp.x);mx.y=maxf(mx.y,gp.z)
			acc+=gp;col=l.light_color;valid+=1
		if valid<=0:continue
		var avg:=acc/float(valid)
		var spread:=maxf(mx.x-mn.x,mx.y-mn.y)
		if valid>=2 and spread<22.0 and added<120:
			# ---- building / shopfront group ----
			var gy:=float(height_at(avg.x,avg.z))
			# lower-ground-floor lights (windows / doors) = strongest warm spill anchors
			var low_acc:=Vector3.ZERO;var low_col:=col;var low_n:=0
			for rec in arr:
				var l:OmniLight3D=rec[0]
				if !is_instance_valid(l):continue
				var gp:=l.global_position
				if gp.y<=avg.y+0.15:
					low_acc+=gp;low_col=l.light_color;low_n+=1
			var low_pos:Vector3=low_acc/float(low_n) if low_n>0 else avg
			var c:=col.lerp(Color("ffd09a"),0.42)
			# restrained soft warm facade fill (kept low so upper floors stay cool)
			# Window/door spill light sits right at the lit ground-floor window band so its warm
			# glow washes the nearby wall, awning, doorframe and pavement around each shopfront.
			var bl:=OmniLight3D.new()
			bl.name="BounceSpill%d"%added
			bl.position=Vector3(low_pos.x,maxf(low_pos.y-0.45,gy+1.15),low_pos.z)
			bl.light_color=c
			bl.omni_range=clampf(10.5+spread*0.28,10.5,15.0)
			bl.omni_attenuation=1.28
			bl.light_specular=0.0
			bl.shadow_enabled=false
			bl.light_volumetric_fog_energy=0.08
			bl.distance_fade_enabled=true
			bl.distance_fade_begin=44.0
			bl.distance_fade_length=18.0
			bl.light_energy=0.0
			bl.visible=false
			add_child(bl)
			bounce_lights.append([bl,0.15+0.022*clampf(float(valid),2.0,6.0)])
			# directional warm window spill: downward spot from the ground-floor window band
			if spill_lights.size()<56:
				var sp:=SpotLight3D.new()
				sp.name="WindowSpill%d"%spill_lights.size()
				sp.position=Vector3(low_pos.x,maxf(low_pos.y,gy+2.5),low_pos.z)
				sp.rotation=Vector3(-PI/2,0.0,0.0)
				sp.light_color=low_col.lerp(Color("ffd7a3"),0.36)
				sp.spot_range=clampf(11.0+minf(spread,8.0)*0.36,11.0,14.5)
				sp.spot_angle=73.0
				sp.spot_attenuation=1.05
				sp.spot_angle_attenuation=0.68
				sp.light_specular=0.25
				sp.light_volumetric_fog_energy=0.28
				sp.shadow_enabled=false
				sp.shadow_bias=0.045
				sp.shadow_normal_bias=1.2
				sp.shadow_blur=1.35
				sp.shadow_opacity=0.85
				sp.distance_fade_enabled=true
				sp.distance_fade_begin=42.0
				sp.distance_fade_length=18.0
				sp.light_energy=0.0
				sp.visible=false
				add_child(sp)
				spill_lights.append([sp,1.25+0.11*clampf(float(valid),2.0,6.0)])
			var psz:=14.0+minf(spread,8.0)*0.35
			pool_xf.append(Transform3D(Basis.from_scale(Vector3(psz,1.0,psz)),Vector3(low_pos.x,gy+0.11,low_pos.z)))
			pool_col.append(Color(c.r,c.g,c.b,0.46))
			added+=1
		else:
			# ---- individual street lamps / single-lamp props ----
			for rec in arr:
				if added>=280:break
				var l:OmniLight3D=rec[0]
				if !is_instance_valid(l):continue
				var raw_e:=float(rec[1])
				var gp:=l.global_position
				var gy:=float(height_at(gp.x,gp.z))
				if raw_e>0.95:
					# Wide rows / single high-energy shop lights (skipped by the compact building
					# group pass): treat each distinct local cluster like a shopfront so it still
					# gets a warm facade fill, a window-spill spot and a ground pool.
					var too_close:=false
					for sr in spill_lights:
						if is_instance_valid(sr[0]) and Vector2(gp.x-sr[0].global_position.x,gp.z-sr[0].global_position.z).length()<7.0:
							too_close=true;break
					if too_close or spill_lights.size()>=56:continue
					var c2:=l.light_color.lerp(Color("ffd09a"),0.42)
					var bl2:=OmniLight3D.new()
					bl2.name="BounceSpillW%d"%added
					bl2.position=Vector3(gp.x,maxf(gp.y-0.45,gy+1.15),gp.z)
					bl2.light_color=c2
					bl2.omni_range=11.5
					bl2.omni_attenuation=1.28
					bl2.light_specular=0.0
					bl2.shadow_enabled=false
					bl2.light_volumetric_fog_energy=0.08
					bl2.distance_fade_enabled=true
					bl2.distance_fade_begin=44.0
					bl2.distance_fade_length=18.0
					bl2.light_energy=0.0
					bl2.visible=false
					add_child(bl2)
					bounce_lights.append([bl2,0.16])
					var sp2:=SpotLight3D.new()
					sp2.name="WindowSpillW%d"%spill_lights.size()
					sp2.position=Vector3(gp.x,maxf(gp.y,gy+2.5),gp.z)
					sp2.rotation=Vector3(-PI/2,0.0,0.0)
					sp2.light_color=l.light_color.lerp(Color("ffd7a3"),0.36)
					sp2.spot_range=12.0
					sp2.spot_angle=73.0
					sp2.spot_attenuation=1.05
					sp2.spot_angle_attenuation=0.68
					sp2.light_specular=0.25
					sp2.light_volumetric_fog_energy=0.28
					sp2.shadow_enabled=false
					sp2.shadow_bias=0.045
					sp2.shadow_normal_bias=1.2
					sp2.shadow_blur=1.35
					sp2.shadow_opacity=0.85
					sp2.distance_fade_enabled=true
					sp2.distance_fade_begin=42.0
					sp2.distance_fade_length=18.0
					sp2.light_energy=0.0
					sp2.visible=false
					add_child(sp2)
					spill_lights.append([sp2,1.35])
					pool_xf.append(Transform3D(Basis.from_scale(Vector3(14.0,1.0,14.0)),Vector3(gp.x,gy+0.11,gp.z)))
					pool_col.append(Color(c2.r,c2.g,c2.b,0.46))
					added+=1
					continue
				var pos:=Vector3(gp.x,maxf(gy+1.7,gp.y-1.5),gp.z)
				var c:=l.light_color.lerp(Color("ffd29a"),0.30)
				var bl:=OmniLight3D.new()
				bl.name="BounceLamp%d"%added
				bl.position=pos
				bl.light_color=c
				bl.omni_range=11.5
				bl.omni_attenuation=1.15
				bl.light_specular=0.0
				bl.shadow_enabled=false
				bl.light_volumetric_fog_energy=0.04
				bl.distance_fade_enabled=true
				bl.distance_fade_begin=46.0
				bl.distance_fade_length=18.0
				bl.light_energy=0.0
				bl.visible=false
				add_child(bl)
				bounce_lights.append([bl,0.075])
				pool_xf.append(Transform3D(Basis.from_scale(Vector3(9.5,1.0,9.5)),Vector3(gp.x,gy+0.11,gp.z)))
				pool_col.append(Color(c.r,c.g,c.b,0.42))
				# warm halo around the lantern itself (bigger than the lamp head)
				if halo_xf.size()<200:
					var hs:=3.1 if raw_e>=0.6 else 2.1
					halo_xf.append(Transform3D(Basis.from_scale(Vector3(hs,hs,1.0)),gp))
					halo_col.append(Color(1.0,0.64,0.30,0.40))
				added+=1
	# ---- residential / district house window light spill (all towns & Lido/Riva/Borgo) ----
	# Each shell building glows with warm windows at night; cluster them on a 24m grid (outside
	# the shopfront group centres handled above) into shadowless warm spill lights + ground pools
	# so window glow reaches nearby walls, gardens, streets and the night mist instead of only
	# floating as an emissive pane.
	var qnode=get_node_or_null("SouthernQuay")
	var existing_centers:Array=[]
	for rec in spill_lights:
		if is_instance_valid(rec[0]):existing_centers.append(rec[0].global_position)
	if qnode!=null:
		var cells={}
		for child in qnode.get_children():
			if !(child is Node3D):continue
			if child.get_child_count()<5:continue
			var has_shell:=false
			for cc in child.get_children():
				var cnm:=str(cc.name)
				if cnm=="shell" or cnm=="shell_far":has_shell=true;break
			if !has_shell:continue
			var gp:Vector3=child.global_position
			var near_existing:=false
			for ep in existing_centers:
				if Vector2(gp.x-ep.x,gp.z-ep.z).length()<13.0:near_existing=true;break
			if near_existing:continue
			var ckey:=Vector2i(int(floor(gp.x/24.0)),int(floor(gp.z/24.0)))
			if !cells.has(ckey):cells[ckey]=[]
			cells[ckey].append(child)
		var cell_list=[]
		for ckey in cells:cell_list.append([cells[ckey].size(),ckey,cells[ckey]])
		cell_list.sort_custom(func(a,b):return int(a[0])>int(b[0]))
		var res_added:=0
		for rec in cell_list:
			if res_added>=140:break
			var arr:Array=rec[2]
			var vacc:=Vector3.ZERO;var vcount:=0
			for c in arr:
				if is_instance_valid(c):vacc+=c.global_position;vcount+=1
			if vcount<=0:continue
			var p:Vector3=vacc/float(vcount)
			var gy:=float(height_at(p.x,p.z))
			var pos:=Vector3(p.x,maxf(p.y+1.45,gy+1.35),p.z)
			var lc:=float(vcount)
			var rl:=OmniLight3D.new()
			rl.name="HouseSpill%d"%res_added
			rl.position=pos
			rl.light_color=Color("ffd09a")
			rl.omni_range=clampf(12.0+lc*0.9,12.0,16.5)
			rl.omni_attenuation=1.22
			rl.light_specular=0.0
			rl.shadow_enabled=false
			rl.light_volumetric_fog_energy=0.22
			rl.distance_fade_enabled=true
			rl.distance_fade_begin=46.0
			rl.distance_fade_length=18.0
			rl.light_energy=0.0
			rl.visible=false
			add_child(rl)
			bounce_lights.append([rl,0.24+0.055*clampf(lc,1.0,4.0)])
			var hsz:=clampf(12.5+lc*1.0,12.5,16.5)
			pool_xf.append(Transform3D(Basis.from_scale(Vector3(hsz,1.0,hsz)),Vector3(p.x,gy+0.11,p.z)))
			pool_col.append(Color(1.0,0.76,0.46,0.44))
			res_added+=1
	if pool_xf.is_empty():return
	var pm:=PlaneMesh.new()
	pm.size=Vector2(1.0,1.0)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=pm
	mm.instance_count=pool_xf.size()
	for i in pool_xf.size():
		mm.set_instance_transform(i,pool_xf[i])
		mm.set_instance_color(i,pool_col[i])
	mm.visible_instance_count=pool_xf.size()
	pool_mat=ShaderMaterial.new()
	pool_mat.shader=preload("res://shaders/night_light_pool.gdshader")
	pool_node=MultiMeshInstance3D.new()
	pool_node.name="NightLightPools"
	pool_node.multimesh=mm
	pool_node.material_override=pool_mat
	pool_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool_node.layers=1<<19
	pool_node.visible=false
	add_child(pool_node)
	# one additive billboard MultiMesh for warm lantern halos
	if halo_node!=null and is_instance_valid(halo_node):
		halo_node.queue_free()
		halo_node=null
	halo_mat=null
	if !halo_xf.is_empty():
		var qm:=QuadMesh.new()
		qm.size=Vector2(1.0,1.0)
		var hm:=MultiMesh.new()
		hm.transform_format=MultiMesh.TRANSFORM_3D
		hm.use_colors=true
		hm.mesh=qm
		hm.instance_count=halo_xf.size()
		for i in halo_xf.size():
			hm.set_instance_transform(i,halo_xf[i])
			hm.set_instance_color(i,halo_col[i])
		hm.visible_instance_count=halo_xf.size()
		halo_mat=ShaderMaterial.new()
		halo_mat.shader=preload("res://shaders/night_lamp_halo.gdshader")
		halo_node=MultiMeshInstance3D.new()
		halo_node.name="NightLampHalos"
		halo_node.multimesh=hm
		halo_node.material_override=halo_mat
		halo_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo_node.layers=1<<19
		halo_node.visible=false
		add_child(halo_node)

func _update_local_shadows(force:=false)->void:
	# Selective night shadows: nearest few street lamps + nearest two shop-window spill spots.
	var vp=get_viewport()
	if vp==null:return
	var cam:Camera3D=vp.get_camera_3d()
	if cam==null:return
	var cp:Vector3=cam.global_position
	if !force and !_shadow_dirty and cp.distance_squared_to(_shadow_cam)<36.0 and absf(last_lamp_fac-_shadow_lamp)<0.055:
		return
	_shadow_cam=cp
	_shadow_lamp=last_lamp_fac
	_shadow_dirty=false
	var night_on:=last_lamp_fac>0.18
	var arr=[]
	for l in shadow_candidates:
		if is_instance_valid(l):
			arr.append([Vector2(l.global_position.x-cp.x,l.global_position.z-cp.z).length_squared(),l])
	arr.sort_custom(func(a,b):return float(a[0])<float(b[0]))
	var picked={}
	if night_on:
		var n:=0
		for rec in arr:
			if float(rec[0])>38.0*38.0 or n>=local_shadow_max:break
			var l:OmniLight3D=rec[1]
			picked[l.get_instance_id()]=true
			n+=1
	for rec in arr:
		var l:OmniLight3D=rec[1]
		var want:=picked.has(l.get_instance_id())
		if l.shadow_enabled!=want:l.shadow_enabled=want
	var sarr=[]
	for rec in spill_lights:
		var sl:SpotLight3D=rec[0]
		if is_instance_valid(sl):
			sarr.append([Vector2(sl.global_position.x-cp.x,sl.global_position.z-cp.z).length_squared(),sl])
	sarr.sort_custom(func(a,b):return float(a[0])<float(b[0]))
	var spicked={}
	if night_on:
		for i in mini(2,sarr.size()):
			if float(sarr[i][0])>30.0*30.0:break
			var sl:SpotLight3D=sarr[i][1]
			spicked[sl.get_instance_id()]=true
	for rec in sarr:
		var sl:SpotLight3D=rec[1]
		var want:=spicked.has(sl.get_instance_id())
		if sl.shadow_enabled!=want:sl.shadow_enabled=want

func _collect_lamp_materials()->void:
	var q=get_node_or_null("SouthernQuay")
	if q!=null:
		room_material=q.get_meta("rooms",null)
		quay_finish=q.get_meta("quay_finish",null)
		quay_panes=q.get_meta("quay_panes",null)
		orrery=q.get_meta("orrery",null)
		for mat in q.get_meta("fountain_water",[]):
			mat.set_shader_parameter("shallow_color",WAKA_WATER.shallow)
			mat.set_shader_parameter("deep_color",WAKA_WATER.deep)
			mat.set_shader_parameter("sand_color",WAKA_WATER.sand)
			if not water_lighting.has(mat):water_lighting.append(mat)
		lamp_glass_mat=q.get_meta("lamp_glass_mat",null)
		lamp_wick_mat=q.get_meta("lamp_wick_mat",null)

func _build_ground_fog()->void:
	ground_fog_mats.clear()
	ground_fog_nodes.clear()
	var defs=[]
	# ---- existing street corridors (kept for dense street-level mist) ----
	defs.append({"n":"LakesideMain","c":Vector2(0.0,-38.0),"h":Vector2(8.5,97.0),"y":0.04,"d":0.12})
	for cz in [-66.0,-22.0,22.0]:
		defs.append({"n":"LakesideCross","c":Vector2(0.0,cz),"h":Vector2(38.0,8.5),"y":0.04,"d":0.12})
	for cx in [-33.0,33.0]:
		defs.append({"n":"LakesideSide","c":Vector2(cx,-22.0),"h":Vector2(5.5,50.0),"y":0.04,"d":0.12})
	for t in towns:
		var id=str(t.get("id",""))
		var tx=float(t.x);var tz=float(t.z);var ty=float(t.y)
		var amx=float(t.get("main_x",t.x));var amz=float(t.get("main_z",t.z))
		if id=="tussock":
			defs.append({"n":"TussockMain","c":Vector2(amx,amz+25.0),"h":Vector2(8.0,122.0),"y":ty+0.05,"d":0.12})
			defs.append({"n":"TussockCross","c":Vector2(amx-2.5,amz+3.0),"h":Vector2(60.0,7.0),"y":ty+0.04,"d":0.12})
		elif id=="southfield":
			defs.append({"n":"SouthfieldMain","c":Vector2(amx,amz-5.0),"h":Vector2(8.0,120.0),"y":ty+0.05,"d":0.12})
			defs.append({"n":"SouthfieldCross","c":Vector2(amx-2.5,amz-5.0),"h":Vector2(60.0,7.0),"y":ty+0.04,"d":0.12})
	# ---- town & district blankets: cover every street, alley, plaza and waterfront ----
	# Western district cluster (Lido hillside, Riva harbour, Borgo old town + southern quarter):
	# one broad thin blanket + local denser pools. The fog shader samples the terrain heightfield,
	# so volumes cover the full elevation range without floating or clipping.
	defs.append({"n":"WestDistrictBlanket","c":Vector2(-205.0,-70.0),"h":Vector2(285.0,190.0),"y":0.0,"d":0.078})
	defs.append({"n":"LidoTerrace","c":Vector2(-190.0,-68.0),"h":Vector2(195.0,75.0),"y":0.0,"d":0.085})
	defs.append({"n":"RivaPort","c":Vector2(-403.0,-68.0),"h":Vector2(75.0,75.0),"y":-5.5,"d":0.095})
	defs.append({"n":"BorgoOldTown","c":Vector2(-245.0,-35.0),"h":Vector2(185.0,130.0),"y":0.0,"d":0.090})
	defs.append({"n":"BorgoSouth","c":Vector2(-410.0,-165.0),"h":Vector2(70.0,85.0),"y":-5.5,"d":0.090})
	defs.append({"n":"LakesideEast","c":Vector2(0.0,-35.0),"h":Vector2(75.0,110.0),"y":0.0,"d":0.080})
	for t in towns:
		var id=str(t.get("id",""))
		var bmx=float(t.get("main_x",t.x));var bmz=float(t.get("main_z",t.z))
		if id=="tussock":
			defs.append({"n":"TussockTown","c":Vector2(bmx,bmz+10.0),"h":Vector2(110.0,135.0),"y":float(t.y),"d":0.12})
		elif id=="southfield":
			defs.append({"n":"SouthfieldTown","c":Vector2(bmx,bmz-5.0),"h":Vector2(105.0,125.0),"y":float(t.y),"d":0.12})
	var map_rect_v=Vector4(min_x,min_z,1.0/maxf(width_m,1.0),1.0/maxf(height_m,1.0))
	var idx=0
	for def in defs:
		var c:Vector2=def.c;var hsz:Vector2=def.h
		# sample the terrain heightfield over the box to size the FogVolume so near-ground mist
		# remains inside the volume at every elevation (hillside terraces / valleys)
		var mn_y:=1e9;var mx_y:=-1e9
		for iz in 7:
			var fz=-1.0+2.0*float(iz)/6.0
			for ix in 7:
				var fx=-1.0+2.0*float(ix)/6.0
				var hh:=float(height_at(c.x+fx*hsz.x,c.y+fz*hsz.y))
				mn_y=minf(mn_y,hh);mx_y=maxf(mx_y,hh)
		if !is_finite(mn_y) or !is_finite(mx_y):mn_y=float(def.y);mx_y=float(def.y)
		var span:=clampf(mx_y-mn_y,0.0,60.0)
		var box_h:=span+26.0
		var bottom:=mn_y-3.0
		var cy:=bottom+box_h*0.5
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/ground_fog.gdshader")
		mat.set_shader_parameter("noise_tex",cloud_tex)
		mat.set_shader_parameter("height_tex",height_tex)
		mat.set_shader_parameter("map_rect",map_rect_v)
		mat.set_shader_parameter("center",c)
		mat.set_shader_parameter("half_size",hsz)
		mat.set_shader_parameter("ground_y",float(def.y))
		mat.set_shader_parameter("density",float(def.d))
		mat.set_shader_parameter("height_falloff",2.6)
		mat.set_shader_parameter("fog_tint",Color("9fb4dc"))
		mat.set_shader_parameter("amount",0.0)
		mat.set_shader_parameter("drift",0.0)
		mat.set_shader_parameter("wind",cloud_state.wind)
		var fv:=FogVolume.new()
		fv.name="StreetGroundFog_%s_%d"%[str(def.n),idx]
		fv.shape=3  # box
		fv.size=Vector3(hsz.x*2.0,box_h,hsz.y*2.0)
		fv.position=Vector3(c.x,cy,c.y)
		fv.material=mat
		fv.visible=false
		add_child(fv)
		ground_fog_mats.append(mat)
		ground_fog_nodes.append(fv)
		idx+=1

func _make_fluid_sim_viewport(vp_name:String, sh:Shader)->Array:
	var vp=SubViewport.new()
	vp.name=vp_name
	vp.size=Vector2i(FLUID_SIM_W,FLUID_SIM_H)
	vp.disable_3d=true
	vp.transparent_bg=false
	vp.use_hdr_2d=true
	vp.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(vp)
	var rect=ColorRect.new()
	rect.color=Color(1.0,1.0,1.0,1.0)
	rect.position=Vector2.ZERO
	rect.size=Vector2(float(FLUID_SIM_W),float(FLUID_SIM_H))
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat=ShaderMaterial.new()
	mat.shader=sh
	rect.material=mat
	vp.add_child(rect)
	return [vp,mat]

func _build_fluid_fog_overlay()->void:
	fluid_sim_state_vps.clear();fluid_sim_detail_vps.clear()
	fluid_sim_state_mats.clear();fluid_sim_detail_mats.clear()
	fluid_fog_bursts.clear()
	var map_rect_v=Vector4(min_x,min_z,1.0/maxf(width_m,1.0),1.0/maxf(height_m,1.0))
	var sim_shader:Shader=preload("res://shaders/fluid_fog_sim.gdshader")
	var det_shader:Shader=preload("res://shaders/fluid_fog_detail.gdshader")
	var sv=_make_fluid_sim_viewport("FluidStateVP",sim_shader)
	var dv=_make_fluid_sim_viewport("FluidDetailVP",det_shader)
	fluid_sim_state_vps.append(sv[0]);fluid_sim_state_mats.append(sv[1])
	fluid_sim_detail_vps.append(dv[0]);fluid_sim_detail_mats.append(dv[1])
	for i in 1:
		var sm:ShaderMaterial=fluid_sim_state_mats[i]
		sm.set_shader_parameter("cloud_noise",cloud_tex)
		sm.set_shader_parameter("height_tex",height_tex)
		sm.set_shader_parameter("map_rect",map_rect_v)
		sm.set_shader_parameter("sim_origin",fluid_sim_origin)
		sm.set_shader_parameter("sim_size",fluid_sim_size)
		sm.set_shader_parameter("grid_w",float(FLUID_SIM_W))
		sm.set_shader_parameter("grid_h",float(FLUID_SIM_H))
		sm.set_shader_parameter("reset_flag",1.0)
		sm.set_shader_parameter("dt",0.0)
		sm.set_shader_parameter("sim_time",0.0)
		sm.set_shader_parameter("wind_vel",Vector2(0.28,0.12))
		sm.set_shader_parameter("relax_tau",24.0)
		sm.set_shader_parameter("edge_diffusion",2.4)
		sm.set_shader_parameter("vel_smooth",4.0)
		sm.set_shader_parameter("gravity_gain",3.0)
		sm.set_shader_parameter("divergence_gain",1.7)
		sm.set_shader_parameter("impulse_count",0)
		var dm:ShaderMaterial=fluid_sim_detail_mats[i]
		dm.set_shader_parameter("sim_size",fluid_sim_size)
		dm.set_shader_parameter("grid_w",float(FLUID_SIM_W))
		dm.set_shader_parameter("grid_h",float(FLUID_SIM_H))
		dm.set_shader_parameter("reset_flag",1.0)
		dm.set_shader_parameter("dt",0.0)
		dm.set_shader_parameter("detail_reset_tau",14.0)
	fluid_sim_read_idx=0
	fluid_sim_state_imgtex=null
	fluid_sim_detail_imgtex=null
	fluid_sim_time=0.0
	fluid_sim_initialized=false
	fluid_sim_last_frame=-1
	fluid_player_last_valid=false
	fluid_car_last_valid=false
	fluid_fog_mat=ShaderMaterial.new()
	fluid_fog_mat.shader=preload("res://shaders/fluid_fog_raymarch.gdshader")
	fluid_fog_mat.render_priority=110
	fluid_fog_mat.set_shader_parameter("sim_origin",fluid_sim_origin)
	fluid_fog_mat.set_shader_parameter("sim_size",fluid_sim_size)
	fluid_fog_mat.set_shader_parameter("max_height",fluid_sim_max_height)
	fluid_fog_mat.set_shader_parameter("cloud_noise",cloud_tex)
	fluid_fog_mat.set_shader_parameter("height_tex",height_tex)
	fluid_fog_mat.set_shader_parameter("map_rect",map_rect_v)
	fluid_fog_mat.set_shader_parameter("fog_y_min",-1.0)
	fluid_fog_mat.set_shader_parameter("fog_y_max",11.0)
	fluid_fog_mat.set_shader_parameter("max_distance",72.0)
	fluid_fog_mat.set_shader_parameter("density_per_m",0.56)
	fluid_fog_mat.set_shader_parameter("soft_top_fraction",0.5)
	fluid_fog_mat.set_shader_parameter("min_soft_top",0.30)
	fluid_fog_mat.set_shader_parameter("near_fade_start",0.5)
	fluid_fog_mat.set_shader_parameter("near_fade_end",2.4)
	fluid_fog_mat.set_shader_parameter("fog_amount",0.0)
	fluid_fog_mat.set_shader_parameter("fog_tint",Vector3(0.29,0.41,0.67))
	fluid_fog_mat.set_shader_parameter("moon_tint",Vector3(0.56,0.72,1.02))
	fluid_fog_mat.set_shader_parameter("ambient_power",0.16)
	fluid_fog_mat.set_shader_parameter("moon_power",0.42)
	fluid_fog_mat.set_shader_parameter("lamp_power",1.70)
	fluid_fog_mat.set_shader_parameter("fluid_lamp_count",0)
	var qm=QuadMesh.new()
	qm.size=Vector2(1.0,1.0)
	fluid_fog_overlay=MeshInstance3D.new()
	fluid_fog_overlay.name="FluidFogOverlay"
	fluid_fog_overlay.mesh=qm
	fluid_fog_overlay.material_override=fluid_fog_mat
	fluid_fog_overlay.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fluid_fog_overlay.extra_cull_margin=100.0
	fluid_fog_overlay.layers=4
	fluid_fog_overlay.visible=false
	add_child(fluid_fog_overlay)
	fluid_fog_mat.set_shader_parameter("sim_state_tex",fluid_sim_state_vps[0].get_texture())
	fluid_fog_mat.set_shader_parameter("sim_detail_tex",fluid_sim_detail_vps[0].get_texture())

func add_fluid_fog_burst(pos:Vector3,radius:float=5.0,strength:float=8.5,thin:float=5.2,life:float=0.85)->void:
	# One-shot radial push (spin-kick / splash / explosion style) that opens a hole in the fog
	# and pushes the displaced mist outward into a temporary ridge.
	fluid_fog_bursts.append({"p":Vector2(pos.x,pos.z),"r":radius,"strength":strength,"thin":thin,"life":life,"age":0.0})

func _in_fluid_sim_xz(x:float,z:float,pad:float=2.0)->bool:
	return x>=fluid_sim_origin.x-pad and x<=fluid_sim_origin.x+fluid_sim_size.x+pad and z>=fluid_sim_origin.y-pad and z<=fluid_sim_origin.y+fluid_sim_size.y+pad

func _collect_fluid_impulses(dt:float)->Array:
	var out=[]
	var main=get_parent()
	if main!=null:
		var players_v=main.get("players")
		if players_v is Dictionary and players_v.size()>0:
			var pid=1
			if multiplayer!=null and multiplayer.has_multiplayer_peer():pid=multiplayer.get_unique_id()
			var pl=players_v.get(pid)
			if pl==null:pl=players_v.values()[0]
			if pl is Node3D:
				var inside=false
				var iv=pl.get("inside")
				if iv!=null:inside=bool(iv)
				if !inside:
					var pp:Vector3=(pl as Node3D).global_position
					if fluid_player_last_valid:
						var pv=(pp-fluid_player_last)/maxf(dt,0.001);pv.y=0.0
						var sp=pv.length()
						if sp>0.2 and _in_fluid_sim_xz(pp.x,pp.z):
							out.append([Vector4(pp.x,pp.z,3.4,clampf(sp*1.6,2.2,5.5)),Vector4(pv.x*0.55,0.0,clampf(sp*1.3,1.6,4.2),0.0)])
					fluid_player_last=pp;fluid_player_last_valid=true
				else:
					fluid_player_last_valid=false
		var car_v=main.get("car")
		if car_v is Node3D:
			var cp:Vector3=(car_v as Node3D).global_position
			if fluid_car_last_valid:
				var cvel=(cp-fluid_car_last)/maxf(dt,0.001);cvel.y=0.0
				var csp=cvel.length()
				if csp>0.5 and _in_fluid_sim_xz(cp.x,cp.z,3.0):
					out.append([Vector4(cp.x,cp.z,4.8,clampf(csp*0.90,1.7,5.8)),Vector4(cvel.x*0.35,cvel.z*0.35,clampf(csp*0.75,1.1,4.3),0.0)])
			fluid_car_last=cp;fluid_car_last_valid=true
	var keep=[]
	for b in fluid_fog_bursts:
		var age=float(b.age)+dt
		var life=maxf(float(b.life),0.01)
		if age<life:
			var k=1.0-age/life
			var bp:Vector2=b.p
			out.append([Vector4(bp.x,bp.y,float(b.r),float(b.strength)*(0.35+0.65*k)),Vector4(0.0,0.0,float(b.thin)*k,0.0)])
			b.age=age
			keep.append(b)
	fluid_fog_bursts=keep
	return out

func _update_fluid_fog()->void:
	if fluid_fog_overlay==null or fluid_fog_mat==null:return
	var cam=get_viewport().get_camera_3d()
	if cam==null:
		fluid_fog_overlay.visible=false
		return
	var cam_pos=cam.global_position
	var sim_center=fluid_sim_origin+fluid_sim_size*0.5
	var near_lakeside=Vector2(cam_pos.x-sim_center.x,cam_pos.z-sim_center.y).length()<245.0
	var show=fluid_fog_amount>0.002 and near_lakeside
	fluid_fog_overlay.visible=show
	if !show:return
	var d=0.22
	var size=get_viewport().get_visible_rect().size
	var aspect=size.aspect() if size.y>0.0 else 16.0/9.0
	var h=2.0*d*tan(deg_to_rad(cam.fov)*0.5)
	var w=h*aspect
	fluid_fog_overlay.global_transform=cam.global_transform * Transform3D(Basis.from_scale(Vector3(w,h,1.0)),Vector3(0.0,0.0,-d))
	# ---- advance 2D shallow-water fog simulation once per rendered frame ----
	var frame=Engine.get_process_frames()
	if fluid_sim_last_frame!=frame:
		fluid_sim_last_frame=frame
		if !fluid_sim_initialized:
			fluid_sim_initialized=true
			var sm0:ShaderMaterial=fluid_sim_state_mats[0]
			sm0.set_shader_parameter("reset_flag",1.0)
			sm0.set_shader_parameter("dt",0.0)
			sm0.set_shader_parameter("sim_time",0.0)
			sm0.set_shader_parameter("impulse_count",0)
			var dm0:ShaderMaterial=fluid_sim_detail_mats[0]
			dm0.set_shader_parameter("reset_flag",1.0)
			dm0.set_shader_parameter("dt",0.0)
			fluid_sim_state_vps[0].render_target_update_mode=SubViewport.UPDATE_ONCE
			fluid_sim_detail_vps[0].render_target_update_mode=SubViewport.UPDATE_ONCE
		else:
			fluid_sim_accum+=clampf(fluid_last_dt,0.0,0.25)
			var dt=0.0
			if fluid_sim_accum>=1.0/30.0-0.0002:
				dt=minf(fluid_sim_accum,1.0/30.0)
				fluid_sim_accum=0.0
			if dt>0.0:
				# Read back the previous simulation result into regular ImageTextures (sampling a
				# ViewportTexture inside another SubViewport's canvas shader is unreliable), then
				# render the next shallow-water step reading those textures.
				var simg=fluid_sim_state_vps[0].get_texture().get_image()
				var dimg=fluid_sim_detail_vps[0].get_texture().get_image()
				if simg!=null:
					if fluid_sim_state_imgtex==null:fluid_sim_state_imgtex=ImageTexture.create_from_image(simg)
					else:fluid_sim_state_imgtex.update(simg)
				if dimg!=null:
					if fluid_sim_detail_imgtex==null:fluid_sim_detail_imgtex=ImageTexture.create_from_image(dimg)
					else:fluid_sim_detail_imgtex.update(dimg)
				if fluid_sim_state_imgtex!=null:
					var impulses=_collect_fluid_impulses(dt)
					var imp_pos:=PackedVector4Array()
					var imp_vel:=PackedVector4Array()
					var imp_n=mini(impulses.size(),12)
					for i in 12:
						if i<imp_n:
							imp_pos.append(impulses[i][0]);imp_vel.append(impulses[i][1])
						else:
							imp_pos.append(Vector4(0.0,0.0,0.0,0.0));imp_vel.append(Vector4(0.0,0.0,0.0,0.0))
					var wv=Vector2(cloud_state.wind.x,cloud_state.wind.y)
					if wv.length()>0.001:wv=wv.normalized()*0.35
					fluid_sim_time+=dt
					var sm:ShaderMaterial=fluid_sim_state_mats[0]
					sm.set_shader_parameter("state_prev",fluid_sim_state_imgtex)
					sm.set_shader_parameter("reset_flag",0.0)
					sm.set_shader_parameter("dt",dt)
					sm.set_shader_parameter("sim_time",fluid_sim_time)
					sm.set_shader_parameter("wind_vel",wv)
					sm.set_shader_parameter("impulse_pos",imp_pos)
					sm.set_shader_parameter("impulse_vel",imp_vel)
					sm.set_shader_parameter("impulse_count",imp_n)
					var dm:ShaderMaterial=fluid_sim_detail_mats[0]
					dm.set_shader_parameter("detail_prev",fluid_sim_detail_imgtex)
					dm.set_shader_parameter("state_prev",fluid_sim_state_imgtex)
					dm.set_shader_parameter("reset_flag",0.0)
					dm.set_shader_parameter("dt",dt)
					fluid_sim_state_vps[0].render_target_update_mode=SubViewport.UPDATE_ONCE
					fluid_sim_detail_vps[0].render_target_update_mode=SubViewport.UPDATE_ONCE
	fluid_fog_mat.set_shader_parameter("moon_dir",fluid_moon_dir)
	fluid_fog_mat.set_shader_parameter("moon_strength",night_strength_cache)
	fluid_fog_mat.set_shader_parameter("fog_amount",fluid_fog_amount)
	# ---- select nearest/strongest active Lakeside lamps for warm fog scatter ----
	var focus=cam_pos - cam.global_transform.basis.z*14.0
	var cand=[]
	for rec in night_lights:
		var l:OmniLight3D=rec[0]
		if !is_instance_valid(l) or !l.visible:continue
		if l.light_energy<0.15:continue
		var lp=l.global_position
		if lp.x<-75.0 or lp.x>82.0 or lp.z<-162.0 or lp.z>86.0:continue
		var dcam=lp.distance_squared_to(cam_pos)
		if dcam>3600.0:continue
		var dfo=lp.distance_squared_to(focus)
		var score=dfo/(maxf(l.light_energy,0.2)*maxf(l.omni_range,3.0)*0.15)
		cand.append([score,l])
	cand.sort_custom(func(a,b):return a[0]<b[0])
	var lp_arr:=PackedVector4Array()
	var lc_arr:=PackedVector4Array()
	for i in 4:
		if i<cand.size():
			var l:OmniLight3D=cand[i][1]
			var lp=l.global_position
			lp_arr.append(Vector4(lp.x,lp.y,lp.z,maxf(l.omni_range,4.0)))
			var col=l.light_color
			lc_arr.append(Vector4(col.r,col.g,col.b,clampf(l.light_energy*0.16,0.0,1.2)))
		else:
			lp_arr.append(Vector4(0.0,0.0,0.0,0.0))
			lc_arr.append(Vector4(0.0,0.0,0.0,0.0))
	fluid_fog_mat.set_shader_parameter("fluid_lamp_pos",lp_arr)
	fluid_fog_mat.set_shader_parameter("fluid_lamp_col",lc_arr)
	fluid_fog_mat.set_shader_parameter("fluid_lamp_count",mini(cand.size(),4))

func set_cloud_preset(name:String,seconds:=8.0)->void:
	if not CLOUD_PRESETS.has(name):
		return
	cloud_from=cloud_state.duplicate(true)
	cloud_target=CLOUD_PRESETS[name].duplicate(true)
	cloud_preset_name=name
	cloud_blend_dur=maxf(seconds,0.01)
	cloud_blend_t=0.0

func _step_cloud_preset(dt:float)->void:
	if cloud_target.is_empty() or cloud_from.is_empty() or cloud_blend_t>=cloud_blend_dur:
		return
	cloud_blend_t=minf(cloud_blend_t+dt,cloud_blend_dur)
	var k=clampf(cloud_blend_t/cloud_blend_dur,0.0,1.0)
	k=k*k*(3.0-2.0*k)
	for key in cloud_target:
		if key=="wind":
			cloud_state.wind=Vector2(cloud_from.wind).lerp(Vector2(cloud_target.wind),k)
		else:
			cloud_state[key]=lerpf(float(cloud_from[key]),float(cloud_target[key]),k)
	if cloud_blend_t>=cloud_blend_dur:
		cloud_state=cloud_target.duplicate(true)
	_apply_cloud_state_to_sky()
	for m in cloud_mats:
		m.set_shader_parameter("cloud_wind",cloud_state.wind)

func _build_environment():
	cloud_tex=cloud_texture();cloud_vol=_load_cloud_volume(CLOUD_SHAPE_NOISE,128)
	cloud_detail_vol=_load_cloud_volume(CLOUD_DETAIL_NOISE,64)
	sky.shader=preload("res://shaders/sky.gdshader")
	sky.set_shader_parameter("cloud_noise",cloud_tex)
	sky.set_shader_parameter("cloud_volume",cloud_vol)
	sky.set_shader_parameter("cloud_detail",cloud_detail_vol)
	_apply_cloud_state_to_sky()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new();env.sky.sky_material=sky;env.sky.radiance_size=Sky.RADIANCE_SIZE_256;env.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=.42
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled=true
	env.fog_sky_affect=.14
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=34.0
	env.fog_depth_end=4800.0
	env.fog_depth_curve=1.10
	env.fog_sun_scatter=.36
	env.fog_aerial_perspective=.84
	env.fog_height=22.0
	env.fog_height_density=.0012
	env.volumetric_fog_enabled=true
	env.volumetric_fog_length=2800.
	env.volumetric_fog_detail_spread=1.45
	env.volumetric_fog_anisotropy=.74
	env.volumetric_fog_albedo=Color("f1f6ff")
	env.volumetric_fog_ambient_inject=.55
	env.volumetric_fog_sky_affect=.12
	env.volumetric_fog_temporal_reprojection_enabled=true
	env.volumetric_fog_temporal_reprojection_amount=.92
	env.adjustment_enabled=true
	env.adjustment_contrast=1.14
	env.adjustment_saturation=1.18
	_build_god_rays()
	set_color_filter(color_filter_name)
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_white=5.
	env.glow_enabled=true
	env.glow_intensity=.30
	env.glow_hdr_threshold=1.12
	env.glow_bloom=.026
	env.ssao_enabled=true
	env.ssao_radius=1.65
	env.ssao_intensity=2.7
	env.ssao_power=2.1
	env.ssao_light_affect=.34
	# SSIL adds noisy screen-space bounce light that shimmers on shadow edges during camera/wind motion.
	env.ssil_enabled=false
	env.ssil_radius=2.2
	env.ssil_intensity=.78
	env.ssil_sharpness=.98
	env.ssil_normal_rejection=1.
	env.ssr_enabled=true
	env.ssr_max_steps=64
	env.ssr_fade_in=.12
	env.ssr_fade_out=4.
	env.ssr_depth_tolerance=.35
	var we=WorldEnvironment.new();we.environment=env;add_child(we)
	add_child(sun)
	sun.shadow_enabled=true
	# --- shadow stability tuning ---
	# Longer shadow draw distance (150 -> 200 -> 220 m). The first three cascade split distances
	# stay ~13.5 / 36 / 75 m so near/mid texel density and stability are unchanged; only the last
	# cascade stretches to 220 m. Trees cast real 3D shadows near the player and cheap shadow-only
	# proxy canopies out to this range (see VegetationArt / MeadowGrove).
	sun.directional_shadow_max_distance=220.
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_split_1=.06136
	sun.directional_shadow_split_2=.16364
	sun.directional_shadow_split_3=.34091
	# Lower bias/normal-bias keeps shadow edges attached instead of pulsing/sliding with view angle.
	sun.shadow_bias=.06
	sun.shadow_normal_bias=1.6
	# 0 angular distance avoids noisy PCSS penumbra sampling; PCF blur gives a soft, stable edge.
	sun.light_angular_distance=0.0
	sun.shadow_blur=1.6
	sun.directional_shadow_fade_start=.85
	sun.light_specular=1.5
	_build_mountain_mist()
	_build_ground_fog()
	_build_fluid_fog_overlay()
	_light(9.0,0.)

func _build_mountain_mist():
	# L1: global thin ambient mist FogVolume (smooth ribbon hugging valleys, mountain feet & lower slopes)
	# L2: raymarched volumetric clouds wrapping mid-slopes, composited on a screen overlay quad
	#     using the same baked Perlin-Worley/Worley 3D clouds & lighting model as the sky.
	var tex:Texture2D=null
	if FileAccess.file_exists(DATA+"mountain_fog_mask.bin"):
		var bytes=FileAccess.get_file_as_bytes(DATA+"mountain_fog_mask.bin")
		if bytes.size()>=512*384*4:
			var img=Image.create_from_data(512,384,false,Image.FORMAT_RGBA8,bytes)
			img.generate_mipmaps()
			tex=ImageTexture.create_from_image(img)
	fog_mask_tex=tex
	mountain_fog_mat=ShaderMaterial.new()
	mountain_fog_mat.shader=preload("res://shaders/mountain_fog.gdshader")
	if tex!=null: mountain_fog_mat.set_shader_parameter("fog_mask",tex)
	mountain_fog_mat.set_shader_parameter("noise_tex",cloud_tex)
	mountain_fog_mat.set_shader_parameter("base_strength",0.0058)
	mountain_fog_mat.set_shader_parameter("cloud_strength",0.0)
	mountain_fog_mat.set_shader_parameter("emission_strength",0.03)
	mountain_fog_mat.set_shader_parameter("drift",0.0)
	mountain_fog_mat.set_shader_parameter("wind",cloud_state.wind)
	mountain_fog_mat.set_shader_parameter("mist_tint",Color("bdd2eb"))
	mountain_fog_volume=FogVolume.new()
	mountain_fog_volume.name="MountainFogVolume"
	mountain_fog_volume.shape=4  # world / global
	mountain_fog_volume.size=Vector3(16384.0,1400.0,12288.0)
	mountain_fog_volume.position=Vector3(0.0,520.0,2048.0)
	mountain_fog_volume.material=mountain_fog_mat
	add_child(mountain_fog_volume)
	# raymarched mountain cloud overlay
	mountain_cloud_mat=ShaderMaterial.new()
	mountain_cloud_mat.shader=preload("res://shaders/mountain_clouds.gdshader")
	mountain_cloud_mat.render_priority=100
	mountain_cloud_mat.set_shader_parameter("cloud_noise",cloud_tex)
	mountain_cloud_mat.set_shader_parameter("cloud_volume",cloud_vol)
	mountain_cloud_mat.set_shader_parameter("cloud_detail",cloud_detail_vol)
	if tex!=null: mountain_cloud_mat.set_shader_parameter("fog_mask",tex)
	mountain_cloud_mat.set_shader_parameter("coverage",0.55)
	mountain_cloud_mat.set_shader_parameter("cloud_base",140.0)
	mountain_cloud_mat.set_shader_parameter("cloud_thick",520.0)
	mountain_cloud_mat.set_shader_parameter("shape_scale",0.00072)
	mountain_cloud_mat.set_shader_parameter("detail_scale",0.0036)
	mountain_cloud_mat.set_shader_parameter("weather_scale",0.00036)
	mountain_cloud_mat.set_shader_parameter("cloud_time",0.0)
	mountain_cloud_mat.set_shader_parameter("cloud_wind",cloud_state.wind)
	mountain_cloud_mat.set_shader_parameter("cloud_tint",Color("ffffff"))
	mountain_cloud_mat.set_shader_parameter("cloud_shade",Color("8fa9cf"))
	mountain_cloud_mat.set_shader_parameter("sun_tint",Color("fff4df"))
	mountain_cloud_mat.set_shader_parameter("horizon_tint",Color("dde8f4"))
	mountain_cloud_mat.set_shader_parameter("sun_dir",Vector3(0.45,0.62,0.35))
	var qm=QuadMesh.new()
	qm.size=Vector2(1.0,1.0)
	mountain_cloud_overlay=MeshInstance3D.new()
	mountain_cloud_overlay.name="MountainCloudOverlay"
	mountain_cloud_overlay.mesh=qm
	mountain_cloud_overlay.material_override=mountain_cloud_mat
	mountain_cloud_overlay.cast_shadow=0
	mountain_cloud_overlay.extra_cull_margin=100.0
	mountain_cloud_overlay.layers=4
	add_child(mountain_cloud_overlay)

func _update_mountain_cloud_overlay():
	if mountain_cloud_overlay==null: return
	var cam=get_viewport().get_camera_3d()
	if cam==null: return
	var d=0.30
	var size=get_viewport().get_visible_rect().size
	var aspect=size.aspect() if size.y>0.0 else 16.0/9.0
	var h=2.0*d*tan(deg_to_rad(cam.fov)*0.5)
	var w=h*aspect
	mountain_cloud_overlay.global_transform=cam.global_transform * Transform3D(Basis.from_scale(Vector3(w,h,1.0)),Vector3(0.0,0.0,-d))

func _make_color_lut(file_name:String)->Texture3D:
	var bytes=FileAccess.get_file_as_bytes(DATA+file_name)
	if bytes.size()<33*33*33*4:
		return null
	var imgs=[]
	var slice=33*33*4
	for z in 33:
		var img=Image.create_from_data(33,33,false,Image.FORMAT_RGBA8,bytes.slice(z*slice,(z+1)*slice))
		imgs.append(img)
	var tex=ImageTexture3D.new()
	tex.create(Image.FORMAT_RGBA8,33,33,33,false,imgs)
	return tex

func _build_god_rays():
	godray_layer=CanvasLayer.new()
	godray_layer.name="GodRaysLayer"
	godray_layer.layer=0
	add_child(godray_layer)
	godray_rect=ColorRect.new()
	godray_rect.name="GodRaysRect"
	godray_rect.color=Color(1,1,1,1)
	godray_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	godray_rect.anchor_right=1.0
	godray_rect.anchor_bottom=1.0
	godray_rect.offset_left=0.0; godray_rect.offset_top=0.0; godray_rect.offset_right=0.0; godray_rect.offset_bottom=0.0
	godray_mat=ShaderMaterial.new()
	godray_mat.shader=preload("res://shaders/god_rays.gdshader")
	godray_mat.set_shader_parameter("intensity",0.54)
	godray_mat.set_shader_parameter("threshold",0.72)
	godray_rect.material=godray_mat
	godray_rect.visible=false
	godray_layer.add_child(godray_rect)

func _update_god_rays():
	if godray_mat==null: return
	var use_moon:=godray_base_strength<=0.001 and moon_godray_strength>0.001
	var ray_src_dir:Vector3=moon_toward_dir if use_moon else sun_toward_dir
	var ray_base:float=moon_godray_strength if use_moon else godray_base_strength
	var strength:=0.0
	var sun_uv:=Vector2(0.5,0.25)
	var vp=get_viewport()
	var cam:=(vp.get_camera_3d() if vp!=null else null)
	if cam!=null:
		var xf:=cam.global_transform
		godray_mat.set_shader_parameter("cam_pos",xf.origin)
		godray_mat.set_shader_parameter("cam_right",xf.basis.x.normalized())
		godray_mat.set_shader_parameter("cam_up",xf.basis.y.normalized())
		godray_mat.set_shader_parameter("cam_fwd",-xf.basis.z.normalized())
		godray_mat.set_shader_parameter("tan_half",tan(deg_to_rad(cam.fov)*0.5))
	if vp!=null and ray_base>0.001:
		if cam!=null:
			var fwd=-cam.global_transform.basis.z
			var ahead=fwd.dot(ray_src_dir)
			var ahead_fac=smoothstep(-0.05,0.35,ahead)
			if ahead_fac>0.001:
				var size=vp.get_visible_rect().size
				if size.y>0.0:
					var sp=cam.unproject_position(cam.global_position+ray_src_dir*1000.0)
					sun_uv=sp/size
					var off=maxf(absf(sun_uv.x-0.5)*2.0,absf(sun_uv.y-0.5)*2.0)
					var edge_fac=1.0-smoothstep(0.95,1.55,off)
					strength=ray_base*ahead_fac*edge_fac
					godray_mat.set_shader_parameter("aspect",size.x/size.y)
	godray_mat.set_shader_parameter("sun_uv",sun_uv)
	godray_mat.set_shader_parameter("sun_strength",strength)
	godray_mat.set_shader_parameter("threshold",0.44 if use_moon else 0.72)
	godray_mat.set_shader_parameter("intensity",0.34 if use_moon else 0.54)
	godray_mat.set_shader_parameter("time",weather_time)
	godray_mat.set_shader_parameter("cloud_noise",cloud_tex)
	godray_mat.set_shader_parameter("cloud_shadow",cloud_shadow_params)
	godray_mat.set_shader_parameter("cloud_wind",cloud_state.wind)
	godray_mat.set_shader_parameter("cloud_time",weather_time)
	godray_mat.set_shader_parameter("cloud_gap",cloud_gap_strength if (strength>0.001 and not use_moon) else 0.0)
	if godray_rect!=null:
		godray_rect.visible=strength>0.001
	_update_fluid_fog()

func _update_terrain_cloud_shadow()->void:
	# Terrain3D has its own shader, so terrain cloud shadows use a lightweight terrain-following
	# overlay grid (world-space, snapped around the camera, rebuilt only when the camera moves far).
	var vp=get_viewport()
	if vp==null:return
	var cam=vp.get_camera_3d()
	if cam==null:return
	if terrain_cloud_shadow_mat==null:
		terrain_cloud_shadow_mat=ShaderMaterial.new()
		terrain_cloud_shadow_mat.shader=preload("res://shaders/terrain_cloud_shadow.gdshader")
		terrain_cloud_shadow_mat.render_priority=-20
	if terrain_cloud_shadow==null:
		terrain_cloud_shadow=MeshInstance3D.new()
		terrain_cloud_shadow.name="TerrainCloudShadow"
		terrain_cloud_shadow.material_override=terrain_cloud_shadow_mat
		terrain_cloud_shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain_cloud_shadow.layers=1<<19
		terrain_cloud_shadow.extra_cull_margin=8.0
		add_child(terrain_cloud_shadow)
	terrain_cloud_shadow_mat.set_shader_parameter("cloud_noise",cloud_tex)
	terrain_cloud_shadow_mat.set_shader_parameter("cloud_wind",cloud_state.wind)
	terrain_cloud_shadow_mat.set_shader_parameter("cloud_time",weather_time)
	terrain_cloud_shadow_mat.set_shader_parameter("cloud_shadow",cloud_shadow_params)
	terrain_cloud_shadow_mat.set_shader_parameter("cloud_sun",cloud_sun_dir)
	terrain_cloud_shadow_mat.set_shader_parameter("night_dark",night_strength_cache)
	var cx:float=round(cam.global_position.x/TCS_CELL)*TCS_CELL
	var cz:float=round(cam.global_position.z/TCS_CELL)*TCS_CELL
	if absf(cx-_tcs_center.x)<TCS_CELL*0.75 and absf(cz-_tcs_center.y)<TCS_CELL*0.75:
		return
	_tcs_center=Vector2(cx,cz)
	var n:=TCS_HALF*2+1
	var verts:=PackedVector3Array();verts.resize(n*n)
	var use_t3d:=t3d!=null and t3d.data!=null
	for iz in n:
		var z:float=cz+float(iz-TCS_HALF)*TCS_CELL
		for ix in n:
			var x:float=cx+float(ix-TCS_HALF)*TCS_CELL
			var h:float=0.0
			if use_t3d:
				h=float(t3d.data.get_height(Vector3(x,0.0,z)))
			if !is_finite(h) or absf(h)>4000.0:h=height_at(x,z)
			verts[iz*n+ix]=Vector3(x,h+0.10,z)
	var idx:=PackedInt32Array()
	for iz in TCS_HALF*2:
		for ix in TCS_HALF*2:
			var a:=iz*n+ix;var b:=a+1;var c:=a+n;var d:=c+1
			idx.append_array([a,b,c,b,d,c])
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	terrain_cloud_shadow.mesh=mesh
	terrain_cloud_shadow.visible=true

func _build_color_tone_filter():
	tone_layer=CanvasLayer.new()
	tone_layer.name="ToneSeparationLayer"
	tone_layer.layer=0
	add_child(tone_layer)
	tone_rect=ColorRect.new()
	tone_rect.name="ToneSeparationRect"
	tone_rect.color=Color(1,1,1,1)
	tone_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tone_rect.anchor_right=1.0
	tone_rect.anchor_bottom=1.0
	tone_rect.offset_left=0.0; tone_rect.offset_top=0.0; tone_rect.offset_right=0.0; tone_rect.offset_bottom=0.0
	tone_mat=ShaderMaterial.new()
	tone_mat.shader=preload("res://shaders/tone_separation.gdshader")
	tone_mat.set_shader_parameter("strength",0.60)
	tone_mat.set_shader_parameter("band_count",6.0)
	tone_mat.set_shader_parameter("edge_softness",0.115)
	tone_mat.set_shader_parameter("chroma_mix",0.16)
	tone_mat.set_shader_parameter("chroma_steps",8.0)
	tone_rect.material=tone_mat
	tone_layer.add_child(tone_rect)
	tone_layer.visible=false

func set_color_filter(name:String)->void:
	# name: "posterize" (default tone separation) / "off" / LUT presets "layered" / "golden" / "cinematic"
	color_filter_name=name
	if tone_layer==null:
		_build_color_tone_filter()
	if name=="off":
		env.adjustment_color_correction=null
		tone_layer.visible=false
		return
	if name=="posterize" or name=="tone":
		env.adjustment_color_correction=null
		tone_layer.visible=true
		return
	tone_layer.visible=false
	if !color_lut_cache.has(name):
		color_lut_cache[name]=_make_color_lut("color_lut_%s.bin"%name)
	var tex=color_lut_cache.get(name)
	if tex!=null:
		env.adjustment_enabled=true
		env.adjustment_color_correction=tex

func set_tone_filter_strength(s:float)->void:
	if tone_mat!=null:
		tone_mat.set_shader_parameter("strength",clampf(s,0.0,1.0))

func set_tone_filter_bands(n:int)->void:
	if tone_mat!=null:
		tone_mat.set_shader_parameter("band_count",float(clampi(n,2,10)))

func set_aerial_perspective(enabled:bool,strength:float=1.0)->void:
	aerial_perspective_enabled=enabled
	aerial_perspective_strength=clampf(strength,0.0,1.0)
	_light(day_hour,0.0)

func _light(hour:float,dt:float):
	weather_time+=dt
	fluid_last_dt=dt
	_step_cloud_preset(dt)
	var t=(hour-6.)*PI/12.
	var h=sin(t)
	var f=smoothstep(-.17,.33,h)
	var warm=1.-smoothstep(.12,.87,h)
	var twilight=1.-smoothstep(.05,.52,absf(h))
	var amber=warm*f
	var haze=.40+.42*warm+.15*twilight
	# night / lamp envelopes
	var night_strength=1.-smoothstep(-.52,-.06,h)   # long dusk/blue hour; stars & moon fade in after sunset
	var lamp_fac=1.-smoothstep(.0,.16,h)           # lamps off in day; start ~17:30, full at 18:00 dusk
	var deep_night=1.-smoothstep(-.68,-.30,h)
	var day_dir=Vector3(cos(t),maxf(.11,absf(h)*.78),-.49).normalized()
	var moon_dir=Vector3(-.22,.36,-.68).normalized()
	var light_mix=smoothstep(-.16,.08,h)
	var dir=moon_dir.lerp(day_dir,light_mix).normalized()
	sun.look_at(-dir)
	sun.light_energy=(.08+1.02*f)*(1.0-.45*night_strength)+.29*night_strength
	var day_col=Color("97baff").lerp(Color("fff5dc").lerp(Color("ff9c59"),warm),f)
	sun.light_color=day_col.lerp(Color("b6caf8"),night_strength*.64)
	# stronger forward-scattered sun shafts at golden hour; softer moon shafts at night
	sun.light_volumetric_fog_energy=(.95+.34*amber+0.08*twilight*f)*lerpf(1.0,1.12,night_strength)
	env.ambient_light_color=Color("7488c8").lerp(Color("a8ceff"),f).lerp(Color("8796d6"),twilight*.45).lerp(Color("45639f"),night_strength*.52)
	env.ambient_light_energy=.205+.07*f-.075*night_strength
	env.fog_light_color=Color("243355").lerp(Color("b8d9e4"),f).lerp(Color("f7ad86"),twilight*.72).lerp(Color("2b3d66"),night_strength*.40)
	env.fog_density=(.000012+.000022*haze+.000010*amber)*lerpf(1.0,.85,night_strength)
	# atmospheric volumetric haze: visible Tyndall shafts through buildings, awnings & trees
	env.volumetric_fog_density=(.00038+.00032*haze+.00016*amber)*lerpf(1.0,.96,night_strength)*volumetric_scale
	var vol_alb=Color("f1f6ff").lerp(Color("ffe9cf"),clampf(amber*.65+twilight*.18,0.0,0.75)).lerp(Color("c3d3f2"),night_strength*.75)
	env.volumetric_fog_albedo=vol_alb
	var mood=float(cloud_state.get("mood",0.0))
	if mood>0.001:
		sun.light_energy*=lerpf(1.0,0.70,mood)
		env.ambient_light_color=env.ambient_light_color.lerp(Color("8795a8"),mood*0.35)
	# ---- aerial perspective ----
	# Far terrain/mountains fade into the horizon sky color with distance (aerial perspective),
	# while valley haze is thicker low down and thins toward peaks; sun-side haze warms at golden hour.
	if aerial_perspective_enabled:
		var ap:=clampf(aerial_perspective_strength,0.0,1.0)
		var dusk_mix:=clampf(warm*0.5+twilight*0.4,0.0,1.0)
		var cloudy_mix:=clampf(mood*0.72+warm*0.16+night_strength*0.12,0.0,1.0)
		env.fog_mode=Environment.FOG_MODE_DEPTH
		env.fog_depth_begin=lerpf(64.0,34.0,ap)*lerpf(1.0,0.68,dusk_mix)
		env.fog_depth_end=lerpf(6800.0,4800.0,ap)*lerpf(1.0,0.76,cloudy_mix)
		env.fog_depth_curve=lerpf(1.0,1.10,ap)+0.16*clampf(mood*0.65+night_strength*0.35,0.0,1.0)
		env.fog_height=lerpf(12.0,22.0,ap)+6.0*night_strength
		env.fog_height_density=(0.0004+0.0008*ap)+0.0007*clampf(mood*0.55+night_strength*0.4,0.0,1.0)
		env.fog_aerial_perspective=clampf((0.18+0.64*ap)+0.06*f+0.05*twilight-0.20*night_strength+0.08*mood,0.10,0.94)
		env.fog_sun_scatter=clampf((0.24+0.12*ap)+0.16*amber+0.14*twilight-0.10*night_strength+0.12*mood,0.08,0.68)
		env.fog_sky_affect=.11+0.04*ap
	else:
		env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
		env.fog_sun_scatter=.24
		env.fog_aerial_perspective=.18
		env.fog_height=1.5
		env.fog_height_density=.002
		env.fog_sky_affect=.11
	var zenith_col=Color("081226").lerp(Color("1173cb"),f).lerp(Color("7286a4"),mood*0.38)
	zenith_col=zenith_col.lerp(Color("101f42"),night_strength*.65)
	var horizon_col=env.fog_light_color.lerp(Color("a7b6c4"),mood*0.30)
	horizon_col=horizon_col.lerp(Color("2c426e"),night_strength*.52)
	var cloud_col=horizon_col.lerp(sun.light_color,f*.97).lerp(Color("d9dee4"),mood*0.35)
	cloud_col=cloud_col.lerp(Color("4a6294"),night_strength*.48)
	var shade_col=horizon_col.lerp(env.ambient_light_color,.62).darkened(.28).lerp(Color("56657a"),mood*0.35)
	var sky_sun_dir=day_dir if h>0.0 else -day_dir
	sky.set_shader_parameter("sun_tint",sun.light_color.lerp(Color("b8ccfa"),night_strength*.65))
	sky.set_shader_parameter("zenith",zenith_col)
	sky.set_shader_parameter("horizon",horizon_col)
	sky.set_shader_parameter("cloud",cloud_col)
	sky.set_shader_parameter("shade",shade_col)
	# direct sunlight reflections on glass (glossy sun glints/sheen; not object mirror reflections)
	RenderingServer.global_shader_parameter_set(&"glass_sun_dir",day_dir)
	RenderingServer.global_shader_parameter_set(&"glass_sun_color",Vector3(sun.light_color.r,sun.light_color.g,sun.light_color.b))
	var glass_sun_pw=smoothstep(-.05,.12,h)*(0.38+0.92*f+amber*0.38)*lerpf(1.0,0.55,mood)
	RenderingServer.global_shader_parameter_set(&"glass_sun_power",glass_sun_pw)
	# screen-space Tyndall shafts: active while the daytime sun is above the horizon
	sun_toward_dir=day_dir
	godray_base_strength=clampf(smoothstep(-.08,.04,h)*lerpf(0.28,0.82,clampf(warm+twilight*0.35,0.0,1.0))*lerpf(1.0,0.45,mood),0.0,1.0)
	cloud_gap_strength=clampf(smoothstep(-.06,.05,h)*lerpf(0.55,1.0,clampf(warm+twilight*0.45,0.0,1.0))*lerpf(1.0,0.40,mood),0.0,1.0)
	if godray_mat!=null:
		var grc:Color=Color("fff2d8").lerp(Color("ffd39a"),clampf(amber+twilight*.3,0.0,0.8))
		grc=grc.lerp(Color("b8d0ff"),night_strength*0.92)
		godray_mat.set_shader_parameter("ray_color",grc)
	sky.set_shader_parameter("night_factor",night_strength)
	sky.set_shader_parameter("moon_dir",moon_dir)
	# global night-world data for foliage translucency / gap fill (shader globals)
	moon_toward_dir=moon_dir
	RenderingServer.global_shader_parameter_set(&"night_moon_dir",moon_dir)
	var nfill:float=night_strength*0.80
	RenderingServer.global_shader_parameter_set(&"night_moon_color",Vector3(0.21,0.27,0.39)*nfill)
	RenderingServer.global_shader_parameter_set(&"night_sky_color",Vector3(0.070,0.100,0.150)*nfill)
	var moon_up:=smoothstep(0.08,0.40,moon_dir.y)
	moon_godray_strength=clampf(night_strength*moon_up*0.24*lerpf(1.0,0.45,mood),0.0,1.0)
	sky.set_shader_parameter("moon_tint",Color("c5d6fa"))
	if mountain_fog_mat!=null:
		# L1 ambient mist: cool blue-grey ribbon (dimmed & cooled into night)
		var mcol=horizon_col.lerp(Color("d1e0f2"),0.62).lerp(Color("f5f9fd"),f*0.24)
		mcol=mcol.lerp(sun.light_color,clampf(amber*0.18+(1.0-f)*0.12+twilight*0.10,0.0,0.34))
		mcol=mcol.lerp(Color("93a0b1"),mood*0.36)
		mcol=mcol.lerp(Color("33466b"),night_strength*.72)
		mountain_fog_mat.set_shader_parameter("mist_tint",mcol)
		mountain_fog_mat.set_shader_parameter("drift",weather_time)
		mountain_fog_mat.set_shader_parameter("wind",cloud_state.wind)
		mountain_fog_mat.set_shader_parameter("base_strength",clampf((0.0056+0.0014*haze+0.0024*mood)*lerpf(1.0,0.82,night_strength),0.0045,0.0100))
		mountain_fog_mat.set_shader_parameter("emission_strength",lerpf(0.03,0.012,night_strength))
	if mountain_cloud_mat!=null:
		# L2 raymarched mountain clouds: sunlit cumulus by day, dark moonlit silhouettes at night
		var ccolt=horizon_col.lerp(Color("ffffff"),0.86).lerp(sun.light_color,clampf(0.18+amber*0.34,0.0,0.58))
		ccolt=ccolt.lerp(Color("6f84aa"),night_strength*.88)
		var cshade=zenith_col.lerp(Color("7f9fca"),0.52).lerp(Color("4f688d"),mood*0.40).lightened(0.08)
		cshade=cshade.lerp(Color("26395c"),night_strength*.78)
		mountain_cloud_mat.set_shader_parameter("cloud_tint",ccolt)
		mountain_cloud_mat.set_shader_parameter("cloud_shade",cshade)
		mountain_cloud_mat.set_shader_parameter("sun_tint",sun.light_color.lerp(Color("fff6e6"),0.42))
		mountain_cloud_mat.set_shader_parameter("horizon_tint",horizon_col.lerp(Color("d6e2ee"),0.5).lerp(Color("2a3d60"),night_strength*.85))
		mountain_cloud_mat.set_shader_parameter("sun_dir",sky_sun_dir)
		mountain_cloud_mat.set_shader_parameter("sun_power",f)
		mountain_cloud_mat.set_shader_parameter("cloud_time",weather_time)
		mountain_cloud_mat.set_shader_parameter("cloud_wind",cloud_state.wind)
		var cov=clampf(0.52+0.14*haze+0.22*mood+(float(cloud_state.get("cover",0.42))-0.42)*0.40,0.40,0.86)
		mountain_cloud_mat.set_shader_parameter("coverage",cov)
		mountain_cloud_mat.set_shader_parameter("strength",clampf((1.15+0.20*haze+0.40*mood)*lerpf(1.0,0.64,night_strength),1.0,1.8))
	sky.set_shader_parameter("sun",sky_sun_dir)
	sky.set_shader_parameter("drift",weather_time*.013)
	sky.set_shader_parameter("cloud_time",weather_time)
	var cam=Vector3.ZERO
	var vp=get_viewport()
	if vp!=null:
		var c3=vp.get_camera_3d()
		if c3!=null:cam=c3.global_position
	sky.set_shader_parameter("cam_pos",cam)
	for m in cloud_mats:
		m.set_shader_parameter("cloud_time",weather_time)
	# Slightly boosted shadow strength so large cloud banks read clearly on terrain, roofs,
	# trees and water while remaining subtle in clear weather presets.
	var shadow=Vector4(cloud_state.scale,cloud_state.cover,cloud_state.base+cloud_state.thick*.5,clampf(cloud_state.shadow*f*1.22,0.0,1.0))
	cloud_shadow_params=shadow
	# sky clouds move toward the actual sun/moon; ground cloud shadows follow the same direction
	cloud_sun_dir=day_dir if h>0.0 else day_dir
	for m in cloud_mats:
		m.set_shader_parameter("cloud_shadow",shadow)
		m.set_shader_parameter("cloud_sun",cloud_sun_dir)
		m.set_shader_parameter("cloud_wind",cloud_state.wind)
		m.set_shader_parameter("cloud_time",weather_time)
	sky.set_shader_parameter("cloud_shadow",shadow)
	for wm in water_lighting:
		wm.set_shader_parameter("cloud_wind",cloud_state.wind)
		wm.set_shader_parameter("sky_zenith",zenith_col)
		wm.set_shader_parameter("sky_horizon",horizon_col)
		wm.set_shader_parameter("sky_cloud",cloud_col)
		wm.set_shader_parameter("sky_shade",shade_col)
		wm.set_shader_parameter("sun_dir",dir if night_strength<0.5 else sky_sun_dir)
		wm.set_shader_parameter("sun_color",sun.light_color)
		wm.set_shader_parameter("sun_power",maxf(f,0.22*night_strength))
		var wspeed=Vector2(cloud_state.wind).length()
		wm.set_shader_parameter("wind_wave",clampf(wspeed/13.04,0.65,1.65))
		wm.set_shader_parameter("weather_scale",cloud_state.scale)
		wm.set_shader_parameter("cloud_scales",Vector4(1.0/maxf(float(cloud_state.shape_scale),100.0),1.0/maxf(float(cloud_state.detail_scale),100.0),cloud_state.cov_var,cloud_state.type_var))
		wm.set_shader_parameter("cloud_style",Vector4(cloud_state.density,cloud_state.erosion,cloud_state.type,cloud_state.evolution))
		wm.set_shader_parameter("cloud_detail_ready",1.0)
	# town / shop / street lamp lights: dimmed off by day, warm and glowing at night
	if room_material!=null:room_material.set_shader_parameter("night",lamp_fac)
	if quay_finish!=null:quay_finish.set_shader_parameter("local_hour",hour)
	if lamp_glass_mat!=null:lamp_glass_mat.set_shader_parameter("glow",lamp_fac)
	if lamp_wick_mat!=null:lamp_wick_mat.set_shader_parameter("glow",lamp_fac)
	var lamp_base=lerpf(0.04,6.0,lamp_fac)
	for rec in night_lights:
		var l=rec[0]
		if is_instance_valid(l):
			var be=float(rec[1]);var br=float(rec[3])
			var att0=float(rec[5]) if rec.size()>5 else 1.0
			var rel_h=float(rec[6]) if rec.size()>6 else l.global_position.y
			var lk=lamp_base
			# Small low-energy street lamps (Quay lamps range 5.8-6.4, TownLife lamps 0.85/7.5)
			# all share the same night boost. Range cap keeps very wide fixtures from flooding
			# whole towns; attenuation eases toward 1.05 so TownLife's steeper 1.35 falloff matches.
			if be<=1.0 and br<=8.0:
				lk=lamp_base*1.35
				var nr=minf(br*lerpf(1.0,1.85,lamp_fac),12.5)
				if absf(l.omni_range-nr)>0.002:l.omni_range=nr
				var na=lerpf(att0,minf(att0,1.05),lamp_fac)
				if absf(l.omni_attenuation-na)>0.002:l.omni_attenuation=na
				# strong volumetric scattering so street-lamp light diffuses through night mist
				var nf=maxf(lerpf(0.0,1.6,lamp_fac),float(rec[2])*lerpf(0.12,2.0,lamp_fac))
				if absf(l.light_volumetric_fog_energy-nf)>0.002:l.light_volumetric_fog_energy=nf
			else:
				if l.omni_range!=br:l.omni_range=br
				if absf(l.omni_attenuation-att0)>0.002:l.omni_attenuation=att0
				var nf2=maxf(float(rec[2])*lerpf(0.12,2.0,lamp_fac),0.0)
				if absf(l.light_volumetric_fog_energy-nf2)>0.002:l.light_volumetric_fog_energy=nf2
			var ne=be*(lerpf(.86,1.84,lamp_fac) if rec[4] else lk)
			# building upper-floor window lights are dimmed at night so facade gradients read
			# warm at ground level and cooler/darker under the roofs. Use height above local
			# terrain instead of world y so hillside/valley new districts classify correctly.
			if !rec[4] and be>0.95:
				ne*=lerpf(1.0,0.34 if rel_h<=4.6 else 0.055,lamp_fac)
			if absf(l.light_energy-ne)>0.0005:l.light_energy=ne
	# ---- night polish: fake-GI bounce lights, ground pools, wet road sheen, grading & bloom ----
	var bounce_fac=smoothstep(0.02,0.45,lamp_fac)
	for rec in bounce_lights:
		var bl:OmniLight3D=rec[0]
		if is_instance_valid(bl):
			bl.light_energy=float(rec[1])*bounce_fac
			bl.visible=bounce_fac>0.01
	for rec in spill_lights:
		var sl:SpotLight3D=rec[0]
		if is_instance_valid(sl):
			sl.light_energy=float(rec[1])*bounce_fac
			sl.visible=bounce_fac>0.01
	if pool_mat!=null:pool_mat.set_shader_parameter("strength",bounce_fac*1.25)
	if pool_node!=null:pool_node.visible=bounce_fac>0.01
	if halo_mat!=null:halo_mat.set_shader_parameter("strength",bounce_fac)
	if halo_node!=null:halo_node.visible=bounce_fac>0.01
	night_strength_cache=night_strength
	RenderingServer.global_shader_parameter_set(&"night_amount",night_strength)
	if terrain_cloud_shadow_mat!=null:terrain_cloud_shadow_mat.set_shader_parameter("night_dark",night_strength)
	var wet_fac=clampf(night_strength*0.88,0.0,1.0)
	for rm in road_mats.values():
		if rm is ShaderMaterial:
			var srm:ShaderMaterial=rm
			srm.set_shader_parameter("night_wet",wet_fac)
			srm.set_shader_parameter("moon_strength",night_strength)
			srm.set_shader_parameter("moon_dir",moon_dir)
	if quay_finish!=null:
		quay_finish.set_shader_parameter("night_wet",wet_fac)
		quay_finish.set_shader_parameter("night",night_strength)
		quay_finish.set_shader_parameter("moon_amount",night_strength)
		quay_finish.set_shader_parameter("moon_dir",moon_dir)
		quay_finish.set_shader_parameter("moon_tint",Vector3(0.44,0.62,0.96))
	if quay_panes!=null:
		quay_panes.set_shader_parameter("night",lamp_fac)
	last_lamp_fac=lamp_fac
	preload("res://scripts/PaintedBuilding.gd").apply_night_fill(night_strength*lerpf(1.0,0.72,mood))
	_update_local_shadows()
	env.adjustment_contrast=lerpf(1.14,1.18,night_strength)
	env.adjustment_saturation=lerpf(1.18,1.14,night_strength)
	env.glow_intensity=lerpf(.30,.52,night_strength)
	env.glow_hdr_threshold=lerpf(1.12,1.02,night_strength)
	env.glow_bloom=lerpf(.026,.055,night_strength)
	env.volumetric_fog_ambient_inject=lerpf(.55,.34,night_strength)
	# midnight / early-dawn street ground fog: full 00:00-06:00, fading in ~22:30, gone by ~08:30
	var dh_dawn=absf(fposmod(hour-3.0+12.0,24.0)-12.0)
	var fog_phase=1.0-smoothstep(2.8,5.6,dh_dawn)
	var fog_amt=fog_phase*ground_fog_strength
	ground_fog_amount=fog_amt
	# Ray-marched fluid mist on cold Lakeside nights: thinner shoulder season mist from dusk,
	# full thick rolling currents around midnight-06:00.
	fluid_fog_amount=ground_fog_strength*smoothstep(0.05,0.45,night_strength)*(0.38+0.62*fog_phase)
	fluid_moon_dir=moon_dir
	if fluid_fog_mat!=null:
		fluid_fog_mat.set_shader_parameter("fog_amount",fluid_fog_amount)
		fluid_fog_mat.set_shader_parameter("moon_strength",night_strength)
		fluid_fog_mat.set_shader_parameter("moon_dir",moon_dir)
		fluid_fog_mat.set_shader_parameter("moon_tint",Vector3(0.56,0.72,1.02))
	var moon_fog_glow:float=night_strength*night_strength*(0.55+0.45*smoothstep(0.08,0.42,moon_dir.y))*0.032
	for m in ground_fog_mats:
		m.set_shader_parameter("amount",fog_amt)
		m.set_shader_parameter("drift",weather_time)
		m.set_shader_parameter("wind",cloud_state.wind)
		m.set_shader_parameter("moon_glow",moon_fog_glow)
		m.set_shader_parameter("moon_tint",Color("9fb9e8"))
	for fv in ground_fog_nodes:
		fv.visible=fog_amt>0.002
func _update_glass_camera()->void:
	# glass SSR uses these view/projection matrices instead of inverting matrices per pixel.
	# Only update when the camera actually moved/changed (idle frames skip both GDScript inverse and RS calls).
	var vp=get_viewport()
	if vp==null:return
	var cam=vp.get_camera_3d()
	if cam==null:return
	var xf=cam.global_transform
	if _glass_cam_valid and cam.fov==_glass_cam_fov and xf.is_equal_approx(_glass_cam_xf):return
	_glass_cam_valid=true
	_glass_cam_fov=cam.fov
	_glass_cam_xf=xf
	RenderingServer.global_shader_parameter_set(&"glass_view_m",Projection(xf.affine_inverse()))
	RenderingServer.global_shader_parameter_set(&"glass_proj_m",Projection(cam.get_camera_projection()))

func _process(dt):
	if is_instance_valid(orrery):orrery.rotation.y=fposmod(orrery.rotation.y+dt*.186,TAU)
	if day_cycle_enabled and DisplayServer.get_name()!="headless":
		day_hour=fposmod(day_hour+dt*24.0/day_length,24.0)
	_update_glass_camera()
	_update_water_surface()
	_light(day_hour,dt)
	_update_terrain_cloud_shadow()
	_update_god_rays()
	_update_mountain_cloud_overlay()
	_update_terrain_lod(dt)

# ---------------- terrain (chunked + LOD + skirts) ----------------
func _make_terrain_mesh(x0:float,z0:float,w:float,dep:float,cells:int)->ArrayMesh:
	# uniform high-resolution chunk mesh; neighbouring chunks share identical edge
	# samples (same cell size / height function), so chunk seams are watertight.
	var verts=PackedVector3Array();var norms=PackedVector3Array();var uvs=PackedVector2Array()
	var csx=w/float(cells);var csz=dep/float(cells)
	var d0=12.0
	verts.resize((cells+1)*(cells+1));norms.resize((cells+1)*(cells+1));uvs.resize((cells+1)*(cells+1))
	for iz in cells+1:
		var z=z0+float(iz)*csz
		for ix in cells+1:
			var x=x0+float(ix)*csx
			var h=height_at(x,z)
			var nx=-(height_at(x+d0,z)-height_at(x-d0,z))/(2.0*d0)
			var nz=-(height_at(x,z+d0)-height_at(x,z-d0))/(2.0*d0)
			var idx=iz*(cells+1)+ix
			verts[idx]=Vector3(x,h,z)
			norms[idx]=Vector3(nx,1.0,nz).normalized()
			uvs[idx]=Vector2((x-min_x)/width_m,(z-min_z)/height_m)
	var indices=PackedInt32Array()
	indices.resize(cells*cells*6)
	var k=0
	for iz in cells:
		for ix in cells:
			var a=iz*(cells+1)+ix;var b=a+1;var c=a+cells+1;var e=c+1
			indices[k]=a;indices[k+1]=b;indices[k+2]=c
			indices[k+3]=c;indices[k+4]=b;indices[k+5]=e
			k+=6
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=norms
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,terrain_mat)
	return mesh

func _build_terrain():
	# --- collision chunks (physics/raycasts/tests) from source heightfield ---
	# Coarse 62.5 m cells are fine on open lowlands, but around lakes (especially the long Waka
	# Lake shoreline) they cut corners several metres below the visual terrain and the player/RV
	# sinks into the ground. Chunks intersecting a lake (or the tarn) are therefore tessellated
	# at 12.5 m (Waka) / 20.8 m (other lakes) while keeping the same height function.
	var coll=Node3D.new();coll.name="TerrainCollision";add_child(coll)
	var ccw=width_m/float(COLL_COLS);var cch=height_m/float(COLL_ROWS)
	var refine=[]
	for l in meta.water.lakes:
		var bb=l.get("bbox",[])
		if bb.size()==4:
			var wid=str(l.id)=="waka"
			var m=120.0 if wid else 80.0
			refine.append([float(bb[0])-m,float(bb[1])+m,float(bb[2])-m,float(bb[3])+m,160 if wid else 96])
	if meta.water.has("tarn"):
		var trr=tarn_radius+60.0
		refine.append([tarn_center.x-trr,tarn_center.x+trr,tarn_center.y-trr,tarn_center.y+trr,96])
	for cz in COLL_ROWS:
		for cx in COLL_COLS:
			var x0=min_x+float(cx)*ccw;var z0=min_z+float(cz)*cch
			var x1c=x0+ccw;var z1c=z0+cch
			var cells:int=COLL_CELLS
			for rb in refine:
				if x1c>float(rb[0]) and x0<float(rb[1]) and z1c>float(rb[2]) and z0<float(rb[3]):
					cells=maxi(cells,int(rb[4]))
			var faces=PackedVector3Array()
			var cdx=ccw/float(cells);var cdz=cch/float(cells)
			faces.resize(cells*cells*6)
			var fi=0
			for iz in cells:
				var zz0=z0+float(iz)*cdz;var zz1=zz0+cdz
				for ix in cells:
					var xx0=x0+float(ix)*cdx;var xx1=xx0+cdx
					var a=Vector3(xx0,height_at(xx0,zz0),zz0);var b=Vector3(xx1,height_at(xx1,zz0),zz0)
					var c=Vector3(xx0,height_at(xx0,zz1),zz1);var d2=Vector3(xx1,height_at(xx1,zz1),zz1)
					faces[fi]=a;faces[fi+1]=b;faces[fi+2]=c
					faces[fi+3]=c;faces[fi+4]=b;faces[fi+5]=d2
					fi+=6
			var body=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0;body.name="Solid_%d_%d"%[cx,cz];coll.add_child(body)
			var cs=CollisionShape3D.new();var shape=ConcavePolygonShape3D.new();shape.set_faces(faces);cs.shape=shape;body.add_child(cs)
	# --- Terrain3D visual terrain (clipmap LOD, 4m height resolution, 8 tiling CC0 layers) ---
	# NOTE: regions/control maps share the same 4m grid; our coarse collision above stays authoritative.
	if ClassDB.class_exists("Terrain3D"):
		t3d=Terrain3D.new()
		t3d.name="Terrain"
		add_child(t3d)
		t3d.region_size=T3D_REGION_SIZE
		t3d.vertex_spacing=T3D_SPACING
		t3d.mesh_size=48
		t3d.mesh_lods=7
		t3d.render_layers=2          # only town ground Decals project onto it (cull_mask=2)
		t3d.collision_mode=0         # collision disabled: our chunked TerrainCollision handles physics
		t3d.material.world_background=0  # Terrain3DMaterial.NONE (WorldEnvironment sky shows)
		t3d.material.auto_shader=false
		t3d.material.set_shader_param("blend_sharpness",0.030)
		t3d.material.set_shader_param("mipmap_bias",-0.7)
		t3d.material.set_shader_param("depth_blur",0.55)
		t3d.material.set_shader_param("enable_projection",true)
		t3d.material.set_shader_param("projection_threshold",0.45)
		t3d.material.set_shader_param("enable_macro_variation",true)
		t3d.material.set_shader_param("macro_variation1",Color(0.88,0.90,0.91))
		t3d.material.set_shader_param("macro_variation2",Color(0.97,0.95,0.91))
		t3d.material.set_shader_param("macro_variation_slope",0.22)
		t3d_assets=Terrain3DAssets.new()
		for i in T3D_LAYER_FILES.size():
			var spec=T3D_LAYER_FILES[i]
			var ta=Terrain3DTextureAsset.new()
			ta.name=str(spec[0])
			ta.id=i
			ta.albedo_texture=load(str(spec[1]))
			ta.normal_texture=load(str(spec[2]))
			ta.albedo_color=T3D_LAYER_TINTS[i]
			ta.uv_scale=float(T3D_LAYER_UV[i])
			if i==0:
				ta.normal_depth=1.45
				ta.ao_strength=0.9
			elif i==2:
				ta.normal_depth=1.45
				ta.ao_strength=0.9
			elif i==3:
				ta.normal_depth=1.05
				ta.ao_strength=0.45
			elif i==7:
				ta.normal_depth=1.4
				ta.ao_strength=0.85
			else:
				ta.normal_depth=1.4
				ta.ao_strength=0.8
			ta.roughness=0.0
			ta.detiling_rotation=0.18
			t3d_assets.set_texture(i,ta)
		t3d.assets=t3d_assets
		var raw_h=FileAccess.get_file_as_bytes(DATA+"t3d_height.bin")
		var raw_c=FileAccess.get_file_as_bytes(DATA+"t3d_control.bin")
		if raw_h.size()>=T3D_COLS*T3D_ROWS*4 and raw_c.size()>=T3D_COLS*T3D_ROWS*4:
			var himg=Image.create_from_data(T3D_COLS,T3D_ROWS,false,Image.FORMAT_RF,raw_h)
			# Preserve sub-grid terrain detail outside the street's graded corridor.
			for iz in range(958,1064):
				for ix in range(1921,2037):
					var x=T3D_ORIGIN.x+ix*T3D_SPACING
					var z=T3D_ORIGIN.z+iz*T3D_SPACING
					var t=-x
					var centre=-66.-28.*smoothstep(88.,156.,t)+21.*smoothstep(181.,281.,t)-7.*smoothstep(284.,355.,t)
					var weight=(1.-smoothstep(31.,60.,absf(z-centre)))*(1.-smoothstep(384.,406.,t))*smoothstep(56.,72.,t)
					var district=smoothstep(55.,72.,t)*(1.-smoothstep(384.,406.,t))*smoothstep(-197.,-170.,z)*(1.-smoothstep(35.,61.,z))
					weight=maxf(weight,district)
					if is_lido_paved(x,z) or (x< -230. and x> -421. and z> -184. and z<56.):weight=1.
					if weight>0.:
						var h=lerpf(himg.get_pixel(ix,iz).r,height_at(x,z),weight)
						himg.set_pixel(ix,iz,Color(h,0,0))
			var cimg=Image.create_from_data(T3D_COLS,T3D_ROWS,false,Image.FORMAT_RF,raw_c)
			t3d.data.import_images([himg,cimg,null],T3D_ORIGIN,0.0,1.0)
		else:
			push_warning("Terrain3D data missing: run docs/design/bake_t3d.py")
	_build_town_decals()

func _build_town_decals():
	# project the town ground textures onto Terrain3D only (render layer 2), avoiding any
	# coplanar geometry / z-fighting with the landscape.
	for i in towns.size():
		var t=towns[i]
		if i>=town_texs.size() or town_texs[i]==null:continue
		var d=Decal.new()
		d.name="TownGround_"+str(t.id)
		d.texture_albedo=town_texs[i]
		d.albedo_mix=1.0
		d.normal_fade=0.0
		d.upper_fade=0.15
		d.lower_fade=0.15
		d.size=Vector3(360.0,16.0,300.0)
		d.position=Vector3(float(t.x),float(t.y)+6.0,float(t.z))
		d.cull_mask=2
		add_child(d)

func _update_terrain_lod(_dt:float, _force:bool=false):
	# Chunks use a uniform high-detail mesh (watertight seams) and are frustum-culled
	# per MeshInstance3D. Hook kept for a future streaming/LOD pass.
	pass

# ---------------- water ----------------
func _make_water(opts:Dictionary)->ShaderMaterial:
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/map_water.gdshader")
	m.set_shader_parameter("height_tex",height_tex)
	m.set_shader_parameter("shore_tex",shore_tex)
	m.set_shader_parameter("cloud_volume",cloud_vol)
	m.set_shader_parameter("cloud_detail",cloud_detail_vol)
	m.set_shader_parameter("wave_grad",load("res://assets/textures/water/water_wave_grad.png"))
	m.set_shader_parameter("map_rect",Vector4(min_x,min_z,1.0/width_m,1.0/height_m))
	for k in opts:
		if !str(k).begins_with("tide_"):m.set_shader_parameter(k,opts[k])
	if opts.mode!=3:m.set_meta("surface_settings",opts)
	cloud_receiver(m)
	water_mats.append(m)
	water_lighting.append(m)
	return m

func _make_water_disc_mesh()->ArrayMesh:
	# Camera-following radial water grid: dense near the viewer for real geometric wave relief,
	# coarse far rings out to the horizon. Displacement/normals are evaluated in world space.
	if water_disc_mesh!=null:return water_disc_mesh
	# Dense inner rings (0.18-0.9m spacing) let contact ripple/wake crests displace real geometry near the camera.
	var radii=[0.0]
	var rr=0.0
	while rr<20.0:
		var step=0.18 if rr<3.0 else (0.28 if rr<6.5 else (0.45 if rr<11.0 else 0.90))
		rr+=step
		radii.append(rr)
	for far_r in [21.5,25.5,30.0,35.0,41.0,48.0,56.0,65.0,76.0,88.0,102.0,118.0,136.0,157.0,181.0,208.0,239.0,275.0,316.0,363.0,417.0,479.0,550.0,632.0,726.0,834.0,958.0,1100.0,1264.0,1452.0,1668.0,1916.0,2200.0,2527.0,2902.0,3333.0,3828.0,4398.0,5050.0,5800.0,6700.0,7800.0,9200.0,11000.0,13500.0,17000.0,22000.0,30000.0]:
		radii.append(far_r)
	var seg=256
	var verts=PackedVector3Array();var norms=PackedVector3Array();var idx=PackedInt32Array()
	verts.append(Vector3.ZERO);norms.append(Vector3.UP)
	var nring=radii.size()-1
	for i in nring:
		var r=float(radii[i+1])
		for sidx in seg:
			var a=TAU*float(sidx)/float(seg)
			verts.append(Vector3(cos(a)*r,0.0,sin(a)*r));norms.append(Vector3.UP)
	# centre fan
	for sidx in seg:
		idx.append(0);idx.append(1+(sidx+1)%seg);idx.append(1+sidx)
	# ring quads
	for i in range(nring-1):
		var o0=1+i*seg;var o1=o0+seg
		for sidx in seg:
			var s1=(sidx+1)%seg
			var a=o0+sidx;var b=o0+s1;var c=o1+sidx;var d2=o1+s1
			idx.append(a);idx.append(c);idx.append(b)
			idx.append(b);idx.append(c);idx.append(d2)
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=norms;arrays[Mesh.ARRAY_INDEX]=idx
	water_disc_mesh=ArrayMesh.new()
	water_disc_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return water_disc_mesh

func _add_water_plane(water_name:String,center_x:float,center_z:float,size_x:float,size_z:float,level:float,mat:Material)->MeshInstance3D:
	var mi=MeshInstance3D.new();mi.name=water_name
	mi.mesh=_make_water_disc_mesh();mi.material_override=mat
	mi.position=Vector3(center_x,level,center_z)
	mi.cast_shadow=0
	mi.layers=8   # excluded from the reflection camera (avoid water reflecting itself)
	add_child(mi)
	water_surface_nodes.append(mi)
	ripples.plane(mat,level,mat.get_meta("surface_settings"))
	return mi

func _nearest_water_level(pos:Vector3)->float:
	var best=float(water_levels["waka"]);var bestd=1e9
	for l in meta.water.lakes:
		var bb=l.get("bbox",[])
		if bb.size()==4:
			var dx=maxf(maxf(float(bb[0])-pos.x,pos.x-float(bb[1])),0.0)
			var dz=maxf(maxf(float(bb[2])-pos.z,pos.z-float(bb[3])),0.0)
			var d=Vector2(dx,dz).length()
			if d<bestd:bestd=d;best=float(l.level)
	var td=maxf(Vector2(pos.x-tarn_center.x,pos.z-tarn_center.y).length()-tarn_radius,0.0)
	if td<bestd:bestd=td;best=float(water_levels["tarn"])
	if bestd>800.0 and height_at(pos.x,pos.z)<float(water_levels["sea"])+30.0:
		best=float(water_levels["sea"])
	return best

func _build_water_reflection()->void:
	if DisplayServer.get_name()=="headless":return
	water_refl_vp=SubViewport.new()
	water_refl_vp.name="WaterReflectionVP"
	water_refl_vp.size=Vector2i(640,360)
	water_refl_vp.own_world_3d=false
	water_refl_vp.transparent_bg=false
	water_refl_vp.msaa_3d=Viewport.MSAA_DISABLED
	water_refl_vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	water_refl_vp.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	add_child(water_refl_vp)
	water_refl_cam=Camera3D.new()
	water_refl_cam.name="WaterReflectionCam"
	water_refl_cam.environment=env
	water_refl_cam.cull_mask=0xFFFFF & ~(4|8|16|(1<<19))   # skip trees/water/Quay interior/glass & terrain cloud shadow overlay in reflection
	water_refl_cam.near=0.05
	water_refl_cam.far=4200.0
	water_refl_vp.add_child(water_refl_cam)
	water_refl_cam.current=true

func _update_water_surface()->void:
	var cam=get_viewport().get_camera_3d()
	if cam==null:return
	var cpos=cam.global_position
	for n in water_surface_nodes:
		if is_instance_valid(n):
			n.position.x=cpos.x;n.position.z=cpos.z
	if water_refl_vp==null or water_refl_cam==null:return
	var vs=get_viewport().get_visible_rect().size
	if vs.x<2.0 or vs.y<2.0:return
	var rsz=Vector2i(maxi(160,int(vs.x*0.42)),maxi(90,int(vs.y*0.42)))
	var xf=cam.global_transform
	var fwd=-xf.basis.z
	var up=xf.basis.y
	var lvl=_nearest_water_level(cpos)
	# 1) whole view frustum above the water horizon while camera is above water -> plane cannot be visible
	var half_v=deg_to_rad(cam.fov)*0.5
	var elev=asin(clampf(fwd.y,-1.0,1.0))
	if cpos.y>lvl+0.2 and elev-half_v>0.02:
		if water_refl_vp.render_target_update_mode!=SubViewport.UPDATE_DISABLED:
			water_refl_vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
		water_refl_hidden_by_pitch=true
		return
	# 2) adaptive schedule: keep texture + refl_vp matched; skip redundant low-value re-renders
	var proj_main=cam.get_camera_projection()
	var size_changed=water_refl_vp.size!=rsz
	var just_visible=water_refl_hidden_by_pitch
	var need=false
	if !water_refl_ready or size_changed or just_visible:
		need=true
	else:
		var pos_d=xf.origin.distance_to(water_refl_cam_xf.origin)
		var ang_d=acos(clampf(fwd.dot(-water_refl_cam_xf.basis.z),-1.0,1.0))
		var fov_d=absf(proj_main[1][1]-water_refl_cam_proj[1][1])
		if pos_d>3.0 or ang_d>0.5 or fov_d>0.15:
			need=true
		else:
			# fast movement/turn: every frame (no lag); walking/turning: every 2nd frame; idle breathing: every 8th frame
			var interval=1 if (pos_d>0.28 or ang_d>0.05) else (2 if (pos_d>0.012 or ang_d>0.003 or fov_d>0.004) else 8)
			water_refl_idle_tick+=1
			need=(water_refl_idle_tick % interval)==0
	if !need:return
	water_refl_hidden_by_pitch=false
	water_refl_ready=true
	water_refl_idle_tick=0
	water_refl_cam_xf=xf
	water_refl_cam_proj=proj_main
	if size_changed:water_refl_vp.size=rsz
	water_refl_frame+=1
	var eye=cpos
	var eye2=Vector3(eye.x,2.0*lvl-eye.y,eye.z)
	var fwd2=Vector3(fwd.x,-fwd.y,fwd.z)
	var up2=Vector3(up.x,-up.y,up.z)
	water_refl_cam.near=maxf(cam.near,0.03);water_refl_cam.far=cam.far;water_refl_cam.fov=cam.fov
	water_refl_cam.look_at_from_position(eye2,eye2+fwd2,up2)
	var proj=water_refl_cam.get_camera_projection()
	var view_xf=water_refl_cam.global_transform.affine_inverse()
	var vp=proj * Projection(view_xf)
	for wm in water_mats:
		wm.set_shader_parameter("refl_vp",vp)
		wm.set_shader_parameter("reflection_ready",1.0)
		if !water_refl_tex_bound:
			wm.set_shader_parameter("reflection_tex",water_refl_vp.get_texture())
	water_refl_tex_bound=true
	water_refl_vp.render_target_update_mode=SubViewport.UPDATE_ONCE

func _build_river_mesh(r:Dictionary,mat:Material)->MeshInstance3D:
	var pts=r.pts;var ys=r.ys;var n=pts.size()
	var hw=float(r.get("half_width",100.0))
	var samples=[]
	# smooth centerline normals + accumulate distance for UV
	var dist=0.0
	for i in n:
		var c=Vector2(float(pts[i][0]),float(pts[i][1]))
		var pv=Vector2(float(pts[maxi(i-1,0)][0]),float(pts[maxi(i-1,0)][1]))
		var nx=Vector2(float(pts[mini(i+1,n-1)][0]),float(pts[mini(i+1,n-1)][1]))
		var dir=nx-pv
		if dir.length()<0.001:dir=Vector2(0,1)
		dir=dir.normalized();var side=Vector2(-dir.y,dir.x)
		if i>0:dist+=c.distance_to(Vector2(float(pts[i-1][0]),float(pts[i-1][1])))
		var y=float(ys[mini(i,ys.size()-1)])
		var w=hw*(0.86+0.14*sin(float(i)*0.09))
		var vl=c+side*w;var vr=c-side*w
		samples.append([Vector3(vl.x,y,vl.y),Vector3(vr.x,y,vr.y),dist])
	var verts=PackedVector3Array();var norms=PackedVector3Array();var uvs=PackedVector2Array();var idx=PackedInt32Array()
	for s in samples:
		var l:Vector3=s[0];var rr:Vector3=s[1];var dd=float(s[2])
		verts.append(l);norms.append(Vector3.UP);uvs.append(Vector2(0.0,dd))
		verts.append(rr);norms.append(Vector3.UP);uvs.append(Vector2(1.0,dd))
	for i in samples.size()-1:
		var a=i*2;var b=a+1;var c=i*2+2;var d2=i*2+3
		idx.append(a);idx.append(c);idx.append(b)
		idx.append(b);idx.append(c);idx.append(d2)
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=norms;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=idx
	var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ripples.river(mat,verts,idx)
	var mi=MeshInstance3D.new();mi.name="River_"+str(r.get("id",""));mi.mesh=mesh;mi.material_override=mat;mi.cast_shadow=0
	add_child(mi)
	return mi

func _build_water():
	ripples=preload("res://scripts/WaterRipples.gd").new()
	add_child(ripples)
	ripples.setup(self)
	# sea: large flat plane clipped by terrain height in the shader
	var sea_mat=_make_water({"mode":1,"sdf_channel":0,"shallow_color":Color("449fae"),"deep_color":Color("0c4a60"),"sand_color":Color("8a887c"),"depth_scale":0.6,"wave_scale":1.0,"tide_amp":0.10,"tide_speed":0.30,"tide_phase":0.7,"shore_softness":0.10})
	_add_water_plane("Water_Sea",50.0,2087.5,42000.0,32000.0,float(water_levels["sea"]),sea_mat)
	# lakes: flat planes at lake level, shaped by signed shore mask + terrain depth
	var lake_cfg={
		"waka":WAKA_WATER,
		"glacier":{"channel":2,"shallow":Color("59a99b"),"deep":Color("175964"),"sand":Color("989688"),"depth":1.08,"tide":0.14,"tide_speed":0.42,"tide_phase":1.8,"shore_softness":0.040,"wave":1.0,"refl":0.92},
		"mist":{"channel":3,"shallow":Color("56a093"),"deep":Color("15505b"),"sand":Color("949284"),"depth":1.08,"tide":0.12,"tide_speed":0.45,"tide_phase":3.4,"shore_softness":0.038,"wave":0.96,"refl":0.92},
	}
	for l in meta.water.lakes:
		var id=str(l.id)
		var cfg=lake_cfg.get(id,lake_cfg["waka"])
		var mat=_make_water({"mode":0,"sdf_channel":int(cfg.channel),"shallow_color":cfg.shallow,"deep_color":cfg.deep,"sand_color":cfg.sand,"depth_scale":float(cfg.depth),"wave_scale":float(cfg.wave),"tide_amp":float(cfg.tide),"tide_speed":float(cfg.tide_speed),"tide_phase":float(cfg.tide_phase),"shore_softness":float(cfg.shore_softness),"reflection_strength":float(cfg.refl)})
		var bb=l.get("bbox",[])
		var x0=0.0;var x1=0.0;var z0=0.0;var z1=0.0
		if bb.size()==4:
			x0=float(bb[0]);x1=float(bb[1]);z0=float(bb[2]);z1=float(bb[3])
		else:
			var minp=Vector2(1e9,1e9);var maxp=Vector2(-1e9,-1e9)
			for p in l.pts:
				minp.x=minf(minp.x,float(p[0]));maxp.x=maxf(maxp.x,float(p[0]));minp.y=minf(minp.y,float(p[1]));maxp.y=maxf(maxp.y,float(p[1]))
			x0=minp.x-600.0;x1=maxp.x+600.0;z0=minp.y-600.0;z1=maxp.y+600.0
		_add_water_plane("Water_"+id,(x0+x1)*.5,(z0+z1)*.5,x1-x0,z1-z0,float(l.level),mat)
	# tarn: flat plane clipped by terrain
	var tarn_mat=_make_water({"mode":2,"sdf_channel":0,"shallow_color":Color("5ea69d"),"deep_color":Color("1a555f"),"sand_color":Color("a8a494"),"depth_scale":1.3,"wave_scale":0.78,"tide_amp":0.055,"tide_speed":0.50,"tide_phase":4.2,"shore_softness":0.035,"tarn_mask":Vector3(tarn_center.x,tarn_center.y,tarn_plane_radius*1.06)})
	var tr=tarn_plane_radius
	_add_water_plane("Water_Tarn",tarn_center.x,tarn_center.y,tr*2.0,tr*2.0,float(water_levels["tarn"]),tarn_mat)
	# rivers: terrain-following ribbons; shader clips to the real carved channel and foam/sand from depth
	for r in meta.water.rivers:
		if !r.has("ys"):
			continue
		var fd=r.get("flow",[1.0,0.0])
		var mat=_make_water({"mode":3,"sdf_channel":4,"shallow_color":Color("82dcd0"),"deep_color":Color("2b9295"),"sand_color":Color("a39b86"),"depth_scale":2.6,"wave_scale":1.0,"flow_dir":Vector2(float(fd[0]),float(fd[1])),"flow_speed":2.6})
		_build_river_mesh(r,mat)
	_build_water_reflection()

# ---------------- roads ----------------
func _road_material(kind:String)->ShaderMaterial:
	if !road_mats.has(kind):
		var m=ShaderMaterial.new()
		# current Quay-style procedural road material (old map_road shader/textures kept untouched)
		m.shader=preload("res://shaders/road_current.gdshader")
		m.set_shader_parameter("mode",int(ROAD_MODE.get(kind,0)))
		cloud_receiver(m)
		road_mats[kind]=m
	return road_mats[kind]

func _is_town_gateway(id:String)->bool:
	return id in ["lakeside_s","lakeside_n","tussock_s","tussock_ne","southfield_n","southfield_s"]

# The lakeside walking track crosses several narrow angled alleys. Clipping by
# just the first centre vertex leaves the leading edge of a strip over the kerb.
func _trail_hits_paving(a:Dictionary,b:Dictionary)->bool:
	if minf(a.c.x,b.c.x)>2. or maxf(a.c.x,b.c.x)< -514.:return false
	if minf(a.c.z,b.c.z)>162. or maxf(a.c.z,b.c.z)< -274.:return false
	var count=maxi(1,ceili(a.c.distance_to(b.c)))
	for i in count+1:
		var t=float(i)/count
		for part in ["l","c","r"]:
			var p:Vector3=a[part].lerp(b[part],t)
			if is_lido_paved(p.x,p.z):return true
	return false

func _build_roads():
	for r in roads:
		var kind=str(r.kind)
		var half=float(ROAD_HALF.get(kind,3.0))
		var pts=r.pts
		var n=pts.size()
		var gate_start=_is_town_gateway(str(r.get("start","")))
		var gate_end=_is_town_gateway(str(r.get("end","")))
		var total_len=0.0
		for i in range(1,n):
			total_len+=Vector2(float(pts[i][0])-float(pts[i-1][0]),float(pts[i][2])-float(pts[i-1][2])).length()
		var bridge=[];bridge.resize(n);bridge.fill(false)
		for br in r.get("bridge_ranges",[]):
			var i0=int(br[0]);var i1=int(br[1])
			for k in range(maxi(i0,0),mini(i1,n-1)+1):bridge[k]=true
		var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows=[];var dist=0.0
		var lift=0.10 if kind!="trail" else 0.22
		var trail=kind=="trail"
		for i in n:
			var p=Vector3(float(pts[i][0]),float(pts[i][1]),float(pts[i][2]))
			var prevp=Vector3(float(pts[maxi(i-1,0)][0]),0,float(pts[maxi(i-1,0)][2]))
			var nextp=Vector3(float(pts[mini(i+1,n-1)][0]),0,float(pts[mini(i+1,n-1)][2]))
			var tan=nextp-prevp
			if tan.length()<.001:tan=Vector3(0,0,1)
			tan=tan.normalized()
			var side=Vector3(-tan.z,0,tan.x)
			if i>0:dist+=Vector2(p.x-prevp.x,p.z-prevp.z).length()
			# town gateways: taper the ribbon down to the town main street width and flush height,
			# so the ribbon merges into the town decal street instead of ending as a wide blunt cap
			var gt=0.0
			if gate_start:gt=maxf(gt,clampf(1.0-dist/38.0,0.0,1.0))
			if gate_end:gt=maxf(gt,clampf(1.0-(total_len-dist)/38.0,0.0,1.0))
			gt=gt*gt*(3.0-2.0*gt)
			var half_row=lerpf(half,TOWN_STREET_HALF,gt) if not trail else half
			var lift_row=lerpf(lift,0.032,gt) if not trail else lift
			var lx=p.x+side.x*half_row;var lz=p.z+side.z*half_row
			var rx=p.x-side.x*half_row;var rz=p.z-side.z*half_row
			var lv:Vector3;var cv:Vector3;var rv:Vector3
			var lc:Vector3;var cc:Vector3;var rc:Vector3
			if trail:
				# walking trails drape on the natural terrain
				var hl=height_at(lx,lz)+lift;var hc=height_at(p.x,p.z)+lift;var hr=height_at(rx,rz)+lift
				lv=Vector3(lx,hl,lz);cv=Vector3(p.x,hc,p.z);rv=Vector3(rx,hr,rz)
				lc=Vector3(lx,hl-.16,lz);cc=Vector3(p.x,hc-.16,p.z);rc=Vector3(rx,hr-.16,rz)
			else:
				# horizontal road deck across the road width at the graded profile height;
				# bridges use the same deck at their arched height (no lateral tilt on hillsides)
				var yv=p.y+lift_row-.06
				lv=Vector3(lx,yv,lz);cv=Vector3(p.x,yv,p.z);rv=Vector3(rx,yv,rz)
				var yc=p.y-.06
				lc=Vector3(lx,yc,lz);cc=Vector3(p.x,yc,p.z);rc=Vector3(rx,yc,rz)
			rows.append({"l":lv,"c":cv,"r":rv,"cl":lc,"cc":cc,"cr":rc,"dist":dist})
		var faces=PackedVector3Array()
		for i in n-1:
			var a=rows[i];var b=rows[i+1]
			if trail and _trail_hits_paving(a,b):continue
			var u0=float(a["dist"]);var u1=float(b["dist"])
			for strip in [[a["l"],b["l"],a["c"],b["c"],0.0,0.5],[a["c"],b["c"],a["r"],b["r"],0.5,1.0]]:
				var al:Vector3=strip[0];var bl:Vector3=strip[1];var ac:Vector3=strip[2];var bc:Vector3=strip[3]
				var ua:float=strip[4];var ub:float=strip[5]
				var tris=[[al,bl,ac,Vector2(ua,u0),Vector2(ua,u1),Vector2(ub,u0)],[ac,bl,bc,Vector2(ub,u0),Vector2(ua,u1),Vector2(ub,u1)]]
				for tri in tris:
					var p0:Vector3=tri[0];var p1:Vector3=tri[1];var p2:Vector3=tri[2]
					var uv0:Vector2=tri[3];var uv1:Vector2=tri[4];var uv2:Vector2=tri[5]
					for k in 3:
						st.set_normal(Vector3.UP);st.set_uv([uv0,uv1,uv2][k]);st.add_vertex([p0,p1,p2][k])
			if kind!="trail":
				for strip in [[a["cl"],b["cl"],a["cc"],b["cc"]],[a["cc"],b["cc"],a["cr"],b["cr"]]]:
					var al:Vector3=strip[0];var bl:Vector3=strip[1];var ac:Vector3=strip[2];var bc:Vector3=strip[3]
					for tri in [[al,bl,ac],[ac,bl,bc]]:
						var p0:Vector3=tri[0];var p1:Vector3=tri[1];var p2:Vector3=tri[2]
						if (p1-p0).cross(p2-p0).y>0.0:
							faces.append(p0);faces.append(p2);faces.append(p1)
						else:
							faces.append(p0);faces.append(p1);faces.append(p2)
		var mi=MeshInstance3D.new()
		mi.name="Road_"+str(r.name).substr(0,2)
		mi.mesh=st.commit();mi.material_override=_road_material(kind);mi.cast_shadow=0
		add_child(mi)
		if kind!="trail" and faces.size()>=3:
			var body=StaticBody3D.new();body.name="RoadHit_"+str(r.name).substr(0,2);body.collision_layer=1;body.collision_mask=0;add_child(body)
			var cs=CollisionShape3D.new();var shape=ConcavePolygonShape3D.new();shape.set_faces(faces);cs.shape=shape;body.add_child(cs)

	_build_junctions()
	_build_bridges()
	_build_lakeside_main_street()

func _catmull(p0:Vector2,p1:Vector2,p2:Vector2,p3:Vector2,t:float)->Vector2:
	var t2=t*t;var t3=t2*t
	return 0.5*((2.0*p1)+(-p0+p2)*t+(2.0*p0-5.0*p1+4.0*p2-p3)*t2+(-p0+3.0*p1-3.0*p2+p3)*t3)

func _build_lakeside_main_street():
	# High-resolution asphalt overlay for Lakeside's main street (replaces the blurry decal street
	# between the two town gateways). Width 9 m, same shader/lift as the tapered highway ribbon
	# that connects at both ends; visual only, the town pad collision + humps remain authoritative.
	if towns.is_empty():return
	var t=towns[0]
	if str(t.id)!="lakeside":return
	var pad_y=float(t.y)
	var raw=[Vector2(0.0,87.5),Vector2(0.0,27.5),Vector2(0.0,-32.5),Vector2(0.0,-92.5),Vector2(0.0,-167.5)]
	# smooth Catmull-Rom samples through the existing street control points
	var ctrl=[raw[0]*2.0-raw[1]]+raw+[raw[-1]*2.0-raw[-2]]
	var dense=[]
	for i in range(1,ctrl.size()-2):
		var n=16
		for k in n:
			dense.append(_catmull(ctrl[i-1],ctrl[i],ctrl[i+1],ctrl[i+2],float(k)/float(n)))
	dense.append(raw[-1])
	var half=4.5
	var lift=0.032
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows=[];var dist=0.0
	for i in dense.size():
		var p2=dense[i]
		var prev=dense[maxi(i-1,0)];var nxt=dense[mini(i+1,dense.size()-1)]
		var tan=nxt-prev
		if tan.length()<.001:tan=Vector2(0.0,-1.0)
		tan=tan.normalized()
		var side=Vector2(-tan.y,tan.x)
		if i>0:dist+=p2.distance_to(dense[i-1])
		var y=pad_y+lift
		rows.append({"l":Vector3(p2.x+side.x*half,y,p2.y+side.y*half),"c":Vector3(p2.x,y,p2.y),"r":Vector3(p2.x-side.x*half,y,p2.y-side.y*half),"dist":dist})
	for i in dense.size()-1:
		var a=rows[i];var b=rows[i+1]
		var u0=float(a["dist"]);var u1=float(b["dist"])
		for strip in [[a["l"],b["l"],a["c"],b["c"],0.0,0.5],[a["c"],b["c"],a["r"],b["r"],0.5,1.0]]:
			var al:Vector3=strip[0];var bl:Vector3=strip[1];var ac:Vector3=strip[2];var bc:Vector3=strip[3]
			var ua:float=strip[4];var ub:float=strip[5]
			for tri in [[al,bl,ac,Vector2(ua,u0),Vector2(ua,u1),Vector2(ub,u0)],[ac,bl,bc,Vector2(ub,u0),Vector2(ua,u1),Vector2(ub,u1)]]:
				var p0:Vector3=tri[0];var p1:Vector3=tri[1];var p2:Vector3=tri[2]
				var uv0:Vector2=tri[3];var uv1:Vector2=tri[4];var uv2:Vector2=tri[5]
				for k in 3:
					st.set_normal(Vector3.UP);st.set_uv([uv0,uv1,uv2][k]);st.add_vertex([p0,p1,p2][k])
	var mi=MeshInstance3D.new()
	mi.name="LakesideMainStreet"
	mi.mesh=st.commit();mi.material_override=_road_material("highway");mi.cast_shadow=0
	add_child(mi)

func _junction_material()->ShaderMaterial:
	if not road_mats.has("__junction"):
		var m=ShaderMaterial.new()
		m.shader=preload("res://shaders/road_current.gdshader")
		m.set_shader_parameter("mode",5)
		cloud_receiver(m)
		road_mats["__junction"]=m
	return road_mats["__junction"]

func _build_junctions():
	for j in road_junctions:
		var rad=float(j.get("radius",0.0))
		if rad<=0.0:continue
		var cx=float(j.get("x",0.0));var cy=float(j.get("y",0.0));var cz=float(j.get("z",0.0))
		var seg=44
		# visual pad slightly above the road ribbons (which sit at ground + 0.07)
		var top=cy+0.105
		var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in seg:
			var a0=float(i)/float(seg)*TAU;var a1=float(i+1)/float(seg)*TAU
			var p0=Vector3(cx+cos(a0)*rad,top,cz+sin(a0)*rad)
			var p1=Vector3(cx+cos(a1)*rad,top,cz+sin(a1)*rad)
			var c=Vector3(cx,top,cz)
			for v in [c,p0,p1]:
				st.set_normal(Vector3.UP);st.set_uv(Vector2(0.5,0.0));st.add_vertex(v)
		var mi=MeshInstance3D.new();mi.name="Junction_"+str(j.get("id",""));mi.mesh=st.commit();mi.material_override=_junction_material();mi.cast_shadow=0;add_child(mi)
		# flat collision pad at ground height
		var faces=PackedVector3Array()
		for i in seg:
			var a0=float(i)/float(seg)*TAU;var a1=float(i+1)/float(seg)*TAU
			faces.append(Vector3(cx,cy,cz));faces.append(Vector3(cx+cos(a1)*rad,cy,cz+sin(a1)*rad));faces.append(Vector3(cx+cos(a0)*rad,cy,cz+sin(a0)*rad))
		var body=StaticBody3D.new();body.name="JunctionHit_"+str(j.get("id",""));body.collision_layer=1;body.collision_mask=0;add_child(body)
		var cs=CollisionShape3D.new();var shape=ConcavePolygonShape3D.new();shape.set_faces(faces);cs.shape=shape;body.add_child(cs)

func _beam(parent:Node3D,p0:Vector3,p1:Vector3,sz:Vector2,col:String,collide:bool=false)->void:
	var d=p1-p0;var L=d.length()
	if L<0.02:return
	var mid=(p0+p1)*.5
	var basis=Basis.looking_at(d.normalized(),Vector3.UP)
	var g=Node3D.new();parent.add_child(g);g.transform=Transform3D(basis,mid)
	G.box(g,Vector3.ZERO,Vector3(sz.x,sz.y,L+0.04),col)
	if collide:
		var b=StaticBody3D.new();b.collision_layer=32;b.collision_mask=0;g.add_child(b)
		var cs=CollisionShape3D.new();var bs=BoxShape3D.new();bs.size=Vector3(sz.x+0.08,sz.y+0.1,L+0.04);cs.shape=bs;b.add_child(cs)

func _build_bridges():
	for r in roads:
		var kind=str(r.kind)
		if kind=="trail":continue
		var half=float(ROAD_HALF.get(kind,3.0))
		var brs=r.get("bridges",[])
		for br in brs:
			var pts=br.get("pts",[])
			if pts.size()<2:continue
			var bg=G.group(self,Vector3.ZERO);bg.name="Bridge_"+str(r.name).substr(0,2)
			var n=pts.size()
			var left=[];var right=[];var center=[]
			for i in n:
				var p=Vector3(float(pts[i][0]),float(pts[i][1]),float(pts[i][2]))
				center.append(p)
				var pp=Vector3(float(pts[maxi(i-1,0)][0]),0,float(pts[maxi(i-1,0)][2]))
				var np=Vector3(float(pts[mini(i+1,n-1)][0]),0,float(pts[mini(i+1,n-1)][2]))
				var tan=np-pp
				if tan.length()<.001:tan=Vector3(0,0,1)
				tan=tan.normalized()
				var side=Vector3(-tan.z,0,tan.x)
				var rail_off=half+0.28
				left.append(p+side*rail_off+Vector3(0,0.04,0))
				right.append(p-side*rail_off+Vector3(0,0.04,0))
			var arc=[0.0]
			for i in range(1,n):arc.append(arc[-1]+Vector2(center[i].x-center[i-1].x,center[i].z-center[i-1].z).length())
			var total=arc[-1]
			# continuous steel rails + posts along both edges
			for side_pts in [left,right]:
				for i in range(n-1):
					_beam(bg,side_pts[i]+Vector3(0,0.82,0),side_pts[i+1]+Vector3(0,0.82,0),Vector2(0.14,0.16),"8e918b",true)
					_beam(bg,side_pts[i]+Vector3(0,0.42,0),side_pts[i+1]+Vector3(0,0.42,0),Vector2(0.09,0.10),"7a7d78",false)
				var next_post=0.0
				for i in n:
					if arc[i]>=next_post-0.01 or i==n-1:
						var q=side_pts[i]
						G.box(bg,q+Vector3(0,0.42,0),Vector3(0.16,0.98,0.16),"757973")
						next_post=arc[i]+3.6
			# piers under long spans + concrete caps
			var pier_n=maxi(1,int(floor(total/15.0))) if total>=8.0 else 0
			if total>=8.0 and total<24.0:pier_n=1
			var last_s=-1e9
			for k in range(pier_n):
				var s=total*(float(k)+1.0)/float(pier_n+1)
				if s-last_s<3.0:continue
				last_s=s
				var i=0
				while i<n-1 and arc[i+1]<s:i+=1
				var f=clampf((s-arc[i])/maxf(arc[i+1]-arc[i],0.001),0.0,1.0)
				var p0=center[i].lerp(center[i+1],f)
				var tan=Vector3(center[i+1].x-center[i].x,0,center[i+1].z-center[i].z)
				if tan.length()<.001:tan=Vector3(0,0,1)
				tan=tan.normalized()
				var yaw=atan2(tan.x,tan.z)
				var bed=height_at(p0.x,p0.z)-1.2
				var deck_bot=p0.y-0.06
				if deck_bot-bed>0.8:
					var pg=Node3D.new();bg.add_child(pg);pg.position=Vector3(p0.x,0,p0.z);pg.rotation.y=yaw
					# cap beam across the deck
					G.box(pg,Vector3(0,deck_bot-0.22,0),Vector3(half*2.0+0.5,0.42,1.5),"8b887d")
					# pier column(s) down to the riverbed
					var ch=deck_bot-0.42-bed
					if ch>0.3:
						G.box(pg,Vector3(0,bed+ch*0.5,0),Vector3(1.55,ch,1.15),"827f74")
			# abutments at both ends
			for ei in [0,n-1]:
				var p=center[ei]
				var q=center[mini(1,n-1)] if ei==0 else center[maxi(0,n-2)]
				var tan=Vector3(p.x-q.x,0,p.z-q.z)
				if tan.length()<.001:tan=Vector3(0,0,1)
				tan=tan.normalized()
				var ag=Node3D.new();bg.add_child(ag)
				var out=0.7 if ei==0 else -0.7
				ag.position=Vector3(p.x,0,p.z)+tan*out
				ag.rotation.y=atan2(tan.x,tan.z)
				G.box(ag,Vector3(0,p.y-0.85,0),Vector3(half*2.0+0.9,1.45,1.5),"999587")

# ---------------- POI props & signs ----------------
func _sign_post(pos:Vector3, title:String, sub:String, kind:String):
	var g=G.group(self,Vector3(pos.x,pos.y,pos.z))
	var y=0.0
	if kind=="major":
		G.box(g,Vector3(0,1.5,0),Vector3(.15,3.0,.15),"4b3d32")
		G.box(g,Vector3(0,2.85,0),Vector3(2.6,1.25,.12),"efeee3")
		G.box(g,Vector3(0,2.85,.07),Vector3(2.46,1.11,.03),"2b5d4b")
		var l=G.sign_text(g,Vector3(0,2.85,.095),title,"f8f3e4",.30)
		l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		l.outline_size=6;l.outline_modulate=Color("18241f");l.no_depth_test=true;l.visibility_range_end=420.
		if sub!="":
			var s=G.sign_text(g,Vector3(0,2.28,.095),sub,"ecd9b5",.16)
			s.billboard=BaseMaterial3D.BILLBOARD_ENABLED;s.outline_size=4;s.outline_modulate=Color("18241f");s.no_depth_test=true;s.visibility_range_end=300.
	else:
		var col="e0a45c" if kind=="event" else "3f7a5a"
		G.box(g,Vector3(0,.75,0),Vector3(.09,1.5,.09),"4b3d32")
		G.box(g,Vector3(0,1.42,0),Vector3(1.15,.42,.06),"f0eee2")
		G.box(g,Vector3(0,1.42,.045),Vector3(1.05,.34,.02),col)
		var l=G.sign_text(g,Vector3(0,1.42,.07),title,"1c2823",.17)
		l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.no_depth_test=true;l.visibility_range_end=160.
		if sub!="":
			var s=G.sign_text(g,Vector3(0,.45,0),sub,"f3e7cd",.12)
			s.billboard=BaseMaterial3D.BILLBOARD_ENABLED;s.outline_size=4;s.outline_modulate=Color("18241f");s.no_depth_test=true;s.visibility_range_end=110.
	return g

func _camp(pos:Vector3,title:String):
	var g=G.group(self,pos)
	# RV pad
	G.box(g,Vector3(0,.07,0),Vector3(11,.12,5.2),"a3a594")
	G.box(g,Vector3(0,.14,0),Vector3(10.8,.04,5.0),"c9c7ae")
	G.box(g,Vector3(-4.5,.16,-2.2),Vector3(.16,.05,4.6),"f1ead8");G.box(g,Vector3(4.5,.16,-2.2),Vector3(.16,.05,4.6),"f1ead8")
	# tents
	for i in 3:
		var tx=-4.5+i*3.2;var tz=4.5+0.6*sin(i*2.1)
		var t=G.group(g,Vector3(tx,.9,tz))
		var m=G.cyl(t,Vector3.ZERO,.95,1.7,"d7ae6e" if i!=1 else "6f9a7c",.05,4)
		m.rotation.y=PI/4
		G.box(t,Vector3(0,-.8,0),Vector3(.2,.15,.2),"3a3d32")
	# fire pit
	G.cyl(g,Vector3(3.4,.16,3.5),1.1,.08,"77766d")
	for k in 5:
		var a=k*TAU/5
		G.cyl(g,Vector3(3.4+cos(a)*.8,.23,3.5+sin(a)*.8),.18,.28,"6f6b5f")
	G.box(g,Vector3(3.4,.42,3.5),Vector3(.8,.12,.12),"513a2e")
	# picnic table
	G.box(g,Vector3(-3.2,.55,4.2),Vector3(2.0,.12,.75),"9a7b52")
	G.box(g,Vector3(-3.2,.32,4.2),Vector3(2.0,.1,.35),"7f6444")
	for sx in [-.8,.8]:G.box(g,Vector3(-3.2+sx,.28,4.2),Vector3(.12,.5,.7),"604a32")
	# sign (world position beside the camp pad; previously queued at the map origin)
	_sign_post(Vector3(pos.x+6.0,height_at(pos.x+6.0,pos.z-2.3),pos.z-2.3),title,"CAMP","camp")

func _ruin(pos:Vector3,title:String,seed_:int):
	var rng=RandomNumberGenerator.new();rng.seed=seed_
	var g=G.group(self,pos)
	# broken walls
	for i in 3:
		var ang=rng.randf_range(-.5,.5)+i*PI/2
		var w=G.group(g,Vector3(rng.randf_range(-2.2,2.2),0,rng.randf_range(-2.2,2.2)))
		w.rotation.y=ang
		var h=rng.randf_range(1.0,2.3)
		G.box(w,Vector3(0,h*.5,0),Vector3(rng.randf_range(2.4,4.2),h,.28),"8a7d6b")
		G.box(w,Vector3(.5,h+.05,0),Vector3(1.2,.16,.32),"6d5d4d")
		# collision
		var rw=G.wall(w,Vector3(0,h*.5,0),Vector3(2.8,h,.3));rw.collision_layer=32
	# fallen beams/crates/barrels
	G.box(g,Vector3(1.5,.35,1.2),Vector3(2.8,.18,.2),"6b5038").rotation.y=.6
	G.box(g,Vector3(1.5,.65,1.0),Vector3(2.8,.18,.2),"6b5038").rotation.y=.7
	G.box(g,Vector3(-2.0,.5,-1.2),Vector3(1.15,1.0,1.15),"ab7046")
	G.cyl(g,Vector3(2.5,.5,-1.5),.34,.9,"3d7a75")
	_sign_post(Vector3(pos.x+4.0,height_at(pos.x+4.0,pos.z+2.2),pos.z+2.2),title,"RUIN","ruin")

func _build_pois():
	var idx=0
	for p in pois:
		idx+=1
		var pos=Vector3(float(p.x),float(p.y),float(p.z))
		var kind=str(p.get("kind",""))
		var nm=str(p.get("name",""))
		if kind=="major":
			if p.id=="glacier_pier":
				# small timber jetty and boat shed at the glacier lake pier
				var g=G.group(self,pos)
				G.box(g,Vector3(0,.15,0),Vector3(12,.3,7),"c9b894")
				G.box(g,Vector3(0,.32,0),Vector3(11,.06,6),"d9c7a3")
				G.box(g,Vector3(-4.8,1.7,1.8),Vector3(3.2,2.6,2.8),"886a4d");G.box(g,Vector3(-4.8,3.12,1.8),Vector3(3.8,.22,3.3),"4e5b55")
				var hw=G.wall(g,Vector3(-4.8,1.7,1.8),Vector3(3.2,2.6,2.8));hw.collision_layer=32
				G.box(g,Vector3(5,.12,-3.8),Vector3(2.6,1.4,1.7),"9c6d4a");G.box(g,Vector3(5,1.0,-3.8),Vector3(2.9,.15,2.0),"4c4b42")
				_sign_post(pos+Vector3(-7,0,-4),nm,"GLACIER PIER","major")
			elif p.id=="rainforest_hut":
				var g=G.group(self,pos)
				G.box(g,Vector3(0,.18,0),Vector3(10,.32,8),"8f7f6b")
				G.box(g,Vector3(-1.4,1.65,0),Vector3(5.2,2.7,4.0),"7e644b")
				G.box(g,Vector3(-1.4,3.15,0),Vector3(6.0,.22,4.8),"3e5f4d")
				var hw2=G.wall(g,Vector3(-1.4,1.65,0),Vector3(5.2,2.7,4.0));hw2.collision_layer=32
				G.box(g,-Vector3(1.6,.9,-1.1),Vector3(2.0,1.0,2.2),"6a5540")
				G.box(g,Vector3(3.3,1.5,1.4),Vector3(.16,3.0,.16),"4b3d32")
				_sign_post(pos+Vector3(4.2,0,-3.4),nm,"RAINFOREST HUT","major")
			elif p.id=="cloud_pass":
				# gate pylons & sign at the story pass
				var g=G.group(self,pos)
				for sx in [-4.2,4.2]:
					G.box(g,Vector3(sx,2.2,0),Vector3(1.0,4.4,1.0),"6d6658")
					G.box(g,Vector3(sx,4.45,0),Vector3(1.35,.25,1.35),"d79a5a")
				G.box(g,Vector3(0,4.9,0),Vector3(9.4,.45,.45),"4b3d32")
				G.box(g,Vector3(0,4.9,0),Vector3(7.2,1.0,.16),"efeee3")
				G.box(g,Vector3(0,4.9,.09),Vector3(7.0,.86,.03),"2a5b4b")
				var l=G.sign_text(g,Vector3(0,4.9,.12),"云脊垭口  ·  CLOUD PASS","f8f3e4",.44)
				l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.outline_size=6;l.no_depth_test=true;l.visibility_range_end=700.
				var s=G.sign_text(g,Vector3(0,3.7,0),"下一张地图 · 剧情解锁","e6c38d",.24)
				s.billboard=BaseMaterial3D.BILLBOARD_ENABLED;s.outline_size=5;s.no_depth_test=true;s.visibility_range_end=500.
				_sign_post(pos+Vector3(-6.5,0,2.0),"云脊垭口","CLOUD PASS","major")
			elif p.id=="south_ferry":
				pass # ferry terminal handled inside Southfield town
			else:
				_sign_post(pos,nm,str(p.get("en","")),"major")
		elif kind=="camp":
			_camp(pos,nm)
		elif kind=="ruin":
			_ruin(pos,nm,idx*97+13)
		elif kind=="event":
			_sign_post(pos,nm,str(p.get("en","")),"event")
		# halo/water/other POIs get no world prop

# ---------------- vegetation ----------------
func _add_batch(k:String,pos:Vector3,size:Vector3,col:Color,basis:Basis=Basis.IDENTITY):
	if is_lido_paved(pos.x,pos.z) or waka_shore.replaces(pos):return
	if !_batch.has(k):_batch[k]=[]
	_batch[k].append([Transform3D(basis*Basis.from_scale(size),pos),col])

func _flush_batches():
	for k in _batch:
		if !_meshes.has(k):continue
		var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=_meshes[k]
		mm.instance_count=_batch[k].size()
		for i in mm.instance_count:
			var a=_batch[k][i];mm.set_instance_transform(i,a[0]);mm.set_instance_color(i,a[1])
		var node=MultiMeshInstance3D.new();node.multimesh=mm;node.name="Veg_"+k;node.layers=1
		if k in ["flax","ponga","cabbage_top"]:node.cast_shadow=0
		add_child(node)
	_batch.clear()

func _ponga_mesh()->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gen=RandomNumberGenerator.new();gen.seed=4207
	for f in 9:
		var a=f*TAU/9.+gen.randf_range(-.18,.18)
		var dir=Vector3(cos(a),0.,sin(a));var side=Vector3(-dir.z,0.,dir.x)
		var length=gen.randf_range(1.15,1.65)
		var prev_l=Vector3.ZERO;var prev_r=Vector3.ZERO
		for i in range(1,6):
			var t=float(i)/5.
			var c=dir*(length*t)+Vector3.UP*(sin(t*PI*.58)*.62-t*t*.66)
			var hw=sin(t*PI)*.19*(1.-.18*t)
			var l=c-side*hw;var r=c+side*hw
			if i==1:prev_l=dir*.04+Vector3.UP*.04;prev_r=prev_l
			var n=(Vector3.UP*.72+dir*.28).normalized()
			for v in [prev_l,prev_r,l,l,prev_r,r]:st.set_normal(n);st.add_vertex(v)
			prev_l=l;prev_r=r
	return st.commit()

func _cabbage_mesh()->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gen=RandomNumberGenerator.new();gen.seed=9901
	for i in 26:
		var a=i*TAU/26.+gen.randf_range(-.2,.2)
		var dir=Vector3(cos(a),0.,sin(a));var side=Vector3(-dir.z,0.,dir.x)
		var tilt=gen.randf_range(.25,1.05);var length=gen.randf_range(.85,1.45)
		var tip=dir*(sin(tilt)*length)+Vector3.UP*(cos(tilt)*length*.92)
		var mid=tip*.48+dir*.09;var w=.065+gen.randf_range(-.015,.015)
		var n=(Vector3.UP*.4+dir*.6).normalized();var bl=side*w
		for v in [Vector3(0,.02,0),bl,mid,Vector3(0,.02,0),mid,-bl,mid,tip,bl*.25,mid,-bl*.25,tip]:
			st.set_normal(n);st.add_vertex(v)
	return st.commit()

func _flax_mesh()->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gen=RandomNumberGenerator.new();gen.seed=5513
	for i in 18:
		var a=gen.randf_range(-PI,PI);var dir=Vector3(cos(a),0.,sin(a));var side=Vector3(-dir.z,0.,dir.x)
		var length=gen.randf_range(.8,1.35);var lean=gen.randf_range(.15,.55);var base=dir*gen.randf_range(.02,.16)
		var n=(Vector3.UP*.65+dir*.35).normalized();var prev_l=base;var prev_r=base
		for k in range(1,5):
			var t=float(k)/4.
			var c=base+dir*(lean*length*t*t)+Vector3.UP*(length*t*(1.-.16*lean))
			var hw=.05*(1.-.88*t);var l=c-side*hw;var r=c+side*hw
			for v in [prev_l,prev_r,l,l,prev_r,r]:st.set_normal(n);st.add_vertex(v)
			prev_l=l;prev_r=r
	return st.commit()

func _load_glb_mesh(path:String)->Mesh:
	if !ResourceLoader.exists(path):return null
	var sc=load(path)
	if sc==null:return null
	var inst=sc.instantiate()
	var mesh:Mesh=null
	for n in inst.find_children("*","MeshInstance3D",true,false):
		mesh=n.mesh;break
	inst.free()
	return mesh

# Register cloud-shadow-capable ShaderMaterials (trees, far LODs, planters, Quay buildings,
# props) with the shared cloud weather uniforms. Runs once after all world nodes are built.
func _register_cloud_shadow_materials()->void:
	for n in find_children("*","GeometryInstance3D",true,false):
		var mats:Array=[]
		if n is MeshInstance3D:
			if n.material_override!=null:mats.append(n.material_override)
			if n.mesh!=null:
				for si in n.mesh.get_surface_count():mats.append(n.mesh.surface_get_material(si))
		elif n is MultiMeshInstance3D:
			if n.material_override!=null:mats.append(n.material_override)
			if n.multimesh!=null and n.multimesh.mesh!=null:
				for si in n.multimesh.mesh.get_surface_count():mats.append(n.multimesh.mesh.surface_get_material(si))
		for m in mats:
			if m is ShaderMaterial:
				var sm:ShaderMaterial=m
				var sh=sm.shader
				if sh==null:continue
				var path:String=str(sh.resource_path)
				if path in CLOUD_SHADOW_SHADERS:
					var id:int=sm.get_instance_id()
					if _cloud_registered.has(id):continue
					_cloud_registered[id]=true
					cloud_receiver(sm)

# ---------------- blue-noise forest layout helpers ----------------
func _load_forest_blue_noise()->void:
	if blue_noise.size()>=BN_SIZE*BN_SIZE*2:return
	var path:="res://data/noise/blue_noise_256.bin"
	if FileAccess.file_exists(path):
		var b:=FileAccess.get_file_as_bytes(path)
		if b.size()>=BN_SIZE*BN_SIZE*2:blue_noise=b

func _bn_rank(gx:int,gz:int,ox:int=0,oz:int=0)->float:
	if blue_noise.size()>=BN_SIZE*BN_SIZE*2:
		var x:=posmod(gx+ox,BN_SIZE);var z:=posmod(gz+oz,BN_SIZE)
		var i:=(z*BN_SIZE+x)*2
		return float(int(blue_noise[i]) | (int(blue_noise[i+1])<<8))/65535.0
	# fallback: deterministic hash if the baked rank texture is missing
	return fposmod(sin(float(gx+ox)*12.9898+float(gz+oz)*78.233)*43758.5453,1.0)

func _cell_hash01(gx:int,gz:int,seed_:int)->float:
	return fposmod(sin(float(gx)*127.1+float(gz)*311.7+float(seed_)*74.7)*43758.5453,1.0)

func _tree_spacing_radius(key:String,h:float)->float:
	if key.begins_with("fir_tall"):return 2.05+0.025*clampf(h-8.0,0.0,7.0)
	if key.begins_with("pine_small"):return 1.75+0.018*clampf(h-4.0,0.0,6.0)
	if key.begins_with("fir_small"):return 1.15+0.04*clampf(h-1.5,0.0,4.0)
	return 1.2

func _forest_spacing_ok(spatial:Dictionary,x:float,z:float,radius:float)->bool:
	const CS:=10.0
	var cx:=int(floor(x/CS));var cz:=int(floor(z/CS))
	for oz in range(-1,2):
		for ox in range(-1,2):
			var key:=Vector2i(cx+ox,cz+oz)
			if !spatial.has(key):continue
			for rec in spatial[key]:
				var dx:=x-float(rec[0]);var dz:=z-float(rec[1]);var rr:=radius+float(rec[2])
				if dx*dx+dz*dz<rr*rr:return false
	return true

func _forest_spacing_add(spatial:Dictionary,x:float,z:float,radius:float)->void:
	var key:=Vector2i(int(floor(x/10.0)),int(floor(z/10.0)))
	if !spatial.has(key):spatial[key]=[]
	spatial[key].append([x,z,radius])

func _build_vegetation():
	# materials / meshes
	var foliage=StandardMaterial3D.new();foliage.vertex_color_use_as_albedo=true;foliage.roughness=.92;foliage.cull_mode=BaseMaterial3D.CULL_DISABLED
	_meshes["ponga"]=_ponga_mesh();_meshes["cabbage_top"]=_cabbage_mesh();_meshes["flax"]=_flax_mesh()
	for k in ["ponga","cabbage_top","flax"]:_meshes[k].surface_set_material(0,foliage)
	var cyl=CylinderMesh.new();cyl.height=1.;cyl.top_radius=.44;cyl.bottom_radius=.5;cyl.radial_segments=6;cyl.material=StandardMaterial3D.new();cyl.material.albedo_color=Color("6a5846")
	_meshes["trunk"]=cyl
	# ---- blue-noise forest distribution ----
	# Base forest & understory: one jittered 16 m candidate cell per blue-noise rank sample;
	# thresholds are the old seeded density probabilities scaled to the cell candidate count,
	# so overall density/gates stay familiar but clumps/voids are replaced by blue-noise spacing.
	# Grove stands: local 6 m candidate cells inside each stand ellipse are ranked by
	# blue-noise/density (denser core, feathered irregular edge) and the best valid "want"
	# points are kept; a spatial hash enforces species/height-based minimum spacing.
	_load_forest_blue_noise()
	var rng=RandomNumberGenerator.new();rng.seed=20261226
	var tree_batches={}
	for key in PolyTrees.SPRITES:tree_batches[key]=PackedVector4Array()
	var forest_spatial={}
	var total=0;var young=0;var grove_total=0
	var cell:=16.0
	var bx0:=int(floor((min_x+150.0)/cell));var bx1:=int(floor((max_x-150.0)/cell))
	var bz0:=int(floor((min_z+150.0)/cell));var bz1:=int(floor((max_z-150.0)/cell))
	var map_area:=maxf(1.0,(max_x-min_x-300.0)*(max_z-min_z-300.0))
	# Old loops used hard caps of 42k canopy + 9k understory over random tries; calibrate the
	# blue-noise thresholds to keep that overall density while removing clumps/overlaps.
	var main_scale:=460000.0*cell*cell/map_area*0.188
	var young_scale:=220000.0*cell*cell/map_area*0.150
	for gz in range(bz0,bz1+1):
		var zc:=(float(gz)+0.5)*cell
		for gx in range(bx0,bx1+1):
			var xc:=(float(gx)+0.5)*cell
			var west:=xc<-1800.0
			var p_main:=0.92 if west else (0.56 if xc<-500.0 else 0.26)
			if west or (xc>-500.0 and xc<900.0 and zc>-2000.0 and zc<2200.0):p_main*=1.15
			var grove:=sin(xc*0.0043+zc*0.0037+sin(zc*0.0026)*1.7)*0.5+0.5
			p_main*=0.42+0.95*smoothstep(0.15,0.68,grove)
			var td:=1e9
			for t in towns:
				var dtx:=xc-float(t.x);var dtz:=zc-float(t.z)
				var dd:=sqrt(dtx*dtx+dtz*dtz)
				if dd<td:td=dd
			if td<1100.0:p_main*=1.0+1.0*clampf(1.0-(td-170.0)/930.0,0.0,1.0)
			var p_young:=(0.80 if west else (0.50 if xc<-500.0 else 0.28))*(0.34+0.88*smoothstep(0.20,0.72,grove))
			if td<700.0:p_young*=1.25
			# --- main canopy tree ---
			var placed_main:=false
			if _bn_rank(gx,gz,0,0)<clampf(p_main*main_scale,0.0,0.94):
				var x:=xc+(_cell_hash01(gx,gz,11)-0.5)*cell*0.56
				var z:=zc+(_cell_hash01(gx,gz,29)-0.5)*cell*0.56
				if td>=170.0 and !is_lido_paved(x,z) and !near_road(x,z,6.5) and !is_water_any(x,z) and !waka_shore.replaces(Vector3(x,0.0,z)):
					var y:=height_at(x,z)
					if y<=640.0 and y>=float(water_levels["sea"])+2.0:
						var roll:=rng.randf();var key:String;var h:float
						if roll<0.46:
							key="fir_tall_"+["a","b","c"][rng.randi()%3]
							h=rng.randf_range(8.6,14.8)*(1.14 if west else 0.98)
						elif roll<0.72:
							key="pine_small_"+["a","b","c"][rng.randi()%3]
							h=rng.randf_range(5.0,10.2)
						else:
							key="fir_small_"+["a","b","c"][rng.randi()%3]
							h=rng.randf_range(2.2,5.4)
						rng.randi() # retained per-tree tint draw
						var rad:=_tree_spacing_radius(key,h)
						if _forest_spacing_ok(forest_spatial,x,z,rad):
							_forest_spacing_add(forest_spatial,x,z,rad)
							tree_batches[key].append(Vector4(x,y-.06,z,h))
							total+=1
							placed_main=true
			if placed_main:continue
			# --- understory young tree (same blue-noise cell field, salted rank) ---
			if _bn_rank(gx,gz,97,151)<clampf(p_young*young_scale,0.0,0.90):
				var x:=xc+(_cell_hash01(gx,gz,41)-0.5)*cell*0.56
				var z:=zc+(_cell_hash01(gx,gz,53)-0.5)*cell*0.56
				if td>=150.0 and !is_lido_paved(x,z) and !near_road(x,z,5.0) and !is_water_any(x,z) and !waka_shore.replaces(Vector3(x,0.0,z)):
					var y:=height_at(x,z)
					if y<=520.0 and y>=float(water_levels["sea"])+2.0:
						var key="fir_small_"+["a","b","c"][rng.randi()%3] if rng.randf()<0.55 else "pine_small_"+["a","b","c"][rng.randi()%3]
						var h:=rng.randf_range(1.6,4.2)
						rng.randi() # retained per-tree tint draw
						var rad:=_tree_spacing_radius(key,h)
						if _forest_spacing_ok(forest_spatial,x,z,rad):
							_forest_spacing_add(forest_spatial,x,z,rad)
							tree_batches[key].append(Vector4(x,y-.04,z,h))
							young+=1
	# dense cold-climate conifer stands near towns / lake / foothills so forests read as real stands
	var grove_centers=[]
	for t in towns:
		for gi in 16:
			var ang=rng.randf()*TAU;var dist=rng.randf_range(200.0,1350.0)
			grove_centers.append([float(t.x)+cos(ang)*dist,float(t.z)+sin(ang)*dist,rng.randf_range(58.0,125.0),rng.randf_range(58.0,125.0),int(rng.randf_range(140.0,230.0))])
	for gi in 78:
		var gx=rng.randf_range(min_x+450,max_x-450);var gz=rng.randf_range(min_z+450,max_z-450)
		if gx<-1200.0 or rng.randf()<0.42:
			grove_centers.append([gx,gz,rng.randf_range(65.0,140.0),rng.randf_range(65.0,140.0),int(rng.randf_range(150.0,240.0))])
	var grove_cell:=6.0
	for gc in grove_centers:
		var cx:float=gc[0];var cz:float=gc[1];var rx:float=gc[2];var rz:float=gc[3];var want:int=gc[4]
		# irregular outline: warp normalized ellipse radius with low-frequency noise
		var gx0:=int(floor((cx-rx)/grove_cell));var gx1:=int(floor((cx+rx)/grove_cell))
		var gz0:=int(floor((cz-rz)/grove_cell));var gz1:=int(floor((cz+rz)/grove_cell))
		var cands:Array=[]
		for cgz in range(gz0,gz1+1):
			var zc:=(float(cgz)+0.5)*grove_cell
			var v:=(zc-cz)/rz
			for cgx in range(gx0,gx1+1):
				var xc:=(float(cgx)+0.5)*grove_cell
				var u:=(xc-cx)/rx
				var rr2:=u*u+v*v
				if rr2>=1.0:continue
				var edge_n:=0.86+0.20*sin(xc*0.061+zc*0.047+sin(zc*0.031)*1.7)
				if sqrt(rr2)>=edge_n:continue
				var rn:=sqrt(rr2)/maxf(edge_n,0.01)
				# blue-noise importance sampling: thin feathered edge, denser core
				var dens:=clampf(1.12-0.88*smoothstep(0.20,1.0,rn),0.08,1.0)
				var rank:=_bn_rank(cgx,cgz,211,73)
				var prio:=rank/maxf(dens,0.04)
				var x:=xc+(_cell_hash01(cgx,cgz,71)-0.5)*grove_cell*0.5
				var z:=zc+(_cell_hash01(cgx,cgz,83)-0.5)*grove_cell*0.5
				cands.append([prio,x,z])
		cands.sort_custom(func(a,b):return float(a[0])<float(b[0]))
		var placed:=0;var gt:=0
		for c in cands:
			if placed>=want or gt>=want*6:break
			gt+=1
			var x:float=c[1];var z:float=c[2]
			if is_lido_paved(x,z) or near_town(x,z,170.0) or near_road(x,z,5.5) or is_water_any(x,z) or waka_shore.replaces(Vector3(x,0.0,z)):continue
			var y:=height_at(x,z)
			if y>600.0 or y<float(water_levels["sea"])+2.0:continue
			var roll:=rng.randf();var key:String;var h:float
			if roll<0.55:
				key="fir_tall_"+["a","b","c"][rng.randi()%3]
				h=rng.randf_range(8.8,14.6)
			elif roll<0.78:
				key="pine_small_"+["a","b","c"][rng.randi()%3]
				h=rng.randf_range(5.0,9.8)
			else:
				key="fir_small_"+["a","b","c"][rng.randi()%3]
				h=rng.randf_range(2.2,5.0)
			rng.randi() # retained per-tree tint draw
			var rad:=_tree_spacing_radius(key,h)
			if !_forest_spacing_ok(forest_spatial,x,z,rad):continue
			_forest_spacing_add(forest_spatial,x,z,rad)
			tree_batches[key].append(Vector4(x,y-.06,z,h))
			placed+=1;grove_total+=1
	forest_layout_stats={"main":total,"young":young,"grove":grove_total,"grove_centers":grove_centers.size(),"cells":(bx1-bx0+1)*(bz1-bz0+1),"main_scale":main_scale,"young_scale":young_scale}
	var grove_renderer=preload("res://scripts/MeadowGrove.gd").new()
	add_child(grove_renderer)
	grove_renderer.setup(tree_batches,waka_shore)
	# ---- Poly Haven deadwood: fallen trunks + dry branches (cold late-winter accents) ----
	var dead_mat=PolyTrees.cold_bark_material("dead_tree_trunk_02_diff_1k.jpg","dead_tree_trunk_02_nor_gl_1k.jpg",Color(0.74,0.76,0.80))
	var dry_mat=PolyTrees.cold_bark_material("dry_branches_medium_01_diff_2k.jpg","dry_branches_medium_01_nor_gl_2k.jpg",Color(0.76,0.74,0.76))
	var log_mesh=_load_glb_mesh("res://assets/vegetation/polyhaven/meshes/dead_log_lod0.glb")
	var branch_meshes=[_load_glb_mesh("res://assets/vegetation/polyhaven/meshes/dry_branch_a_lod0.glb"),_load_glb_mesh("res://assets/vegetation/polyhaven/meshes/dry_branch_b_lod0.glb"),_load_glb_mesh("res://assets/vegetation/polyhaven/meshes/dry_branch_c_lod0.glb")]
	if log_mesh!=null:
		var log_xf=[]
		for i in 460:
			var x=rng.randf_range(min_x+180,max_x-180);var z=rng.randf_range(min_z+180,max_z-180)
			if is_lido_paved(x,z) or near_town(x,z,150.0) or near_road(x,z,4.5) or is_water_any(x,z):continue
			var y=height_at(x,z)
			if y>520.0 or y<float(water_levels["sea"])+2.0:continue
			if absf(height_at(x+2.0,z)-y)>1.3 or absf(height_at(x,z+2.0)-y)>1.3:continue
			var west=x<-1800.0
			if !west and rng.randf()<0.55:continue
			var s=rng.randf_range(0.9,1.6)
			log_xf.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(Vector3(s*0.95,s*0.85,s*0.95)),Vector3(x,y-0.18,z)))
		if !log_xf.is_empty():
			var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=log_mesh;mm.instance_count=log_xf.size()
			for i in log_xf.size():mm.set_instance_transform(i,log_xf[i])
			var node=MultiMeshInstance3D.new();node.name="PolyDeadLogs";node.multimesh=mm;node.material_override=dead_mat;node.layers=1;node.cast_shadow=1
			node.visibility_range_end=680.0;add_child(node)
	for bi in branch_meshes.size():
		var bm=branch_meshes[bi]
		if bm==null:continue
		var bxf=[]
		for i in 200:
			var x=rng.randf_range(min_x+180,max_x-180);var z=rng.randf_range(min_z+180,max_z-180)
			if is_lido_paved(x,z) or near_town(x,z,145.0) or near_road(x,z,4.0) or is_water_any(x,z):continue
			var y=height_at(x,z)
			if y>560.0 or y<float(water_levels["sea"])+2.0:continue
			if bi==0 and x> -900.0 and rng.randf()<0.45:continue
			var s=rng.randf_range(1.0,1.9)
			bxf.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(Vector3(s,s,s)),Vector3(x,y-0.03,z)))
		if !bxf.is_empty():
			var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=bm;mm.instance_count=bxf.size()
			for i in bxf.size():mm.set_instance_transform(i,bxf[i])
			var node=MultiMeshInstance3D.new();node.name="PolyDryBranch%d"%bi;node.multimesh=mm;node.material_override=dry_mat;node.layers=1;node.cast_shadow=1
			node.visibility_range_end=520.0;add_child(node)
	# ponga / cabbage / flax scatter
	for i in 1600:
		var x=rng.randf_range(min_x+200,max_x-200);var z=rng.randf_range(min_z+200,max_z-200)
		if is_lido_paved(x,z) or near_town(x,z,170.0) or near_road(x,z,5.0) or is_water_any(x,z):continue
		var y=height_at(x,z)
		if y>520.0 or y<float(water_levels["sea"])+2.0:continue
		var west=x<-2000.0
		if !west and rng.randf()<.62:continue
		var s=rng.randf_range(.75,1.4)
		if i%3==0:
			_add_batch("cabbage_top",Vector3(x,y+2.2*s,z),Vector3(1.9*s,1.45*s,1.9*s),Color("5d8c45").lerp(Color("739f52"),rng.randf()),Basis(Vector3.UP,rng.randf_range(-PI,PI)))
			_add_batch("trunk",Vector3(x,y+1.1*s,z),Vector3(.17*s,2.2*s,.17*s),Color("7a6955"))
		elif i%3==1:
			_add_batch("flax",Vector3(x,y,z),Vector3(1.35*s,1.05*s,1.35*s),Color("3f6c39").lerp(Color("558747"),rng.randf()),Basis(Vector3.UP,rng.randf_range(-PI,PI)))
		else:
			_add_batch("ponga",Vector3(x,y+1.4*s,z),Vector3(1.85*s,1.25*s,1.85*s),Color("3d7d3c").lerp(Color("579b4d"),rng.randf()),Basis(Vector3.UP,rng.randf_range(-PI,PI)))
			_add_batch("trunk",Vector3(x,y+.7*s,z),Vector3(.16*s,1.4*s,.16*s),Color("574838"))
	_flush_batches()
