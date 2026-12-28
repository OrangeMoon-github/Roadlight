extends CanvasLayer
## God-view vehicle extension editor (Starfield / No Man's Sky style orbit build
## mode). Replaces the old first-person gravity-gun assembly mode entirely.
## - opens while the RV is parked anywhere
## - finite extension inventory + unlimited structural blueprints
## - free placement on real surfaces, optional grid snapping
## - parametric structure parts with drag handles
## - main cabin templates replace the shell and adapt furniture
## - weight budget bar shows used capacity and remaining cargo allowance
const UI=preload("res://scripts/RoadUI.gd")
var plates={}
const DB=preload("res://scripts/Installables.gd")
const G=preload("res://scripts/Geo.gd")
const FONT=preload("res://assets/Roadlight.otf")
const INK=Color("0e1d28f2")
const PANEL=Color(UI.INK,.97)
const MINT=UI.MINT
const GOLD=UI.GOLD
const CREAM=UI.PAPER
const SUB=UI.SUB
const RED=Color("ff7a5c")
const NAVY=Color("163a45")

var world
var build
var car
var room
var mode="vehicle"
var selected_furn=-1
var _hover_furn=-1
var active=false
var canvas
var yaw=-.92
var pitch=.36
var dist=9.6
var focus=Vector3.ZERO
var tab="main"
var selected_def=""
var selected_structure=""
var selected_uid=""
var selected_base=""
var ground
var selected_ground_id=-1
var _pending={}
var _lmb_down=false
var _current_plan={}
var _ui_press_pos=Vector2.ZERO
var _ui_drag_def=""
var _ui_dragging=false
var snap_grid=false
var grid_size=.25
var hover_plan={}
var hover_info=""
var _transition=0.
var _ui_hits=[]
var _ghost
var _ghost_mat
var _gizmo_root
var _handles=[]
var _drag={}
var _orbit={}
var _rmb={}
var _mouse_pos=Vector2.ZERO
var _tabs=[["base","基础"],["main","主车厢"],["open","门窗"],["struct","结构"],["attach","外挂"]]
const FURN_TABS=[["stor","储物"],["appl","电器"],["life","生活 / 制作"],["deco","装饰"]]
var _cut_nodes=[]
var _cut_art_id=0
var _cut_facing=""
const TABS_X=24.
const TABS_Y=24.
const PANEL_W=318.
const ROW_H=34.
const ROW_Y=142.
const ROW_COUNT=11
const PANEL_H=600.
const WEIGHT_W=342.
const WEIGHT_H=142.
const DETAIL_W=342.
const DETAIL_H=156.
const PANEL_SNAP=46.
const PANEL_STICK=11.
const PANEL_MARGIN=10.
const UI_CFG="user://roadlight_editor_ui.cfg"
var _panel_pos={}
var _panel_locked={}
var _panel_drag={}
var _panel_snap_fx={}
var _win_preview={}
var _ui_was_visible=true

func _ready():
	layer=20
	canvas=Control.new()
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.visible=false
	canvas.draw.connect(_draw_overlay)
	UI.appear(canvas,1.)
	for name_id in ["left","weight","detail"]:
		var surface=UI.new()
		canvas.add_child(surface)
		surface.show_behind_parent=true
		surface.set_surface(PANEL,GOLD if name_id=="weight" else MINT)
		surface.show()
		plates[name_id]=surface
	_load_ui_layout()

func _default_panel_pos() -> Dictionary:
	return {
		"left":Vector2(TABS_X,TABS_Y),
		"weight":Vector2(TABS_X+PANEL_W+16.,TABS_Y),
		"detail":Vector2(TABS_X+PANEL_W+16.,TABS_Y+WEIGHT_H+12.)
	}

func _load_ui_layout():
	_panel_pos=_default_panel_pos()
	_panel_locked={"left":false,"weight":false,"detail":false}
	var cf=ConfigFile.new()
	if cf.load(UI_CFG)!=OK:return
	for nm in ["left","weight","detail"]:
		var x=cf.get_value("panels",nm+"_x",null)
		var y=cf.get_value("panels",nm+"_y",null)
		if x!=null and y!=null:_panel_pos[nm]=Vector2(float(x),float(y))
		_panel_locked[nm]=bool(cf.get_value("panels",nm+"_locked",false))

func _save_ui_layout():
	var cf=ConfigFile.new()
	for nm in ["left","weight","detail"]:
		cf.set_value("panels",nm+"_x",_panel_pos[nm].x)
		cf.set_value("panels",nm+"_y",_panel_pos[nm].y)
		cf.set_value("panels",nm+"_locked",bool(_panel_locked.get(nm,false)))
	cf.save(UI_CFG)

func _viewport_size() -> Vector2:
	if canvas and canvas.size.x>10. and canvas.size.y>10.:return canvas.size
	return Vector2(1280.,720.)

func _panel_size(nm:String) -> Vector2:
	if nm=="left":return Vector2(PANEL_W,PANEL_H)
	if nm=="weight":return Vector2(WEIGHT_W,WEIGHT_H)
	return Vector2(DETAIL_W,DETAIL_H)

func _panel_rects() -> Dictionary:
	var vp=_viewport_size()
	var out={}
	for nm in ["left","weight","detail"]:
		var sz=_panel_size(nm)
		var p:Vector2=_panel_pos.get(nm,Vector2.ZERO)
		p.x=clampf(p.x,0.,maxf(0.,vp.x-sz.x))
		p.y=clampf(p.y,0.,maxf(0.,vp.y-sz.y))
		_panel_pos[nm]=p
		out[nm]=Rect2(p,sz)
	return out

func _in_warehouse_panel(pt:Vector2) -> bool:
	return _panel_rects().left.has_point(pt)

func _panel_snap_target(nm:String, pos:Vector2) -> Dictionary:
	var vp=_viewport_size()
	var sz=_panel_size(nm)
	var left=PANEL_MARGIN
	var right=vp.x-sz.x-PANEL_MARGIN
	var top=PANEL_MARGIN
	var bottom=vp.y-sz.y-PANEL_MARGIN
	var dx_best=INF;var tx_best=pos.x;var edge_x=""
	if absf(pos.x-left)<dx_best:dx_best=absf(pos.x-left);tx_best=left;edge_x="left"
	if absf(right-pos.x)<dx_best:dx_best=absf(right-pos.x);tx_best=right;edge_x="right"
	var dy_best=INF;var ty_best=pos.y;var edge_y=""
	if absf(pos.y-top)<dy_best:dy_best=absf(pos.y-top);ty_best=top;edge_y="top"
	if absf(bottom-pos.y)<dy_best:dy_best=absf(bottom-pos.y);ty_best=bottom;edge_y="bottom"
	return {
		"x":tx_best if dx_best<=PANEL_SNAP else INF,
		"y":ty_best if dy_best<=PANEL_SNAP else INF,
		"dx":dx_best,"dy":dy_best,"edge_x":edge_x,"edge_y":edge_y
	}

func _update_panel_drag(pos:Vector2):
	if _panel_drag.is_empty():return
	var nm=str(_panel_drag.name)
	var sz=_panel_size(nm)
	var vp=_viewport_size()
	var raw=pos-_panel_drag.offset
	raw.x=clampf(raw.x,PANEL_MARGIN,maxf(PANEL_MARGIN,vp.x-sz.x-PANEL_MARGIN))
	raw.y=clampf(raw.y,PANEL_MARGIN,maxf(PANEL_MARGIN,vp.y-sz.y-PANEL_MARGIN))
	var t=_panel_snap_target(nm,raw)
	var np=raw
	if t.x!=INF:
		var d=float(t.dx)
		var pull=1. if d<=PANEL_STICK else clampf(.28+.62*(1.-d/PANEL_SNAP),0.,1.)
		np.x=lerpf(raw.x,t.x,pull)
	if t.y!=INF:
		var d2=float(t.dy)
		var pull2=1. if d2<=PANEL_STICK else clampf(.28+.62*(1.-d2/PANEL_SNAP),0.,1.)
		np.y=lerpf(raw.y,t.y,pull2)
	if pos.distance_to(_panel_drag.start)>3.:_panel_drag.moved=true
	_panel_drag["raw"]=raw
	_panel_drag["target"]=_panel_snap_target(nm,np)
	_panel_pos[nm]=np

func _snap_panel(nm:String) -> bool:
	var vp=_viewport_size()
	var sz=_panel_size(nm)
	var p:Vector2=_panel_pos[nm]
	var t=_panel_snap_target(nm,p)
	var np=p
	var snapped=false
	if t.x!=INF:
		np.x=t.x;snapped=true
	if t.y!=INF:
		np.y=t.y;snapped=true
	np.x=clampf(np.x,PANEL_MARGIN,maxf(PANEL_MARGIN,vp.x-sz.x-PANEL_MARGIN))
	np.y=clampf(np.y,PANEL_MARGIN,maxf(PANEL_MARGIN,vp.y-sz.y-PANEL_MARGIN))
	_panel_pos[nm]=np
	if snapped:
		_panel_snap_fx={"name":nm,"time":.42,"dur":.42,"edge_x":str(t.edge_x),"edge_y":str(t.edge_y)}
	return snapped

func _try_start_panel_drag(pos:Vector2) -> bool:
	for hit in _ui_hits:
		if hit.r.has_point(pos) and hit.type in ["tab","item","snap","close","lock","mode_toggle"]:return false
	var rects=_panel_rects()
	for nm in ["left","weight","detail"]:
		if rects[nm].has_point(pos):
			if _panel_locked.get(nm,false):return true
			_panel_drag={"name":nm,"offset":pos-_panel_pos[nm],"start":pos,"moved":false}
			return true
	return false

func _local_player():
	if !world:return null
	return world.players.get(multiplayer.get_unique_id())

func open(start_mode:String="vehicle"):
	if active or !world or !world.car:return
	if NetworkManager.online and !multiplayer.is_server():
		var p=_local_player()
		if p:world.note(p,"仅房主可以打开改造编辑器")
		return
	build=world.car.rig
	car=world.car
	if !build:return
	room=car.cabin
	mode="furniture" if start_mode=="furniture" else "vehicle"
	active=true
	canvas.visible=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	selected_def=""
	selected_structure=""
	selected_uid=""
	selected_base=""
	selected_furn=-1
	_hover_furn=-1
	_cut_nodes.clear()
	_cut_art_id=0
	hover_plan={}
	hover_info=""
	tab="main" if mode=="vehicle" else str(FURN_TABS[0][0])
	_transition=1.0
	if mode=="furniture":
		focus=car.global_position+car.global_basis*Vector3(0,1.45,2.0)
		yaw=-.86;pitch=.44;dist=7.2
	else:
		focus=car.global_position+car.global_basis*Vector3(0,1.35,2.35)
	_ensure_ghost()
	_gizmo_root=Node3D.new()
	car.add_child(_gizmo_root)
	ground=preload("res://scripts/GroundStaging.gd").new()
	world.add_child(ground)
	ground.setup(world)
	selected_ground_id=-1
	_pending={}
	_lmb_down=false
	_current_plan={}
	_mouse_pos=get_viewport().get_mouse_position()
	if world and world.ui and world.ui.game:
		_ui_was_visible=world.ui.game.visible
		world.ui.game.visible=false
	world.notice_timer=0.
	_panel_rects()
	world.look=Vector2(yaw,pitch)
	if mode=="furniture":_collect_cutaway()
	_update_gizmos()

func close(force:=false):
	if !active:return
	if !force and ground and ground.has_ground_required_missing():
		world.toast("车底盘、车头与油箱是必须要件，请先装回车辆（可保留在地面，但不能缺少）")
		return
	_reset_cutaway()
	if ground:
		ground.return_all_to_warehouse(force)
		ground.shutdown()
		ground.queue_free()
		ground=null
	_clear_window_preview(false)
	_win_preview={}
	active=false
	canvas.visible=false
	_panel_drag={}
	_panel_snap_fx={}
	if world and world.ui and world.ui.game:world.ui.game.visible=_ui_was_visible
	_clear_ghost()
	if _gizmo_root and is_instance_valid(_gizmo_root):_gizmo_root.queue_free()
	_gizmo_root=null
	_handles.clear()
	_drag={}
	_orbit={}
	_rmb={}
	_pending={}
	_lmb_down=false
	_ui_dragging=false
	_ui_drag_def=""
	selected_uid=""
	selected_structure=""
	selected_base=""
	selected_def=""
	selected_ground_id=-1
	selected_furn=-1
	_hover_furn=-1
	# If the main cabin was removed to the warehouse, keep the player in the cab.
	var p=_local_player()
	if p and !build.has_main():
		p.inside=true
		p.roof=false
		p.offset=Vector3(.24,.72,-1.16)
		p.update_pose()
	if car and !car.all_wheels_installed():
		world.toast("有车轮留在仓库，车辆暂时无法行驶")
	if world and world.active:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _clear_ghost():
	if _ghost and is_instance_valid(_ghost):_ghost.queue_free()
	_ghost=null

func _hide_ghost():
	if _ghost and is_instance_valid(_ghost):_ghost.hide()

func _ensure_ghost():
	if _ghost and is_instance_valid(_ghost):return
	_ghost=MeshInstance3D.new()
	var box=BoxMesh.new()
	box.size=Vector3.ONE
	_ghost.mesh=box
	_ghost_mat=StandardMaterial3D.new()
	_ghost_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.no_depth_test=true
	_ghost.material_override=_ghost_mat
	car.add_child(_ghost)
	_ghost.hide()

# ---------------------------------------------------------------------------
# Camera and editor frame update
# ---------------------------------------------------------------------------
func update_camera(dt):
	if !active or !world.camera:return
	if _orbit.get("drag",false):pass
	var cy=cos(pitch)
	var offset=Vector3(sin(yaw)*cy,sin(pitch),cos(yaw)*cy)*dist
	world.camera.position=focus+offset
	world.camera.look_at(focus,Vector3.UP)
	world.camera.fov=56.

