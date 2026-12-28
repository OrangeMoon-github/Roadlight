extends Node
const DB=preload("res://scripts/Installables.gd")
const FWork=preload("res://scripts/FurnitureWork.gd")
const Packing=preload("res://scripts/Packing.gd")
var w
var p
var car
var build
var room
var failed=false

func check(ok,label):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",label)

func tick(n=1):
	for i in n:await get_tree().physics_frame

func find_surface(key:String):
	for s in build.surfaces():
		if s.key==key:return s
	return {}

func uv_at(surface,local_point):
	var rel=local_point-surface.origin
	return Vector2(rel.dot(surface.u_axis),rel.dot(surface.v_axis))

func validate_at(k,surface,local_point,angle):
	var uv=uv_at(surface,local_point)
	return room._validate_at(k,surface,uv,angle,true)

func aim_at(local_point):
	p.update_pose()
	var dir=(car.to_global(local_point)-p.eye()).normalized()
	p.pitch=asin(dir.y)
	p.yaw=atan2(-dir.x,-dir.z)-car.rotation.y
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)

func find_ext(uid):
	return build.get_extension(uid)

func _ready():
	SaveSystem.path="user://deepbuild_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	await tick(5)
	p=w.players[1]
	car=w.car
	build=car.rig
	room=car.cabin
	await test_catalog_and_defaults()
	await test_hammer_flow()
	await test_furniture_rules()
	await test_openings_and_structures()
	await test_attachments()
	await test_cabin_replacement()
	await test_save_and_sync()
	await test_editor()
	print("DEEP BUILD TEST DONE failed=",failed)
	get_tree().quit(1 if failed else 0)

func test_catalog_and_defaults():
	check(DB.furniture_count()==21 and DB.furniture_index("launcher_bench")==20,"21 furniture definitions including the workshop")
	check(DB.furniture_index("cooler")==16 and DB.furniture_index("solar_array")==17,"cooler and pv array moved into furniture catalog")
	check(DB.furniture_def(16).name=="薄型冷机" and DB.furniture_def(17).name=="光伏阵列","reclassified names")
	check(DB.extension("cooler").is_empty() and DB.extension("solar_array").is_empty(),"cooler / pv are no longer extension definitions")
	check(DB.extension("bay_side").type=="attachment" and DB.extension("canopy_retract").type=="attachment" and DB.extension("platform_fold").type=="attachment","structural extensions classified")
	check(DB.extension("door_side").type=="opening" and DB.extension("window_travel").adaptive,"openings and adaptive windows")
	var mains=0
	for id in DB.extension_ids():
		if DB.extension(id).type=="main_cabin":mains+=1
	check(mains==4,"multiple collectible main cabin templates")
	check(build.main_id=="cabin_standard" and build.structures.is_empty(),"default build state")
	var counts={}
	for e in build.extensions:counts[e.def]=int(counts.get(e.def,0))+1
	check(counts.get("door_side",0)==2 and counts.get("window_travel",0)==2,"factory doors and windows installed through shared planner")
	check(room.pieces[1].placed and room.pieces[2].placed and room.pieces[10].placed and room.pieces[12].placed,"default furniture placed on real surfaces")
	var report=build.weight_report()
	check(report.rated==820. and report.total==report.build and report.cargo==0. and report.cargo_room==report.cargo_allowance and report.cargo_room>0.,"weight report has used / cargo allowance / remaining")
	check(report.get("base_mass",0.)>1900.,"base vehicle components reported separately in weight report")
	# Vehicle component concept: chassis + 4 wheels + cab are first-class components.
	var base=build.base_components()
	check(base.size()==4,"chassis, wheel, cab and fuel tank base components exposed")
	var roles=[]
	for d in base:roles.append(d.role)
	check("chassis" in roles and "wheel" in roles and "cab" in roles and "fuel_tank" in roles,"four-part vehicle base classification")
	check(car.fuel_tank_installed and absf(car.fuel_capacity()-100.)<.01,"fuel tank base component drives max fuel capacity")
	check(DB.CATEGORY_LABEL.get("extension","")=="车辆组件" and DB.CATEGORY_LABEL.get("furniture","")=="家具","component category naming")
	# Cabin front is automatically open to the fixed cab.
	check(find_surface("cabin:z-").is_empty() and find_surface("cabin:out:z-").is_empty(),"cabin front wall removed/open")
	check(!build.plan_extension("door_side","cabin","z-",Vector2.ZERO).get("ok",false),"front opening rejects blocking openings")
	var f0=find_surface("cabin:floor")
	check(f0.origin.z-f0.half_v < -1.0,"cabin floor extends forward to cab junction")
	print("  weight report ",report)

