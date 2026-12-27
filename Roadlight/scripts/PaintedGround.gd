extends RefCounted
## Shared hand-painted ground material library (plaza tiles, cream pavers, sidewalks, aprons)
## plus road texture binding for map_road.gdshader. Every surface shares the same painted palette,
## matte roughness range and cloud-shadow response so the whole ground reads as one illustration.
const SHADER=preload("res://shaders/painted_ground.gdshader")
const TEX="res://assets/textures/ground/"
const DEFS={
	"terracotta":{"prefix":"painted_terracotta_tiles_","uv":Vector2(0.30,0.30),"normal":0.85,"rough":0.02,"tint":Color(1.0,1.0,1.0),"swath":0.025,"ao":0.95,"parallax":0.030},
	"terracotta_warm":{"prefix":"painted_terracotta_tiles_","uv":Vector2(0.30,0.30),"normal":0.85,"rough":0.02,"tint":Color(1.06,1.01,0.94),"swath":0.025,"ao":0.95,"parallax":0.030},
	"stone":{"prefix":"painted_stone_pavers_","uv":Vector2(0.28,0.28),"normal":1.05,"rough":0.02,"tint":Color(1.0,1.0,1.0),"swath":0.022,"ao":0.92,"parallax":0.024},
	"stone_cool":{"prefix":"painted_stone_pavers_","uv":Vector2(0.23,0.23),"normal":0.95,"rough":0.02,"tint":Color(0.68,0.72,0.73),"swath":0.020,"ao":0.85,"parallax":0.020},
	"stone_cool_dark":{"prefix":"painted_stone_pavers_","uv":Vector2(0.23,0.23),"normal":0.95,"rough":0.02,"tint":Color(0.54,0.58,0.59),"swath":0.020,"ao":0.85,"parallax":0.020},
	"sidewalk":{"prefix":"painted_stone_pavers_","uv":Vector2(0.32,0.32),"normal":0.95,"rough":0.02,"tint":Color(0.95,0.94,0.90),"swath":0.020,"ao":0.82,"parallax":0.018},
	"sidewalk_edge":{"prefix":"painted_stone_pavers_","uv":Vector2(0.32,0.32),"normal":0.95,"rough":0.02,"tint":Color(0.80,0.78,0.73),"swath":0.020,"ao":0.82,"parallax":0.018},
	"lawn":{"prefix":"painted_grass_","dir":"res://assets/textures/ground/","uv":Vector2(0.24,0.24),"normal":0.55,"rough":0.0,"tint":Color(1.02,1.06,0.90),"swath":0.025,"ao":0.4,"parallax":0.0},
	"marble":{"prefix":"painted_marble_","dir":"res://assets/textures/building/","uv":Vector2(0.215,0.215),"normal":1.05,"rough":0.04,"tint":Color(0.88,0.86,0.82),"swath":0.018,"ao":0.88,"parallax":0.024},
	"marble_warm":{"prefix":"painted_marble_","dir":"res://assets/textures/building/","uv":Vector2(0.215,0.215),"normal":1.05,"rough":0.04,"tint":Color(0.92,0.87,0.80),"swath":0.018,"ao":0.88,"parallax":0.024},
	"marble_cool":{"prefix":"painted_marble_","dir":"res://assets/textures/building/","uv":Vector2(0.215,0.215),"normal":1.05,"rough":0.04,"tint":Color(0.82,0.85,0.86),"swath":0.018,"ao":0.88,"parallax":0.024},
	"planks":{"prefix":"painted_planks_","dir":"res://assets/textures/building/","uv":Vector2(0.27,0.27),"normal":0.85,"rough":0.0,"tint":Color(0.92,0.80,0.64),"swath":0.015,"ao":0.75,"parallax":0.018},
}
static var _mats={}
static func material(key:String,map=null)->ShaderMaterial:
	if _mats.has(key):
		_register(map,_mats[key])
		return _mats[key]
	var d:Dictionary=DEFS.get(key,DEFS["stone"])
	var pfx=str(d.prefix)
	var dir="res://assets/textures/ground/"
	if d.has("dir"):dir=str(d.dir)
	var m:=ShaderMaterial.new()
	m.shader=SHADER
	m.set_shader_parameter("albedo_tex",load(dir+pfx+"albedo.png"))
	m.set_shader_parameter("normal_tex",load(dir+pfx+"normal.png"))
	m.set_shader_parameter("rough_tex",load(dir+pfx+"rough.png"))
	m.set_shader_parameter("ao_tex",load(dir+pfx+"ao.png"))
	m.set_shader_parameter("height_tex",load(dir+pfx+"height.png"))
	m.set_shader_parameter("uv_scale",d.uv)
	m.set_shader_parameter("normal_strength",d.normal)
	m.set_shader_parameter("rough_bias",d.rough)
	m.set_shader_parameter("tint",d.tint)
	m.set_shader_parameter("swath_strength",d.swath)
	m.set_shader_parameter("ao_strength",float(d.get("ao",0.85)))
	m.set_shader_parameter("parallax_world",float(d.get("parallax",0.02)))
	_mats[key]=m
	_register(map,m)
	return m
static func _register(map,mat)->void:
	if map==null or !map.has_method("cloud_receiver"):return
	if map.get("cloud_mats")!=null and not map.cloud_mats.has(mat):
		map.cloud_receiver(mat)

static func configure_road(m:ShaderMaterial)->void:
	# Bind the unified hand-painted asphalt / gravel / dirt texture sets to map_road.gdshader.
	m.set_shader_parameter("asphalt_albedo",load(TEX+"asphalt_handpainted_albedo.png"))
	m.set_shader_parameter("asphalt_normal",load(TEX+"asphalt_handpainted_normal.png"))
	m.set_shader_parameter("asphalt_rough",load(TEX+"asphalt_handpainted_rough.png"))
	m.set_shader_parameter("asphalt_ao",load(TEX+"asphalt_handpainted_ao.png"))
	m.set_shader_parameter("asphalt_height",load(TEX+"asphalt_handpainted_height.png"))
	m.set_shader_parameter("gravel_albedo",load(TEX+"painted_gravel_albedo.png"))
	m.set_shader_parameter("gravel_normal",load(TEX+"painted_gravel_normal.png"))
	m.set_shader_parameter("gravel_rough",load(TEX+"painted_gravel_rough.png"))
	m.set_shader_parameter("gravel_ao",load(TEX+"painted_gravel_ao.png"))
	m.set_shader_parameter("dirt_albedo",load(TEX+"painted_dirt_albedo.png"))
	m.set_shader_parameter("dirt_normal",load(TEX+"painted_dirt_normal.png"))
	m.set_shader_parameter("dirt_rough",load(TEX+"painted_dirt_rough.png"))
	m.set_shader_parameter("dirt_ao",load(TEX+"painted_dirt_ao.png"))
