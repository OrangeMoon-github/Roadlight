extends Node
var w
var p
var car
var failed=false

func check(ok,msg):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",msg)

func ticks(n=1):
	for i in n:await get_tree().physics_frame

func _ready():
	SaveSystem.path="user://nzmap_%d.json"%OS.get_process_id()
	var MapDB=preload("res://scripts/MapDB.gd")
	# --- map database / story unlock ---
	check(GameState.current_map=="nz_south" and GameState.map_unlocked("nz_south"),"first map New Zealand South Block unlocked by default")
	check(!GameState.map_unlocked("nz_north") and !GameState.map_unlocked("nz_fiord"),"later map blocks locked behind story")
	check(MapDB.title("nz_south").contains("新西兰"),"first map metadata describes NZ South Island")
	check(GameState.unlock_map("nz_north") and GameState.map_unlocked("nz_north") and !GameState.unlock_map("nz_north"),"story unlock API unlocks next map once")
	var maps=GameState.pack_maps();GameState.reset();GameState.unpack_maps(maps)
	check(GameState.current_map=="nz_south" and GameState.map_unlocked("nz_north"),"map progress packs/unpacks through save state")
	GameState.reset()
	# --- world scene: 16x10 km open block ---
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w);w.auto_test=true;w.menu("solo")
	await ticks(30)
	car=w.car;p=w.players[1];var m=w.desert
	check(m!=null and m.get_node_or_null("Terrain")!=null and m.get_node_or_null("TerrainCollision")!=null,"open world terrain visual and heightfield collision exist")
	check(absf(m.width_m-16000.0)<1.0 and absf(m.height_m-10000.0)<1.0,"world block is 16 x 10 km")
	check(GameState.WORLD_MAX_X-GameState.WORLD_MIN_X>15900.0 and GameState.WORLD_MAX_Z-GameState.WORLD_MIN_Z>9900.0,"gameplay bounds cover the full 16 x 10 km block")
	check(m.towns.size()==3 and m.towns[0].name=="湖湾镇" and m.towns[1].name=="金草镇" and m.towns[2].name=="南岸牧场","three v2 towns baked at world coordinates")
	check(m.roads.size()>=15,"multi-loop road network baked (highway, sealed, gravel, 4wd, trails)")
	var kinds={}
	for r in m.roads:kinds[r.kind]=int(kinds.get(r.kind,0))+1
	check(int(kinds.get("highway",0))>=5 and int(kinds.get("sealed",0))>=2 and int(kinds.get("gravel",0))>=1 and int(kinds.get("4wd",0))>=1 and int(kinds.get("trail",0))>=4,"road network includes highways, sealed roads, gravel/4wd tracks and walking trails (%s)"%str(kinds))
	var camps=0;var ruins=0;var events=0;var majors=0
	for poi in m.pois:
		match str(poi.get("kind","")):
			"camp":camps+=1
			"ruin":ruins+=1
			"event":events+=1
			"major":majors+=1
	check(camps>=5 and ruins>=6 and events>=10 and majors>=4,"exploration layer includes 5 camps, 6 ruins, 10 events and major POIs")
	check(GameState.in_service_zone(car.position),"RV starts inside Lakeside station service zone")
	check(car.contacts>=3 and absf(car.position.y-height_y(m,0,0))<.12,"RV settles on Lakeside main street")
	check(absf(m.height_at(0,0))<.01,"Lakeside town pad sits at world y=0")
	# cargo station 0 populated by default; station 1 populates near Tussock
	var before=cargo_count()
	w.cargo.populate(1)
	check(cargo_count()>before,"station 1 cargo populates near Tussock Creek")
	var fountain=m.get_node("SouthernQuay/SolariaFountain")
	for part in ["pool","jets"]:
		var water=fountain.get_node(part)
		var mat=water.material_override
		check(mat.shader==preload("res://shaders/map_water.gdshader") and mat.get_shader_parameter("mode")== (4 if part=="pool" else 5),"Solaria "+part+" uses Waka water shader")
		check(mat in m.water_lighting and mat not in m.water_mats and water.layers==8 and mat.get_shader_parameter("shallow_color")==m.WAKA_WATER.shallow,"Solaria "+part+" follows sky without lake tide or reflection feedback")
	var waka=m.meta.water.lakes[0]
	var lake_center=Vector3(float(waka.pts[0][0]),float(m.water_levels["waka"])-2.0,float(waka.pts[0][1]))
	check(m.is_deep_water(lake_center),"deep lake water is flagged for vehicle blocking")
	check(!m.is_deep_water(Vector3(0,0,0)),"town pad is not water")
	# Check the full bank, including the branches remote from the town.
	var shore=m.get_node("WakaShore")
	var jetty=m.get_node("WakaJetty")
	var clear_deck=true
	for z in range(-21,42):
		for x in [-2.,0.,2.]:
			var pt=jetty.to_global(Vector3(x,.70,z))
			if !m.is_paved_ground(pt.x,pt.z) or pt.y<=maxf(m.height_at(pt.x,pt.z),m.mesh_height_at(pt.x,pt.z)):
				clear_deck=false
	check(clear_deck,"jetty planks clear the terrain and mask field grass from entry to tip")
	var wet_trees=0
	var paved=0
	var counts={}
	var northern=false
	var southern=false
	var bad_jetty=0
	for tile in shore.tiles.values():
		for key in tile:
			counts[key]=counts.get(key,0)+tile[key].size()
			for tf in tile[key]:
				var at=tf.origin
				if key.begins_with("tree"):
					if m.is_water_any(at.x,at.z) or at.y<shore.lake_level+.2:wet_trees+=1
					if at.z<80:northern=true
					if at.z>4160:southern=true
				if m.near_road(at.x,at.z,1.5) or m.is_paved_ground(at.x,at.z):paved+=1
				var local=jetty.to_local(at)
				if absf(local.x)<2.6 and absf(local.z-10.)<31.:bad_jetty+=1
	check(northern and southern and shore.samples>1000,"Waka bank extends to both ends")
	check(wet_trees==0 and paved==0 and bad_jetty==0,"shore vegetation clears water for trees, streets and jetty")
	for kind in ["tree0","tree1","tree2","tree3","raupo","toetoe","slate","shingle","driftwood","shrub"]:
		check(counts.get(kind,0)>0,"Waka "+kind+" distributed")
	shore._update(shore.mouth_to_world())
	var near_count=0
	var far_count=0
	for variant in 8:
		near_count+=shore.batches["tree%d"%variant].visible_instance_count
		far_count+=shore.batches["far%d"%variant].visible_instance_count
	check(near_count>0 and far_count>0,"Waka uses both full trees and distant atlas from the pier")
	shore._update(Vector3(4200,0,-2100))
	var remaining=0
	for mm in shore.batches.values():remaining+=mm.visible_instance_count
	check(remaining==0,"shore batches empty beyond visibility range")
	shore._update(car.position)
	check_meadow(m)
	var cpaths={}
	for cm in m.cloud_mats:
		if cm is ShaderMaterial and cm.shader!=null:cpaths[cm.shader.resource_path]=true
	check(cpaths.has("res://shaders/quay.gdshader") and cpaths.has("res://shaders/deciduous_leaf.gdshader") and cpaths.has("res://shaders/fir_needle.gdshader") and cpaths.has("res://shaders/deciduous_tree_lod.gdshader") and cpaths.has("res://shaders/road_current.gdshader") and cpaths.has("res://shaders/map_water.gdshader"),"cloud shadow receivers cover trees, town buildings, roads and water")
	check(m.terrain_cloud_shadow!=null and m.terrain_cloud_shadow.mesh!=null and m.terrain_cloud_shadow.visible,"terrain-following cloud shadow overlay mesh is built")
	var cg=m.godray_mat.get_shader_parameter("cloud_gap")
	check(cg!=null and float(cg)>=0.0 and m.godray_mat.get_shader_parameter("cloud_noise")!=null,"cloud-gap god ray uniforms are bound")
	# --- night lighting polish: fake-GI bounce lights, ground pools, wet roads, grading/glow ---
	var day_keep=m.day_hour
	m.set_time_of_day(21.5)
	check(m.bounce_lights.size()>=20 and m.pool_node!=null and m.pool_node.visible,"night fake-GI bounce lights and ground pools are built")
	var pool_cnt=0
	if m.pool_node!=null and m.pool_node.multimesh!=null:pool_cnt=m.pool_node.multimesh.visible_instance_count
	check(pool_cnt==m.bounce_lights.size() and m.pool_mat!=null,"one additive ground pool per bounce light in a single MultiMesh")
	var rw=0.0
	var rms=0.0
	for rm in m.road_mats.values():
		if rm is ShaderMaterial:
			var wv=rm.get_shader_parameter("night_wet")
			if wv!=null:rw=maxf(rw,float(wv))
			var mv=rm.get_shader_parameter("moon_strength")
			if mv!=null:rms=maxf(rms,float(mv))
	check(rw>0.5 and rms>0.5,"wet night road reflection and moonlight road highlight parameters are driven at night")
	check(m.env.glow_intensity>0.45 and m.env.adjustment_contrast>1.12 and m.env.ambient_light_energy<0.17 and m.env.ambient_light_energy>0.09,"night is darker with punchier highlights and higher contrast")
	m.set_time_of_day(day_keep)
	check(m.pool_node!=null and !m.pool_node.visible and m.env.glow_intensity<0.34,"night bounce pools and extra glow hide during the day")
	check(!preload("res://scripts/PaintedBuilding.gd").night_fill_active(),"deep-blue night sky fill switches off during the day")
	# --- Plan A night realism: selective local shadows, directional shop spill, lamp halos, wet materials ---
	m.set_time_of_day(21.5)
	m._shadow_dirty=true
	m._update_local_shadows(true)
	check(m.spill_lights.size()>=8,"directional shop-window spill spotlights are built")
	var halo_cnt=0
	if m.halo_node!=null and m.halo_node.multimesh!=null:halo_cnt=m.halo_node.multimesh.visible_instance_count
	check(m.halo_node!=null and halo_cnt>=40,"night lamp halos are batched in one MultiMesh")
	var sh_on=0
	for l in m.shadow_candidates:
		if l.shadow_enabled:sh_on+=1
	var sp_on=0
	for r in m.spill_lights:
		if r[0].shadow_enabled:sp_on+=1
	check(sh_on>0 and sh_on<=m.local_shadow_max and sp_on<=2,"selective night local shadows stay within the nearest-light budget")
	var qwet=m.quay_finish.get_shader_parameter("night_wet") if m.quay_finish!=null else null
	var qnight=m.quay_panes.get_shader_parameter("night") if m.quay_panes!=null else null
	var qdark=m.quay_finish.get_shader_parameter("night") if m.quay_finish!=null else null
	check(qwet!=null and float(qwet)>0.5 and qnight!=null and float(qnight)>0.5 and qdark!=null and float(qdark)>0.5,"building facade wetness, night emission dimming and glass night shaders are driven at night")
	var qmoon=m.quay_finish.get_shader_parameter("moon_amount") if m.quay_finish!=null else null
	var qmdir=m.quay_finish.get_shader_parameter("moon_dir") if m.quay_finish!=null else null
	check(qmoon!=null and float(qmoon)>0.5 and qmdir!=null,"rooftop moon sheen parameters are driven at night")
	# --- all-town night ground fog + enhanced window/door spill ---
	check(m.ground_fog_nodes.size()>=16,"night ground fog volumes cover street corridors and all town/district blankets")
	var fog_targets={}
	for t in m.towns:
		if str(t.id)=="tussock":fog_targets["tussock"]=Vector2(float(t.main_x),float(t.main_z)+25.0)
		elif str(t.id)=="southfield":fog_targets["southfield"]=Vector2(float(t.main_x),float(t.main_z)-5.0)
	fog_targets["lido"]=Vector2(-180.0,-70.0)
	fog_targets["borgo"]=Vector2(-245.0,-35.0)
	fog_targets["riva"]=Vector2(-403.0,-68.0)
	var fog_covered={}
	var fog_height_ok=true
	for fv in m.ground_fog_nodes:
		if !(fv is FogVolume):continue
		var fm:ShaderMaterial=fv.material
		if fm==null:continue
		if fm.get_shader_parameter("height_tex")==null:fog_height_ok=false
		var fc:Vector2=fm.get_shader_parameter("center")
		var fh:Vector2=fm.get_shader_parameter("half_size")
		for key in fog_targets:
			var tp:Vector2=fog_targets[key]
			if absf(tp.x-fc.x)<=fh.x and absf(tp.y-fc.y)<=fh.y:fog_covered[key]=true
	check(fog_height_ok and fog_covered.size()==fog_targets.size() and fog_covered.has("tussock") and fog_covered.has("southfield") and fog_covered.has("lido") and fog_covered.has("borgo") and fog_covered.has("riva"),"night fog follows terrain heightfield and blankets Tussock/Southfield/Lido/Borgo/Riva")
	m._update_god_rays()
	var ff_ok=m.fluid_fog_mat!=null and m.fluid_fog_overlay!=null and m.fluid_fog_overlay.layers==4
	if ff_ok:
		ff_ok=m.fluid_fog_mat.get_shader_parameter("sim_state_tex")!=null and m.fluid_fog_mat.get_shader_parameter("height_tex")!=null
		var ff_amt=m.fluid_fog_mat.get_shader_parameter("fog_amount")
		ff_ok=ff_ok and ff_amt!=null and float(ff_amt)>0.25 and m.fluid_fog_amount>0.25
		ff_ok=ff_ok and m.fluid_state.size==Vector2i(m.FLUID_SIM_W*2,m.FLUID_SIM_H)
		ff_ok=ff_ok and m.fluid_state.render_target_clear_mode==SubViewport.CLEAR_MODE_NEVER
		ff_ok=ff_ok and m.fluid_step.get_shader_parameter("height_tex")!=null and m.fluid_detail!=null
		ff_ok=ff_ok and m.fluid_sim_size.x/m.FLUID_SIM_W<=.5 and m.MIST_BOUNDS.has_point(Vector2(-400,-70))
	check(ff_ok,"shallow-water Lakeside fluid fog sim + raymarch overlay are active at night with terrain height & 2D thickness map")
	m.add_fluid_fog_burst(Vector3(0.0,0.0,10.0),3.0,5.0,4.0,0.5)
	check(m.fluid_fog_bursts.size()==1,"fluid fog accepts radial push bursts (kick / splash / explosion)")
	var house_spills=0
	for rec in m.bounce_lights:
		var hl:OmniLight3D=rec[0]
		if is_instance_valid(hl) and str(hl.name).begins_with("HouseSpill"):house_spills+=1
	var max_spill=0.0
	for rec in m.spill_lights:max_spill=maxf(max_spill,float(rec[1]))
	check(house_spills>=60 and m.bounce_lights.size()>150 and m.pool_node.multimesh.visible_instance_count==m.bounce_lights.size() and max_spill>1.5,"residential window spill lights & pools cover all districts and shopfront spill is strengthened")
	# --- new district light parity fixes ---
	var townlamp_ok=false
	for rec in m.night_lights:
		var tl:OmniLight3D=rec[0]
		if is_instance_valid(tl) and float(rec[1])<=1.0 and float(rec[3])>=7.4:
			if tl.omni_range>10.5 and tl.light_energy>5.5 and tl.omni_attenuation<1.15:townlamp_ok=true
	check(townlamp_ok,"TownLife 7.5m street lamps receive the night range/energy/attenuation boost")
	var sol_ok=false
	for rec in m.night_lights:
		var sl:OmniLight3D=rec[0]
		if is_instance_valid(sl) and str(sl.get_parent().name)=="Solarium":
			sol_ok=float(rec[1])>0.95 and sl.light_energy>1.2
	check(sol_ok and m.spill_lights.size()>=17,"hillside high-energy lights classify by local terrain height and skipped single lights get spill treatment")
	# every lampglass/wick lantern site must have at least one real OmniLight (auto-repaired from wick mesh)
	var wick_missing=0;var auto_lights=0
	var qdist=m.get_node_or_null("SouthernQuay")
	if qdist!=null:
		for cnode in qdist.get_children():
			if !(cnode is Node3D):continue
			var has_wick=false;var lc=0
			for cc in cnode.get_children():
				if cc is MeshInstance3D and str(cc.name)=="wick":has_wick=true
				if cc is OmniLight3D:
					lc+=1
					if str(cc.name).begins_with("AutoFixtureLight"):auto_lights+=1
			if has_wick and lc==0:wick_missing+=1
	check(wick_missing==0 and auto_lights>=100,"all lampglass/wick lantern sites have real OmniLights (auto-repaired fixtures)")
	# --- translucent foliage fill + moonlit fog / moon shafts ---
	var fog_moon_glow=0.0
	for fmat in m.ground_fog_mats:
		var mg=fmat.get_shader_parameter("moon_glow")
		if mg!=null:fog_moon_glow=maxf(fog_moon_glow,float(mg))
	check(fog_moon_glow>0.015 and m.sun.light_volumetric_fog_energy>0.9 and m.moon_godray_strength>0.05,"moonlight illuminates night ground fog, volumetric fog and moon-gap shaft source")
	var PB=preload("res://scripts/PaintedBuilding.gd")
	check(PB.night_fill_active(),"deep-blue night sky fill is active on hand-painted StandardMaterial buildings")
	# NOTE: checked again after restoring day hour below (fill must switch off by day)
	m.set_time_of_day(day_keep)
	m._shadow_dirty=true
	m._update_local_shadows(true)
	var sh_day=0
	for l in m.shadow_candidates:
		if l.shadow_enabled:sh_day+=1
	check(sh_day==0 and m.halo_node!=null and !m.halo_node.visible,"night local shadows and lamp halos switch off by day")
	m._update_god_rays()
	check(m.fluid_fog_amount<0.01 and m.fluid_fog_overlay!=null and !m.fluid_fog_overlay.visible,"fluid fog switches off by day")
	# --- steering: full U-turn at low speed on the town pad ---
	p.inside=true;p.offset=Vector3(.22,.72,-.18);p.update_pose();p.seat()
	await ticks(6)
	check(p.driving(),"driver in seat for steering test")
	p.axes=Vector2(.85,-.06)
	var max_yaw=0.
	for i in 320:
		await ticks(1)
		max_yaw=maxf(max_yaw,absf(car.rotation.y))
		if absf(car.rotation.y)>2.4:break
	check(max_yaw>2.4,"steering can turn past old 0.39 rad cap into a full U-turn")
	var held_yaw=car.rotation.y
	p.axes=Vector2(0.,-0.08)
	await ticks(25)
	check(absf(wrapf(car.rotation.y-held_yaw,-PI,PI))<.1,"releasing steering keeps heading instead of snapping straight")
	p.axes=Vector2.ZERO
	# --- all three towns: flat pad, grounded, service zone, detailed meshes ---
	for i in 3:
		var tp=GameState.station_position(i)
		car.position=Vector3(tp.x,GameState.height_at(tp.x,tp.z)+.3,tp.z)
		car.rotation.y=0.;car.speed=0.
		await ticks(25)
		check(car.contacts>=3 and absf(car.position.y-GameState.height_at(car.position.x,car.position.z))<.25,"town %d pad is drivable and grounded"%i)
		check(GameState.in_service_zone(car.position),"town %d is inside station service zone"%i)
	var mesh_count=m.find_children("*","MeshInstance3D",true,false).size()
	check(mesh_count>350,"three detailed towns, POIs and props built (%d meshes)"%mesh_count)
	check(m.get_node_or_null("LakesideMainStreet")!=null,"Lakeside main street has a crisp asphalt overlay mesh")
	check(m.find_child("LakesideInnModel",true,false)!=null,"Lakeside Inn model is placed in town")
	var inn_mesh_count=0
	var inn=m.find_child("LakesideInnModel",true,false)
	if inn:
		for c in inn.find_children("*","MeshInstance3D",true,false): inn_mesh_count+=1
	check(inn_mesh_count>=8,"Lakeside Inn model has full mesh set (walls/roof/windows/doors/balcony/signs/decor/stairs)")
	check(m.find_child("LakesideTavernModel",true,false)!=null,"Lakeside Tavern shell GLB is placed in town")
	var tav_shell_count=0
	var tav=m.find_child("LakesideTavernModel",true,false)
	if tav:
		for c in tav.find_children("*","MeshInstance3D",true,false): tav_shell_count+=1
	check(tav_shell_count>=7,"Lakeside Tavern shell has architecture meshes (walls/roof/windows/doors/deck/stairs/signs)")
	var tav_main_sign_kept=false
	if tav:
		var sn=tav.find_child("Signs",true,false) as MeshInstance3D
		if sn!=null and sn.mesh!=null:
			for si in sn.mesh.get_surface_count():
				var smat=sn.mesh.surface_get_material(si)
				if smat!=null and smat.resource_name=="sign_tavern":tav_main_sign_kept=true
	check(tav_main_sign_kept,"Lakeside Tavern main LAKESIDE TAVERN sign board is kept")
	var tap_blade_gone=true
	var q_tap=m.get_node_or_null("SouthernQuay")
	if q_tap!=null:
		var tap_sh=q_tap.get_node_or_null("taproom/shell") as MeshInstance3D
		if tap_sh!=null and tap_sh.mesh!=null:
			for si in tap_sh.mesh.get_surface_count():
				var arr=tap_sh.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
				var ii=arr[Mesh.ARRAY_INDEX]
				if vs==null or ii==null:continue
				for t in range(0,ii.size(),3):
					if t+2>=ii.size():break
					var cc:Vector3=(vs[ii[t]]+vs[ii[t+1]]+vs[ii[t+2]])/3.0
					if cc.x>6.1 and cc.x<9.3 and cc.y>2.2 and cc.y<7.9 and cc.z>5.5 and cc.z<7.5:tap_blade_gone=false
	check(tap_blade_gone,"taproom TAP blade sign beside the tavern is removed")
	var tav_props=0
	var tp=m.find_child("LakesideTavernProps",true,false)
	if tp:
		for c in tp.get_children(): tav_props+=1
	check(tav_props>=30,"Lakeside Tavern refined component kit instances are placed (%d)"%tav_props)
	var stray_signs=0
	for l in m.find_children("*","Label3D",true,false):
		if (l.text=="CAMP" or l.text=="RUIN") and Vector2(l.global_position.x,l.global_position.z).length()<60.0:
			stray_signs+=1
	check(stray_signs==0,"camp/ruin signposts sit at their POIs instead of floating above Lakeside")
	# --- M-key full-screen world map overlay ---
	car.position=Vector3(0,0,0);car.rotation.y=0.
	await ticks(2)
	check(w.world_map!=null and !w.world_map.opened,"world map overlay exists and starts closed")
	check(w.world_map.world_to_map_km(0,0).distance_to(Vector2(7.95,7.0875))<0.001,"world origin maps to map km (7.95, 7.0875)")
	var back=w.world_map.map_km_to_world(7.95,7.0875)
	check(absf(back.x)<0.01 and absf(back.y)<0.01,"map km converts back to world coordinates")
	var ev_m=InputEventKey.new();ev_m.keycode=KEY_M;ev_m.pressed=true;Input.parse_input_event(ev_m)
	await ticks(3)
	check(w.world_map.opened and w.world_map.visible,"M opens the full-screen world map")
	var sp=w.world_map.map_km_to_screen(7.95,7.0875)
	var inv=w.world_map.screen_to_map_km(sp)
	check(inv.distance_to(Vector2(7.95,7.0875))<0.01,"map screen coordinates round-trip with cursor coordinates")
	var ev_m2=InputEventKey.new();ev_m2.keycode=KEY_M;ev_m2.pressed=true;Input.parse_input_event(ev_m2)
	await ticks(3)
	check(!w.world_map.opened and w.world_map.mouse_filter==Control.MOUSE_FILTER_IGNORE,"M releases map input immediately")
	await ticks(13)
	check(!w.world_map.opened and !w.world_map.visible,"M closes the world map")
	# save carries maps + car position in new world
	GameState.unlock_map("nz_north");GameState.parked=true
	car.position=Vector3(0,0,0);car.rotation.y=0.
	SaveSystem.save_station(w.grid,w.cargo)
	var saved=SaveSystem.read_station()
	check(saved.get("maps",{}).get("unlocked",[]).has("nz_north") and saved.get("maps",{}).get("current","")=="nz_south","save file preserves unlocked maps")
	GameState.reset()
	print("NZ MAP TEST DONE failed=",failed)
	get_tree().quit(1 if failed else 0)