func test_hammer_flow():
	p.offset=Vector3(.3,.72,2.9)
	p.update_pose()
	aim_at(Vector3(.35,.72,3.45))
	await tick(2)
	p.plan=5
	p.place_rot=deg_to_rad(35)
	p.hammer=true
	var cand=room.candidate(p,5)
	check(cand.get("ok",false),"hammer candidate finds free real floor surface")
	if !cand.get("ok",false):
		print("  candidate failed ",cand)
		p.hammer=false
		return
	check(absf(cand.angle-deg_to_rad(35))<.001,"candidate keeps arbitrary 360 degree angle")
	var tool0=p.life.condition(6)
	room.work.begin(p,FWork.INSTALL,5,"use")
	check(room.work.jobs.has(p.peer),"5 second installation job starts")
	for i in 310:room.work.step(p,1./60.)
	check(room.pieces[5].placed and absf(room.pieces[5].angle-deg_to_rad(35))<.02,"long press installs stool at arbitrary angle")
	check(not room.work.jobs.has(p.peer) and p.life.condition(6)==tool0-7,"install consumes 7% hammer durability")
	# remove it again with the hammer
	aim_at(room.pieces[5].pos)
	await tick(2)
	check(room.hit(p)==5,"aim hit tests rotated furniture OBB")
	p.plan=-1
	room.work.begin(p,FWork.REMOVE,5,"grab")
	check(room.work.jobs.has(p.peer),"removal job starts")
	for i in 310:room.work.step(p,1./60.)
	check(not room.pieces[5].placed and room.pieces[5].stored,"removal packs furniture into warehouse")
	check(p.life.condition(6)==tool0-14,"removal consumes another 7% hammer durability")
	var crate=null
	for b in w.cargo.goods.values():
		if b.get_meta("kind")==3+5:crate=b
	check(crate!=null,"packed furniture crate exists as cargo")
	if crate:w.cargo.remove(crate.get_meta("cid"))
	p.hammer=false

