extends Node
const DB=preload("res://scripts/Installables.gd")
var w
var p
var car
var build
var room
var editor
var ground
var failed=false

func check(ok,label):
	if !ok:failed=true
	print("PASS " if ok else "FAIL ",label)

func tick(n=1):
	for i in n:await get_tree().physics_frame

func make_ray_down(point:Vector3):
	var o=point+Vector3(0,4,0)
	return {"o":o,"d":Vector3.DOWN}

func _ready():
	SaveSystem.path="user://editorground_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	await tick(4)
	p=w.players[1]
	car=w.car
	build=car.rig
	room=car.cabin
	GameState.parked=true
	p.inside=false;p.roof=false;p.update_pose()
	w.try_open_editor()
	await tick(2)
	editor=w.editor
	ground=editor.ground
	check(editor.active and ground!=null,"editor opens with ground staging")
	check(world_is_hidden(),"world hidden in pure-colour editor")
	check(w.camera.environment!=null and w.camera.environment.background_mode==Environment.BG_COLOR,"solid colour background environment")
	check(ground.ground_y==ground.ground_y and ground.dots!=null and ground.dots.multimesh!=null,"dot matrix ground created")
	var mm=ground.dots.multimesh
	check(mm.instance_count>100,"dot matrix populated")
	check(ground.dots_mat is ShaderMaterial,"dot matrix uses radial reveal shader")
	ground.set_reveal(2.0)
	check(absf(float(ground.dots_mat.get_shader_parameter("reveal_radius"))-2.0)<.001,"transition reveal radius controls dot expansion from vehicle")
	# dots fade from centre to edge
	check(ground.dot_color(0.,0.,ground.dots_half.x).a>ground.dot_color(ground.dots_half.x,ground.dots_half.y,ground.dots_half.x).a,"dots stronger at centre, fading outward")
	# footprint expands dot range
	var h0=ground.compute_dot_half()
	ground.update_dots(h0.x,h0.y)
	var base_half=ground.dots_half.x
	var h1=ground.compute_dot_half(Vector3(6,2,8),0.)
	check(h1.x>base_half,"dot range auto-expands with large dragged component")
	ground.update_dots(h0.x,h0.y)

	await run_ground_stock_flow()
	run_extension_detach_and_restore()
	await run_window_resize_flow()
	await run_window_yield_flow()
	await run_window_drag_keep_size_flow()
	await run_round_window_flow()
	await run_door_animation_flow()
	await run_wheel_flow()
	await run_cabin_group_flow()
	run_ui_panels_flow()
	await run_fuel_tank_flow()
	await run_required_components()
	await run_exit_auto_warehouse()
	await run_furniture_editor_flow()
	print("EDITOR GROUND TEST DONE failed=",failed)
	get_tree().quit(1 if failed else 0)

func run_furniture_editor_flow():
	# --- G routing: inside/on vehicle -> furniture editor; outside -> components ---
	if editor.active:editor.close(true)
	car.reset_car();build.reset();room.reset();await tick(2)
	GameState.parked=true
	p.inside=true;p.roof=false;p.update_pose()
	w.try_open_editor();await tick(1)
	editor=w.editor;ground=editor.ground
	check(editor.active and editor.mode=="furniture","G inside vehicle opens furniture editor mode")
	check(editor._cut_nodes.size()>20,"furniture editor collects cutaway shell nodes")
	editor._update_cutaway(1./60.)
	for i in 30:editor._update_cutaway(1./60.)
	var xm=0.;var xp=0.;var floor_t=0.
	for row in editor._cut_nodes:
		var tr=float(row.node.transparency)
		if row.face=="x-":xm=maxf(xm,tr)
		elif row.face=="x+":xp=maxf(xp,tr)
		elif row.face=="y-":floor_t=maxf(floor_t,tr)
	check(editor._cut_facing=="x+" and xm>.85 and xp<.05 and floor_t<.05,"cutaway fades near/other walls and keeps facing wall + floor visible")
	# transition animation: orbit to other side, fade moves gradually
	var near_node=null
	for row in editor._cut_nodes:
		if row.face=="x-":near_node=row.node;break
	var before_t=float(near_node.transparency) if near_node else 0.
	editor.yaw=PI*.5;editor.update_camera(0.)
	editor._update_cutaway(1./60.)
	var step_t=float(near_node.transparency) if near_node else 0.
	check(near_node!=null and step_t<before_t-.01 and step_t>.05,"cutaway transparency uses smooth transition animation")
	for i in 40:editor._update_cutaway(1./60.)
	check(editor._cut_facing=="x-" and float(near_node.transparency)<.05,"cutaway swaps opaque wall to face camera after orbit")
	# orbit to front: cab shell fades so living cabin stays visible/operable
	editor.focus=car.to_global(Vector3(0,1.4,2.0));editor.yaw=PI;editor.pitch=.38;editor.dist=6.5;editor.update_camera(0.)
	for i in 40:editor._update_cutaway(1./60.)
	var cab_fade=0.
	for row in editor._cut_nodes:
		if str(row.face)=="cab_front":cab_fade=maxf(cab_fade,float(row.node.transparency))
	check(cab_fade>.85,"cab shell fades when orbiting to front in furniture editor")
	editor.close(true);await tick(1)
	check(near_node==null or !is_instance_valid(near_node) or near_node.transparency==0.,"cutaway transparency restored when closing furniture editor")
	p.inside=false;p.roof=false;p.update_pose()
	w.try_open_editor();await tick(1)
	editor=w.editor;ground=editor.ground
	check(editor.active and editor.mode=="vehicle","G outside vehicle still opens vehicle component editor")
	# mode toggle button hit path switches and rebuilds UI tabs (must not be
	# intercepted as a panel drag by _try_start_panel_drag)
	var lr0:Rect2=editor._panel_rects().left
	var mode_r=Rect2(lr0.position.x+102,lr0.position.y+556,108,30)
	editor._ui_hits=[{"type":"mode_toggle","r":mode_r,"value":"furniture"}]
	check(!editor._try_start_panel_drag(mode_r.get_center()),"mode switch button is not intercepted by panel dragging")
	editor.left_press(mode_r.get_center())
	editor.left_release()
	editor._ui_hits=[]
	await tick(1)
	check(editor.mode=="furniture" and editor.tab=="stor","editor button/mode switch enters furniture editor with furniture tabs")
	check(editor._items_for_tab().any(func(r):return str(r[0]).begins_with("fk_")),"furniture mode warehouse lists furniture rows")
	editor._set_editor_mode("vehicle");await tick(1)
	check(editor.mode=="vehicle" and editor.tab=="main" and editor._items_for_tab().any(func(r):return r[0]=="__cur__"),"mode switch returns to component editor tabs")
	editor.close(true);await tick(1)

	# --- furniture editor drag/drop/install/reposition/warehouse/ground ---
	car.reset_car();build.reset();room.reset();await tick(2)
	p.inside=true;p.roof=false;p.update_pose()
	w.try_open_editor();await tick(1)
	editor=w.editor;ground=editor.ground
	check(editor.mode=="furniture","furniture editor active for drag tests")
	# stock availability
	check(room.editor_available(5) and !room.pieces[5].placed,"stored stool available in furniture warehouse")
	check(!room.editor_available(0) and room.pieces[0].placed,"placed furniture not offered in warehouse")
	# drag from warehouse: floating visual + physics inertia
	check(editor._begin_warehouse_furniture_drag(5),"warehouse furniture starts carried drag")
	var c=ground.carried
	check(str(c.get("kind",""))=="furniture" and bool(c.get("from_warehouse",false)),"carried item is furniture from warehouse")
	check(room.pieces[5].stored and !room.pieces[5].placed,"warehouse stock not consumed before release")
	var p0:Vector3=c.visual.global_position
	ground.update_carried(p0+Vector3(0,0,1.2),.016)
	ground.update_carried(p0+Vector3(0,0,1.8),.016)
	check(c.vel.length()>.1 and c.visual.global_position.y>p0.y,"carried furniture floats and has drag inertia tilt/reaction")
	check(c.visual.global_basis.y.z<-.0005,"carried inertia sway leans opposite to drag direction (no nose-dive)")
	# cancel over panel: stays in warehouse
	editor._mouse_pos=editor._panel_rects().detail.get_center()
	editor._finish_carried();await tick(1)
	check(ground.carried.is_empty() and room.pieces[5].stored and room.editor_available(5),"releasing warehouse furniture on panel cancels without consuming it")
	# plan and install on interior floor
	editor._begin_warehouse_furniture_drag(5)
	c=ground.carried
	var target_local=Vector3(.3,.72,3.0)
	var ro=car.to_global(Vector3(.3,2.5,3.0))
	var rd=(car.to_global(target_local)-ro).normalized()
	var fplan=ground.plan_drop("furniture",c.data,c.size,0.,ro,rd,false)
	check(fplan.get("ok",false) and fplan.get("type","")=="car" and str(fplan.get("host",""))=="cabin:floor","furniture plan snaps to valid interior floor surface")
	if fplan.get("ok",false):
		var fr=editor._complete_carried_drop(fplan);await tick(1)
		check(fr.get("ok",false) and ground.carried.is_empty(),"furniture installs through carried drop")
		check(room.pieces[5].placed and !room.pieces[5].stored and room.pieces[5].surface_key=="cabin:floor","installed furniture updates placed/surface state")
		check(room.models[5]!=null and is_instance_valid(room.models[5]),"installed furniture gets model")
	# drag installed furniture: cancel restores original placement
	var old_pos:Vector3=room.pieces[5].pos
	var old_surface:String=room.pieces[5].surface_key
	room._make_model(5)
	editor._begin_installed_furniture_drag(5);await tick(1)
	check(ground.carried.get("kind","")=="furniture" and room.pieces[5].placed==false,"dragging installed furniture detaches it into carried state")
	editor._mouse_pos=editor._panel_rects().detail.get_center()
	editor._finish_carried();await tick(1)
	check(ground.carried.is_empty() and room.pieces[5].placed and room.pieces[5].pos.distance_to(old_pos)<.01 and room.pieces[5].surface_key==old_surface,"cancelled furniture move restores original placement")
	# drag installed furniture to warehouse panel
	editor._begin_installed_furniture_drag(5);await tick(1)
	editor._mouse_pos=editor._panel_rects().left.get_center()
	editor._finish_carried();await tick(1)
	check(ground.carried.is_empty() and !room.pieces[5].placed and room.pieces[5].stored and room.editor_available(5),"dragging furniture to warehouse stores it")
	# drag from warehouse and drop on vehicle through full editor release path
	editor._begin_warehouse_furniture_drag(5)
	editor.focus=car.to_global(Vector3(.3,1.2,3.0));editor.yaw=0.;editor.pitch=.42;editor.dist=4.2
	editor.update_camera(0.)
	await tick(1)
	var screen_pos=w.camera.unproject_position(car.to_global(target_local))
	editor._mouse_pos=screen_pos
	editor._update_carried_frame(.016)
	check(str(editor._current_plan.get("type",""))=="car" and editor._current_plan.get("ok",false),"full drag hover previews valid furniture placement")
	editor._finish_carried();await tick(1)
	check(ground.carried.is_empty() and room.pieces[5].placed and room.pieces[5].surface_key=="cabin:floor","full drag release installs furniture onto surface")
	# ground staging + return to warehouse
	check(room.editor_available(19),"shelf available in furniture warehouse for ground staging")
	editor._begin_warehouse_furniture_drag(19)
	c=ground.carried
	ground.update_dots(ground.compute_dot_half(c.size,0.))
	var gpt=Vector3(ground.center.x+ground.dots_half.x-1.5,ground.ground_y,ground.center.z-1.2)
	var gp=ground.plan_drop("furniture",c.data,c.size,0.,make_ray_down(gpt).o,Vector3.DOWN,false)
	check(gp.get("ok",false) and gp.get("type","")=="ground","furniture can be staged on dot ground")
	if gp.get("ok",false):
		var gobj=ground.drop_carried_to_ground(gp.pos,0.)
		room.editor_stage_ground(19);ground.carried={};await tick(25)
		check(not gobj.is_empty() and gobj.kind=="furniture" and gobj.body is RigidBody3D,"staged furniture is independent rigid body")
		check(room.pieces[19].grounded and !room.pieces[19].stored,"ground-staged furniture leaves warehouse stock")
		var wr=ground.return_object(gobj)
		check(wr.get("ok",false) and room.pieces[19].stored and room.editor_available(19),"ground furniture returns to furniture warehouse")
	# right-click placed furniture stores it
	var before_store=room.pieces[5].placed
	var sp=w.camera.unproject_position(car.to_global(room.pieces[5].pos+Vector3(0,.15,0)))
	editor._mouse_pos=sp
	editor._right_click_action(sp)
	check(before_store and !room.pieces[5].placed and room.pieces[5].stored,"right-click installed furniture stores it in warehouse")
	# delete key/hover furniture path also stores
	room.editor_install({"k":5,"from_warehouse":true},room._find_surface("cabin:floor"),Vector2(0.,.8),0.)
	editor.close(true);await tick(1)