func update_editor(dt):
	if !active or !ground:return
	ground.tick(dt)
	_transition=maxf(0.,_transition-dt*.95)
	if _panel_snap_fx.get("time",0.)>0.:
		_panel_snap_fx.time=maxf(0.,_panel_snap_fx.time-dt)
		if _panel_snap_fx.time<=0.:_panel_snap_fx={}
	# footprint used to auto-expand the dot matrix ground range
	var fs=Vector3.ZERO
	var fyaw=0.
	if !ground.carried.is_empty():
		fs=ground.carried.size;fyaw=ground.carried.rot
	elif ground.drag.has("obj") and ground.drag.get("obj",null)!=null:
		fs=ground.drag.obj.size;fyaw=ground.drag.obj.rot
	var dh=ground.compute_dot_half(fs,fyaw)
	ground.update_dots(dh.x,dh.y)
	if _transition>0.:
		var u=1.-_transition
		var ease=1.-pow(1.-u,2.6)
		var maxr=Vector2(ground.dots_half.x,ground.dots_half.y).length()+1.5
		ground.set_reveal(lerpf(.35,maxr,ease))
	else:
		ground.set_reveal(9999.)
	if !ground.carried.is_empty():_update_carried_frame(dt)
	elif ground.drag.has("obj") and ground.drag.get("obj",null)!=null:_update_ground_drag_frame(dt)
	else:
		_update_hover()
		_update_selection_ghost()
	_update_gizmos()
	if mode=="furniture":_update_cutaway(dt)
	var bounds=_panel_rects()
	for key in plates:
		var face=plates[key]
		face.position=bounds[key].position
		face.fit(bounds[key].size)
		face.strength=0. if !_panel_drag.is_empty() else (.22 if key=="left" else .46)
	canvas.queue_redraw()

func _mouse_ray() -> Dictionary:
	var cam=world.camera
	if !cam:return {}
	var origin=cam.project_ray_origin(_mouse_pos)
	var dir=cam.project_ray_normal(_mouse_pos)
	return {"o":origin,"d":dir}

func _to_local_ray(r:Dictionary) -> Dictionary:
	if r.is_empty():return {}
	return {"o":car.to_local(r.o),"d":car.global_basis.inverse()*r.d}

func _update_hover():
	hover_plan={}
	hover_info=""
	_current_plan={}
	if !ground:return
	if _is_ui_point(_mouse_pos):
		_hide_ghost()
		return
	var r=_mouse_ray()
	if r.is_empty():return
	var lr=_to_local_ray(r)
	if lr.is_empty():return
	if mode=="furniture":
		_hide_ghost()
		_hover_furn=_pick_furniture(lr.o,lr.d)
		if _hover_furn>=0:
			var fd=room.def_of(_hover_furn)
			hover_info="%s · 按住拖动可调整位置/拆下 · 右键收回家具仓库"%fd.name
		return
	var ext=_pick_extension(lr.o,lr.d)
	if !ext.is_empty():
		var d=build.ext_def(ext)
		hover_info=("%s · 耐久 %d%% · 按住拖动可拆下"%[d.name,ext.hp])
		return
	var st=_pick_structure(lr.o,lr.d)
	if !st.is_empty():
		hover_info="%s · 点击选中 · 拖控制点改尺寸 · 拖动可拆下"%build.structure_def(st.def).name
		return
	var gobj=ground.pick_object(r.o,r.d)
	if !gobj.is_empty():
		hover_info="%s · 按住拖动 · 松到左侧仓库收回"%_ground_name(gobj)
		return
	var slot=_pick_wheel(lr.o,lr.d)
	if slot!="":
		hover_info="公路轮胎 · %s · 按住拖动可拆下"%slot
		return
	if car.fuel_tank_installed and ground._ray_aabb(lr.o,lr.d,_fuel_tank_pick_aabb()):
		hover_info="标准油箱 · 容量 %d L · 按住拖动可沿底盘移动或拆下（必须件）"%roundi(DB.BASE_COMPONENTS.fuel_tank.capacity)
		return

func _ground_name(obj:Dictionary) -> String:
	match str(obj.kind):
		"furniture":
			var fk=int(obj.data.get("k",-1))
			if fk>=0 and fk<DB.furniture_count():return str(DB.furniture_def(fk).name)
			return "家具"
		"extension":
			var d=DB.extension(str(obj.data.get("def","")))
			return str(d.get("name","组件"))
		"cabin":
			var md=DB.extension(str(obj.data.get("main","cabin_standard")))
			return str(md.get("name","主车厢"))
		"structure":
			var sd=DB.extension(str(obj.data.get("def","struct_wall")))
			return str(sd.get("name","结构件"))
		"wheel":return "公路轮胎"
		"cab":return "标准车头 / 驾驶室"
		"chassis":return "标准车底盘"
		"fuel_tank":return "标准油箱"
	return "组件"

func _pseudo_face_info(surface:Dictionary) -> Dictionary:
	# snap_face_uv only uses half_u/half_v.
	return {"half_u":surface.half_u,"half_v":surface.half_v}

func _local_to_ground(lr:Dictionary) -> Vector3:
	# Intersect the cursor ray with the vehicle floor plane or nearest point.
	var o:Vector3=lr.o
	var d:Vector3=lr.d
	var ib=build.inner_box()
	var plane_y=ib.position.y
	if absf(d.y)>.001:
		var t=(plane_y-o.y)/d.y
		if t>0.:
			var p=o+d*t
			return Vector3(clampf(p.x,ib.position.x+.2,ib.end.x-.2),plane_y,clampf(p.z,ib.position.z+.2,ib.end.z-.2))
	return Vector3(ib.get_center().x,plane_y,ib.get_center().z)

func _update_ghost_plan(plan:Dictionary):
	if plan.is_empty() or !plan.has("def"):
		_hide_ghost()
		return
	_ensure_ghost()
	var def:Dictionary=plan.def
	var ok=plan.get("ok",false)
	_ghost_mat.albedo_color=Color("45f0b955" if ok else "ff6a4b55")
	if plan.has("u"):
		var info=build.face_info(plan.host,plan.face)
		if info.is_empty():_clear_ghost();return
		var p=build.face_point(info,plan.u,plan.v)
		var d=def
		if d.get("type","")=="opening":
			_ghost.transform=Transform3D(info.basis,p-info.normal*.03)
			_ghost.scale=Vector3(plan.w,plan.h,.06)
			_ghost.show()
		else:
			var depth=float(d.get("size",Vector3.ONE).z)
			_ghost.transform=Transform3D(info.basis,p+info.normal*depth*.5)
			_ghost.scale=Vector3(plan.w,plan.h,depth)
			_ghost.show()
	else:
		_ghost.hide()

func _update_selection_ghost():
	if mode=="furniture":
		_hide_ghost()
		if selected_furn>=0 and (selected_furn>=DB.furniture_count() or !room.pieces[selected_furn].placed):
			selected_furn=-1
		return
	if selected_ground_id>=0 and ground:
		var gobj={}
		for o in ground.objects:
			if o.id==selected_ground_id:gobj=o;break
		if gobj.is_empty():
			selected_ground_id=-1
		else:
			_ensure_ghost()
			_ghost_mat.albedo_color=Color("7fe9ff38")
			var body:Node= gobj.body
			var lc=car.to_local(body.global_position)
			var lb=car.global_basis.inverse()*body.global_basis
			_ghost.transform=Transform3D(lb,lc)
			_ghost.scale=gobj.size+Vector3.ONE*.04
			_ghost.show()
			return
	if selected_uid!="":
		var e=build.get_extension(selected_uid)
		if e.is_empty():
			selected_uid=""
			_hide_ghost()
			return
		_ensure_ghost()
		_ghost_mat.albedo_color=Color("7fe9ff38")
		var def=build.ext_def(e)
		if def.get("type","")=="opening":
			var info=build.face_info(e.host,e.face)
			if info.is_empty():return
			var pt=build.face_point(info,e.u,e.v)
			_ghost.transform=Transform3D(info.basis,pt)
			_ghost.scale=Vector3(e.w+.05,e.h+.05,.09)
			_ghost_mat.albedo_color=Color("7fe9ff18") if def.get("resizable",false) else Color("7fe9ff38")
		else:
			var box=build.ext_box(e)
			_ghost.transform=Transform3D(Basis.IDENTITY,box.get_center())
			_ghost.scale=box.size+Vector3.ONE*.04
		_ghost.show()
		return
	if selected_structure!="":
		var st=build.get_structure(selected_structure)
		if st.is_empty():
			selected_structure=""
			_hide_ghost()
			return
		_ensure_ghost()
		_ghost_mat.albedo_color=Color("ffd36a32")
		_ghost.transform=Transform3D(Basis.IDENTITY,st.pos)
		_ghost.scale=st.size+Vector3.ONE*.03
		_ghost.show()
		return
	_hide_ghost()

func _selected_def_ground_size() -> Vector3:
	if selected_def=="":return Vector3.ZERO
	var def=DB.extension(selected_def)
	match def.get("type",""):
		"main_cabin":return def.box.size
		"structure":return def.default_size
		"opening":return ground.spec_for("extension",{"def":selected_def}).size
		"attachment":return def.size
	return Vector3(1.,1.,1.)

func _plan_for_selected_def(o:Vector3,d:Vector3) -> Dictionary:
	if selected_def=="" or !ground:return {}
	var def=DB.extension(selected_def)
	var kind=def.get("type","")
	if kind!="structure" and build.stock(selected_def)<=0:
		return {"ok":false,"reason":"库存中没有该组件"}
	if kind!="structure":ground.update_dots(ground.compute_dot_half(_selected_def_ground_size(),0.))
	match kind:
		"main_cabin":
			var data={"main":selected_def,"main_hp":def.hp,"structures":[],"extensions":[],"furniture":[],"thermal":22.}
			return ground.plan_drop("cabin",data,def.box.size,0.,o,d,snap_grid)
		"opening","attachment":
			var data2={"def":selected_def,"hp":def.hp}
			var sz=ground.spec_for("extension",data2).size
			return ground.plan_drop("extension",data2,sz,0.,o,d,snap_grid)
		"structure":
			var data3={"def":selected_def,"size":def.default_size,"hp":100}
			return ground.plan_drop("structure",data3,def.default_size,0.,o,d,snap_grid)
	return {}

func _plan_center(plan:Dictionary,kind:String,data:Dictionary,size:Vector3) -> Vector3:
	if plan.get("type","")=="ground":return plan.pos
	match kind:
		"furniture":
			if plan.has("pos"):return car.to_global(plan.pos)
			return car.global_position+Vector3(0,1.2,0)
		"extension":
			var info=build.face_info(str(plan.host),str(plan.face))
			if info.is_empty():return Vector3.INF
			var pp:Dictionary=plan.plan
			var pt=build.face_point(info,pp.u,pp.v)
			var d=DB.extension(str(data.def))
			if d.get("type","")=="attachment":pt+=info.normal*(d.size.z*.5)
			return car.to_global(pt)
		"cabin":
			var md=DB.extension(str(data.get("main","cabin_standard")))
			if md.is_empty():md=DB.extension("cabin_standard")
			return car.to_global(md.box.get_center())
		"structure":return car.to_global(plan.pos)
		"wheel":
			var unit=car.wheels[str(plan.slot)]
			return car.to_global(unit.mount+Vector3.UP*.52)
		"cab":return car.to_global(DB.BASE_COMPONENTS.cab_standard.box.get_center())
		"chassis":return car.to_global(DB.BASE_COMPONENTS.chassis_standard.origin)
		"fuel_tank":
			var lp:Vector3=plan.get("local_pos",car.fuel_tank_pos)
			return car.to_global(lp)
	return Vector3.INF

func _show_plan_ghost(plan:Dictionary,kind:String,data:Dictionary,size:Vector3,yaw:float):
	if plan.is_empty() or !plan.get("ok",false):
		_hide_ghost()
		return
	_ensure_ghost()
	_ghost_mat.albedo_color=Color("45f0b955")
	if plan.get("type","")=="ground":
		var lc=car.to_local(plan.pos)
		var lb=car.global_basis.inverse()*Basis(Vector3.UP,yaw)
		_ghost.transform=Transform3D(lb,lc)
		_ghost.scale=size
		_ghost.show()
		return
	# car-mounted preview, ghost is child of car local space
	match kind:
		"furniture":
			if plan.has("pos") and plan.has("basis"):
				_ghost.transform=Transform3D(plan.basis,plan.pos)
				_ghost.scale=size+Vector3.ONE*.015
				_ghost.show()
			else:_hide_ghost()
		"extension":
			var info=build.face_info(str(plan.host),str(plan.face))
			if info.is_empty():_hide_ghost();return
			var pp:Dictionary=plan.plan
			var pt=build.face_point(info,pp.u,pp.v)
			var d=DB.extension(str(data.def))
			if d.get("type","")=="opening":
				_ghost.transform=Transform3D(info.basis,pt-info.normal*.03)
				_ghost.scale=Vector3(pp.w,pp.h,.06)
			else:
				var depth=float(d.size.z)
				_ghost.transform=Transform3D(info.basis,pt+info.normal*depth*.5)
				_ghost.scale=Vector3(pp.w,pp.h,depth)
			_ghost.show()
		"cabin":
			var md=DB.extension(str(data.get("main","cabin_standard")))
			if md.is_empty():md=DB.extension("cabin_standard")
			_ghost.transform=Transform3D(Basis.IDENTITY,md.box.get_center())
			_ghost.scale=md.box.size
			_ghost.show()
		"structure":
			_ghost.transform=Transform3D(Basis.IDENTITY,plan.pos)
			_ghost.scale=plan.size
			_ghost.show()
		"wheel":
			var unit=car.wheels[str(plan.slot)]
			_ghost.transform=Transform3D(Basis.IDENTITY,unit.mount+Vector3.UP*.52)
			_ghost.scale=Vector3(1.04,1.04,.33)
			_ghost.show()
		"cab":
			var cd=DB.BASE_COMPONENTS.cab_standard
			_ghost.transform=Transform3D(Basis.IDENTITY,cd.box.get_center())
			_ghost.scale=cd.box.size
			_ghost.show()
		"chassis":
			var ch=DB.BASE_COMPONENTS.chassis_standard
			_ghost.transform=Transform3D(Basis.IDENTITY,ch.origin)
			_ghost.scale=ch.size
			_ghost.show()
		"fuel_tank":
			var td=DB.BASE_COMPONENTS.fuel_tank
			var glp:Vector3=plan.get("local_pos",car.fuel_tank_pos)
			_ghost.transform=Transform3D(Basis.IDENTITY,glp)
			_ghost.scale=td.size
			_ghost.show()
		_:_hide_ghost()

func _show_invalid_ghost(r:Dictionary,size:Vector3,yaw:float):
	if r.is_empty() or !ground:
		_hide_ghost();return
	var gp=ground.ray_ground(r.o,r.d)
	if gp==null:
		_hide_ghost();return
	_ensure_ghost()
	_ghost_mat.albedo_color=Color("ff555566")
	var pos=Vector3(gp.x,ground.ground_y+size.y*.5,gp.z)
	var lc=car.to_local(pos)
	var lb=car.global_basis.inverse()*Basis(Vector3.UP,yaw)
	_ghost.transform=Transform3D(lb,lc)
	_ghost.scale=size
	_ghost.show()

func _fuel_tank_pick_aabb() -> AABB:
	var side=1. if car.fuel_tank_pos.x>=0. else -1.
	var x=1.27
	var z=car.fuel_tank_pos.z
	if build.has_main():
		var b=build.main_box()
		x=b.end.x+.085
		z=clampf(z,b.position.z+.89,b.end.z-.5)
	return AABB(Vector3(side*(x-.16),.58,z-.57),Vector3(.52,.92,1.14))