func test_furniture_rules():
	# Real geometry validation, arbitrary angle and overlapping rejection.
	var floor=find_surface("cabin:floor")
	var v1=validate_at(5,floor,Vector3(.35,.72,3.45),deg_to_rad(137.))
	check(v1.get("ok",false),"37/137 degree placement on free floor valid")
	if v1.get("ok",false):
		check(absf(v1.basis.x.dot(floor.u_axis)-cos(deg_to_rad(137.)))<.01,"in-surface rotation is continuous, not 90 degree steps")
	var v2=validate_at(5,floor,Vector3(1.04,.72,1.02),0.)
	check(!v2.get("ok",false) and "重叠" in str(v2.get("reason","")),"overlapping real furniture is rejected")
	# Former hard-coded driver / wheel zones no longer block a physically free spot.
	var v3=validate_at(5,floor,Vector3(.50,.72,-.30),0.)
	check(v3.get("ok",false),"formerly hard-coded front zone accepts physically free furniture")
	# Wall mount only: bed cannot float or attach to wall.
	var wall=find_surface("cabin:x+")
	var v4=validate_at(1,wall,Vector3(1.44,1.8,1.0),0.)
	check(!v4.get("ok",false),"bed rejected on vertical wall surface (no floating rules)")
	# Cooler is furniture now and can be placed on exterior wall / roof via real surfaces.
	var out_wall=find_surface("cabin:out:x-")
	var v5=validate_at(16,out_wall,Vector3(-1.5,1.85,4.4),0.)
	check(v5.get("ok",false),"cooler installs as furniture on real exterior wall")
	if v5.get("ok",false):
		room.install_piece(p,16,v5)
		check(room.pieces[16].placed,"cooler furniture placed")
		room.remove_piece(p,16)
		var crate=null
		for b in w.cargo.goods.values():
			if b.get_meta("kind")==3+16:crate=b
		if crate:w.cargo.remove(crate.get_meta("cid"))
	var roof=find_surface("cabin:out:y+")
	var v6=validate_at(17,roof,Vector3(.3,2.92,4.1),deg_to_rad(15.))
	check(v6.get("ok",false),"pv array installs as furniture on exterior roof")
	# 360 degree wrap: near full turn equals original orientation
	var v7=validate_at(5,floor,Vector3(.35,.72,3.45),deg_to_rad(359.))
	check(v7.get("ok",false) and absf(wrapf(v7.angle-deg_to_rad(359.),-PI,PI))<.01,"near-360 degree angle accepted")
	# Warehouse fallback preserves condition, quality and locker contents.
	room.lockers[11].add(1,1,90.)
	room.pieces[11].hp=41
	room.pieces[11].grade=2
	room._warehouse(11)
	check(!room.pieces[11].placed and room.pieces[11].stored and room.pieces[11].hp==41 and room.pieces[11].grade==2,"warehouse preserves durability and grade")
	check(room.lockers[11].items.size()==1 and !w.utility.powered(11),"warehouse preserves locker contents and disconnects power")

func test_openings_and_structures():
	# Arbitrary extra door on the opposite wall, not restricted to factory slot.
	var d_plan=build.plan_extension("door_side","cabin","x-",Vector2(-1.87,0))
	check(d_plan.get("ok",false),"extra door placed at arbitrary free wall location")
	var d_res=build.install_extension("door_side","cabin","x-",Vector2(-1.87,0))
	check(d_res.get("ok",false) and d_res.extension.uid!="","second side door installed alongside original")
	# Multiple openings on the same wall.
	var w_plan=build.plan_extension("window_travel","cabin","x+",Vector2(1.27,.40))
	check(w_plan.get("ok",false),"second window added to same wall segment")
	if w_plan.get("ok",false):
		var old=w_plan.w
		check(old>=w_plan.def.min_size.x and old<=w_plan.def.size.x+.9,"adaptive window width within free span bounds")
		build.install_extension("window_travel","cabin","x+",Vector2(1.27,.40))
	# Structural partition with adaptive window + adaptive rollup.
	var st=build.add_structure("struct_partition",Vector3(0,1.76,2.9),Vector3(2.0,2.08,.06))
	check(st.get("ok",false),"parametric partition created inside cabin")
	if st.get("ok",false):
		var uid=st.uid
		var roll=build.plan_extension("door_rollup",uid,"z+",Vector2(0,0))
		check(roll.get("ok",false) and roll.w<=roll.def.max_size.x+0.01,"adaptive rollup door fits free span")
		if roll.get("ok",false):
			var rr=build.install_extension("door_rollup",uid,"z+",Vector2(0,0))
			check(rr.get("ok",false),"rollup installed on structural wall")
			if rr.get("ok",false):
				check(build.host_openings(uid,"z+").size()>=1,"opening cuts real structural face list")
				build.remove_extension(rr.extension.uid)
		var wp=build.plan_extension("window_travel",uid,"z+",Vector2(0,.12))
		check(wp.get("ok",false) and absf(wp.w-1.2)<.05,"window takes requested adaptive size when space allows")
		var wr={}
		if wp.get("ok",false):wr=build.install_extension("window_travel",uid,"z+",Vector2(0,.12))
		check(wr.get("ok",false),"window installed on partition")
		if wr.get("ok",false):
			var wid=wr.extension.uid
			var old_w=wr.extension.w
			var rr=build.resize_structure(uid,Vector3(0,1.72,2.9),Vector3(1.1,2.0,.06))
			check(rr.get("ok",false),"partition resized parametrically")
			var we=build.get_extension(wid)
			check(!we.is_empty() and we.w<old_w-.15 and we.w>=wp.def.min_size.x-.001,"window automatically shrinks to fit resized wall")
			var inv_before=build.stock("window_travel")
			var shrunk=build.resize_structure(uid,Vector3(0,1.72,2.9),Vector3(.45,2.0,.06))
			check(shrunk.get("ok",false),"partition can shrink below window minimum")
			check(build.get_extension(wid).is_empty() and build.stock("window_travel")==inv_before+1,"window returns to inventory when wall too small")
		build.remove_structure(uid)
		check(build.structures.is_empty(),"partition removed cleanly")
	# Envelope clamping prevents clipping through the cab boundary.
	var ef=build.add_structure("struct_floor",Vector3(0,5.0,3.0),Vector3(9.0,.06,9.0))
	check(ef.get("ok",false),"large structure part created")
	if ef.get("ok",false):
		var s=ef.structure
		var bb=AABB(s.pos-s.size*.5,s.size)
		check(s.size.x<=DB.extension("struct_floor").max_size.x+.001 and s.size.z<=DB.extension("struct_floor").max_size.z+.001,"parametric size clamped to max")
		check(build.ENVELOPE.encloses(bb.grow(-.001)),"structure clamped inside vehicle build boundary")
		var dup=build.add_structure("struct_floor",s.pos,s.size)
		check(!dup.get("ok",false) and "重叠" in dup.get("reason",""),"overlapping structures rejected")
		build.remove_structure(s.uid)