func height_y(m,x,z):return m.height_at(x,z)
func cargo_count():return w.cargo.goods.size()

func check_meadow(m):
	var forest=m.get_node("MeadowGrove")
	var sample
	var expected=0
	for cell in forest.tiles.values():
		expected+=cell.size()
		if sample==null:sample=cell[0]
	check(expected>10000,"Forest is populated from the world seed")
	var stats:Dictionary=m.forest_layout_stats
	check(stats.get("main",0)>30000 and stats.get("young",0)>5000 and stats.get("grove",0)>5000,"Blue-noise forest layers generate canopy, understory and groves")
	check(m.blue_noise.size()>=256*256*2,"Tileable 256 blue-noise rank field is loaded")
	# Validate minimum trunk spacing from the generated placement (8 m hash, 3x3 neighbourhood).
	var sp_grid:Dictionary={}
	var close_pairs:=0
	var min_d2:=1e9
	for cell in forest.tiles.values():
		for item in cell:
			var pose:Transform3D=item[1]
			var px:float=pose.origin.x;var pz:float=pose.origin.z
			var hx:=int(floor(px/8.0));var hz:=int(floor(pz/8.0))
			for oz in range(-1,2):
				for ox in range(-1,2):
					var hk:=Vector2i(hx+ox,hz+oz)
					if !sp_grid.has(hk):continue
					for rec in sp_grid[hk]:
						var dx:float=px-float(rec[0]);var dz:float=pz-float(rec[1])
						var d2:float=dx*dx+dz*dz
						if d2<min_d2:min_d2=d2
						if d2<2.0*2.0:close_pairs+=1
			var gk:=Vector2i(hx,hz)
			if !sp_grid.has(gk):sp_grid[gk]=[]
			sp_grid[gk].append([px,pz])
	check(close_pairs==0 and min_d2>2.0*2.0,"Blue-noise forest enforces minimum tree spacing")
	var eye:Vector3=sample[1].origin
	forest._update(eye)
	# Near 3D trees and billboard LODs intentionally overlap inside the dither-crossfade band
	# (mirror MeadowGrove constants); outside it each tree is submitted to exactly one batch.
	var batch_expected=[]
	for i in forest.batches.size():batch_expected.append(0)
	var overlap=0
	var single=0
	for cell in forest.tiles.values():
		for entry in cell:
			var p:Vector3=entry[1].origin
			var dist:float=eye.distance_to(p)
			if dist>forest.FAR:continue
			var kind:int=entry[0]
			var near_end:float=64.0 if kind>=8 else 86.0
			var lod_begin:float=38.0 if kind>=8 else 54.0
			var near:bool=dist<near_end
			var far:bool=dist>lod_begin
			if near:batch_expected[kind]+=1
			if far:batch_expected[kind+forest.TYPES]+=1
			if near and far:overlap+=1
			elif near or far:single+=1
	var rendered=0
	var per_batch=true
	for i in forest.batches.size():
		var mm=forest.batches[i]
		rendered+=mm.visible_instance_count
		if mm.visible_instance_count!=batch_expected[i]:per_batch=false
	var wanted=0
	for c in batch_expected:wanted+=c
	check(per_batch and rendered==wanted and forest.batches[sample[0]].visible_instance_count>0,"Forest near/far split draws expected batches")
	check(overlap>0 and rendered==single+overlap*2,"Forest LOD crossfade overlaps only inside transition band")
	forest._update(Vector3(0,2500,0))
	var cleared=true
	for mm in forest.batches:
		if mm.visible_instance_count!=0:cleared=false
	check(cleared,"Forest releases distant instances")
	forest._update(car.position)
	var field=m.grass_field
	if field.headless:field._load_masks()
	var counts={"bushes":0,"flowers":0}
	var clear=true
	for x in range(-17,20,3):
		for z in range(-14,18,4):
			var key=Vector2i(x,z)
			var grid=field._build_edge_grid(x*16.,z*16.,12,16./12.)
			var center=Vector3(x*16.+8.,0,z*16.+8.)
			# The headless renderer returns identity for every MultiMesh
			# transform. Validate the real poses before submitting them.
			var poses=field._drift_poses(key,grid,center.x,center.z)
			for group in counts:
				counts[group]+=poses[group].size()
				for pose in poses[group]:
					var p=center+pose.origin
					if not field._allowed(p.x,p.z):clear=false
	print("MEADOW ",counts," trees ",expected)
	check(counts.flowers>0 and counts.bushes>0 and clear,"Drifts and shrubs obey actual ground, road and water masks")
