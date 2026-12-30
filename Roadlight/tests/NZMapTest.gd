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