func test_attachments():
	# Side cargo bay on arbitrary free wall position; portal + interior + grid.
	var bay_plan=build.plan_extension("bay_side","cabin","x-",Vector2(1.81,0))
	check(bay_plan.get("ok",false),"side bay plan valid on free wall segment")
	if !bay_plan.get("ok",false):print("  bay plan fail ",bay_plan.get("reason"))
	var bay_uid=""
	var bay_res=build.install_extension("bay_side","cabin","x-",Vector2(1.81,0))
	check(bay_res.get("ok",false),"side bay installed")
	if bay_res.get("ok",false):
		bay_uid=bay_res.extension.uid
		var rb=AABB(build.ext_room(bay_res.extension))
		check(rb.size.x>0. and rb.size.y>0. and rb.size.z>0.,"bay creates real interior volume")
		check(build.grids.has(bay_uid),"bay owns a cargo grid")
		var surf=find_surface("ext:%s:floor"%bay_uid)
		check(!surf.is_empty() and surf.get("moving",false),"bay interior exposes furniture surface")
		# walking from cabin into the bay through its portal
		var mv=build.inside_move(Vector3(-1.38,.72,4.18),Vector3(-1.56,.72,4.18),"cabin")
		check(!mv.exit and String(mv.room)==bay_uid,"player can cross into bay through generated portal")
	# Retractable canopy: folded flush, expanded creates space, furniture only when expanded.
	var can_plan=build.plan_extension("canopy_retract","cabin","x+",Vector2(-1.86,0))
	check(can_plan.get("ok",false),"retractable canopy plan valid on side wall")
	if !can_plan.get("ok",false):print("  canopy plan fail ",can_plan.get("reason"))
	var can_res=build.install_extension("canopy_retract","cabin","x+",Vector2(-1.86,0))
	check(can_res.get("ok",false),"retractable canopy installed")
	if can_res.get("ok",false):
		var cid=can_res.extension.uid
		var ce=build.get_extension(cid)
		check(ce.folded and build.ext_room(ce).size==Vector3.ZERO,"canopy starts folded flush (no added space)")
		check(find_surface("ext:%s:floor"%cid).is_empty(),"no furniture surface on retracted part")
		var msg=build.toggle_extension(cid,p)
		check("展开" in msg and !build.get_extension(cid).folded,"canopy expands")
		var space=build.ext_room(build.get_extension(cid))
		check(space.size.x>1.8 and space.size.z>1.8 and space.size.x*space.size.z>3.2,"expanded canopy adds walkable interior space")
		var cs=find_surface("ext:%s:floor"%cid)
		check(!cs.is_empty() and cs.moving and cs.get("ext_uid","")==cid,"moving canopy floor is a furniture surface")
		var sv=validate_at(5,cs,cs.origin,deg_to_rad(20.))
		check(sv.get("ok",false),"furniture can be mounted on newly expanded canopy floor")
		if sv.get("ok",false):
			room.install_piece(p,5,sv)
			check(room.pieces[5].placed and room.pieces[5].attached_ext==cid and room.pieces[5].moving,"furniture records moving extension attachment")
			var fold_msg=build.toggle_extension(cid,p)
			check(not build.get_extension(cid).folded and ("移开" in fold_msg or "伸缩" in fold_msg),"retracting with furniture on moving part is blocked safely")
			room.remove_piece(p,5)
			var crate=null
			for b in w.cargo.goods.values():
				if b.get_meta("kind")==3+5:crate=b
			if crate:w.cargo.remove(crate.get_meta("cid"))
		var msg2=build.toggle_extension(cid,p)
		check("收起" in msg2 and build.get_extension(cid).folded,"canopy retracts when clear")
		build.remove_extension(cid)
	# Folding platform on an arbitrary structural wall; moving furniture follows translation.
	var wall=build.add_structure("struct_partition",Vector3(0,1.5,6.2),Vector3(3.0,2.0,.06))
	check(wall.get("ok",false),"exterior test wall created for platform")
	if wall.get("ok",false):
		var wid=wall.uid
		var pf=build.plan_extension("platform_fold",wid,"z+",Vector2(0,.2))
		check(pf.get("ok",false),"folding platform plan valid on arbitrary vertical wall")
		if pf.get("ok",false):
			var pr=build.install_extension("platform_fold",wid,"z+",Vector2(0,.2))
			check(pr.get("ok",false),"folding platform installed")
			if pr.get("ok",false):
				var pid=pr.extension.uid
				check(find_surface("ext:%s:top"%pid).is_empty(),"folded platform hides furniture surface")
				var pm=build.toggle_extension(pid,p)
				check("展开" in pm,"platform expands")
				var top=find_surface("ext:%s:top"%pid)
				check(!top.is_empty() and top.get("moving",false),"expanded platform exposes moving top surface")
				var cv=validate_at(18,top,top.origin,0.)
				check(cv.get("ok",false),"chair mounts on expanded platform top")
				if cv.get("ok",false):
					room.install_piece(p,18,cv)
					check(room.pieces[18].placed and room.pieces[18].attached_ext==pid,"chair attached to platform")
					var old_pos=room.pieces[18].pos
					build.toggle_extension(pid,p)
					room.remove_piece(p,18)
					var crate2=null
					for b in w.cargo.goods.values():
						if b.get_meta("kind")==3+18:crate2=b
					if crate2:w.cargo.remove(crate2.get_meta("cid"))
				var fold=build.toggle_extension(pid,p)
				check("收起" in fold,"platform folds when clear")
				build.remove_extension(pid)
		build.remove_structure(wid)
	# Extension inventory preserves each part's own durability.
	if bay_uid!="":
		var be=build.get_extension(bay_uid)
		be.hp=37
		build.remove_extension(bay_uid)
		var arr=build.inventory_items.get("bay_side",[])
		check(arr.size()>0 and int(arr.back())==37,"removed extension keeps its own durability in inventory")
		var again=build.install_extension("bay_side","cabin","x-",Vector2(1.81,0))
		check(again.get("ok",false) and again.extension.hp==37,"reinstalled extension keeps 37 durability")
		if again.get("ok",false):build.remove_extension(again.extension.uid)

