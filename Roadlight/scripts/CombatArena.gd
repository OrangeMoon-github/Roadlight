extends Node3D
## Lightweight isolated test space: empty gradient void + one slightly reflective floor.
## While active, all main-world visuals, terrain/water/cloud shaders and the heavy sky are hidden/replaced;
## MapNZ processing is paused so the test arena stays cheap to render.
const G=preload("res://scripts/Geo.gd")
const CENTER_XZ=Vector2(-3200.0,-1800.0)
const HALF=14.0
var world
var center:Vector3
var floor_y:float
var player_spawn:Vector3
var spawn_pads:Array=[]
var _isolated=false
var _hidden:Array=[]
var _world_env:WorldEnvironment
var _orig_env:Environment
var _arena_env:Environment
var _desert_was_processing=true

func build(main_node):
	world=main_node
	var ground_h:float=GameState.height_at(CENTER_XZ.x,CENTER_XZ.y) if GameState.map_node!=null else 0.0
	floor_y=maxf(ground_h+145.0,120.0)
	center=Vector3(CENTER_XZ.x,floor_y,CENTER_XZ.y)
	name="CombatArena"
	global_position=center
	player_spawn=center+Vector3(0.0,0.06,6.0)
	for lp in [Vector3(-5.5,0.05,-5.0),Vector3(5.5,0.05,-5.0),Vector3(-3.2,0.05,0.0),Vector3(3.2,0.05,0.0)]:
		spawn_pads.append(center+lp)
	_build_floor()

func _build_floor():
	# single 28x28m floor slab (static physics + one cheap slightly reflective mesh)
	var sb=StaticBody3D.new()
	sb.collision_layer=1
	sb.collision_mask=0
	add_child(sb)
	var cs=CollisionShape3D.new()
	var sh=BoxShape3D.new()
	sh.size=Vector3(HALF*2.0,.8,HALF*2.0)
	cs.shape=sh
	cs.position=Vector3(0.0,-.4,0.0)
	sb.add_child(cs)
	# fully matte floor: no clearcoat, no metallic/specular reflection
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("273a41")
	mat.roughness=1.0
	mat.metallic=0.0
	mat.metallic_specular=0.0
	mat.clearcoat_enabled=false
	var slab=MeshInstance3D.new()
	var bm=BoxMesh.new()
	bm.size=Vector3(HALF*2.0,.22,HALF*2.0)
	slab.mesh=bm
	slab.position=Vector3(0.0,-.11,0.0)
	slab.material_override=mat
	add_child(slab)
	# faint painted ground markings with open central firing lanes
	var ring=MeshInstance3D.new()
	var tm=TorusMesh.new()
	tm.inner_radius=5.55;tm.outer_radius=5.68;tm.rings=64;tm.ring_segments=6
	ring.mesh=tm
	ring.position=Vector3(0.0,.008,0.0)
	var rm=StandardMaterial3D.new()
	rm.albedo_color=Color("d9a04e")
	rm.roughness=.42
	rm.metallic=.05
	ring.material_override=rm
	add_child(ring)
	var ring2=MeshInstance3D.new()
	var tm2=TorusMesh.new()
	tm2.inner_radius=2.30;tm2.outer_radius=2.38;tm2.rings=48;tm2.ring_segments=6
	ring2.mesh=tm2
	ring2.position=Vector3(0.0,.007,0.0)
	var rm2=StandardMaterial3D.new()
	rm2.albedo_color=Color("4b8f8b")
	rm2.roughness=.45
	ring2.material_override=rm2
	add_child(ring2)
	var pad_cols=["d98545","d98545","cda258","cda258"]
	for i in spawn_pads.size():
		var lp=to_local(spawn_pads[i])
		var pad=G.cyl(self,Vector3(lp.x,.004,lp.z),.72,.008,pad_cols[i],1.0,24)
		pad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lp0=to_local(player_spawn)
	var p0=G.cyl(self,Vector3(lp0.x,.004,lp0.z),.82,.008,"4b8f8b",1.0,24)
	p0.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Leave the centre clear. The insulated side baffles break sight lines
	# and give the player something solid to bait a charge into.
	for side in [-1,1]:
		for row in [-1,1]:
			var block=StaticBody3D.new()
			add_child(block)
			block.position=Vector3(7.*side,0,3.35*row)
			block.rotation.y=.34*row*side
			G.collider(block,Vector3.UP*.96,Vector3(2.5,1.92,.66))
			G.part(block,Vector3.UP*.96,Vector3(2.5,1.92,.66),"294657","enamel",.105)
			for y in [.16,1.78]:
				G.part(block,Vector3.UP*y,Vector3(2.53,.14,.7),"d19b53","alloy",.035)
			for z in [-.33,.33]:
				for i in [-1,0,1]:
					G.part(block,Vector3(.55*i,.97,z),Vector3(.3,.8,.03),"456673").rotation.z=.46

