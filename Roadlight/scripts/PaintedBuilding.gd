extends RefCounted
## Cartoon hand-painted PBR building materials (world-space triplanar so boxes, gables, pipes and
## rounded trims all share consistent scale). Neutral clean painted textures are tinted per building.
## Painted metal is used for the chunky rounded trims / frames / structures that define the new style.
const TEX="res://assets/textures/building/"
static var _cache={}
static var _night_applied:float=-1.0
static func night_fill_active()->bool:
	for k in _cache:
		var m=_cache[k]
		if m is StandardMaterial3D and m.emission_enabled:return true
	return false

static func apply_night_fill(amount:float)->void:
	# Deep-blue night sky fill for hand-painted StandardMaterial buildings (Tussock/Southfield/
	# TownArch): lifts unlit walls/roofs that would otherwise collapse to near-black while
	# staying additive/subtle on lamp-lit faces. Disabled by day.
	var a:=clampf(amount,0.0,1.0)
	if absf(a-_night_applied)<0.004:return
	_night_applied=a
	for k in _cache:
		var m=_cache[k]
		if m is StandardMaterial3D:
			var sm:StandardMaterial3D=m
			if a>0.001:
				sm.emission_enabled=true
				sm.emission=Color("1e3566")
				sm.emission_energy_multiplier=0.15*a
			else:
				sm.emission_enabled=false

static func fetch(key:String,prefix:String,col:Color,uv:float,normal_scale:float,spec:float=0.35,metallic:float=0.0,rim:float=0.0,clearcoat:float=0.0)->StandardMaterial3D:
	var ck=key+"|"+prefix+"|"+col.to_html(false)+"|"+str(uv)+"|"+str(normal_scale)
	if _cache.has(ck):return _cache[ck]
	var m:=StandardMaterial3D.new()
	m.albedo_texture=load(TEX+prefix+"_albedo.png")
	m.albedo_color=col
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3(uv,uv,uv)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.normal_enabled=true
	m.normal_texture=load(TEX+prefix+"_normal.png")
	m.normal_scale=normal_scale
	m.roughness_texture=load(TEX+prefix+"_rough.png")
	m.roughness=1.0
	m.metallic=metallic
	m.metallic_specular=spec
	m.ao_enabled=true
	m.ao_texture=load(TEX+prefix+"_ao.png")
	m.ao_light_affect=0.42
	if rim>0.0:
		m.rim_enabled=true
		m.rim=rim
		m.rim_tint=0.45
	if clearcoat>0.0:
		m.clearcoat_enabled=true
		m.clearcoat=clearcoat
		m.clearcoat_roughness=0.20
	_cache[ck]=m
	return m

static func _c(col)->Color:
	if col is Color:return col
	return Color(str(col))

static func plaster(col,uv:=0.23)->StandardMaterial3D:
	return fetch("plaster","painted_plaster",_c(col),uv,1.55,0.30,0.0,0.16)
static func roof(col,uv:=0.145)->StandardMaterial3D:
	return fetch("roof","painted_roof_tiles",_c(col),uv,1.95,0.48,0.0,0.18)
static func planks(col,uv:=0.42)->StandardMaterial3D:
	return fetch("planks","painted_planks",_c(col),uv,1.40,0.34,0.0,0.12)
static func marble(col:="f1ece2",uv:=0.24)->StandardMaterial3D:
	return fetch("marble","painted_marble",_c(col),uv,1.25,0.48,0.0,0.18)
static func stone(col:="a79d8d",uv:=0.42)->StandardMaterial3D:
	# cut-stone plinth / foundation using the clean marble slab layout tinted neutral stone grey
	return fetch("stone","painted_marble",_c(col),uv,1.50,0.32,0.0,0.10)
static func metal(col="b58a52",uv:=0.55,metallic:=0.82)->StandardMaterial3D:
	# painted metal for rounded edge trims, pipes, frames, fire escapes, canopies & roof caps
	return fetch("metal","painted_metal",_c(col),uv,0.95,0.68,metallic,0.18,0.25)