func test_cabin_replacement():
	car.reset_car()
	p.offset=Vector3(.22,.72,-.18)
	p.update_pose()
	await tick(2)
	check(build.main_id=="cabin_standard","reset before cabin replacement")
	# store something in the fridge to verify locker contents survive.
	room.lockers[11].add(2,1,80.)
	var placed_before=0
	var old_pos={}
	for k in DB.furniture_count():
		if room.pieces[k].placed:
			placed_before+=1
			old_pos[k]=room.pieces[k].pos
	var compact_before=build.stock("cabin_compact")
	var res=build.replace_main_cabin("cabin_compact",true)
	check(res.get("ok",false) and build.main_id=="cabin_compact","main cabin template replaced")
	check(build.stock("cabin_compact")==compact_before-1 and build.stock("cabin_standard")==1,"old cabin returned to inventory, new consumed")
	check(room.lockers[11].items.size()==1,"locker contents preserved across shell replacement")
	check(room.pieces.size()==DB.furniture_count(),"all furniture serials retained")
	var lost=0
	var adapted=0
	var all_valid=true
	for k in DB.furniture_count():
		var q=room.pieces[k]
		if q.placed:
			if !room._still_valid(k).get("ok",false):all_valid=false
			if old_pos.has(k) and q.pos.distance_to(old_pos[k])>.01:adapted+=1
		elif !q.stored and !q.sold and !Packing.boxed(room,k):
			lost+=1
	check(lost==0,"no furniture lost on cabin replacement")
	check(all_valid,"every surviving furniture piece is valid against new real geometry")
	check(adapted>=1 or placed_before==0,"furniture adaptively re-layouts/moves when shell dimensions change")
	check(build.extensions.size()>0,"compatible doors/windows adapt to new cabin instead of vanishing")
	# Switch to the largest template and back.
	var r2=build.replace_main_cabin("cabin_longexp",true)
	check(r2.get("ok",false) and build.main_id=="cabin_longexp","second main cabin replacement")
	check(build.stock("cabin_compact")==compact_before,"previous template returned to stock")