func _make_arena_environment()->Environment:
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	var sky=Sky.new()
	var sm=ProceduralSkyMaterial.new()
	sm.sky_top_color=Color("0e161c")
	sm.sky_horizon_color=Color("3a4e59")
	sm.sky_curve=.16
	sm.sky_energy_multiplier=.72
	sm.ground_bottom_color=Color("080d11")
	sm.ground_horizon_color=Color("1b282f")
	sm.ground_curve=.12
	sm.ground_energy_multiplier=.75
	sm.sun_angle_max=0.0
	sm.use_debanding=true
	sky.sky_material=sm
	env.sky=sky
	env.background_energy_multiplier=1.0
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bcced7")
	env.ambient_light_energy=.72
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.0
	env.glow_enabled=false
	env.fog_enabled=false
	env.volumetric_fog_enabled=false
	env.ssao_enabled=false
	env.ssr_enabled=false
	env.ssil_enabled=false
	env.sdfgi_enabled=false
	env.adjustment_enabled=false
	return env

func enter_space(main_node):
	if _isolated:return
	if main_node!=null:world=main_node
	if world==null:return
	_isolated=true
	_hidden.clear()
	_world_env=null
	_orig_env=null
	# hide all rendered main-world nodes (visibility only; physics/collision stays intact far away)
	var roots=[]
	for nd in [world.car,world.props,world.supplies,world.flux]:
		if nd!=null and is_instance_valid(nd) and (nd is Node3D or nd is CanvasLayer):
			roots.append(nd)
	if world.cargo!=null and is_instance_valid(world.cargo) and (world.cargo is Node3D or world.cargo is CanvasLayer):
		roots.append(world.cargo)
	if world.players is Dictionary:
		for pp in world.players.values():
			if pp!=null and is_instance_valid(pp) and pp is Node3D:
				roots.append(pp)
	for nd in roots:
		_hidden.append([nd,nd.visible])
		nd.visible=false
	# hide MapNZ visuals (terrain, water, towns, cloud/godray overlays...) but keep sun + WorldEnvironment
	if world.desert!=null:
		_desert_was_processing=world.desert.is_processing()
		world.desert.set_process(false)
		for c in world.desert.get_children():
			if c is WorldEnvironment:
				_world_env=c
				continue
			if c==world.desert.sun:
				continue
			if c is Node3D or c is CanvasLayer:
				_hidden.append([c,c.visible])
				c.visible=false
		if world.desert.sun!=null:world.desert.sun.visible=true
	if _world_env!=null:
		_orig_env=_world_env.environment
		_arena_env=_make_arena_environment()
		_world_env.environment=_arena_env

func exit_space():
	if !_isolated:return
	for row in _hidden:
		var nd=row[0]
		if is_instance_valid(nd):
			if nd is Node3D or nd is CanvasLayer:nd.visible=row[1]
	_hidden.clear()
	if _world_env!=null and _orig_env!=null:
		_world_env.environment=_orig_env
	_orig_env=null
	_arena_env=null
	if world!=null and world.desert!=null:
		world.desert.set_process(_desert_was_processing)
	_isolated=false