func _pick_wheel(lr_o:Vector3,lr_d:Vector3) -> String:
	var best=""
	var best_t=999.
	for key in car.SLOTS:
		if !car.wheel_installed.get(key,false):continue
		var unit=car.wheels[key]
		var c:Vector3=unit.mount+Vector3.UP*.52
		var oc=lr_o-c
		var b=oc.dot(lr_d)
		var disc=b*b-(oc.dot(oc)-.55*.55)
		if disc<0:continue
		var t=-b-sqrt(disc)
		if t<0:continue
		if t<best_t:
			best_t=t;best=key
	return best

# ---------------------------------------------------------------------------
# Picking helpers
# ---------------------------------------------------------------------------
func _pick_extension(o:Vector3,d:Vector3) -> Dictionary:
	var best={}
	var best_t=999.
	for e in build.extensions:
		var def=build.ext_def(e)
		var t=-1.
		if def.get("type","")=="attachment":
			t=_ray_aabb(o,d,build.ext_box(e))
		else:
			var info=build.face_info(e.host,e.face)
			if info.is_empty():continue
			var c=build.face_point(info,e.u,e.v)
			var rad=maxf(e.w,e.h)*.5
			# ray sphere
			var oc=o-c
			var b=oc.dot(d)
			var cc=oc.dot(oc)-rad*rad
			var disc=b*b-cc
			if disc<0:continue
			t=-b-sqrt(disc)
			if t<0:t=-b+sqrt(disc)
			if t<0:continue
		if t>0. and t<best_t:
			best_t=t
			best=e
	return best

func _pick_structure(o:Vector3,d:Vector3) -> Dictionary:
	var best={}
	var best_t=999.
	for s in build.structures:
		var box=AABB(s.pos-s.size*.5,s.size)
		var t=_ray_aabb(o,d,box)
		if t>0. and t<best_t:
			best_t=t
			best=s
	return best

static func _ray_aabb(o:Vector3,d:Vector3,box:AABB) -> float:
	var tmin=-INF
	var tmax=INF
	for i in 3:
		if absf(d[i])<.00001:
			if o[i]<box.position[i] or o[i]>box.end[i]:return -1.
		else:
			var t1=(box.position[i]-o[i])/d[i]
			var t2=(box.end[i]-o[i])/d[i]
			if t1>t2:
				var tmp=t1;t1=t2;t2=tmp
			tmin=maxf(tmin,t1);tmax=minf(tmax,t2)
			if tmin>tmax:return -1.
	if tmax<0:return -1.
	return tmin if tmin>0. else tmax

# ---------------------------------------------------------------------------
# Glyph handles for parametric structure parts
# ---------------------------------------------------------------------------
func _update_gizmos():
	if !_gizmo_root or !is_instance_valid(_gizmo_root):return
	for c in _gizmo_root.get_children():c.queue_free()
	_handles.clear()
	if selected_structure!="":
		var s=build.get_structure(selected_structure)
		if s.is_empty():
			selected_structure=""
			return
		var def=build.structure_def(s.def)
		var axes=[]
		if def.get("axis","")=="y":axes=[0,2]
		elif def.get("axis","")=="x":axes=[1,2]
		else:axes=[0,1]
		var half=s.size*.5
		for axis in axes:
			for signum in [-1,1]:
				var at=s.pos
				at[axis]+=signum*half[axis]
				var n=G.oval(_gizmo_root,at,Vector3.ONE*.17,GOLD.to_html(false))
				n.cast_shadow=0
				_handles.append({"node":n,"axis":axis,"sign":signum,"uid":s.uid,"pos":at,"kind":"structure"})
		var center=G.oval(_gizmo_root,s.pos,Vector3.ONE*.13,MINT.to_html(false))
		center.cast_shadow=0
		_handles.append({"node":center,"axis":-1,"sign":0,"uid":s.uid,"pos":s.pos,"kind":"structure"})
		return
	if selected_uid!="":
		var e=build.get_extension(selected_uid)
		if e.is_empty():
			selected_uid=""
			return
		var d=build.ext_def(e)
		if d.get("type","")=="opening" and d.get("resizable",false):
			var info=build.face_info(e.host,e.face)
			if info.is_empty():return
			var pts=[Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1),
				Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]
			for hv in pts:
				var at=build.face_point(info,e.u+hv.x*e.w*.5,e.v+hv.y*e.h*.5)+info.normal*.035
				var corner=absf(hv.x)>.5 and absf(hv.y)>.5
				var n=G.oval(_gizmo_root,at,Vector3.ONE*(.115 if corner else .145),(MINT if corner else GOLD).to_html(false))
				n.cast_shadow=0
				_handles.append({"node":n,"kind":"window","uid":e.uid,"hx":int(hv.x),"hy":int(hv.y),"pos":at})

func _handle_at_screen() -> Dictionary:
	var best={}
	var best_d=16.
	for h in _handles:
		var wp=car.to_global(h.pos)
		if world.camera.is_position_behind(wp):continue
		var sp=world.camera.unproject_position(wp)
		var d=sp.distance_to(_mouse_pos)
		if d<best_d:
			best_d=d
			best=h
	return best

# ---------------------------------------------------------------------------
# Input handling (called by Main for every event while active)
# ---------------------------------------------------------------------------
func handle_input(e):
	if !active:return
	if e is InputEventMouseMotion:
		_mouse_pos=e.position
		if !_panel_drag.is_empty():
			_update_panel_drag(e.position)
			return
		if !_orbit.is_empty() and _orbit.get("drag",false):
			if !_rmb.is_empty() and e.relative.length()>.25:_rmb.moved=true
			yaw-=e.relative.x*.0065
			pitch=clampf(pitch+e.relative.y*.0055,.08,1.35)
			return
		if !_rmb.is_empty():
			_rmb.moved=true
			return
		if _lmb_down and !_pending.is_empty() and _drag.is_empty() and ground and ground.drag.is_empty() and ground.carried.is_empty():
			var sp:Vector2=_pending.get("start",_mouse_pos)
			if e.position.distance_to(sp)>6.:
				_kin_pending_begin()
		if !_drag.is_empty():
			_drag_structure(e)
		return
	if e is InputEventMouseButton:
		_mouse_pos=e.position
		if e.button_index==MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist=clampf(dist-.85,3.2,24.);return
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist=clampf(dist+.85,3.2,24.);return
		if e.button_index==MOUSE_BUTTON_RIGHT:
			if e.pressed:
				_rmb={"start":e.position,"moved":false}
				if !_is_ui_point(e.position):
					_orbit={"drag":true}
			else:
				if !_rmb.is_empty() and !_rmb.get("moved",false) and !_is_ui_point(e.position):
					_right_click_action(e.position)
				_orbit={}
				_rmb={}
			return
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:left_press(e.position)
			else:left_release()
			return
		return
	if e is InputEventKey and e.pressed and !e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_G:
				close()
			KEY_R:
				if ground and !ground.carried.is_empty():
					ground.carried.rot=fposmod(float(ground.carried.rot)+TAU/24.,TAU)
				elif ground and ground.drag.has("obj") and ground.drag.get("obj",null)!=null:
					ground.drag.obj.rot=fposmod(float(ground.drag.obj.rot)+TAU/24.,TAU)
			KEY_X,KEY_DELETE:
				_remove_hovered()
			KEY_TAB:
				var atabs=_active_tabs()
				var idx=0
				for i in atabs.size():
					if atabs[i][0]==tab:idx=i
				tab=atabs[(idx+1)%atabs.size()][0]
				selected_def=""
				selected_furn=-1
			KEY_V:
				snap_grid=!snap_grid
		return

func _is_ui_point(pt:Vector2) -> bool:
	var rects=_panel_rects()
	for nm in rects:
		if rects[nm].has_point(pt):return true
	return false

func left_press(pos:Vector2):
	_lmb_down=true
	_mouse_pos=pos
	if _is_ui_point(pos):
		for hit in _ui_hits:
			if hit.type=="lock" and hit.r.has_point(pos):
				var nm=str(hit.value)
				_panel_locked[nm]=!_panel_locked.get(nm,false)
				_save_ui_layout()
				return
		if _try_start_panel_drag(pos):return
		_click_ui(pos)
		return
	if !ground:return
	if !ground.carried.is_empty() or ground.drag.has("obj"):return
	if mode=="furniture":
		var rm=_mouse_ray()
		if rm.is_empty():return
		var lm=_to_local_ray(rm)
		var fk=_pick_furniture(lm.o,lm.d)
		selected_furn=fk
		if fk>=0:_pending={"kind":"furn","k":fk,"start":pos}
		else:_pending={}
		return
	if selected_structure!="":
		var h=_handle_at_screen()
		if !h.is_empty():
			_begin_structure_drag(h)
			return
	elif selected_uid!="":
		var sel_e=build.get_extension(selected_uid)
		if !sel_e.is_empty():
			var sel_d=build.ext_def(sel_e)
			if sel_d.get("type","")=="opening" and sel_d.get("resizable",false):
				var wh=_handle_at_screen()
				if !wh.is_empty() and wh.get("kind","")=="window":
					_begin_window_drag(wh)
					return
	var r=_mouse_ray()
	if r.is_empty():return
	var lr=_to_local_ray(r)
	var ext=_pick_extension(lr.o,lr.d)
	if !ext.is_empty():
		selected_uid=ext.uid;selected_structure="";selected_def="";selected_base="";selected_ground_id=-1
		_pending={"kind":"ext","uid":ext.uid,"start":pos}
		return
	var st=_pick_structure(lr.o,lr.d)
	if !st.is_empty():
		selected_structure=st.uid;selected_uid="";selected_def="";selected_base="";selected_ground_id=-1
		_pending={"kind":"structure","uid":st.uid,"start":pos}
		return
	var gobj=ground.pick_object(r.o,r.d)
	if !gobj.is_empty():
		selected_ground_id=gobj.id;selected_uid="";selected_structure="";selected_def="";selected_base=""
		_pending={"kind":"ground","obj":gobj,"start":pos}
		return
	var slot=_pick_wheel(lr.o,lr.d)
	if slot!="":
		selected_base="wheel_road";selected_uid="";selected_structure="";selected_def="";selected_ground_id=-1
		_pending={"kind":"wheel","slot":slot,"start":pos}
		return
	if car.fuel_tank_installed and ground._ray_aabb(lr.o,lr.d,_fuel_tank_pick_aabb()):
		selected_base="fuel_tank";selected_uid="";selected_structure="";selected_def="";selected_ground_id=-1
		_pending={"kind":"fuel_tank","start":pos}
		return
	if build.has_main():
		var sh=build.pick_surface(lr.o,lr.d,40.)
		if !sh.is_empty() and sh.surface.host_kind=="cabin":
			selected_base="__cabin__";selected_uid="";selected_structure="";selected_def="";selected_ground_id=-1
			_pending={"kind":"cabin","start":pos}
			return
	if car.cab_installed and ground._ray_aabb(lr.o,lr.d,DB.BASE_COMPONENTS.cab_standard.box.grow(.12)):
		selected_base="cab_standard";selected_uid="";selected_structure="";selected_def="";selected_ground_id=-1
		_pending={"kind":"cab","start":pos}
		return
	if car.chassis_installed:
		var ch=DB.BASE_COMPONENTS.chassis_standard
		if ground._ray_aabb(lr.o,lr.d,AABB(ch.origin-ch.size*.5,ch.size)):
			selected_base="chassis_standard";selected_uid="";selected_structure="";selected_def="";selected_ground_id=-1
			_pending={"kind":"chassis","start":pos}
			return
	selected_uid="";selected_structure="";selected_base="";selected_ground_id=-1

func left_release():
	_lmb_down=false
	if !_panel_drag.is_empty():
		if _panel_drag.get("moved",false):
			_snap_panel(str(_panel_drag.name))
			_save_ui_layout()
		_panel_drag={}
		_pending={}
		_drag={}
		return
	if ground:
		if !ground.carried.is_empty():
			_finish_carried()
		elif ground.drag.has("obj") and ground.drag.get("obj",null)!=null:
			_finish_ground_drag()
	_pending={}
	_drag={}

# ---------------------------------------------------------------------------
# Editor modes + Sims-style cutaway display for the furniture editor
# ---------------------------------------------------------------------------
func _active_tabs() -> Array:
	return FURN_TABS if mode=="furniture" else _tabs

func _set_editor_mode(new_mode:String):
	if new_mode==mode:return
	if ground and (!ground.carried.is_empty() or ground.drag.has("obj") or !_drag.is_empty()):
		world.toast("请先松开或取消当前拖动")
		return
	_pending={}
	if mode=="furniture":_reset_cutaway()
	_clear_window_preview(true)
	_win_preview={}
	if ground:
		for obj in ground.objects.duplicate():
			if str(obj.kind)=="furniture":ground.return_object(obj)
	mode=new_mode
	selected_def="";selected_structure="";selected_uid="";selected_base="";selected_ground_id=-1
	selected_furn=-1;_hover_furn=-1;_current_plan={};hover_plan={};hover_info=""
	_hide_ghost()
	tab="main" if mode=="vehicle" else str(FURN_TABS[0][0])
	if mode=="furniture":
		focus=car.global_position+car.global_basis*Vector3(0,1.45,2.0)
		yaw=-.86;pitch=.44;dist=7.2
		_collect_cutaway()
		world.toast("已切换到家具编辑模式")
	else:
		focus=car.global_position+car.global_basis*Vector3(0,1.35,2.35)
		yaw=-.92;pitch=.36;dist=9.6
		world.toast("已切换到车辆部件编辑模式")

func _collect_cutaway():
	_cut_nodes.clear()
	_cut_art_id=0
	if !build or !build.art or !is_instance_valid(build.art):return
	_cut_art_id=build.art.get_instance_id()
	for n in build.art.find_children("*","MeshInstance3D",true,false):
		var face=""
		var host=""
		var cur:Node=n
		while cur:
			if cur.has_meta("cut_face"):face=str(cur.get_meta("cut_face"))
			if cur.has_meta("cut_host"):host=str(cur.get_meta("cut_host"))
			if face!="":break
			cur=cur.get_parent()
		if face=="" or host!="cabin":continue
		_cut_nodes.append({"node":n,"face":face})
	# The fixed cab shell sits in front of the living cabin; fade it only when
	# the camera orbits around to the front so it does not block the interior.
	if car and car.cab_nodes:
		for n in car.cab_nodes:
			if n is MeshInstance3D and is_instance_valid(n):
				_cut_nodes.append({"node":n,"face":"cab_front"})