func test_save_and_sync():
	car.reset_car()
	p.offset=Vector3(.22,.72,2.9)
	p.update_pose()
	await tick(2)
	var st=build.add_structure("struct_partition",Vector3(0,1.76,2.9),Vector3(2.0,2.08,.06))
	check(st.get("ok",false),"save setup partition")
	var door=build.install_extension("door_side","cabin","x-",Vector2(-1.87,0))
	check(door.get("ok",false),"save setup door")
	var floor=find_surface("cabin:floor")
	var sv=validate_at(5,floor,Vector3(.35,.72,3.45),deg_to_rad(33.))
	check(sv.get("ok",false),"save setup stool placement")
	if sv.get("ok",false):room.install_piece(p,5,sv)
	room.lockers[11].add(1,2,70.)
	w.utility.charge=512.
	build.thermal.degrees=25.
	GameState.parked=true
	SaveSystem.save_station(w.grid,w.cargo)
	var data=SaveSystem.read_station()
	check(not data.is_empty() and int(data.version)==8,"version 8 save written and validated")
	var saved_ext_count=build.extensions.size()
	var saved_structs=build.structures.size()
	var saved_inv=build.stock("door_side")
	# mutate then restore
	car.reset_car()
	check(build.main_id=="cabin_standard" and build.structures.is_empty() and !room.pieces[5].placed,"state changed before restore")
	SaveSystem.restore(data,w.grid,w.cargo)
	p.life.sync(data.survivor)
	check(build.main_id=="cabin_standard" and build.structures.size()==saved_structs and build.extensions.size()==saved_ext_count,"build restored from save")
	check(build.stock("door_side")==saved_inv,"extension inventory restored")
	check(room.pieces[5].placed and absf(room.pieces[5].angle-deg_to_rad(33.))<.02,"furniture transform/angle restored")
	check(room.lockers[11].items.size()==1,"locker contents restored")
	check(absf(w.utility.charge-512.)<1. and absf(build.thermal.degrees-25.)<.5,"utility and climate restored")
	# pack / sync round trip used by multiplayer
	var bpack=build.pack()
	var fpack=room.pack()
	var cpack=room.contents()
	var counts=room.pieces.filter(func(q):return q.placed).size()
	build.reset()
	room.reset()
	build.sync(bpack)
	room.sync(fpack)
	room.restore_contents(cpack)
	check(build.structures.size()==saved_structs and build.extensions.size()==saved_ext_count,"network pack/sync restores extensions")
	check(room.pieces.filter(func(q):return q.placed).size()==counts,"network pack/sync restores furniture")
	check(room.lockers[11].items.size()==1,"network pack/sync restores locker contents")

