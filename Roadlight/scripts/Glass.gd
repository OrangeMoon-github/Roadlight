extends RefCounted
## Unified glass material library. All glass in the game (RV auto glass, town/building windows,
## tavern glass room, lantern panes, drinking glasses, roof mug and branded bottles) shares one shader
## and one parameter language: tint, clarity, fresnel edge, natural sky reflection and subtle refraction.
const SHADER=preload("res://shaders/glass.gdshader")
const DEFS={
	"window":{"tint":Color(0.78,0.90,0.94),"tint_strength":0.38,"opacity":0.062,"edge_opacity":0.4,"fresnel_power":3.2,"roughness":0.045,"refraction":0.01,"reflection":2.7,"sky_variation":0.85},
	"glass_room":{"tint":Color(0.86,0.95,0.96),"tint_strength":0.28,"opacity":0.044,"edge_opacity":0.36,"fresnel_power":3.2,"roughness":0.032,"refraction":0.008,"reflection":2.35,"sky_variation":0.85},
	"clear":{"tint":Color(0.84,0.95,0.97),"tint_strength":0.26,"opacity":0.05,"edge_opacity":0.38,"fresnel_power":3.0,"roughness":0.032,"refraction":0.018,"reflection":1.85,"sky_variation":0.35},
	"lantern":{"tint":Color(0.86,0.94,0.96),"tint_strength":0.25,"opacity":0.045,"edge_opacity":0.34,"fresnel_power":3.0,"roughness":0.038,"refraction":0.010,"reflection":1.55,"sky_variation":0.25},
	"mug":{"tint":Color(0.74,0.92,0.94),"tint_strength":0.44,"opacity":0.095,"edge_opacity":0.50,"fresnel_power":2.8,"roughness":0.028,"refraction":0.026,"reflection":1.6,"sky_variation":0.25},
	"mug_rim":{"tint":Color(0.82,0.95,0.96),"tint_strength":0.36,"opacity":0.16,"edge_opacity":0.58,"fresnel_power":2.8,"roughness":0.024,"refraction":0.020,"reflection":1.65,"sky_variation":0.25},
	"mug_handle":{"tint":Color(0.74,0.92,0.94),"tint_strength":0.44,"opacity":0.11,"edge_opacity":0.52,"fresnel_power":2.8,"roughness":0.028,"refraction":0.024,"reflection":1.55,"sky_variation":0.25},
}
const ALIAS={
	"glass":"window","window":"window","glass_clear":"glass_room","glass_room":"glass_room",
	"glass_pane":"clear","clear":"clear",
	"mug_glass":"mug","mug":"mug","mug_glass_rim":"mug_rim","mug_rim":"mug_rim",
	"mug_glass_handle":"mug_handle","mug_handle":"mug_handle",
}
static var _mats={}
static func material(key:String)->ShaderMaterial:
	var k=ALIAS.get(key,key)
	if _mats.has(k):return _mats[k]
	var def:Dictionary=DEFS.get(k,DEFS["clear"])
	var m:=ShaderMaterial.new()
	m.shader=SHADER
	for p in def:m.set_shader_parameter(p,def[p])
	_mats[k]=m
	return m

# Closed glass vessels (bottles) keep the approved look: PBR StandardMaterial3D with Alpha Depth Pre-Pass,
# slightly transparent tinted glass and clearcoat reflections, so paper labels and inner liquid stay crisp.
const SOLID_DEFS={
	"bottle_emerald":{"color":Color("1b4232"),"alpha":0.74,"roughness":0.048},
	"bottle_amber":{"color":Color("552e18"),"alpha":0.76,"roughness":0.048},
	"bottle_teal":{"color":Color("1a484e"),"alpha":0.70,"roughness":0.048},
	"bottle_burgundy":{"color":Color("532129"),"alpha":0.76,"roughness":0.048},
	"bottle_smoke":{"color":Color("acbbb6"),"alpha":0.34,"roughness":0.045},
	"bottle_ink":{"color":Color("1d3038"),"alpha":0.74,"roughness":0.048},
}
static var _solids={}
static func solid(key:String)->Material:
	if _solids.has(key):return _solids[key]
	var d:Dictionary=SOLID_DEFS.get(key,{})
	if d.is_empty():return null
	var m:=StandardMaterial3D.new()
	m.resource_name=key
	# depth pre-pass keeps front/back glass surfaces and inner liquid correctly sorted
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.albedo_color=Color(d.color,d.alpha)
	m.roughness=d.roughness
	m.metallic=0.0
	m.metallic_specular=0.62
	m.clearcoat_enabled=true
	m.clearcoat=0.65
	m.clearcoat_roughness=0.055
	m.refraction_enabled=false
	_solids[key]=m
	return m

static func for_name(nm:String)->Material:
	if SOLID_DEFS.has(nm):return solid(nm)
	if ALIAS.has(nm):return material(nm)
	return null