func _reset_cutaway():
	for row in _cut_nodes:
		var n=row.get("node",null)
		if n and is_instance_valid(n):n.transparency=0.
	_cut_nodes.clear()
	_cut_art_id=0
	_cut_facing=""

func _facing_wall_face() -> String:
	var c=build.main_box().get_center() if build and build.has_main() else Vector3.ZERO
	var cl=car.to_local(world.camera.global_position)
	var d=cl-c
	d.y=0.
	if d.length_squared()<.001:return "x-"
	d=d.normalized()
	var best="x-"
	var bestdot=INF
	for row in [["x+",Vector3.RIGHT],["x-",Vector3.LEFT],["z+",Vector3.BACK]]:
		var dd=d.dot(row[1])
		if dd<bestdot:
			bestdot=dd;best=str(row[0])
	return best

func _update_cutaway(dt:float):
	if !build or !build.art or !is_instance_valid(build.art):return
	if _cut_art_id!=build.art.get_instance_id():
		_reset_cutaway()
		_collect_cutaway()
	var facing=_facing_wall_face()
	_cut_facing=facing
	var step=clampf(dt,0.,.05)*4.5
	for row in _cut_nodes:
		var n:MeshInstance3D=row.node
		if !is_instance_valid(n):continue
		var face=str(row.face)
		var target=0.
		# Keep the single far wall facing the camera and the floor visible;
		# all other shell faces / roof / near walls almost fade out.
		if face=="cab_front":
			var cam_l=car.to_local(world.camera.global_position)
			var front_z=build.main_box().position.z if build.has_main() else -1.13
			if cam_l.z<front_z-.05:target=.93
		elif face!=facing and face!="y-":target=.93
		var cur=n.transparency
		if cur<target:n.transparency=minf(target,cur+step)
		elif cur>target:n.transparency=maxf(target,cur-step)

func _cursor_carry_start() -> Vector3:
	if world and world.camera:
		var o=world.camera.project_ray_origin(_mouse_pos)
		var d=world.camera.project_ray_normal(_mouse_pos)
		return o+d*3.2
	return car.to_global(Vector3(0.,2.0,2.0))

func _begin_warehouse_drag(def_id:String) -> bool:
	if !ground or !ground.carried.is_empty() or !ground.drag.is_empty():return false
	var def=DB.extension(def_id)
	if def.is_empty():return false
	var kind=str(def.get("type",""))
	if kind!="structure" and build.stock(def_id)<=0:
		world.toast("库存中没有该组件")
		return false
	var data={}
	var tag=""
	var size=Vector3.ONE
	var mass=float(def.get("kg",10.))
	match kind:
		"main_cabin":
			data={"main":def_id,"main_hp":def.hp,"structures":[],"extensions":[],"furniture":[],"thermal":22.}
			tag="cabin"
			size=def.box.size
		"opening","attachment":
			data={"def":def_id,"hp":def.hp}
			tag="extension"
			size=ground.spec_for("extension",data).size
		"structure":
			data={"def":def_id,"size":def.default_size,"hp":100}
			tag="structure"
			size=def.default_size
			mass=ground.spec_for("structure",data).mass
		_:
			return false
	var vis=ground.make_visual(tag,data,size)
	var start=_cursor_carry_start()
	ground.begin_carried(tag,data,vis,start,0.,size,mass)
	ground.carried["from_warehouse"]=true
	ground.carried["warehouse_def"]=def_id
	ground.carried["warehouse_kind"]=tag
	ground.carried["ui_press"]=true
	selected_def=""
	selected_base=""
	selected_uid=""
	selected_structure=""
	selected_ground_id=-1
	return true

func _cancel_warehouse_carried():
	if !ground or ground.carried.is_empty():return
	if str(ground.carried.get("warehouse_kind",""))=="wheel":
		var tire=ground.carried.data.get("tire",null)
		if tire!=null:car.add_wheel_stock(tire)
	ground.clear_carried(false)
	_current_plan={}
	_hide_ghost()

func _complete_carried_drop(plan:Dictionary) -> Dictionary:
	if !ground or ground.carried.is_empty():return {"ok":false,"reason":"没有正在拖动的组件"}
	if !plan.get("ok",false):return {"ok":false,"reason":plan.get("reason","无法放置")}
	var c=ground.carried
	var from_wh=bool(c.get("from_warehouse",false))
	var kind=str(c.kind)
	var data=c.data
	var res={"ok":false,"reason":"无法放置"}
	if plan.get("type","")=="car":
		if from_wh and kind=="extension":
			var ir=build.install_extension(str(data.def),str(plan.host),str(plan.face),plan.uv)
			if !ir.get("ok",false):return ir
			ground.clear_carried(false)
			return ir
		if from_wh and kind=="cabin":
			var hp=build.take_from_stock(str(data.main))
			if hp<0:return {"ok":false,"reason":"库存中没有该主车厢模板"}
			data.main_hp=hp
			var cr=ground.commit_drop_car(plan,"cabin",data)
			if cr.get("ok",false):
				ground.clear_carried(false)
				return cr
			build.return_def(str(data.main),hp)
			return cr
		res=ground.commit_drop_car(plan,kind,data)
		if res.get("ok",false):ground.clear_carried(false)
		return res
	elif plan.get("type","")=="ground":
		if kind=="furniture":
			var fk=int(data.get("k",-1))
			ground.drop_carried_to_ground(plan.pos,float(c.rot))
			if room:room.editor_stage_ground(fk)
			return {"ok":true,"k":fk}
		if from_wh:
			if kind=="extension":
				var hp2=build.take_from_stock(str(data.def))
				if hp2<0:return {"ok":false,"reason":"库存中没有该组件"}
				data.hp=hp2
			elif kind=="cabin":
				var hp3=build.take_from_stock(str(data.main))
				if hp3<0:return {"ok":false,"reason":"库存中没有该主车厢模板"}
				data.main_hp=hp3
		ground.drop_carried_to_ground(plan.pos,float(c.rot))
		return {"ok":true}
	return res

func _begin_pending_drag():
	if _pending.is_empty() or !ground:return
	var pd:Dictionary=_pending.duplicate()
	_pending={}
	var pk=str(pd.get("kind",""))
	if pk=="ground":
		return
	if pk=="furn":
		_begin_installed_furniture_drag(int(pd.get("k",-1)))
		return
	if pk=="ext":
		var uid=str(pd.get("uid",""))
		var e=build.get_extension(uid)
		if e.is_empty():return
		var d=build.ext_def(e)
		if d.get("type","")=="attachment":
			if build.grids.has(uid) and build.grids[uid].loads.size()>0:
				world.toast("请先取下该组件上的固定货物");return
			for k in car.cabin.pieces.size():
				if car.cabin.pieces[k].placed and car.cabin.pieces[k].attached_ext==uid:
					world.toast("请先移走安装在该组件上的家具");return
		var info=build.face_info(e.host,e.face)
		var center_local=build.face_point(info,e.u,e.v) if !info.is_empty() else Vector3.ZERO
		if d.get("type","")=="attachment":center_local=build.ext_center(e)
		var start_w=car.to_global(center_local)
		var pre_vis=ground.capture_art_visual("comp_"+uid,start_w)
		var data=build.extract_extension(uid)
		var sz=ground.spec_for("extension",data).size
		var vis=pre_vis if pre_vis else ground.make_visual("extension",data,sz)
		ground.begin_carried("extension",data,vis,start_w,0.,sz,float(d.get("kg",10.)))
		selected_uid=""
		return
	if pk=="structure":
		var sid=str(pd.get("uid",""))
		var st=build.get_structure(sid)
		if st.is_empty():return
		for e in build.extensions:
			if e.host==sid:
				world.toast("请先拆除安装在该结构上的门窗或外挂");return
		for k in car.cabin.pieces.size():
			var q=car.cabin.pieces[k]
			if q.placed and (q.host==sid or String(q.surface_key).begins_with("struct:"+sid)):
				world.toast("请先移走安装在该结构上的家具");return
		var start_w2=car.to_global(st.pos)
		var pre_vis2=ground.capture_art_visual("comp_"+sid,start_w2)
		var data2=build.extract_structure(sid)
		var sz2:Vector3=data2.size
		data2["hp"]=100
		var vis2=pre_vis2 if pre_vis2 else ground.make_visual("structure",data2,sz2)
		var mass2=ground.spec_for("structure",data2).mass
		ground.begin_carried("structure",data2,vis2,start_w2,0.,sz2,mass2)
		selected_structure=""
		_hide_ghost()
		return
	if pk=="wheel":
		var slot=str(pd.get("slot",""))
		var unit=car.wheels.get(slot,null)
		if !unit:return
		var center=car.to_global(unit.mount+Vector3.UP*.52)
		var vis3=ground.capture_wheel_visual(slot)
		var tire=car.remove_wheel(slot)
		if tire==null:return
		ground.begin_carried("wheel",{"tire":tire,"slot":slot},vis3,center,0.,Vector3(1.04,1.04,.33),24.)
		selected_base=""
		return
	if pk=="fuel_tank":
		var td=DB.BASE_COMPONENTS.fuel_tank
		var center0=car.to_global(car.fuel_tank_pos)
		var vis0=ground.make_visual("fuel_tank",{"def":"fuel_tank"},td.size)
		car.set_fuel_tank_installed(false)
		ground.begin_carried("fuel_tank",{"def":"fuel_tank"},vis0,center0,0.,td.size,float(td.kg))
		selected_base=""
		return
	if pk=="cab":
		var cd=DB.BASE_COMPONENTS.cab_standard
		var center4=car.to_global(cd.box.get_center())
		var vis4=ground.make_visual("cab",{"def":"cab_standard"},cd.box.size)
		car.set_cab_installed(false)
		ground.begin_carried("cab",{"def":"cab_standard"},vis4,center4,0.,cd.box.size,float(cd.kg))
		selected_base=""
		return
	if pk=="chassis":
		if ground.has_any_on_vehicle():
			world.toast("请先拆下车头、四个车轮、主车厢及其上的所有组件");return
		var ch=DB.BASE_COMPONENTS.chassis_standard
		var center5=car.to_global(ch.origin)
		var vis5=ground.make_visual("chassis",{"def":"chassis_standard"},ch.size)
		car.set_chassis_installed(false)
		ground.begin_carried("chassis",{"def":"chassis_standard"},vis5,center5,0.,ch.size,float(ch.kg))
		selected_base=""
		return
	if pk=="cabin":
		if !build.has_main():return
		var aabb=build.car_cabin_group_aabb()
		var start_w2=car.to_global(aabb.get_center())
		_hide_ghost()
		var cap=ground.capture_cabin_visual()
		var snap=build.detach_cabin_snapshot()
		if snap.is_empty():return
		snap["_visual_size"]=cap.size
		snap["_mass"]=cap.mass
		ground.begin_carried("cabin",snap,cap.visual,start_w2,0.,cap.size,cap.mass)
		selected_base=""
		_hide_ghost()
		return

func _kin_pending_begin():
	# called from motion once drag threshold passed; handles pending kinds
	var pk=str(_pending.get("kind",""))
	if pk=="ground":
		var obj=_pending.get("obj",{})
		_pending={}
		if obj.is_empty():return
		obj["last_valid_ground"]=obj.body.global_position
		obj["has_ground"]=true
		ground.begin_object_drag(obj)
		return
	_begin_pending_drag()

const FURN_GROUPS={
	"stor":[0,6,7,8,9,19],
	"appl":[3,10,11,12,14,16,17],
	"life":[1,2,4,5,18,20],
	"deco":[13,15]
}

func _pick_furniture(o:Vector3,d:Vector3) -> int:
	if !room:return -1
	var best=-1
	var best_t=80.
	for k in DB.furniture_count():
		var q=room.pieces[k]
		if !q.placed:continue
		var t=room._ray_obb(o,d,q.pos,q.basis,room.SIZE[k]*.5)
		if t>0. and t<best_t:
			best_t=t;best=k
	return best

func _begin_warehouse_furniture_drag(k:int) -> bool:
	if !ground or !room:return false
	if !room.editor_available(k):
		world.toast("该家具不在仓库中")
		return false
	if !ground.carried.is_empty() or !ground.drag.is_empty():return false
	var d=room.def_of(k)
	var size:Vector3=room.SIZE[k]
	var data={"k":k,"from_warehouse":true}
	var vis=ground.make_visual("furniture",data,size)
	var start=_cursor_carry_start()
	ground.begin_carried("furniture",data,vis,start,0.,size,float(d.get("kg",10.)))
	ground.carried["from_warehouse"]=true
	ground.carried["warehouse_def"]="fk_%d"%k
	ground.carried["warehouse_kind"]="furniture"
	ground.carried["warehouse_fk"]=k
	ground.carried["ui_press"]=true
	selected_def="";selected_base="";selected_uid="";selected_structure="";selected_ground_id=-1
	selected_furn=k
	return true

func _begin_installed_furniture_drag(k:int):
	if !ground or !room:return
	var q=room.editor_piece_state(k)
	if q.is_empty() or !q.placed:return
	var old_pos:Vector3=q.pos
	var old_angle=float(q.angle)
	var snap=room.editor_detach(k)
	if snap.is_empty():return
	snap["from_warehouse"]=false
	snap["from_installed"]=true
	var size:Vector3=room.SIZE[k]
	var vis=ground.make_visual("furniture",snap,size)
	var start=car.to_global(old_pos)
	# keep the piece's real mounting orientation (wall/ceiling/floor) while dragged,
	# instead of treating the surface-plane angle as a world yaw
	var surf=room._find_surface(str(q.get("surface_key","")))
	var lb:=Basis(Vector3.UP,old_angle)
	var axis:=Vector3.UP
	if !surf.is_empty():
		lb=room._basis_for(surf,old_angle)
		axis=surf.normal
	var wb:Basis=(car.global_basis*lb).orthonormalized()
	var wax:Vector3=(car.global_basis*axis).normalized()
	ground.begin_carried("furniture",snap,vis,start,old_angle,size,float(room.def_of(k).get("kg",10.)),wb,wax)
	ground.carried["from_warehouse"]=false
	ground.carried["from_installed"]=true
	ground.carried["installed_k"]=k
	ground.carried["orig_state"]=snap.state.duplicate(true)
	selected_furn=k
	_hide_ghost()

func _restore_furniture_carry(c:Dictionary) -> bool:
	if !room or !ground:return false
	if not bool(c.get("from_installed",false)):return false
	room.editor_restore_detached(c.data)
	ground.clear_carried(false)
	_current_plan={}
	_hide_ghost()
	return true

func _restore_window_preview_memory():
	if _win_preview.is_empty():return
	var orig:Dictionary=_win_preview.get("orig",{})
	for uid in orig:
		var e=build.get_extension(str(uid))
		if e.is_empty():continue
		var o:Array=orig[uid]
		e.u=float(o[0]);e.v=float(o[1]);e.w=float(o[2]);e.h=float(o[3])