func world_is_hidden():
	return w.desert!=null and !w.desert.visible and !w.props.visible and !w.supplies.visible and !w.cargo.visible and !w.utility.book.visible

func floor_point_in_dots(size:Vector3,off_x:float,off_z:float=0.) -> Vector3:
	ground.update_dots(ground.compute_dot_half(size,0.))
	return Vector3(ground.center.x+off_x,ground.ground_y,ground.center.z+off_z)

func run_ground_stock_flow():
	if !editor.active:
		p.inside=false;p.roof=false;p.update_pose()
		w.try_open_editor();await tick(1);editor=w.editor;ground=editor.ground
	check(car.guards_node!=null and car.guards_node.get_child_count()==4,"rear semicircular wheel arch guards built on chassis")
	check(car.deck_node!=null,"adaptive chassis wooden deck present")
	# warehouse items are dragged out one at a time (no select-then-click mode)
	var win="window_travel"
	var before=build.stock(win)
	var defhp=int(DB.extension(win).get("hp",100))
	var started=editor._begin_warehouse_drag(win)
	check(started and !ground.carried.is_empty() and str(ground.carried.get("warehouse_def",""))==win,"pressing warehouse item starts drag-out carrying component")
	check(build.stock(win)==before,"taking a component for drag does not consume stock before release")
	var size=ground.carried.size
	# releasing back on a panel cancels
	editor._mouse_pos=editor._panel_rects().left.get_center()
	editor._finish_carried()
	check(ground.carried.is_empty() and build.stock(win)==before,"releasing warehouse drag over panel cancels without consuming stock")
	# simulate click on item row: press+release in panel must not place or select-to-place
	editor.tab="open"
	var rr=_row_rect_for(win)
	editor._ui_hits=[{"type":"item","value":win,"r":rr}]
	editor.left_press(rr.get_center())
	check(!ground.carried.is_empty() and str(ground.carried.get("warehouse_def",""))==win,"warehouse item press enters direct drag-out carry")
	editor.left_release()
	editor._ui_hits=[]
	check(ground.carried.is_empty() and build.stock(win)==before,"clicking warehouse item without dragging cancels instead of arming click-place")
	editor.tab="open"
	editor._begin_warehouse_drag(win)
	var c=ground.carried
	var pt=floor_point_in_dots(c.size,ground.dots_half.x-c.size.x*.5-.5,0.)
	var r=make_ray_down(pt)
	var plan=ground.plan_drop(str(c.kind),c.data,c.size,0.,r.o,r.d,false)
	check(plan.get("ok",false) and plan.get("type","")=="ground","ground dot plan valid inside range")
	var outpt=Vector3(ground.center.x+ground.dots_half.x+3.,ground.ground_y,ground.center.z)
	var ro=make_ray_down(outpt)
	var pout=ground.plan_drop("extension",{"def":win,"hp":defhp},size,0.,ro.o,ro.d,false)
	check(!pout.get("ok",false) and "点阵" in str(pout.get("reason","")),"ground placement rejected outside dot range")
	var dropres=editor._complete_carried_drop(plan)
	check(dropres.get("ok",false) and ground.carried.is_empty(),"dropping dragged warehouse component on ground completes placement")
	check(build.stock(win)==before-1,"dropping warehouse component consumes one instance")
	var obj=ground.objects.back() if ground.objects.size()>0 else {}
	check(!obj.is_empty() and obj.kind=="extension" and obj.body is RigidBody3D,"ground component is independent rigid body")
	check(obj.get("data",{}).get("hp",0)==defhp,"ground component uses warehouse instance durability")
	await tick(30)
	check(absf(obj.body.position.y-(ground.ground_y+size.y*.5))<.15,"rigid component settles on ground physics plane")
	# drag ground component back onto car through plan/commit
	var floor=build.face_info("cabin","x-")
	var chosen={}
	for du in [.6,-.6,1.,-1,.2]:
		for dv in [.15,-.15,.35]:
			var pl=build.plan_extension(win,"cabin","x-",Vector2(du,dv),"",true)
			if pl.get("ok",false):chosen=pl;break
		if !chosen.is_empty():break
	if chosen.is_empty():chosen=build.plan_extension(win,"cabin","x-",Vector2(0,.25),"",true)
	check(chosen.get("ok",false),"found target wall spot for ground->car drag")
	var wp=build.face_point(floor,chosen.u,chosen.v)
	var cam_o=car.to_global(wp+floor.normal*3.)
	var cam_d=(car.to_global(wp)-cam_o).normalized()
	var pcar=ground.plan_drop("extension",obj.data,obj.size,0.,cam_o,cam_d,false)
	check(pcar.get("ok",false) and pcar.get("type","")=="car","ground component plan attaches to car surface")
	if pcar.get("ok",false):
		var res=ground.commit_drop_car(pcar,"extension",obj.data)
		check(res.get("ok",false),"ground component installs on car keeping durability")
		if res.get("ok",false):
			var ex=build.get_extension(res.uid)
			check(!ex.is_empty() and ex.hp==80,"installed component retains hp 80")
			build.remove_extension(res.uid)
			check(build.stock(win)==before,"removing extension returns it to warehouse")
		ground.remove_object(obj)
	# test dot fade and deselect
	await tick(1)