func test_editor():
	car.reset_car()
	p.offset=Vector3(.22,.72,-.18)
	p.update_pose()
	GameState.parked=true
	p.inside=false;p.roof=false;p.update_pose()
	w.try_open_editor()
	check(w.editor.active,"god-view editor opens while parked")
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"editor releases mouse capture")
	# grid snapping utility for optional point-grid placement
	var info=build.face_info("cabin","x+")
	var snapped=build.snap_face_uv(info,Vector2(1.07,.31),.25)
	check(absf(snapped.x*4.-roundf(snapped.x*4.))<.001 and absf(snapped.y*4.-roundf(snapped.y*4.))<.001,"optional grid snapping quantises to 0.25m")
	# base component tab shows chassis/wheels/cab
	w.editor.tab="base"
	var base_items=w.editor._items_for_tab()
	check(base_items.size()==4 and base_items.any(func(r):return r[0]=="chassis_standard") and base_items.any(func(r):return r[0]=="wheel_road") and base_items.any(func(r):return r[0]=="cab_standard") and base_items.any(func(r):return r[0]=="fuel_tank"),"editor base tab lists four-part vehicle components")
	# Installed components are pickable, selectable, highlighted and draggable.
	var ext=null
	for e in build.extensions:
		if e.def=="window_travel" and e.face=="x-":ext=e
	check(ext!=null,"installed window exists for editor selection test")
	if ext!=null:
		var wi=build.face_info(ext.host,ext.face)
		var center=build.face_point(wi,ext.u,ext.v)
		var o=center+wi.normal*4.
		var d=(center-o).normalized()
		var picked=w.editor._pick_extension(o,d)
		check(!picked.is_empty() and picked.uid==ext.uid,"installed component pickable in editor")
		# move installed component by drag API
		var moved=false
		for du in [.25,-.25,.5,-.5,.8,-.8]:
			var old_u=ext.u
			var plan=build.plan_extension(ext.def,ext.host,ext.face,Vector2(ext.u+du,ext.v),ext.uid)
			if plan.get("ok",false):
				var res=build.move_extension(ext.uid,Vector2(ext.u+du,ext.v))
				check(res.get("ok",false) and absf(ext.u-old_u)>.05,"installed component draggable along host surface")
				moved=res.get("ok",false)
				break
		check(moved,"found free drag position for installed window")
		# selection ghost for installed extension
		w.editor.selected_def=""
		w.editor.selected_structure=""
		w.editor.selected_uid=ext.uid
		w.editor._update_selection_ghost()
		check(w.editor._ghost!=null and w.editor._ghost.visible,"selected installed component highlighted")
		# right-button orbit drag must NOT clear selection
		var press=InputEventMouseButton.new()
		press.button_index=MOUSE_BUTTON_RIGHT;press.pressed=true;press.position=Vector2(700,400)
		w.editor.handle_input(press)
		var motion=InputEventMouseMotion.new()
		motion.position=Vector2(760,430);motion.relative=Vector2(60,30)
		w.editor.handle_input(motion)
		var release=InputEventMouseButton.new()
		release.button_index=MOUSE_BUTTON_RIGHT;release.pressed=false;release.position=Vector2(760,430)
		w.editor.handle_input(release)
		check(w.editor.selected_uid==ext.uid,"right-drag orbit keeps installed component selected")
	w.editor.close()
	check(!w.editor.active,"editor closes cleanly")