func _extract_plan_window_adjust(plan:Dictionary) -> Array:
	if plan.get("type","")=="car":
		var pp=plan.get("plan",{})
		if pp is Dictionary:
			var adj=pp.get("window_adjust",[])
			if adj is Array:return adj
	return []

func _apply_window_preview_from_plan(plan:Dictionary) -> bool:
	var adj=_extract_plan_window_adjust(plan)
	var tm={}
	for a in adj:
		if !(a is Dictionary):continue
		var uid=str(a.get("uid",""))
		if uid=="":continue
		var e=build.get_extension(uid)
		if e.is_empty():continue
		tm[uid]=[float(a.get("u",e.u)),float(a.get("v",e.v)),float(a.get("w",e.w)),float(a.get("h",e.h))]
	var keys=tm.keys();keys.sort()
	var parts=[]
	for uid in keys:
		var v:Array=tm[uid]
		parts.append("%s:%.3f,%.3f,%.3f,%.3f"%[uid,v[0],v[1],v[2],v[3]])
	var sig="|".join(parts)
	var old_sig=str(_win_preview.get("sig",""))
	if sig==old_sig:
		for uid in tm:
			var e2=build.get_extension(str(uid))
			if e2.is_empty():continue
			var v2:Array=tm[uid]
			e2.u=v2[0];e2.v=v2[1];e2.w=v2[2];e2.h=v2[3]
		return false
	if sig=="":
		_win_preview={}
		return old_sig!=""
	var orig={}
	for uid in tm:
		var e3=build.get_extension(str(uid))
		if e3.is_empty():continue
		orig[uid]=[e3.u,e3.v,e3.w,e3.h]
		var v3:Array=tm[uid]
		e3.u=v3[0];e3.v=v3[1];e3.w=v3[2];e3.h=v3[3]
	_win_preview={"sig":sig,"orig":orig}
	return old_sig!="" or sig!=""

func _clear_window_preview(rebuild_now:=true):
	if _win_preview.is_empty():return
	var had=str(_win_preview.get("sig",""))!=""
	_restore_window_preview_memory()
	_win_preview={}
	if had and rebuild_now and build and is_instance_valid(build):
		build.rebuild()

func _plan_drop_with_window_preview(kind:String,data:Dictionary,size:Vector3,rot:float,o:Vector3,d:Vector3) -> Dictionary:
	# Plan against committed geometry, then show predicted window shrink live.
	_restore_window_preview_memory()
	var plan=ground.plan_drop(kind,data,size,rot,o,d,snap_grid)
	if _apply_window_preview_from_plan(plan):
		build.rebuild()
	return plan

func _update_carried_frame(dt):
	if !ground or ground.carried.is_empty():return
	var c=ground.carried
	var r=_mouse_ray()
	if r.is_empty():return
	if _is_ui_point(_mouse_pos):
		_clear_window_preview(true)
		_current_plan={}
		_hide_ghost()
		hover_info="松开鼠标收回仓库" if _in_warehouse_panel(_mouse_pos) else "面板区域 · 请拖到点阵地面/车辆/仓库"
		ground.update_carried(c.visual.global_position,dt)
		return
	var plan=_plan_drop_with_window_preview(str(c.kind),c.data,c.size,float(c.rot),r.o,r.d)
	if plan.get("type","")=="ground" and plan.get("ok",false):
		c.last_valid_ground=plan.pos
		c.has_ground=true
	_current_plan=plan
	hover_plan=plan
	# held piece visually follows the mount surface it is aiming at; when there is no valid
	# target keep its carried orientation (and R rotates around the original surface normal)
	if plan.get("ok",false):
		if plan.get("type","")=="car" and plan.has("basis"):
			c["hold_basis"]=(car.global_basis*plan.basis).orthonormalized()
		elif plan.get("type","")=="ground":
			c["hold_basis"]=Basis(Vector3.UP,float(c.rot))
		elif c.has("carry_basis0"):
			c["hold_basis"]=Basis(c["carry_axis"],float(c.rot)-float(c.get("carry_rot0",0.0)))*c["carry_basis0"]
		else:
			c["hold_basis"]=Basis(Vector3.UP,float(c.rot))
	else:
		if c.has("carry_basis0"):
			c["hold_basis"]=Basis(c["carry_axis"],float(c.rot)-float(c.get("carry_rot0",0.0)))*c["carry_basis0"]
		else:
			c["hold_basis"]=Basis(Vector3.UP,float(c.rot))
	var target:Vector3=c.visual.global_position
	if plan.get("ok",false):
		target=_plan_center(plan,str(c.kind),c.data,c.size)
		if target.x==INF:target=c.visual.global_position
	else:
		var gp=ground.ray_ground(r.o,r.d)
		if gp!=null:
			target=Vector3(gp.x,ground.ground_y+c.size.y*.5,gp.z)
		elif c.has_ground:
			target=c.last_valid_ground
	ground.update_carried(target,dt)
	if plan.get("ok",false):_show_plan_ghost(plan,str(c.kind),c.data,c.size,float(c.rot))
	else:_show_invalid_ghost(r,c.size,float(c.rot))
	var nm=_carried_name(c)
	if plan.get("ok",false):
		hover_info=("松开安装 " if plan.get("type","")=="car" else "松开放到地面 ")+nm
	else:
		hover_info="不可放置 · "+str(plan.get("reason",""))
	hover_info+=" · R 旋转 · 拖到左侧仓库收回"

func _carried_name(c:Dictionary) -> String:
	match str(c.kind):
		"furniture":
			var k=int(c.data.get("k",-1))
			if k>=0 and k<DB.furniture_count():return str(DB.furniture_def(k).name)
			return "家具"
		"extension":
			var d=DB.extension(str(c.data.get("def","")))
			return str(d.get("name","组件"))
		"cabin":
			var md=DB.extension(str(c.data.get("main","cabin_standard")))
			return str(md.get("name","主车厢"))
		"structure":
			var sd=DB.extension(str(c.data.get("def","struct_wall")))
			return str(sd.get("name","结构件"))
		"wheel":return "公路轮胎"
		"cab":return "标准车头 / 驾驶室"
		"chassis":return "标准车底盘"
		"fuel_tank":return "标准油箱"
	return "组件"

func _update_ground_drag_frame(dt):
	var obj:Dictionary=ground.drag.get("obj",{})
	if obj.is_empty():return
	var r=_mouse_ray()
	if r.is_empty():return
	if _is_ui_point(_mouse_pos):
		_clear_window_preview(true)
		_current_plan={}
		_hide_ghost()
		hover_info="松开鼠标收回仓库" if _in_warehouse_panel(_mouse_pos) else "面板区域 · 请拖到点阵地面/车辆/仓库"
		ground.update_object_drag(obj.body.global_position,dt)
		return
	var plan=_plan_drop_with_window_preview(str(obj.kind),obj.data,obj.size,float(obj.rot),r.o,r.d)
	if plan.get("type","")=="ground" and plan.get("ok",false):
		obj["last_valid_ground"]=plan.pos
		obj["has_ground"]=true
	_current_plan=plan
	hover_plan=plan
	var target:Vector3=obj.body.global_position
	if plan.get("ok",false):
		target=_plan_center(plan,str(obj.kind),obj.data,obj.size)+Vector3(0.,.15,0.)
	else:
		var gp=ground.ray_ground(r.o,r.d)
		if gp!=null:
			target=Vector3(gp.x,ground.ground_y+obj.size.y*.5+.15,gp.z)
		elif obj.get("has_ground",false):
			target=obj.last_valid_ground+Vector3(0.,.15,0.)
	ground.update_object_drag(target,dt)
	if plan.get("ok",false):_show_plan_ghost(plan,str(obj.kind),obj.data,obj.size,float(obj.rot))
	else:_show_invalid_ghost(r,obj.size,float(obj.rot))
	hover_info=("松开安装 · " if plan.get("type","")=="car" and plan.get("ok",false) else "松开放置 · " if plan.get("ok",false) else "不可放置 · "+str(plan.get("reason","")))
	hover_info+=" · R 旋转 · 松到左侧仓库收回"

func _finish_carried():
	if ground.carried.is_empty():return
	var c=ground.carried
	var from_wh=bool(c.get("from_warehouse",false))
	var had_preview=str(_win_preview.get("sig",""))!=""
	_restore_window_preview_memory()
	_win_preview={}
	var is_furn=str(c.kind)=="furniture"
	var furn_from_inst=is_furn and bool(c.get("from_installed",false))
	if _is_ui_point(_mouse_pos):
		if furn_from_inst:
			if _in_warehouse_panel(_mouse_pos):
				var fwres=ground.return_carried()
				if fwres.get("ok",false):
					world.toast("已收回家具仓库")
					_current_plan={}
					_hide_ghost()
				else:
					world.toast(str(fwres.get("reason","无法收回家具仓库")))
			else:
				_restore_furniture_carry(c)
				world.toast("已恢复原位")
			return
		if from_wh:
			_cancel_warehouse_carried()
			if is_furn:world.toast("已取消拖出")
		elif _in_warehouse_panel(_mouse_pos):
			var wres=ground.return_carried()
			if wres.get("ok",false):
				world.toast("已收回仓库")
				_current_plan={}
				_hide_ghost()
			else:
				world.toast(str(wres.get("reason","必须件不能收入仓库")))
		else:
			world.toast("请拖到点阵地面、车辆或仓库面板")
		if had_preview:build.rebuild()
		return
	var r=_mouse_ray()
	if r.is_empty():
		if furn_from_inst:
			_restore_furniture_carry(c)
		elif from_wh:_cancel_warehouse_carried()
		if had_preview:build.rebuild()
		return
	if is_furn:
		ground.update_dots(ground.compute_dot_half(c.size,float(c.rot)))
		var fplan=ground.plan_drop("furniture",c.data,c.size,float(c.rot),r.o,r.d,snap_grid)
		if fplan.get("ok",false):
			var fres=_complete_carried_drop(fplan)
			if fres.get("ok",false):
				world.toast(("已安装 " if fplan.get("type","")=="car" else "已放到地面 ")+_carried_name(c))
				selected_furn=int(c.data.get("k",-1))
				_current_plan={}
				_hide_ghost()
			else:
				if furn_from_inst:_restore_furniture_carry(c)
				else:_cancel_warehouse_carried()
				world.toast(str(fres.get("reason","无法放置")))
		else:
			if furn_from_inst:_restore_furniture_carry(c)
			else:_cancel_warehouse_carried()
			_current_plan={}
			_hide_ghost()
			world.toast(str(fplan.get("reason","无法放置")))
		return
	ground.update_dots(ground.compute_dot_half(c.size,float(c.rot)))
	var plan=ground.plan_drop(str(c.kind),c.data,c.size,float(c.rot),r.o,r.d,snap_grid)
	if plan.get("ok",false):
		var res=_complete_carried_drop(plan)
		if res.get("ok",false):
			world.toast("已安装" if plan.get("type","")=="car" else "已放到地面")
			selected_uid=str(res.get("uid",""))
			_current_plan={}
			_hide_ghost()
			if had_preview:build.rebuild()
		elif from_wh:
			_cancel_warehouse_carried()
			if had_preview:build.rebuild()
			world.toast(str(res.get("reason","无法安装")))
		else:
			if had_preview:build.rebuild()
			world.toast(str(res.get("reason","无法安装")))
		return
	if from_wh:
		_cancel_warehouse_carried()
		if had_preview:build.rebuild()
		world.toast(str(plan.get("reason","无法放置")))
		return
	if c.get("has_ground",false):
		ground.drop_carried_to_ground(c.last_valid_ground,float(c.rot))
		world.toast("已放到最近的有效地面点")
		_current_plan={}
		_hide_ghost()
		if had_preview:build.rebuild()
	else:
		if had_preview:build.rebuild()
		world.toast("此处无法放置 · "+str(plan.get("reason","请拖到点阵地面或车辆上")))

func _finish_ground_drag():
	if !ground.drag.has("obj") or ground.drag.get("obj",null)==null:return
	var obj:Dictionary=ground.drag.obj
	var had_preview=str(_win_preview.get("sig",""))!=""
	_restore_window_preview_memory()
	_win_preview={}
	if _in_warehouse_panel(_mouse_pos):
		var wres=ground.return_object(obj)
		if wres.get("ok",false):
			ground.remove_object(obj)
			world.toast("已收回仓库")
			_current_plan={}
			_hide_ghost()
			if had_preview:build.rebuild()
			return
		world.toast(str(wres.get("reason","必须件不能收入仓库")))
		ground.end_object_drag(obj.get("last_valid_ground",obj.body.global_position))
		_current_plan={}
		_hide_ghost()
		if had_preview:build.rebuild()
		return
	if _is_ui_point(_mouse_pos):
		ground.end_object_drag(obj.get("last_valid_ground",obj.body.global_position))
		_current_plan={}
		_hide_ghost()
		if had_preview:build.rebuild()
		return
	var r=_mouse_ray()
	if r.is_empty():
		if had_preview:build.rebuild()
		return
	ground.update_dots(ground.compute_dot_half(obj.size,float(obj.rot)))
	var plan=ground.plan_drop(str(obj.kind),obj.data,obj.size,float(obj.rot),r.o,r.d,snap_grid)
	if plan.get("ok",false):
		if plan.get("type","")=="car":
			var res=ground.commit_drop_car(plan,str(obj.kind),obj.data)
			if res.get("ok",false):
				ground.remove_object(obj)
				world.toast("已安装 "+_ground_name(obj))
				if str(obj.kind)=="furniture":selected_furn=int(res.get("k",-1))
				else:selected_uid=str(res.get("uid",""))
				_current_plan={}
				_hide_ghost()
				if had_preview:build.rebuild()
				return
			if had_preview:build.rebuild()
			world.toast(str(res.get("reason","无法安装")))
		elif plan.get("type","")=="ground":
			ground.end_object_drag(plan.pos)
			_current_plan={}
			_hide_ghost()
			if had_preview:build.rebuild()
			return
	var fallback:Vector3=obj.get("last_valid_ground",car.global_position+Vector3(0,ground.ground_y+obj.size.y*.5,0))
	ground.end_object_drag(fallback)
	_current_plan={}
	_hide_ghost()
	if had_preview:build.rebuild()

func _begin_window_drag(h:Dictionary):
	var e=build.get_extension(h.uid)
	if e.is_empty():return
	var info=build.face_info(e.host,e.face)
	if info.is_empty():return
	var d=build.ext_def(e)
	_drag={"mode":"win_resize","uid":h.uid,"hx":int(h.hx),"hy":int(h.hy),
		"init_rect":Rect2(e.u-e.w*.5,e.v-e.h*.5,e.w,e.h),
		"info":info,"min":d.get("min_size",d.size*.6),"max":d.get("max_size",Vector2(999.,999.)),
		"round":str(d.get("resize_mode",""))=="round_ellipse",
		"edge_margin":float(d.get("edge_margin",build.EXT_MARGIN))}