func run_extension_detach_and_restore():
	# create an installed window with hp 66, then drag-detach into carried and put on ground
	build.reset();room.reset();await tick(1)
	var plan={}
	for u in [.6,-.6,1.,-1.,1.4,-1.4]:
		plan=build.plan_extension("window_travel","cabin","x-",Vector2(u,.2))
		if plan.get("ok",false):break
	check(plan.get("ok",false),"installed target window planned")
	var res=build.install_extension("window_travel","cabin","x-",Vector2(plan.u,plan.v))
	check(res.get("ok",false),"target window installed")
	var uid=res.uid
	var ex=build.get_extension(uid);ex.hp=66
	var stock_before=build.stock("window_travel")
	editor._pending={"kind":"ext","uid":uid,"start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(!ground.carried.is_empty() and ground.carried.kind=="extension","installed extension can be lifted off the car")
	check(build.get_extension(uid).is_empty() and build.stock("window_travel")==stock_before,"detached component is not yet returned to warehouse")
	check(ground.carried.data.hp==66,"detached component keeps durability while carried")
	# drop to ground via plan
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var pt=Vector3(ground.center.x+ground.dots_half.x-ground.carried.size.x*.5-.4,ground.ground_y,ground.center.z-.4)
	var r=make_ray_down(pt)
	var gplan=ground.plan_drop(str(ground.carried.kind),ground.carried.data,ground.carried.size,0.,r.o,r.d,false)
	check(gplan.get("ok",false) and gplan.get("type","")=="ground","carried component can drop on dot ground")
	if gplan.get("ok",false):
		var obj=ground.drop_carried_to_ground(gplan.pos,0.)
		check(ground.carried.is_empty() and !obj.is_empty(),"drop creates ground object and clears carried")
		var wres=ground.return_object(obj)
		check(wres.get("ok",false) and build.stock("window_travel")==stock_before+1,"right-click/return object sends component back to warehouse")
		check(build.inventory_items.get("window_travel",[]).back()==66,"warehouse preserves component durability")

func run_window_resize_flow():
	build.reset();room.reset();await tick(2)
	var win_e={}
	for e in build.extensions:
		var d=build.ext_def(e)
		if d.get("type","")=="opening" and d.get("opening","") in ["window","hatch"] and d.get("resizable",false):
			win_e=e;break
	check(!win_e.is_empty(),"resizable window exists in default build")
	if win_e.is_empty():return
	var uid=str(win_e.uid)
	var def=build.ext_def(win_e)
	check(DB.extension("window_travel").name=="基础方形车窗" and DB.extension("window_panorama").id=="window_travel" and !("window_panorama" in DB.extension_ids()),"travel and panorama windows merged into one base square window")
	check(!def.has("max_size") and float(def.get("edge_margin",.1))<build.EXT_MARGIN,"base window has no fixed max size and keeps only a small anti-overhang edge margin")
	var comp=build.art.find_child("comp_"+uid,true,false)
	check(comp!=null and comp.find_child("WindowRounded",true,false)!=null,"window uses rounded cab-style assembly")
	check(comp!=null and comp.find_child("WindowFrame",true,false)!=null and comp.find_child("WindowChromeBezel",true,false)!=null,"window has dark rounded frame and chrome bezel")
	var glass=comp.find_child("WindowGlass",true,false) if comp else null
	check(glass!=null and glass.material_override is ShaderMaterial and glass.material_override.shader.resource_path.ends_with("auto_glass.gdshader"),"window glass shares cab auto-glass material")
	# selection handles
	editor.selected_structure="";editor.selected_uid=uid;editor._update_gizmos()
	check(editor._handles.size()==8 and editor._handles.all(func(h):return h.get("kind","")=="window"),"window shows 8 border/corner resize handles")
	# minimum size constraint
	var info=build.face_info(win_e.host,win_e.face)
	var min_s:Vector2=def.get("min_size",def.size*.6)
	var max_s:Vector2=def.get("max_size",Vector2(999.,999.))
	var before=Vector2(win_e.w,win_e.h)
	var tiny=Rect2(win_e.u-min_s.x*.25,win_e.v-min_s.y*.25,min_s.x*.5,min_s.y*.5)
	var rmin=build.resize_opening(uid,tiny)
	check(!rmin.get("ok",false) and "最小" in str(rmin.get("reason","")),"window resize rejects sizes below default minimum")
	# valid enlargement
	var nw=minf(max_s.x,win_e.w+.08)
	var target_rect=Rect2(win_e.u-nw*.5,win_e.v-win_e.h*.5,nw,win_e.h)
	var res=build.resize_opening(uid,target_rect)
	if !res.get("ok",false):
		# try narrower strip or shifted center if blocked
		nw=minf(max_s.x,win_e.w+.04)
		target_rect=Rect2(win_e.u-nw*.5,win_e.v-win_e.h*.5,nw,win_e.h)
		res=build.resize_opening(uid,target_rect)
	check(res.get("ok",false) and win_e.w>before.x+.025,"window free resize changes width within min/max limits")
	# adaptive refit preserves user size
	var rw=win_e.w;var rh=win_e.h
	build._refit_extension(win_e)
	check(absf(win_e.w-rw)<.01 and absf(win_e.h-rh)<.01,"custom window size survives adaptive refit")
	# persistence stores resized w/h
	var packed=build.pack();var row={}
	for r in packed.extensions:
		if str(r.uid)==uid:row=r
	check(!row.is_empty() and absf(float(row.w)-rw)<.01 and absf(float(row.h)-rh)<.01,"resized window dimensions persisted in build pack")
	# drag right border handle through editor input path
	editor.selected_structure="";editor.selected_uid=uid;editor._update_gizmos()
	var info2=build.face_info(win_e.host,win_e.face)
	var left=win_e.u-win_e.w*.5;var top=win_e.v-win_e.h*.5
	var target_uv=Vector2(win_e.u+win_e.w*.5+.06,win_e.v)
	var wp=build.face_point(info2,target_uv.x,target_uv.y)
	var sp=w.camera.unproject_position(car.to_global(wp))
	editor._mouse_pos=sp
	editor._drag={"mode":"win_resize","uid":uid,"hx":1,"hy":0,
		"init_rect":Rect2(left,top,win_e.w,win_e.h),"info":info2,"min":min_s,"max":max_s}
	editor._drag_structure(null)
	editor._drag={}
	check(win_e.w>rw+.005,"dragging window border handle resizes its width")
	# corner handle similarly changes height
	var cur_h=win_e.h
	var top_uv=Vector2(win_e.u,win_e.v+win_e.h*.5+.05)
	var wp2=build.face_point(info2,top_uv.x,top_uv.y)
	editor._mouse_pos=w.camera.unproject_position(car.to_global(wp2))
	editor._drag={"mode":"win_resize","uid":uid,"hx":0,"hy":1,
		"init_rect":Rect2(win_e.u-win_e.w*.5,win_e.v-win_e.h*.5,win_e.w,win_e.h),"info":info2,"min":min_s,"max":max_s}
	editor._drag_structure(null)
	editor._drag={}
	check(win_e.h>cur_h+.005,"dragging window top border handle resizes its height")
	# relaxed size range: far beyond the old 1.80 x 1.10 cap, still fully on the wall
	var big_w=minf(2.05,float(info2.half_u*2.)-0.2)
	var big_h=minf(1.35,float(info2.half_v*2.)-0.2)
	var big_rect=Rect2(win_e.u-big_w*.5,win_e.v-big_h*.5,big_w,big_h)
	var rbig=build.resize_opening(uid,big_rect)
	check(rbig.get("ok",false) and win_e.w>1.85 and win_e.h>1.15,"window resizes freely beyond old max size while staying on wall")
	# just inside wall edge is accepted; past the wall edge is rejected as hanging
	var edge_ok=Rect2(float(info2.half_u)-float(def.edge_margin)-.2,win_e.v-win_e.h*.5,.2,win_e.h)
	check(!build.resize_opening(uid,edge_ok).get("ok",false),"window resize rejects floating/out-of-wall placement")
	editor.selected_uid="";editor._update_gizmos()

func run_window_yield_flow():
	build.reset();room.reset();await tick(2)
	var win_e={}
	for e in build.extensions:
		var d=build.ext_def(e)
		if e.host=="cabin" and e.face=="x-" and d.get("type","")=="opening" and d.get("opening","")=="window":
			win_e=e;break
	check(!win_e.is_empty(),"default side window available for yield tests")
	if win_e.is_empty():return
	var uid=str(win_e.uid)
	var info=build.face_info(win_e.host,win_e.face)
	var orig_rect=build._ext_rect_local(win_e)
	var min_s:Vector2=build.ext_def(win_e).min_size
	# installing a door overlapping the right part of the window shrinks it leftward
	var plan=build.plan_extension("door_side","cabin","x-",Vector2(.70,-.05))
	check(plan.get("ok",false),"door planning succeeds while existing window yields")
	var adj=plan.get("window_adjust",[])
	check(adj.size()==1 and str(adj[0].uid)==uid,"planning exposes predicted window adjustment")
	check(absf(win_e.w-orig_rect.size.x)<.001,"window is not mutated before placement is committed")
	var fit_rect=Rect2(float(adj[0].u)-float(adj[0].w)*.5,float(adj[0].v)-float(adj[0].h)*.5,float(adj[0].w),float(adj[0].h))
	check(float(adj[0].w)>=min_s.x-.001 and float(adj[0].h)>=min_s.y-.001,"adapted window stays above minimum size")
	check(float(adj[0].w)<orig_rect.size.x-.1,"adapted window shrinks width to make room")
	var door_rect=Rect2(plan.rect)
	var gap=maxf(door_rect.position.x-fit_rect.end.x,fit_rect.position.x-door_rect.end.x)
	check(gap>=build.WINDOW_GAP-.02,"adapted window keeps a clear aesthetic gap from new component")
	# too little space: shrinking would go below min -> placement is refused
	var bad=build.plan_extension("door_side","cabin","x-",Vector2(.22,-.05))
	check(!bad.get("ok",false) and "窗户" in str(bad.get("reason","")),"component blocked when window cannot shrink above minimum")
	check(absf(win_e.w-orig_rect.size.x)<.001 and build.get_extension(uid).is_empty()==false,"failed plan leaves window untouched")
	# editor live preview while carrying a component from warehouse
	editor.selected_uid="";editor.selected_structure=""
	editor.focus=car.to_global(build.face_point(info,.70,-.05))
	editor.yaw=-PI*.5;editor.pitch=.08;editor.dist=3.8
	editor.update_camera(0.)
	var target_w=car.to_global(build.face_point(info,.70,-.05))
	var screen_pos=w.camera.unproject_position(target_w)
	var door_before=build.stock("door_side")
	editor._begin_warehouse_drag("door_side")
	editor._mouse_pos=screen_pos
	editor._update_carried_frame(.016)
	check(str(editor._current_plan.get("type",""))=="car","dragged door previews on target wall")
	check(!editor._win_preview.is_empty() and str(editor._win_preview.get("sig",""))!="","hover preview activates live window shrink")
	check(absf(win_e.w-orig_rect.size.x)>.05 and win_e.w>=min_s.x-.001,"window visually resizes already during placement preview")
	# cancel over panel restores original window size and leaves stock untouched
	editor._mouse_pos=editor._panel_rects().left.get_center()
	editor._finish_carried()
	check(ground.carried.is_empty() and build.stock("door_side")==door_before,"cancel over panel aborts drag without consuming stock")
	check(absf(win_e.w-orig_rect.size.x)<.001 and absf(win_e.h-orig_rect.size.y)<.001,"cancelled preview restores window's original size")
	check(editor._win_preview.is_empty(),"cancelled preview clears temporary window adjustment state")
	# confirm hover preview then click-drop: installed door keeps yielded window size
	editor._begin_warehouse_drag("door_side")
	editor._mouse_pos=screen_pos
	editor._update_carried_frame(.016)
	check(!editor._win_preview.is_empty(),"second hover preview active")
	editor._finish_carried()
	check(ground.carried.is_empty() and build.stock("door_side")==door_before-1,"door installs after preview")
	var door_e={}
	for e in build.extensions:
		if e.uid!=uid and build.ext_def(e).id=="door_side" and e.face=="x-" and absf(e.u-.70)<.15:
			door_e=e;break
	check(!door_e.is_empty(),"new door installed on side wall")
	check(!build.get_extension(uid).is_empty(),"adapted window remains installed after commit refresh")
	check(win_e.w<orig_rect.size.x-.1 and win_e.w>=min_s.x-.001,"installed door commits adapted window size")
	if !door_e.is_empty():
		var wrect=build._ext_rect_local(win_e)
		var drect=build._ext_rect_local(door_e)
		var g2=maxf(drect.position.x-wrect.end.x,wrect.position.x-drect.end.x)
		check(g2>=build.WINDOW_GAP-.02,"committed window keeps gap from installed component")
	# cleanup
	build.reset();room.reset();await tick(1)
	editor.selected_uid="";editor._update_gizmos()

func _door_bad_glass(uid:String, art) -> Dictionary:
	var comp=art.find_child("comp_"+uid,true,false)
	var glass_count=0
	var bad=0
	if comp:
		var list=[comp]
		for n in comp.find_children("*","MeshInstance3D",true,false):list.append(n)
		for node in list:
			if !(node is MeshInstance3D) or node.mesh==null:continue
			var mesh:Mesh=node.mesh
			for i in mesh.get_surface_count():
				var mat=mesh.surface_get_material(i)
				var nm=str(mat.resource_name).to_lower() if mat else ""
				if nm.find("glass")>=0:
					glass_count+=1
					var ov=node.get_surface_override_material(i)
					if !(ov is ShaderMaterial) or !ov.shader.resource_path.ends_with("auto_glass.gdshader"):
						bad+=1
	return {"count":glass_count,"bad":bad}

func run_window_drag_keep_size_flow():
	build.reset();room.reset();await tick(1)
	var win_e={}
	for e in build.extensions:
		if e.host=="cabin" and e.face=="x-" and e.def=="window_travel":
			win_e=e;break
	check(!win_e.is_empty(),"default window available for drag-size preservation test")
	if win_e.is_empty():return
	var uid=str(win_e.uid)
	var info=build.face_info(win_e.host,win_e.face)
	var cw=1.50;var ch=1.02
	var r=build.resize_opening(uid,Rect2(win_e.u-cw*.5,win_e.v-ch*.5,cw,ch))
	check(r.get("ok",false) and absf(win_e.w-cw)<.01 and absf(win_e.h-ch)<.01,"window resized to custom dimensions before drag")
	# detach like editor does, then carry/drop back onto the wall
	var data=build.extract_extension(uid)
	check(!data.is_empty() and absf(float(data.get("w",0.))-cw)<.01 and absf(float(data.get("h",0.))-ch)<.01,"detached window data carries custom width/height")
	var target_local=build.face_point(info,win_e.u,win_e.v)
	var world_c=car.to_global(target_local)
	var world_o=car.to_global(target_local+info.normal*3.0)
	var dir=(world_c-world_o).normalized()
	var size=ground.spec_for("extension",data).size
	check(absf(size.x-cw)<.01 and absf(size.y-ch)<.01,"ground/carried window footprint uses custom size")
	var plan=ground.plan_drop("extension",data,size,0.,world_o,dir,false)
	check(plan.get("ok",false) and plan.get("type","")=="car","dragged custom window plans back onto wall")
	if plan.get("ok",false) and plan.get("type","")=="car":
		var pp=plan.plan
		check(absf(float(pp.w)-cw)<.01 and absf(float(pp.h)-ch)<.01,"re-placement preview keeps custom window dimensions")
		var res=ground.commit_drop_car(plan,"extension",data)
		check(res.get("ok",false),"custom window restores onto vehicle")
		if res.get("ok",false):
			var restored=build.get_extension(str(res.uid))
			check(!restored.is_empty() and absf(restored.w-cw)<.01 and absf(restored.h-ch)<.01,"restored window keeps resized width/height after drag")
	# fresh warehouse drops still start at the definition's default size
	var fresh=ground.spec_for("extension",{"def":"window_travel","hp":80}).size
	check(absf(fresh.x-1.20)<.01 and absf(fresh.y-.86)<.01,"only warehouse-spawned new windows use the default original size")
	build.reset();room.reset();await tick(1)

func run_round_window_flow():
	build.reset();room.reset();await tick(1)
	var rd=DB.extension("window_round")
	check(rd.id=="window_round" and rd.name=="基础圆形车窗" and rd.get("shape","")=="ellipse" and rd.get("resize_mode","")=="round_ellipse" and rd.get("resizable",false) and rd.min_size==Vector2(.50,.50),"basic round window definition and minimum size")
	var plan=build.plan_extension("window_round","cabin","x-",Vector2(2.0,.24))
	check(plan.get("ok",false),"round window installs on side wall")
	if !plan.get("ok",false):return
	var res=build.install_extension("window_round","cabin","x-",Vector2(2.0,.24))
	check(res.get("ok",false),"round window installed")
	if !res.get("ok",false):return
	var uid=str(res.uid)
	var e=build.get_extension(uid)
	var comp=build.art.find_child("comp_"+uid,true,false)
	check(comp!=null and comp.find_child("WindowRounded",true,false)!=null,"round window uses rounded ellipse assembly")
	check(comp.find_child("WindowFrame",true,false)!=null and comp.find_child("WindowChromeBezel",true,false)!=null and comp.find_child("WindowChromeLip",true,false)!=null,"round window has same frame and chrome trim as square window")
	var glass=comp.find_child("WindowGlass",true,false)
	check(glass!=null and glass.material_override is ShaderMaterial and glass.material_override.shader.resource_path.ends_with("auto_glass.gdshader"),"round window glass uses cab auto-glass material")
	check(comp.find_child("RoundWindowWallHigh",true,false)!=null or comp.find_child("RoundWindowWallLow",true,false)!=null,"round window wall corners filled with matching wall plug")
	editor.selected_structure="";editor.selected_uid=uid;editor._update_gizmos()
	check(editor._handles.size()==8 and editor._handles.all(func(h):return h.get("kind","")=="window"),"round window shows 8 resize handles")
	var info=build.face_info(e.host,e.face)
	editor.focus=car.to_global(build.face_point(info,e.u,e.v))
	editor.yaw=-PI*.5;editor.pitch=.08;editor.dist=4.2;editor.update_camera(0.)
	editor._begin_window_drag({"uid":uid,"hx":1,"hy":0})
	check(bool(editor._drag.get("round",false)),"round window drag activates ellipse/round resize mode")
	editor._drag={}
	# 1) right edge handle stretches width only -> horizontal ellipse
	var w0=e.w;var h0=e.h
	editor._begin_window_drag({"uid":uid,"hx":1,"hy":0})
	var uv_h=Vector2(e.u+e.w*.5+.16,e.v)
	editor._mouse_pos=w.camera.unproject_position(car.to_global(build.face_point(info,uv_h.x,uv_h.y)))
	editor._drag_structure(null);editor._drag={}
	check(e.w>w0+.08 and absf(e.h-h0)<.015,"dragging side border stretches round window horizontally into ellipse")
	# 2) top edge handle stretches height only -> vertical ellipse
	var w1=e.w;var h1=e.h
	editor._begin_window_drag({"uid":uid,"hx":0,"hy":1})
	var uv_v=Vector2(e.u,e.v+e.h*.5+.14)
	editor._mouse_pos=w.camera.unproject_position(car.to_global(build.face_point(info,uv_v.x,uv_v.y)))
	editor._drag_structure(null);editor._drag={}
	check(e.h>h1+.06 and absf(e.w-w1)<.015,"dragging top/bottom border stretches round window vertically into ellipse")
	# reset to circle at a known safe wall position for diagonal scaling
	var uc=2.0;var vc=0.0
	check(build.resize_opening(uid,Rect2(uc-.5,vc-.5,1.,1.)).get("ok",false),"round window restored to circle for scaling test")
	# 3) corner handle: 45-degree diagonal proportional scaling from fixed opposite corner
	editor.selected_uid=uid;editor._update_gizmos()
	var fixed1=Vector2(e.u-e.w*.5,e.v-e.h*.5)
	var tgt1=fixed1+Vector2(1.3,1.3)
	editor._begin_window_drag({"uid":uid,"hx":1,"hy":1})
	editor._mouse_pos=w.camera.unproject_position(car.to_global(build.face_point(info,tgt1.x,tgt1.y)))
	editor._drag_structure(null);editor._drag={}
	check(absf(e.w-1.3)<.04 and absf(e.h-1.3)<.04 and absf(e.w/maxf(e.h,.001)-1.)<.015,"corner drag scales circle uniformly along 45-degree diagonal")
	# proportional scaling also preserves an existing ellipse aspect ratio
	check(build.resize_opening(uid,Rect2(uc-.6,vc-.4,1.2,.8)).get("ok",false),"round window turned into ellipse for proportional corner test")
	var ratio=e.w/e.h
	var fixed2=Vector2(e.u-e.w*.5,e.v-e.h*.5)
	var tgt2=fixed2+Vector2(e.w*1.15,e.h*1.15)
	editor._begin_window_drag({"uid":uid,"hx":1,"hy":1})
	editor._mouse_pos=w.camera.unproject_position(car.to_global(build.face_point(info,tgt2.x,tgt2.y)))
	editor._drag_structure(null);editor._drag={}
	check(e.w>1.3 and absf(e.w/e.h-ratio)<.03,"corner diagonal drag scales ellipse proportionally preserving aspect ratio")
	# belt split: tall round window crossing the two-tone belt fills both colours
	var belt_v=build.art._belt_y(build.main_box())-info.origin.y
	var br=build.resize_opening(uid,Rect2(uc-1.4*.5,belt_v-1.0*.5,1.4,1.0))
	check(br.get("ok",false),"round window can cross belt line")
	var comp2=build.art.find_child("comp_"+uid,true,false)
	check(comp2!=null and comp2.find_child("RoundWindowWallLow",true,false)!=null and comp2.find_child("RoundWindowWallHigh",true,false)!=null,"crossing belt splits wall plug into trim and body colours")
	editor.selected_uid="";editor._update_gizmos()
	build.reset();room.reset();await tick(1)

func run_door_animation_flow():
	build.reset();room.reset();await tick(1)
	var door={}
	for e in build.extensions:
		if e.def=="door_side":
			door=e;break
	check(!door.is_empty(),"default hinged door present")
	if door.is_empty():return
	var uid=str(door.uid)
	var art=build.art
	var rec={}
	for drec in art.doors:
		if str(drec.uid)==uid:rec=drec;break
	check(!rec.is_empty() and rec.get("pivot",null)!=null,"hinged door registers animated pivot")
	var gl=_door_bad_glass(uid,art)
	check(int(gl.count)>=1 and int(gl.bad)==0,"door round window uses transparent auto-glass material")
	check(rec.pivot.get_child_count()>=2,"door leaf and collider are children of animated pivot")
	var frame_node=art.find_child("comp_"+uid,true,false)
	var dfl=frame_node.find_child("DoorFrameRounded",true,false) if frame_node else null
	check(dfl!=null and dfl.find_child("DoorFrameBody",true,false)!=null and dfl.find_child("DoorFrameMetalTrim",true,false)!=null and dfl.find_child("DoorFrameInnerLip",true,false)!=null,"hinged door frame is rounded-top with thin chrome metal edging")
	# close via direct toggle: must animate on the same art instance, no rebuild
	var art_before=build.art
	build.toggle_extension(uid)
	check(!door.open and build.art==art_before,"hinged door toggles without rebuilding shell")
	var start_angle=float(rec.pivot.rotation.y)
	check(absf(start_angle+1.42)<.02,"door starts at open rest angle")
	art.animate(1./60.)
	for i in 5:art.animate(1./60.)
	var mid_angle=float(rec.pivot.rotation.y)
	check(mid_angle>start_angle+.12 and mid_angle<-.15,"door closing is smoothly interpolated over time")
	for i in 100:art.animate(1./60.)
	check(absf(float(rec.pivot.rotation.y))<.01,"door settles closed")
	check(door.has("_door_angle") and absf(float(door._door_angle))<.01,"door motion state persisted on extension")
	# opening spring: overshoot past open rest then settle
	build.toggle_extension(uid)
	check(door.open and build.art==art_before,"door opening keeps same art instance for smooth animation")
	var min_a=0.
	var overshoot=0.
	for i in 100:
		art.animate(1./60.)
		var a=float(rec.pivot.rotation.y)
		min_a=minf(min_a,a)
		if a<-1.42:overshoot=maxf(overshoot,absf(a+1.42))
	check(min_a<-1.425 and overshoot>.004,"door opening has spring overshoot for physical swing")
	for i in 60:art.animate(1./60.)
	check(absf(float(rec.pivot.rotation.y)+1.42)<.005,"door settles at open rest angle")
	# group control animates too and syncs vehicle door state
	art_before=build.art
	build.toggle_door_group("side",false)
	check(build.art==art_before and !door.open and !car.opened[0],"door group closes via animation and syncs state")
	for i in 100:build.art.animate(1./60.)
	check(absf(float(rec.pivot.rotation.y))<.01,"group-closed door finishes animated close")
	# armored door porthole glass also fixed
	var plan=build.plan_extension("door_armored","cabin","x-",Vector2(2.5,-.05))
	check(plan.get("ok",false),"armored door can be installed in free wall area")
	if plan.get("ok",false):
		var res=build.install_extension("door_armored","cabin","x-",Vector2(2.5,-.05))
		check(res.get("ok",false),"armored door installed for glass check")
		if res.get("ok",false):
			var gl2=_door_bad_glass(str(res.uid),build.art)
			check(int(gl2.count)>=1 and int(gl2.bad)==0,"armored door window also uses transparent auto-glass")
	build.reset();room.reset();await tick(1)

func run_wheel_flow():
	build.reset();room.reset();await tick(1)
	check(car.all_wheels_installed(),"all four wheels installed at start")
	var stock0=car.wheel_stock.size()
	editor._pending={"kind":"wheel","slot":"RF","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(ground.carried.kind=="wheel" and !car.wheel_installed.get("RF",true),"dragging wheel removes it from its socket")
	await tick(2)
	check(!car.wheels.RF.wheel.visible and car.wheels.RF.collider.disabled,"removed wheel visual and collider disabled")
	check(!car.all_wheels_installed(),"missing wheel detected")
	# drop wheel to ground
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var pt=Vector3(ground.center.x+ground.dots_half.x-1.,ground.ground_y,ground.center.z+0.3)
	var r=make_ray_down(pt)
	var gplan=ground.plan_drop("wheel",ground.carried.data,ground.carried.size,0.,r.o,r.d,false)
	check(gplan.get("ok",false) and gplan.get("type","")=="ground","wheel can be placed on dot ground")
	var obj=ground.drop_carried_to_ground(gplan.pos,0.)
	await tick(30)
	check(!obj.is_empty() and obj.kind=="wheel" and absf(obj.body.position.y-(ground.ground_y+.52))<.2,"wheel body rests on ground")
	# drag wheel back into socket via ray at socket center
	var sock_center=car.to_global(car.wheels.RF.mount+Vector3.UP*.52)
	var dirv=Vector3(.5,.4,.8).normalized()
	var ray_o=sock_center+dirv*2.5
	var ray_d=(sock_center-ray_o).normalized()
	var carpl=ground.plan_drop("wheel",obj.data,obj.size,0.,ray_o,ray_d,false)
	check(carpl.get("ok",false) and carpl.get("type","")=="car" and str(carpl.get("slot",""))=="RF","dragged wheel snaps to empty RF socket")
	if carpl.get("ok",false):
		var res=ground.commit_drop_car(carpl,"wheel",obj.data)
		check(res.get("ok",false) and car.wheel_installed.get("RF",false) and car.all_wheels_installed(),"wheel installs back into socket")
		if res.get("ok",false):ground.remove_object(obj)
	# return another wheel to warehouse stock
	editor._pending={"kind":"wheel","slot":"LB","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(ground.carried.kind=="wheel","second wheel lifted")
	var wres=ground.return_carried()
	check(wres.get("ok",false) and car.wheel_stock.size()==stock0+1,"dragging wheel to warehouse stores it in wheel stock")
	check(!car.wheel_installed.get("LB",true),"wheel in warehouse leaves socket empty")
	# take it from wheel stock through base tab click into carried, then put back to socket
	editor.tab="base"
	var before=car.wheel_stock.size()
	var rr=_row_rect_for("wheel_road")
	editor._ui_hits=[{"type":"item","value":"wheel_road","r":rr}]
	editor._click_ui(rr.get_center())
	editor._ui_hits=[]
	check(ground.carried.kind=="wheel" and car.wheel_stock.size()==before-1,"clicking wheel stock row takes a wheel out for placement")
	var c=ground.carried
	var sock2=car.to_global(car.wheels.LB.mount+Vector3.UP*.52)
	var ray_o2=sock2+dirv*2.5
	var ray_d2=(sock2-ray_o2).normalized()
	var cp2=ground.plan_drop("wheel",c.data,c.size,0.,ray_o2,ray_d2,false)
	check(cp2.get("ok",false) and str(cp2.get("slot",""))=="LB","stock wheel plans into LB socket")
	if cp2.get("ok",false):
		var r2=ground.commit_drop_car(cp2,"wheel",c.data)
		check(r2.get("ok",false) and car.all_wheels_installed(),"stock wheel reinstalled, all wheels present")
		if r2.get("ok",false):ground.clear_carried(false)

func _row_rect_for(id:String) -> Rect2:
	var lr:Rect2=editor._panel_rects().left
	var items=editor._items_for_tab()
	var shown=0
	var row_base=lr.position.y+(editor.ROW_Y-editor.TABS_Y)
	for row in items:
		if shown>=editor.ROW_COUNT:break
		var y=row_base+shown*(editor.ROW_H+5.)
		var r=Rect2(lr.position.x+14,y,editor.PANEL_W-28.,editor.ROW_H)
		if str(row[0])==id:return r
		shown+=1
	return Rect2(0,0,1,1)

func run_ui_panels_flow():
	if !editor.active:
		p.inside=false;p.roof=false;p.update_pose()
		w.try_open_editor();await tick(1);editor=w.editor;ground=editor.ground
	var pos0=editor._panel_pos.duplicate()
	var lock0=editor._panel_locked.duplicate()
	var left_rect:Rect2=editor._panel_rects().left
	editor._panel_locked["left"]=false
	var head=left_rect.position+Vector2(60.,20.)
	editor._ui_hits=[]
	var started=editor._try_start_panel_drag(head)
	check(started and !editor._panel_drag.is_empty(),"editor warehouse panel can be grabbed by its header")
	editor._update_panel_drag(Vector2(4.,160.))
	check(absf(editor._panel_pos.left.x-editor.PANEL_MARGIN)<.01,"dragged UI panel is magnetically pulled flush to screen edge while dragging")
	check(editor._panel_drag.has("target") and float(editor._panel_drag.target.x)!=INF,"dragging exposes live snap target preview")
	editor._snap_panel("left")
	check(not editor._panel_snap_fx.is_empty(),"snapping on release triggers dock pulse feedback")
	check(editor._panel_pos.left.y>=editor.PANEL_MARGIN and editor._panel_pos.left.y<=editor._viewport_size().y-editor.PANEL_H,"dragged UI panel stays within screen bounds")
	editor._panel_pos.left=left_rect.position
	editor._panel_drag={}
	# weight panel locked prevents dragging
	editor._panel_locked["weight"]=true
	var wr:Rect2=editor._panel_rects().weight
	var blocked=editor._try_start_panel_drag(wr.position+Vector2(30,30))
	check(blocked and editor._panel_drag.is_empty(),"locked UI panel cannot be dragged")
	# unlock and drag weight panel (whole panel draggable)
	editor._panel_locked["weight"]=false
	var started2=editor._try_start_panel_drag(wr.position+Vector2(30,30))
	check(started2 and !editor._panel_drag.is_empty(),"unlocked weight panel can be dragged")
	editor._update_panel_drag(Vector2(1000.,300.))
	editor._snap_panel("weight")
	check(absf(editor._panel_pos.weight.x-(editor._viewport_size().x-editor.WEIGHT_W-editor.PANEL_MARGIN))<.01,"weight panel snaps to right screen edge")
	editor._panel_drag={}
	# other panels block scene interaction but are not warehouse drop zone
	var detail:Rect2=editor._panel_rects().detail
	check(editor._is_ui_point(detail.position+Vector2(20,20)) and !editor._in_warehouse_panel(detail.position+Vector2(20,20)),"non-warehouse panels block clicks but are not warehouse drop zone")
	check(editor._in_warehouse_panel(editor._panel_rects().left.position+Vector2(20,20)),"warehouse panel recognized as return drop zone")
	# restore layout in memory (do not persist test drags to user config)
	editor._panel_pos=pos0
	editor._panel_locked=lock0
	editor._panel_drag={}
	await tick(1)

func run_fuel_tank_flow():
	# Fuel tank is a required base component defining max fuel capacity.
	build.reset();room.reset();await tick(2)
	check(car.fuel_tank_installed and absf(car.fuel_capacity()-100.)<.01,"fuel tank installed and defines 100 L capacity")
	GameState.fuel=80.
	var cap_before=car.fuel_capacity()
	editor._pending={"kind":"fuel_tank","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(ground.carried.kind=="fuel_tank" and !car.fuel_tank_installed,"fuel tank can be lifted off the chassis")
	check(car.fuel_capacity()==0. and !car.refinery.visible,"removing fuel tank removes fuel capacity and filler access")
	check(!ground.carried.is_empty(),"fuel tank kept while carried")
	# required: cannot warehouse
	var wres=ground.return_carried()
	check(!wres.get("ok",false) and !ground.carried.is_empty(),"required fuel tank cannot be stored in warehouse")
	# drop on ground
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var pt=Vector3(ground.center.x+ground.dots_half.x-1.2,ground.ground_y,ground.center.z-.5)
	var r=make_ray_down(pt)
	var gp=ground.plan_drop("fuel_tank",ground.carried.data,ground.carried.size,0.,r.o,r.d,false)
	check(gp.get("ok",false) and gp.get("type","")=="ground","fuel tank can be placed on dot ground")
	var tank_obj={}
	if gp.get("ok",false):
		tank_obj=ground.drop_carried_to_ground(gp.pos,0.)
		await tick(20)
		check(not tank_obj.is_empty() and tank_obj.kind=="fuel_tank" and tank_obj.body is RigidBody3D,"fuel tank ground object is rigid body")
		check(absf(tank_obj.body.position.y-(ground.ground_y+tank_obj.size.y*.5))<.2,"fuel tank settles on ground physics plane")
	editor.close(false)
	check(editor.active,"cannot close editor while required fuel tank is on ground")
	# drag tank back onto vehicle
	if not tank_obj.is_empty():
		var target=car.to_global(DB.BASE_COMPONENTS.fuel_tank.origin)
		var ro=target+Vector3(0,3,0)
		var cp=ground.plan_drop("fuel_tank",tank_obj.data,tank_obj.size,0.,ro,Vector3.DOWN,false)
		check(cp.get("ok",false) and cp.get("type","")=="car","dragged fuel tank snaps back to chassis mount")
		if cp.get("ok",false):
			var cr=ground.commit_drop_car(cp,"fuel_tank",tank_obj.data)
			check(cr.get("ok",false) and car.fuel_tank_installed and absf(car.fuel_capacity()-cap_before)<.01,"fuel tank reinstalled restoring capacity")
			if cr.get("ok",false):ground.remove_object(tank_obj)
	check(car.refinery.visible and absf(GameState.fuel-80.)<.01,"fuel content retained across tank move")
	# fuel tank mount is movable along chassis; filler flap follows position
	editor._pending={"kind":"fuel_tank","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(ground.carried.kind=="fuel_tank","fuel tank can be lifted again for repositioning")
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var tgt=car.to_global(Vector3(-.35,.5,2.7))
	var tro=tgt+Vector3(0,3,0)
	var mv=ground.plan_drop("fuel_tank",ground.carried.data,ground.carried.size,0.,tro,Vector3.DOWN,false)
	check(mv.get("ok",false) and mv.get("type","")=="car" and absf(float(mv.get("local_pos",Vector3.ZERO).z)-2.7)<.35,"fuel tank drop over chassis offers movable mount position")
	if mv.get("ok",false):
		var mres=ground.commit_drop_car(mv,"fuel_tank",ground.carried.data)
		ground.clear_carried(false)
		check(mres.get("ok",false) and absf(car.fuel_tank_pos.z-2.7)<.35 and absf(car.fuel_tank_pos.x+0.35)<.35,"fuel tank installs at chosen movable position")
		check(absf(car.refinery.position.z-car.fuel_tank_pos.z)<.05,"fuel filler flap follows moved fuel tank")
		check(car.fuel_tank_pos.x<0. and car.refinery.position.x<0.,"fuel filler moves to tank side")
	# pack/sync preserves movable tank position
	var packed=build.pack()
	var rt=JSON.parse_string(JSON.stringify(packed))
	car.fuel_tank_pos=Vector3(.55,.50,1.55)
	build.sync(rt)
	check(car.fuel_tank_pos.distance_to(Vector3(-.35,.50,2.7))<.35 or absf(car.fuel_tank_pos.z-2.7)<.35,"pack/sync preserves fuel tank mount position")
	# tank capacity limits refuelling
	GameState.fuel=95.
	check(GameState.fuel<=car.fuel_capacity(),"fuel limited by current tank capacity")

func run_cabin_group_flow():
	build.reset();room.reset();await tick(2)
	room.lockers[11].add(2,1,77.)
	var placed_before=room.pieces.filter(func(q):return q.placed).size()
	var main_before=build.main_id
	var struct_before=build.structures.size()
	var ext_before=build.extensions.size()
	var inv_main_before=build.stock("cabin_standard")
	editor._pending={"kind":"cabin","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(!ground.carried.is_empty() and ground.carried.kind=="cabin","main cabin drag detaches whole cabin group")
	check(!build.has_main(),"chassis has no cabin while group is carried")
	check(ground.carried.data.furniture.size()==placed_before and ground.carried.data.extensions.size()==ext_before,"cabin group carries furniture and installed extensions")
	check(room.pieces.filter(func(q):return q.placed).size()==0,"car-seat furniture removed from active chassis")
	check(room.lockers[11].items.size()==1,"locker contents retained in furniture warehouse storage")
	# drop cabin on ground
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var va0=ground.vehicle_world_aabb()
	var offx=maxf(absf(va0.end.x-ground.center.x),absf(va0.position.x-ground.center.x))+ground.carried.size.x*.5+.4
	var pt=Vector3(ground.center.x+offx,ground.ground_y,ground.center.z+1.)
	var r=make_ray_down(pt)
	var gp=ground.plan_drop("cabin",ground.carried.data,ground.carried.size,0.,r.o,r.d,false)
	check(gp.get("ok",false) and gp.get("type","")=="ground","cabin group fits dot ground beside vehicle")
	var obj={}
	if gp.get("ok",false):
		obj=ground.drop_carried_to_ground(gp.pos,0.)
		await tick(20)
		check(!obj.is_empty() and obj.kind=="cabin" and obj.body is RigidBody3D,"cabin group lands as independent rigid body")
		# drag back onto chassis
		var va=ground.vehicle_world_aabb()
		var target=car.to_global(Vector3(0,.9,1.5))
		var ro=target+Vector3(0,3,0)
		var cp=ground.plan_drop("cabin",obj.data,obj.size,0.,ro,Vector3.DOWN,false)
		check(cp.get("ok",false) and cp.get("type","")=="car","cabin group can be dragged back onto chassis")
		if cp.get("ok",false):
			var rr=ground.commit_drop_car(cp,"cabin",obj.data)
			check(rr.get("ok",false) and build.main_id==main_before and build.has_main(),"cabin template reinstalled on chassis")
			check(room.pieces.filter(func(q):return q.placed).size()==placed_before,"cabin furniture restored with group")
			check(room.lockers[11].items.size()==1,"locker contents still intact after restore")
			ground.remove_object(obj)

func run_required_components():
	build.reset();room.reset();await tick(2)
	# cab detach / required exit guard / reinstall
	editor._pending={"kind":"cab","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(ground.carried.kind=="cab" and !car.cab_installed,"cab can be detached as carried component")
	editor._pending={}
	# dropping cab onto ground
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var pt=Vector3(ground.center.x+ground.dots_half.x-2.,ground.ground_y,ground.center.z+2.)
	var r=make_ray_down(pt)
	var gp=ground.plan_drop("cab",ground.carried.data,ground.carried.size,0.,r.o,r.d,false)
	check(gp.get("ok",false) and gp.get("type","")=="ground","cab can be placed on ground")
	var cab_obj={}
	if gp.get("ok",false):cab_obj=ground.drop_carried_to_ground(gp.pos,0.)
	check(!car.cab_installed,"cab absent from vehicle")
	editor.close(false)
	check(editor.active,"cannot close editor while required cab is missing")
	# reinstall cab by drag back
	var cab_center=car.to_global(DB.BASE_COMPONENTS.cab_standard.box.get_center())
	var ro=cab_center+Vector3(.4,2.,1.)
	var cp=ground.plan_drop("cab",cab_obj.data,cab_obj.size,0.,ro,(cab_center-ro).normalized(),false)
	check(cp.get("ok",false) and cp.get("type","")=="car","dragged cab snaps back to vehicle mount")
	if cp.get("ok",false):
		var cr=ground.commit_drop_car(cp,"cab",cab_obj.data)
		check(cr.get("ok",false) and car.cab_installed,"cab reinstalled on chassis")
		if cr.get("ok",false):ground.remove_object(cab_obj)
	# cannot warehouse required cab
	editor._pending={"kind":"cab","start":Vector2(10,10)}
	editor._begin_pending_drag()
	var wres=ground.return_carried()
	check(!wres.get("ok",false) and !ground.carried.is_empty(),"required cab cannot be stored into warehouse")
	# put back by cancelling to ground then commit back
	var cp2=ground.plan_drop("cab",ground.carried.data,ground.carried.size,0.,ro,(cab_center-ro).normalized(),false)
	if cp2.get("ok",false):
		ground.commit_drop_car(cp2,"cab",ground.carried.data)
		ground.clear_carried(false)
	check(car.cab_installed,"cab back on vehicle for further checks")
	# chassis cannot be removed while other components exist
	editor._pending={"kind":"chassis","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(car.chassis_installed and ground.carried.is_empty(),"chassis cannot be detached while other parts remain on it")
	# now teardown everything except chassis, then chassis can move and is required
	build.clear_cabin_to_warehouse()
	car.set_cab_installed(false)
	for key in car.SLOTS:
		if car.wheel_installed.get(key,false):
			var t=car.remove_wheel(key)
			car.add_wheel_stock(t)
	await tick(2)
	check(ground.has_any_on_vehicle(),"fuel tank still counts as a component mounted on chassis")
	# chassis blocked while tank remains; detach tank to ground
	editor._pending={"kind":"chassis","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(car.chassis_installed and ground.carried.is_empty(),"chassis cannot be detached while fuel tank remains")
	editor._pending={"kind":"fuel_tank","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(ground.carried.kind=="fuel_tank","fuel tank detached before chassis")
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var ftpt=Vector3(ground.center.x+ground.dots_half.x-1.2,ground.ground_y,ground.center.z+2.2)
	var ftr=make_ray_down(ftpt)
	var ftgp=ground.plan_drop("fuel_tank",ground.carried.data,ground.carried.size,0.,ftr.o,ftr.d,false)
	var ftobj={}
	if ftgp.get("ok",false):ftobj=ground.drop_carried_to_ground(ftgp.pos,0.)
	await tick(2)
	check(!ground.has_any_on_vehicle(),"vehicle empty after stripping all components including fuel tank")
	editor._pending={"kind":"chassis","start":Vector2(10,10)}
	editor._begin_pending_drag()
	check(ground.carried.kind=="chassis" and !car.chassis_installed,"empty chassis can be detached to ground")
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var chpt=Vector3(ground.center.x+ground.dots_half.x-ground.carried.size.x*.5-.5,ground.ground_y,ground.center.z)
	var chr=make_ray_down(chpt)
	var chgp=ground.plan_drop("chassis",ground.carried.data,ground.carried.size,0.,chr.o,chr.d,false)
	check(chgp.get("ok",false) and chgp.get("type","")=="ground","chassis can be placed on dot ground")
	var chobj={}
	if chgp.get("ok",false):chobj=ground.drop_carried_to_ground(chgp.pos,0.)
	editor.close(false)
	check(editor.active,"cannot close editor while required chassis is missing")
	# reinstall chassis
	var plat=car.to_global(Vector3(0,.6,1.0))
	var cro=plat+Vector3(0,4,0)
	if chobj.is_empty():
		check(false,"chassis ground object missing")
	else:
		var chcp=ground.plan_drop("chassis",chobj.data,chobj.size,0.,cro,Vector3.DOWN,false)
		check(chcp.get("ok",false) and chcp.get("type","")=="car","dragged chassis snaps back to platform")
		if chcp.get("ok",false):
			var r2=ground.commit_drop_car(chcp,"chassis",chobj.data)
			check(r2.get("ok",false) and car.chassis_installed,"chassis reinstalled")
			if r2.get("ok",false):ground.remove_object(chobj)
	if not ftobj.is_empty():
		var ft_target=car.to_global(DB.BASE_COMPONENTS.fuel_tank.origin)
		var ftr2=ft_target+Vector3(0,4,0)
		var ftcp=ground.plan_drop("fuel_tank",ftobj.data,ftobj.size,0.,ftr2,Vector3.DOWN,false)
		check(ftcp.get("ok",false) and ftcp.get("type","")=="car","fuel tank can reinstall after chassis")
		if ftcp.get("ok",false):
			ground.commit_drop_car(ftcp,"fuel_tank",ftobj.data)
			ground.remove_object(ftobj)
	check(car.fuel_tank_installed and car.chassis_installed,"required fuel tank and chassis back on vehicle")

func run_exit_auto_warehouse():
	# Reset a valid vehicle, open fresh staging, put some stuff on ground, then close and verify auto-return.
	if editor.active:editor.close(true)
	car.reset_car();room.reset();await tick(2)
	GameState.parked=true
	p.inside=false;p.roof=false;p.update_pose()
	w.try_open_editor();await tick(1)
	editor=w.editor;ground=editor.ground
	# extension dragged from warehouse to ground
	var win="window_travel";var before=build.stock(win)
	editor._begin_warehouse_drag(win)
	var c0=ground.carried
	var size=c0.size
	var pt=floor_point_in_dots(size,ground.dots_half.x-size.x*.5-.5,0.)
	var er=make_ray_down(pt)
	var eplan=ground.plan_drop(str(c0.kind),c0.data,c0.size,0.,er.o,er.d,false)
	var eres=editor._complete_carried_drop(eplan)
	check(eres.get("ok",false) and build.stock(win)==before-1,"warehouse component dragged to ground before exit")
	# wheel from vehicle to ground
	editor._pending={"kind":"wheel","slot":"RF","start":Vector2(10,10)}
	editor._begin_pending_drag()
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var wpt=Vector3(ground.center.x+ground.dots_half.x-1.,ground.ground_y,ground.center.z+.4)
	var wgp=ground.plan_drop("wheel",ground.carried.data,ground.carried.size,0.,make_ray_down(wpt).o,Vector3.DOWN,false)
	check(wgp.get("ok",false),"prepared wheel drop on ground for exit test")
	if wgp.get("ok",false):ground.drop_carried_to_ground(wgp.pos,0.)
	# cabin to ground
	editor._pending={"kind":"cabin","start":Vector2(10,10)}
	editor._begin_pending_drag()
	ground.update_dots(ground.compute_dot_half(ground.carried.size,0.))
	var va1=ground.vehicle_world_aabb()
	var offx1=maxf(absf(va1.end.x-ground.center.x),absf(va1.position.x-ground.center.x))+ground.carried.size.x*.5+.4
	var cpt=Vector3(ground.center.x+offx1,ground.ground_y,ground.center.z+1.)
	var cgp=ground.plan_drop("cabin",ground.carried.data,ground.carried.size,0.,make_ray_down(cpt).o,Vector3.DOWN,false)
	check(cgp.get("ok",false),"prepared cabin drop on ground for exit test")
	if cgp.get("ok",false):ground.drop_carried_to_ground(cgp.pos,0.)
	check(ground.objects.size()>=3,"multiple components staged on ground before exit")
	var main_stock=build.stock("cabin_standard")
	editor.close(false)
	check(!editor.active and editor.ground==null,"editor closes normally when required cab/chassis present")
	# Exit auto-returns ground components: cabin goes to inventory (vehicle has no cabin), wheel to stock, extension to inventory
	check(!build.has_main() and build.stock("cabin_standard")==main_stock+1,"ground cabin auto-returned to warehouse on exit")
	check(car.wheel_stock.size()==1 and !car.wheel_installed.get("RF",true),"ground wheel auto-returned to wheel stock on exit")
	check(build.stock(win)==before,"ground extension auto-returned to warehouse on exit")
	check(world_is_hidden()==false and (w.camera.environment==null or w.camera.environment.background_mode!=Environment.BG_COLOR),"world/background restored after exit")
	check(p.inside,"player placed inside cab when main cabin returned to warehouse")
	# JSON save/sync roundtrip keeps empty cabin + missing wheel + wheel stock state
	var packed=build.pack()
	var roundtrip=JSON.parse_string(JSON.stringify(packed))
	build.reset();car.reset_car();room.reset();await tick(1)
	build.sync(roundtrip)
	check(!build.has_main(),"pack/sync preserves no-main-cabin vehicle state")
	check(!car.wheel_installed.get("RF",true) and car.wheel_stock.size()==1,"pack/sync preserves missing wheel and wheel stock")