func _begin_structure_drag(h:Dictionary):
	var s=build.get_structure(h.uid)
	if s.is_empty():return
	var ray=_mouse_ray()
	var wp=car.to_global(h.pos)
	var cam=world.camera
	var plane_n=cam.global_basis.z
	var hit=_ray_plane(ray.o,ray.d,wp,plane_n)
	_drag={"mode":"resize","uid":h.uid,"axis":h.axis,"sign":h.sign,
		"init_pos":s.pos,"init_size":s.size,"grab":hit if hit!=null else wp,
		"ray_o":ray.o,"ray_d":ray.d,"plane_n":plane_n}

func _drag_structure(_e):
	if _drag.is_empty():return
	var mode=_drag.mode
	if mode=="ext":
		var ray=_mouse_ray()
		if ray.is_empty():return
		var lr=_to_local_ray(ray)
		var e=build.get_extension(_drag.uid)
		if e.is_empty():return
		var info=build.face_info(e.host,e.face)
		if info.is_empty():return
		var den=lr.d.dot(info.normal)
		if absf(den)<.00001:return
		var t=(info.origin-lr.o).dot(info.normal)/den
		if t<0.:return
		var hitp=lr.o+lr.d*t
		var uv=build.face_uv(info,hitp)
		if snap_grid:uv=build.snap_face_uv(_pseudo_face_info({"half_u":info.half_u,"half_v":info.half_v}),uv,grid_size)
		if _drag.has("last_uv") and _drag.last_uv.distance_to(uv)<.004:return
		_drag.last_uv=uv
		var res=build.move_extension(_drag.uid,uv)
		if res.get("ok",false):
			selected_uid=_drag.uid
		else:
			hover_info=str(res.get("reason","无法移动到此处"))
		return
	if mode=="resize":
		var ray=_mouse_ray()
		if ray.is_empty():return
		var axis=int(_drag.axis)
		var dir=Vector3.ZERO
		dir[axis]=1.
		var cam=world.camera
		# Intersect mouse ray with a plane perpendicular to the drag axis through the handle.
		var s=build.get_structure(_drag.uid)
		if s.is_empty():return
		var handle_local=_drag.init_pos.duplicate()
		handle_local[axis]+=float(_drag.sign)*_drag.init_size[axis]*.5
		var plane_point=car.to_global(handle_local)
		var hit=_ray_plane(ray.o,ray.d,plane_point,dir)
		if hit==null:return
		var grab_axis=car.global_basis*dir
		var grab_world=car.to_global(_drag.grab) if _drag.grab is Vector3 else plane_point
		var delta=(hit-grab_world).dot(grab_axis)
		if snap_grid:delta=snappedf(delta,grid_size)
		var ns:Vector3=_drag.init_size.duplicate()
		var np:Vector3=_drag.init_pos.duplicate()
		if _drag.sign>0:
			ns[axis]=_drag.init_size[axis]+delta
			np[axis]=_drag.init_pos[axis]+delta*.5
		else:
			ns[axis]=_drag.init_size[axis]-delta
			np[axis]=_drag.init_pos[axis]-delta*.5
		if snap_grid:
			ns[axis]=snappedf(ns[axis],grid_size)
		build.resize_structure(_drag.uid,np,ns)
	elif mode=="win_resize":
		var ray=_mouse_ray()
		if ray.is_empty():return
		var e=build.get_extension(str(_drag.uid))
		if e.is_empty():return
		var info:Dictionary=_drag.info
		var lr=_to_local_ray(ray)
		var den=lr.d.dot(info.normal)
		if absf(den)<.00001:return
		var t=(info.origin-lr.o).dot(info.normal)/den
		if t<0.:return
		var hitp=lr.o+lr.d*t
		var uv=build.face_uv(info,hitp)
		if snap_grid:uv=Vector2(snappedf(uv.x,grid_size),snappedf(uv.y,grid_size))
		var r0:Rect2=_drag.init_rect
		var min_s:Vector2=_drag.min
		var max_s:Vector2=_drag.max
		var bounds=build._bounds_rect(info,float(_drag.get("edge_margin",build.EXT_MARGIN)))
		var hx=int(_drag.hx);var hy=int(_drag.hy)
		var round_mode=bool(_drag.get("round",false))
		var rect=Rect2()
		var round_desc=""
		if round_mode and hx!=0 and hy!=0:
			# Round window corner: uniform diagonal (45-degree) scaling anchored
			# at the opposite corner; width and height scale together.
			var fixed=Vector2(r0.position.x if hx>0 else r0.end.x,
				r0.end.y if hy<0 else r0.position.y)
			var diag=Vector2(hx*r0.size.x,hy*r0.size.y)
			var denom=diag.length_squared()
			if denom<.0001:return
			var sc=((uv-fixed).dot(diag))/denom
			var s_min=maxf(min_s.x/maxf(r0.size.x,.001),min_s.y/maxf(r0.size.y,.001))
			var max_w=(bounds.end.x-fixed.x) if hx>0 else (fixed.x-bounds.position.x)
			var max_h=(bounds.end.y-fixed.y) if hy>0 else (fixed.y-bounds.position.y)
			var s_max=minf(max_w/maxf(r0.size.x,.001),max_h/maxf(r0.size.y,.001))
			if max_s.x<900.:s_max=minf(s_max,max_s.x/maxf(r0.size.x,.001))
			if max_s.y<900.:s_max=minf(s_max,max_s.y/maxf(r0.size.y,.001))
			sc=clampf(sc,s_min,maxf(s_min,s_max))
			var nw=r0.size.x*sc;var nh=r0.size.y*sc
			var center=fixed+Vector2(hx*nw*.5,hy*nh*.5)
			rect=Rect2(center.x-nw*.5,center.y-nh*.5,nw,nh)
			round_desc="45° 等比缩放"
		else:
			var left=r0.position.x;var right=r0.end.x;var bottom=r0.position.y;var top=r0.end.y
			if hx<0:
				left=minf(uv.x,right-min_s.x)
				left=maxf(left,right-max_s.x)
				left=maxf(left,bounds.position.x)
				if right-left<min_s.x:left=right-min_s.x
			elif hx>0:
				right=maxf(uv.x,left+min_s.x)
				right=minf(right,left+max_s.x)
				right=minf(right,bounds.end.x)
				if right-left<min_s.x:right=left+min_s.x
			if hy<0:
				bottom=minf(uv.y,top-min_s.y)
				bottom=maxf(bottom,top-max_s.y)
				bottom=maxf(bottom,bounds.position.y)
				if top-bottom<min_s.y:bottom=top-min_s.y
			elif hy>0:
				top=maxf(uv.y,bottom+min_s.y)
				top=minf(top,bottom+max_s.y)
				top=minf(top,bounds.end.y)
				if top-bottom<min_s.y:top=bottom+min_s.y
			rect=Rect2(left,bottom,right-left,top-bottom)
			if round_mode:round_desc="单轴拉伸椭圆"
		if _drag.has("last_rect") and _drag.last_rect.is_equal_approx(rect):return
		_drag.last_rect=rect
		var res=build.resize_opening(str(_drag.uid),rect)
		if res.get("ok",false):
			selected_uid=str(_drag.uid)
			if round_mode:
				hover_info="圆形车窗 %.2f × %.2f m（%s）"%[e.w,e.h,round_desc]
			else:
				hover_info="窗户尺寸 %.2f × %.2f m（最小 %.2f × %.2f m）"%[e.w,e.h,min_s.x,min_s.y]
		else:
			hover_info=str(res.get("reason","无法调整尺寸"))
		return
	elif mode=="move":
		var ray=_mouse_ray()
		if ray.is_empty():return
		var hit=_ray_plane(ray.o,ray.d,car.to_global(Vector3(0,_drag.plane_y,0)),Vector3.UP)
		if hit==null:return
		# Anchor grab point to initial center so movement is relative and stable.
		if !_drag.has("grab"):
			var start_hit=_ray_plane(ray.o,ray.d,car.to_global(Vector3(0,_drag.plane_y,0)),Vector3.UP)
			if start_hit==null:return
			_drag.grab=start_hit
		var delta_w=hit-_drag.grab
		var delta_l=car.global_basis.inverse()*delta_w
		var np=_drag.start_pos+delta_l
		np.y=_drag.start_pos.y
		if snap_grid:
			np.x=snappedf(np.x,grid_size);np.z=snappedf(np.z,grid_size)
		build.move_structure(_drag.uid,np)

func _ray_plane(o:Vector3,d:Vector3,pt:Vector3,n:Vector3) -> Variant:
	var den=d.dot(n)
	if absf(den)<.00001:return null
	var t=(pt-o).dot(n)/den
	if t<0.:return null
	return o+d*t

func _try_add_structure(at:Vector3):
	var def=DB.extension(selected_def)
	var size:Vector3=def.default_size
	var siz=build._clamp_structure(selected_def,Vector3.ZERO,size)
	var pos=at
	pos.y=build.inner_box().position.y+siz.size.y*.5
	if def.axis=="y":
		if def.get("piece","")=="roof":pos.y=build.inner_box().end.y-siz.size.y*.5
		else:pos.y=build.inner_box().position.y+siz.size.y*.5
	var res=build.add_structure(selected_def,pos,size)
	if !res.get("ok",false):
		# try a sensible interior default near the centre
		var ib=build.inner_box()
		var def2=DB.extension(selected_def)
		var sz:Vector3=def2.default_size
		var c=ib.get_center()
		if def2.get("axis","")=="z":
			sz.y=minf(sz.y,ib.size.y-.08);pos=Vector3(c.x,ib.position.y+sz.y*.5,c.z)
		elif def2.get("axis","")=="x":
			sz.y=minf(sz.y,ib.size.y-.08);pos=Vector3(ib.position.x+sz.x*.5+.02,ib.position.y+sz.y*.5,c.z)
		else:
			pos=Vector3(c.x,ib.position.y+sz.y*.5,c.z)
		res=build.add_structure(selected_def,pos,sz)
	if res.get("ok",false):
		selected_structure=res.uid
		world.toast("已添加结构件 · 拖拽控制点调整")
	else:
		world.toast(str(res.get("reason","无法创建结构件")))

func _right_click_action(pos:Vector2):
	if ground and !ground.carried.is_empty():
		var had_prev=str(_win_preview.get("sig",""))!=""
		_restore_window_preview_memory()
		_win_preview={}
		if bool(ground.carried.get("from_warehouse",false)):
			_cancel_warehouse_carried()
			world.toast("已取消拖出")
		else:
			var wres=ground.return_carried()
			world.toast("已收回仓库" if wres.get("ok",false) else str(wres.get("reason","必须件不能收入仓库")))
		_current_plan={}
		_hide_ghost()
		if had_prev:build.rebuild()
		return
	if ground and ground.drag.has("obj"):return
	if mode=="furniture":
		var rmc=_mouse_ray()
		if !rmc.is_empty():
			var lmc=_to_local_ray(rmc)
			var fk=_pick_furniture(lmc.o,lmc.d)
			if fk>=0:
				room.editor_store(fk)
				if selected_furn==fk:selected_furn=-1
				_current_plan={}
				_hide_ghost()
				world.toast("已收回家具仓库")
				return
		selected_furn=-1
		return
	var cam=world.camera
	var o=cam.project_ray_origin(pos)
	var d=cam.project_ray_normal(pos)
	if ground:
		var gobj=ground.pick_object(o,d)
		if !gobj.is_empty():
			var r0=ground.return_object(gobj)
			if r0.get("ok",false):
				world.toast("已收回仓库")
				if selected_ground_id==gobj.id:selected_ground_id=-1
			else:
				world.toast(str(r0.get("reason","必须件不能收入仓库")))
			return
	var lr=_to_local_ray(_to_local_screen_ray(pos))
	if lr.is_empty():return
	if selected_structure!="":
		var g=build.get_structure(selected_structure)
		if !g.is_empty():
			build.remove_structure(selected_structure)
			selected_structure=""
			world.toast("已移除结构件")
			return
	var ext=_pick_extension(lr.o,lr.d)
	if !ext.is_empty():
		var uid=ext.uid
		var res=build.remove_extension(uid)
		if selected_uid==uid:selected_uid=""
		world.toast(str(res.get("reason","已回收")))
		return
	var st=_pick_structure(lr.o,lr.d)
	if !st.is_empty():
		build.remove_structure(st.uid)
		world.toast("已移除结构件")
		return
	selected_def=""
	selected_structure=""
	selected_uid=""
	selected_base=""
	selected_ground_id=-1

func _to_local_screen_ray(pos:Vector2) -> Dictionary:
	var cam=world.camera
	if !cam:return {}
	var o=cam.project_ray_origin(pos)
	var d=cam.project_ray_normal(pos)
	return {"o":car.to_local(o),"d":car.global_basis.inverse()*d}

func _remove_hovered():
	if ground and !ground.carried.is_empty():
		var had_prev2=str(_win_preview.get("sig",""))!=""
		_restore_window_preview_memory()
		_win_preview={}
		if bool(ground.carried.get("from_warehouse",false)):
			_cancel_warehouse_carried()
			world.toast("已取消拖出")
		else:
			var wres=ground.return_carried()
			world.toast("已收回仓库" if wres.get("ok",false) else str(wres.get("reason","必须件不能收入仓库")))
		_current_plan={}
		_hide_ghost()
		if had_prev2:build.rebuild()
		return
	if ground and ground.drag.has("obj"):return
	if mode=="furniture":
		var rf=_mouse_ray()
		if !rf.is_empty():
			var lrf=_to_local_ray(rf)
			var fk=_pick_furniture(lrf.o,lrf.d)
			if fk>=0:
				room.editor_store(fk)
				if selected_furn==fk:selected_furn=-1
				_current_plan={}
				_hide_ghost()
				world.toast("已收回家具仓库")
				return
		selected_furn=-1
		return
	if selected_structure!="":
		build.remove_structure(selected_structure)
		selected_structure=""
		world.toast("已移除结构件")
		return
	var r=_mouse_ray()
	if r.is_empty():return
	if ground:
		var gobj=ground.pick_object(r.o,r.d)
		if !gobj.is_empty():
			var r0=ground.return_object(gobj)
			world.toast("已收回仓库" if r0.get("ok",false) else str(r0.get("reason","必须件不能收入仓库")))
			if selected_ground_id==gobj.id:selected_ground_id=-1
			return
	var lr=_to_local_ray(r)
	var ext=_pick_extension(lr.o,lr.d)
	if !ext.is_empty():
		var uid=ext.uid
		var res=build.remove_extension(uid)
		if selected_uid==uid:selected_uid=""
		world.toast(str(res.get("reason","已回收")))

# ---------------------------------------------------------------------------
# UI drawing
# ---------------------------------------------------------------------------
func _items_for_tab() -> Array:
	var out=[]
	if mode=="furniture":
		var ids=FURN_GROUPS.get(tab,FURN_GROUPS.stor)
		for k in ids:
			var fd=room.def_of(k)
			var cnt=1 if room.editor_available(k) else 0
			out.append(["fk_%d"%int(k),str(fd.name),cnt,false])
		return out
	if tab=="base":
		for d in DB.base_components():
			var cnt=-1
			var nm=str(d.name)
			if d.get("role","")=="wheel":
				cnt=car.wheel_stock.size()
			elif d.get("role","")=="cab":
				nm+="  ["+("车上" if car.cab_installed else "已拆下")+"]"
			elif d.get("role","")=="chassis":
				nm+="  ["+("车上" if car.chassis_installed else "已拆下")+"]"
			elif d.get("role","")=="fuel_tank":
				nm+="  ["+("车上" if car.fuel_tank_installed else "已拆下")+"]"
			out.append([d.id,nm,cnt,false])
	elif tab=="main":
		out.append(["__cur__","当前: "+(DB.extension(build.main_id).name if build.has_main() else "未安装主车厢"),1,true])
		for id in build.inventory:
			var d=DB.extension(id)
			if d.get("type","")=="main_cabin":
				out.append([id,d.name,build.stock(id),false])
	elif tab=="open":
		for id in DB.extension_ids():
			var d=DB.extension(id)
			if d.get("type","")=="opening":
				out.append([id,d.name,build.stock(id),false])
	elif tab=="attach":
		for id in DB.extension_ids():
			var d=DB.extension(id)
			if d.get("type","")=="attachment":
				out.append([id,d.name,build.stock(id),false])
	elif tab=="struct":
		for id in DB.extension_ids():
			var d=DB.extension(id)
			if d.get("type","")=="structure":
				out.append([id,d.name,9999,false])
	return out

func _click_ui(pos:Vector2):
	for hit in _ui_hits:
		var r:Rect2=hit.r
		if r.has_point(pos):
			match hit.type:
				"tab":
					tab=hit.value
					selected_def=""
					selected_structure=""
					selected_uid=""
					selected_base=""
					selected_ground_id=-1
					selected_furn=-1
				"mode_toggle":
					_set_editor_mode("furniture" if mode=="vehicle" else "vehicle")
					return
				"item":
					if hit.value=="__cur__":
						return
					if mode=="furniture":
						var hid=str(hit.value)
						if hid.begins_with("fk_"):
							_begin_warehouse_furniture_drag(int(hid.substr(3)))
						return
					if tab=="base":
						if hit.value=="wheel_road" and car.wheel_stock.size()>0 and ground and ground.carried.is_empty() and ground.drag.is_empty():
							var tire=car.take_wheel_stock()
							if tire!=null:
								var sz=Vector3(1.04,1.04,.33)
								var vis=ground.make_visual("wheel",{},sz)
								var start=_cursor_carry_start()
								ground.begin_carried("wheel",{"tire":tire},vis,start,0.,sz,24.)
								ground.carried["from_warehouse"]=true
								ground.carried["warehouse_def"]="wheel_road"
								ground.carried["warehouse_kind"]="wheel"
								ground.carried["ui_press"]=true
						selected_base=hit.value
						selected_def=""
						selected_structure=""
						selected_uid=""
						selected_ground_id=-1
						return
					_begin_warehouse_drag(str(hit.value))
					return
				"snap":
					snap_grid=!snap_grid
				"lock":
					var nm=str(hit.value)
					_panel_locked[nm]=!_panel_locked.get(nm,false)
					_save_ui_layout()
				"close":
					close()
			return

func _clip(text:String,n:int) -> String:
	return text if text.length()<=n else text.substr(0,n)+"…"

func _font(size:int):
	return FONT

func _words(pos:Vector2,text:String,color:Color,size:int=16,width:float=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	canvas.draw_string(FONT,pos,text,align,width,size,color)

func _panel(rect:Rect2,col:Color,r:=8):
	var over=rect.size.y<=42. and rect.has_point(_mouse_pos) and _panel_drag.is_empty()
	var fill=col.lerp(MINT,.14) if over else col
	canvas.draw_style_box(UI.style(fill,int(r),Color(MINT,.54 if over else .14)),rect)

func _draw_lock_button(nm:String, rect:Rect2):
	var r=Rect2(rect.position.x+rect.size.x-58.,rect.position.y+8.,48.,20.)
	var locked=bool(_panel_locked.get(nm,false))
	_panel(r,Color("2c5c64") if locked else Color("183340"),5.)
	_words(r.position+Vector2(0,15),"已固定" if locked else "固定",MINT if locked else SUB,11,48.,HORIZONTAL_ALIGNMENT_CENTER)
	_ui_hits.append({"type":"lock","value":nm,"r":r})

func _draw_panel_snap_hints(vp:Vector2):
	if _panel_drag.is_empty():return
	var nm=str(_panel_drag.name)
	var sz=_panel_size(nm)
	var p:Vector2=_panel_pos[nm]
	var t=_panel_snap_target(nm,p)
	var target_pos=p
	var active_x=float(t.x)!=INF
	var active_y=float(t.y)!=INF
	if active_x:target_pos.x=float(t.x)
	if active_y:target_pos.y=float(t.y)
	var pulse=.75+.25*sin(Time.get_ticks_msec()*.014)
	if active_x:
		var strength=clampf(1.-float(t.dx)/PANEL_SNAP,0.,1.)
		canvas.draw_line(Vector2(target_pos.x+sz.x*.5,0.),Vector2(target_pos.x+sz.x*.5,vp.y),Color(MINT.r,MINT.g,MINT.b,(.18+.22*strength)*pulse),1.6,true)
		if str(t.edge_x)=="left":canvas.draw_rect(Rect2(0.,0.,9.,vp.y),Color(MINT.r,MINT.g,MINT.b,(.20+.38*strength)*pulse))
		elif str(t.edge_x)=="right":canvas.draw_rect(Rect2(vp.x-9.,0.,9.,vp.y),Color(MINT.r,MINT.g,MINT.b,(.20+.38*strength)*pulse))
	if active_y:
		var strength2=clampf(1.-float(t.dy)/PANEL_SNAP,0.,1.)
		canvas.draw_line(Vector2(0.,target_pos.y+sz.y*.5),Vector2(vp.x,target_pos.y+sz.y*.5),Color(MINT.r,MINT.g,MINT.b,(.18+.22*strength2)*pulse),1.6,true)
		if str(t.edge_y)=="top":canvas.draw_rect(Rect2(0.,0.,vp.x,9.),Color(MINT.r,MINT.g,MINT.b,(.20+.38*strength2)*pulse))
		elif str(t.edge_y)=="bottom":canvas.draw_rect(Rect2(0.,vp.y-9.,vp.x,9.),Color(MINT.r,MINT.g,MINT.b,(.20+.38*strength2)*pulse))
	if active_x or active_y:
		var pr=Rect2(target_pos,sz)
		canvas.draw_rect(pr,Color(MINT.r,MINT.g,MINT.b,.07),true)
		canvas.draw_rect(pr.grow(2.),Color(MINT.r,MINT.g,MINT.b,.72*pulse),false,2.2)
		# corner brackets make the target feel like a dock slot
		var cl=18.
		for cx in [pr.position.x,pr.end.x]:
			for cy in [pr.position.y,pr.end.y]:
				var sx=1. if cx==pr.position.x else -1.
				var sy=1. if cy==pr.position.y else -1.
				canvas.draw_line(Vector2(cx,cy),Vector2(cx+sx*cl,cy),Color(MINT.r,MINT.g,MINT.b,.95*pulse),3.,true)
				canvas.draw_line(Vector2(cx,cy),Vector2(cx,cy+sy*cl),Color(MINT.r,MINT.g,MINT.b,.95*pulse),3.,true)

func _draw_panel_snap_fx(vp:Vector2):
	if _panel_drag.is_empty():return
	var nm=str(_panel_drag.name)
	var r:Rect2=_panel_rects()[nm]
	if _panel_locked.get(nm,false):return
	# glow around the currently dragged panel + dock label when magnet is active
	var t=_panel_snap_target(nm,_panel_pos[nm])
	var active=float(t.x)!=INF or float(t.y)!=INF
	if active:
		canvas.draw_rect(r.grow(2.),Color(MINT.r,MINT.g,MINT.b,.65),false,2.)
		var label="吸附贴边"
		_words(Vector2(r.position.x,r.position.y-8.),label,MINT,12,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _draw_panel_snap_pulse(vp:Vector2):
	if _panel_snap_fx.is_empty():return
	var k=clampf(float(_panel_snap_fx.time)/float(_panel_snap_fx.dur),0.,1.)
	var nm=str(_panel_snap_fx.name)
	var r:Rect2=_panel_rects()[nm]
	var glow=Rect2(r.position-Vector2.ONE*(5.+14.*(1.-k)),r.size+Vector2.ONE*(10.+28.*(1.-k)))
	canvas.draw_rect(glow,Color(MINT.r,MINT.g,MINT.b,.75*k),false,3.)
	canvas.draw_rect(r.grow(1.),Color(MINT.r,MINT.g,MINT.b,.28*k),true)
	# flash the snapped screen edge
	if str(_panel_snap_fx.get("edge_x",""))!="":
		var ex="left" if str(_panel_snap_fx.edge_x)=="left" else "right"
		var er=Rect2(0.,0.,14.,vp.y) if ex=="left" else Rect2(vp.x-14.,0.,14.,vp.y)
		canvas.draw_rect(er,Color(MINT.r,MINT.g,MINT.b,.45*k))
	if str(_panel_snap_fx.get("edge_y",""))!="":
		var ey="top" if str(_panel_snap_fx.edge_y)=="top" else "bottom"
		var er2=Rect2(0.,0.,vp.x,14.) if ey=="top" else Rect2(0.,vp.y-14.,vp.x,14.)
		canvas.draw_rect(er2,Color(MINT.r,MINT.g,MINT.b,.45*k))
	if k>.15:
		var pill=Rect2(r.position.x+r.size.x*.5-36.,r.position.y-22.,72.,20.)
		_panel(pill,Color("2c5c64f2"),7.)
		_words(pill.position+Vector2(0,15.),"已吸附",MINT,12,72.,HORIZONTAL_ALIGNMENT_CENTER)

func _draw_overlay():
	if !active or !build:return
	_ui_hits.clear()
	var vp=_viewport_size()
	var rects=_panel_rects()
	var lr:Rect2=rects.left
	var wr:Rect2=rects.weight
	var dr:Rect2=rects.detail
	# live magnet/dock hints behind the panels
	_draw_panel_snap_hints(vp)
	# warehouse / inventory panel (also the drag-to-return drop zone)
	_draw_lock_button("left",lr)
	if ground and (!ground.carried.is_empty() or ground.drag.has("obj")) and _in_warehouse_panel(_mouse_pos):
		canvas.draw_rect(lr.grow(3.),MINT,false,3.)
		_words(Vector2(lr.position.x+16,lr.position.y+lr.size.y-10),"松开鼠标收回仓库",MINT,14,PANEL_W-32.,HORIZONTAL_ALIGNMENT_CENTER)
	var is_furn=mode=="furniture"
	if is_furn:
		_words(Vector2(lr.position.x+16,lr.position.y+32),"家具布置    /    仓库",GOLD,17)
		_words(Vector2(lr.position.x+16,lr.position.y+54),"拖到安装面放置，或拖到地面暂存",SUB,12)
	else:
		_words(Vector2(lr.position.x+16,lr.position.y+32),"车辆组件    /    仓库",GOLD,17)
		_words(Vector2(lr.position.x+16,lr.position.y+54),"拖到车身安装，或拖到地面暂存",SUB,12)
	# tabs
	var atabs=_active_tabs()
	var gap=6.
	var tw=(PANEL_W-32.-gap*float(maxi(0,atabs.size()-1)))/float(maxi(1,atabs.size()))
	for i in atabs.size():
		var t=atabs[i]
		var r=Rect2(lr.position.x+16+i*(tw+gap),lr.position.y+68,tw,32.)
		var on=t[0]==tab
		_panel(r,Color("2c5c64") if on else Color("183340"),6.)
		_words(r.position+Vector2(0,21),t[1],CREAM if on else SUB,12 if t[0]=="life" else 15,tw,HORIZONTAL_ALIGNMENT_CENTER)
		_ui_hits.append({"type":"tab","value":t[0],"r":r})
	# items
	var items=_items_for_tab()
	var shown=0
	var row_base=lr.position.y+(ROW_Y-TABS_Y)
	for row in items:
		if shown>=ROW_COUNT:break
		var y=row_base+shown*(ROW_H+5.)
		var r=Rect2(lr.position.x+14,y,PANEL_W-28.,ROW_H)
		var wh_def=str(ground.carried.get("warehouse_def","")) if (ground and !ground.carried.is_empty()) else ""
		var sel=(str(row[0])==wh_def) or (tab=="base" and row[0]==selected_base)
		if is_furn and str(row[0]).begins_with("fk_"):
			sel=sel or int(str(row[0]).substr(3))==selected_furn
		if row[0]=="__cur__":
			_panel(r,Color("1d3a44"),7.)
			_words(r.position+Vector2(12,22),str(row[1]),GOLD,15)
			shown+=1
			continue
		var avail=int(row[2])
		_panel(r,Color("2b5560") if sel else Color("17313d"),7.)
		if sel:canvas.draw_rect(Rect2(r.position+Vector2(0,4),Vector2(4,r.size.y-8)),MINT)
		_words(r.position+Vector2(14,22),str(row[1]),CREAM if avail!=0 else Color("779199"),15)
		var cnt="固定" if avail<0 else (str(avail) if avail<99999 else "蓝图")
		_words(r.position+Vector2(r.size.x-10,22),cnt,GOLD if avail!=0 else RED,14,-1,HORIZONTAL_ALIGNMENT_RIGHT)
		_ui_hits.append({"type":"item","value":row[0],"r":r})
		shown+=1
	# snap toggle / close
	var snap_r=Rect2(lr.position.x+16,lr.position.y+556,78.,30.)
	_panel(snap_r,Color("2c5c64") if snap_grid else Color("183340"),6.)
	_words(snap_r.position+Vector2(0,21),"吸附: "+("开" if snap_grid else "关"),CREAM if snap_grid else SUB,13,78,HORIZONTAL_ALIGNMENT_CENTER)
	_ui_hits.append({"type":"snap","r":snap_r,"value":"toggle"})
	var mode_r=Rect2(lr.position.x+102,lr.position.y+556,108.,30.)
	_panel(mode_r,Color("2c5c64") if is_furn else Color("183340"),6.)
	_words(mode_r.position+Vector2(0,21),"切到车辆部件" if is_furn else "切到家具",CREAM if is_furn else SUB,13,108,HORIZONTAL_ALIGNMENT_CENTER)
	_ui_hits.append({"type":"mode_toggle","r":mode_r,"value":"furniture" if !is_furn else "vehicle"})
	var close_r=Rect2(lr.position.x+PANEL_W-100,lr.position.y+556,84.,30.)
	_panel(close_r,Color("3d2f35"),6.)
	_words(close_r.position+Vector2(0,21),"G/Esc 退出",CREAM,13,84,HORIZONTAL_ALIGNMENT_CENTER)
	_ui_hits.append({"type":"close","r":close_r,"value":"close"})
	# weight / capacity panel
	var report=build.weight_report()
	_draw_lock_button("weight",wr)
	_words(Vector2(wr.position.x+16,wr.position.y+28),"载重与余量",GOLD,17,wr.size.x-86)
	_words(Vector2(wr.position.x+16,wr.position.y+50),"车身 %d kg  +  货物 %d kg  /  额定 %d kg"%[roundi(report.build),roundi(report.cargo),roundi(report.rated)],CREAM,14)
	var bar_pos=Vector2(wr.position.x+16,wr.position.y+62)
	var bar_w=wr.size.x-32.
	var bar_h=15.
	canvas.draw_rect(Rect2(bar_pos,Vector2(bar_w,bar_h)),Color("0a1a22"))
	var used_frac=clampf(report.build/report.rated,0.,1.)
	var cargo_frac=clampf(report.cargo/report.rated,0.,maxf(0.,1.-used_frac))
	canvas.draw_rect(Rect2(bar_pos,Vector2(bar_w*used_frac,bar_h)),MINT)
	canvas.draw_rect(Rect2(bar_pos+Vector2(bar_w*used_frac,0),Vector2(bar_w*cargo_frac,bar_h)),GOLD)
	for i in range(1,10):
		canvas.draw_rect(Rect2(bar_pos+Vector2(roundf(bar_w*.1*i),0),Vector2(1.5,bar_h)),Color("0e1d28"))
	_words(Vector2(wr.position.x+16,wr.position.y+98),"已用 %d%%  ·  留给货物 %d kg"%[roundi(report.used_ratio*100.),roundi(report.cargo_room)],GOLD if report.used_ratio<=1. else RED,14)
	_words(Vector2(wr.position.x+16,wr.position.y+118),"基础组件(底盘+四轮+车头+油箱) %d kg"%roundi(report.get("base_mass",0.)),SUB,12)
	_words(Vector2(wr.position.x+16,wr.position.y+135),"上装、家具和货物计入额定载重",SUB,11)
	# selection / inventory details panel
	_draw_lock_button("detail",dr)
	var dx=dr.position.x+16.
	var dy=dr.position.y
	var title_txt="组件信息"
	var desc_txt="点击车体上的任意已安装组件即可选中"
	var info1=""
	var info2=""
	var hint_txt="选中组件后可拖拽调整位置；右键拖拽旋转视角"
	if is_furn:
		title_txt="家具布置"
		desc_txt="从左侧家具仓库按住家具拖到车内表面，松手安装"
		info1="家具放在对应挂载面：地面 / 墙面 / 天花板 / 车外"
		info2="拖动时轻轻浮空，并随速度产生惯性倾斜"
		hint_txt="R 旋转 15° · 拖回左侧家具仓库收回 · 右键移除"
		if ground and !ground.carried.is_empty():
			var c=ground.carried
			var fk=int(c.data.get("k",-1))
			var fdef=room.def_of(fk) if fk>=0 and fk<DB.furniture_count() else {}
			title_txt=str(fdef.get("name","家具"))+"  /  拖动中"
			desc_txt=_clip(str(fdef.get("desc","")),22)
			info1="尺寸 %.2f × %.2f × %.2f m · %.0f kg"%[c.size.x,c.size.y,c.size.z,float(c.mass)]
			info2="挂载: "+DB.mount_text(fk)
			hint_txt="松开左键确认 · 仓库拖出的家具松在面板上取消 · R 旋转 15°"
		elif selected_furn>=0 and selected_furn<DB.furniture_count():
			var fk2=selected_furn
			var fdef2=room.def_of(fk2)
			var pstate=room.pieces[fk2]
			title_txt=str(fdef2.get("name","家具"))
			desc_txt=_clip(str(fdef2.get("desc","")),22)
			info1=" · ".join(fdef2.get("roles",[]))+"    /    "+DB.mount_text(fk2)
			info2="%d kg · 耐久 %d / %d · %s" % [int(fdef2.get("kg",0)),int(pstate.hp),int(fdef2.get("hp",80)),DB.QUALITY[clampi(int(pstate.grade),0,3)]]
			hint_txt="按住拖动调整位置或拆下 · 右键收回家具仓库"
	elif ground and !ground.carried.is_empty():
		var c=ground.carried
		title_txt=_carried_name(c)+"  /  拖动中"
		desc_txt="松开放到点阵地面或车辆上 · R 旋转 15°"
		info1="尺寸 %.2f × %.2f × %.2f m · %.0f kg"%[c.size.x,c.size.y,c.size.z,float(c.mass)]
		info2="拖动时轻轻浮空，并随速度产生惯性倾斜"
		hint_txt="松开左键确认 · 仓库拖出的组件松开在面板上取消"
	elif ground and ground.drag.has("obj") and ground.drag.get("obj",null)!=null:
		var dobj=ground.drag.obj
		title_txt=_ground_name(dobj)+"  /  拖动中"
		desc_txt="松开放到点阵地面或安装回车辆"
		info1="尺寸 %.2f × %.2f × %.2f m · %.0f kg"%[dobj.size.x,dobj.size.y,dobj.size.z,float(dobj.mass)]
		info2="拖动时轻轻浮空，并随速度产生惯性倾斜"
		hint_txt="松开左键确认 · 仓库拖出的组件松开在面板上取消"
	elif selected_ground_id>=0 and ground:
		var sobj={}
		for o in ground.objects:
			if o.id==selected_ground_id:sobj=o;break
		if !sobj.is_empty():
			title_txt=_ground_name(sobj)+"  /  地面组件"
			desc_txt="独立刚体组件，保留耐久并参与真实落地物理"
			info1="尺寸 %.2f × %.2f × %.2f m · %.0f kg"%[sobj.size.x,sobj.size.y,sobj.size.z,float(sobj.mass)]
			info2="可在点阵范围内继续拖动，或拖到车上安装"
			hint_txt="按住拖动 · 拖回左侧仓库收回 · 右键收回"
	elif selected_def!="":
		var d=DB.extension(selected_def)
		title_txt=str(d.get("name",""))
		desc_txt=_clip(str(d.get("desc","")),22)
		var kind_name={"main_cabin":"主车厢模板","opening":"门窗 / 开洞","structure":"结构件蓝图","attachment":"外挂组件"}.get(d.get("type",""),"车辆组件")
		info1=kind_name+"    /    %d kg"%int(d.get("kg",0))
		if d.get("type","")=="structure":info2="尺寸 " + str(d.default_size)
		hint_txt="左键放到点阵地面或安装到车辆 · 右键拖拽旋转视角"
	elif selected_uid!="":
		var e=build.get_extension(selected_uid)
		if !e.is_empty():
			var d=build.ext_def(e)
			title_txt=str(d.get("name",""))
			desc_txt=_clip(str(d.get("desc","")),22)
			var state="展开" if (d.get("type","")=="attachment" and !e.get("folded",true)) else ("已收起" if d.get("type","")=="attachment" else ("开启" if e.get("open",false) else "关闭" if e.get("opens",false) else "固定"))
			var host_name="主车厢" if e.host=="cabin" else build.structure_def(build.get_structure(e.host).get("def","")).get("name","结构件") if !build.get_structure(e.host).is_empty() else e.host
			info1="安装于 %s · 耐久 %d%% · %s"%[host_name,int(e.hp),state]
			info2="尺寸 %.2f × %.2f m"%[e.w,e.h]
			if d.get("resizable",false):
				var mn:Vector2=d.get("min_size",d.size*.6)
				info2="尺寸 %.2f × %.2f m · 最小 %.2f × %.2f m"%[e.w,e.h,mn.x,mn.y]
				if str(d.get("resize_mode",""))=="round_ellipse":
					hint_txt="拖上下/左右边框拉伸椭圆 · 拖四角 45° 等比缩放 · 按住主体可拆下"
				else:
					hint_txt="拖动边框控制点调整长宽 · 按住主体拖动可拆下 · 右键拆除"
			else:
				hint_txt="按住拖动可移动或拆下放到地面 · 右键拆除回仓库 · E 开关"
	elif selected_structure!="":
		var st=build.get_structure(selected_structure)
		var d=build.structure_def(st.get("def","struct_wall"))
		title_txt=str(d.get("name","结构件"))
		desc_txt=_clip(str(d.get("desc","")),22)
		info1="尺寸 %.2f × %.2f × %.2f m"%[st.size.x,st.size.y,st.size.z]
		info2="位置 (%.2f, %.2f, %.2f)"%[st.pos.x,st.pos.y,st.pos.z]
		hint_txt="拖拽黄色控制点改尺寸 · 按住拖动可拆下放到地面 · 右键移除"
	elif selected_base=="__cabin__":
		var md=build.main_def()
		title_txt=str(md.get("name","主车厢"))+"  /  当前主车厢"
		desc_txt=_clip(str(md.get("desc","")),22)
		info1="质量 %d kg · 耐久 %d%% · 保温 %.2f"%[int(md.get("kg",0)),build.main_hp,float(md.get("insulation",0.))]
		info2="尺寸 %.2f × %.2f × %.2f m"%[md.box.size.x,md.box.size.y,md.box.size.z]
		hint_txt="前端自动与驾驶室贯通 · 在「主车厢」页选模板后点击车体替换"
	elif selected_base!="":
		var d=DB.BASE_COMPONENTS.get(selected_base,{})
		title_txt=str(d.get("name","基础组件"))+"  /  车辆组件"
		desc_txt=_clip(str(d.get("desc","")),22)
		info1="质量 %d kg"%int(d.get("kg",0))
		if d.get("role","")=="wheel":info2="数量 %d · 半径 %.2f m · 宽 %.2f m"%[int(d.get("count",4)),d.get("radius",.52),d.get("width",.33)]
		elif d.get("role","")=="chassis":info2="尺寸 %.2f × %.2f × %.2f m"%[d.size.x,d.size.y,d.size.z]
		elif d.get("role","")=="cab":info2="驾驶座 (%.2f, %.2f, %.2f)"%[d.seat.x,d.seat.y,d.seat.z]
		elif d.get("role","")=="fuel_tank":info2="最大存油量 %d L · 挂点 (%.2f, %.2f)"%[roundi(d.capacity),car.fuel_tank_pos.x,car.fuel_tank_pos.z]
		hint_txt="按住油箱盖拖动可沿底盘移动或拆到地面/装回（车头/底盘/油箱为必须件）"
	_words(Vector2(dx,dy+27),_clip(title_txt,16),MINT,16,dr.size.x-86)
	_words(Vector2(dx,dy+52),desc_txt,CREAM,13,310)
	_words(Vector2(dx,dy+78),info1,GOLD,14,310)
	_words(Vector2(dx,dy+101),info2,SUB,13,310)
	_words(Vector2(dx,dy+128),hint_txt,SUB,12,310)
	_draw_panel_snap_fx(vp)
	_draw_panel_snap_pulse(vp)
	# editor notice (game HUD is hidden while editing)
	if world and world.notice_timer>0. and world.ui and world.ui.message and world.ui.message.text!="":
		var msg=world.ui.message.text
		var nr=Rect2(vp.x*.5-270.,vp.y-92.,540.,34.)
		_panel(nr,Color("102735f2"),9.)
		_words(Vector2(nr.position.x,nr.position.y+22),msg,MINT,16,nr.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	# bottom hints / hover message
	var hint=hover_info
	if hint=="":
		if is_furn:
			if ground and (!ground.carried.is_empty() or ground.drag.has("obj")):
				hint="按住左键拖到车内表面或点阵地面松开 · R 旋转 15° · 拖到左侧家具仓库收回"
			elif selected_furn>=0:
				hint="拖动家具可调整位置 · 松到车内表面安装或松到左侧家具仓库收回 · 右键直接收回"
			else:
				hint="按住左侧家具拖出到车内表面 · 右键拖拽旋转视角 · 点下方按钮可切换车辆部件编辑"
		elif ground and (!ground.carried.is_empty() or ground.drag.has("obj")):
			hint="按住左键拖到点阵地面或车辆上松开 · R 旋转 15° · 拖到左侧仓库面板收回"
		elif selected_structure!="":
			hint="拖拽黄色控制点调整结构尺寸 · 按住拖动可拆下放到地面 · 右键移除 · X 删除"
		elif selected_def=="":
			hint="按住左侧仓库组件拖出到点阵地面或车辆 · 组件可按住拖动 · 拖面板空白处移动 / 点「固定」锁定 · 右键转视角"
	_words(Vector2(vp.x*.5-520.,vp.y-24),hint,CREAM if hover_info!="" else SUB,14,1040.,HORIZONTAL_ALIGNMENT_CENTER)
	# Transition: dot field + pure-colour world bloom outward from under the vehicle
	if _transition>0. and ground:
		var u=1.-_transition
		var ease=1.-pow(1.-u,2.4)
		var gcenter=Vector3(ground.center.x,ground.ground_y+.02,ground.center.z)
		var maxr=Vector2(ground.dots_half.x,ground.dots_half.y).length()+1.5
		var cur_r=lerpf(.35,maxr,ease)
		var cam=world.camera
		var ring_radii=[cur_r,cur_r*.72,cur_r*.46]
		for ri in ring_radii.size():
			var rr:float=ring_radii[ri]
			var pts=PackedVector2Array()
			for i in 65:
				var a=TAU*float(i)/64.
				var wp=gcenter+Vector3(cos(a),0.,sin(a))*rr
				pts.append(cam.unproject_position(wp))
			var alpha=(.55 if ri==0 else .28)*clampf(_transition*1.2,0.,1.)
			canvas.draw_polyline(pts,Color(MINT.r,MINT.g,MINT.b,alpha),2.6 if ri==0 else 1.6,true)
		var sp=cam.unproject_position(gcenter)
		canvas.draw_circle(sp,lerpf(26.,4.,ease),Color(MINT.r,MINT.g,MINT.b,.16*_transition))
