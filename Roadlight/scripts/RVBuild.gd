extends Node3D
## Unified vehicle extension system.
## Owns the main cabin template, parametric structural parts, openings and
## attached modules. Furniture is owned by FurnitureSystem and mounts on the
## real surfaces exported here. Replaces the old ModuleRig + CoachSkin.
const DB=preload("res://scripts/Installables.gd")
const Art=preload("res://scripts/BuildArt.gd")
const Grid=preload("res://scripts/VehicleGrid.gd")
const Thermal=preload("res://scripts/Thermal.gd")
const G=preload("res://scripts/Geo.gd")

const WALL=.06
const FLOOR_T=.056
const ROOF_T=.06
const DOOR_MARGIN=.055
const EXT_MARGIN=.085
const WINDOW_GAP=.22
const SNAP_GRID=.25
const WELD=8
# Rear area of the fixed cab that remains walkable from the main cabin.
const CAB_MIN_Z=-1.648
const FRONT_COLLAR=.34
# Generous build volume around the fixed chassis/cab. Structural parts are
# clamped to this region so free dragging never clips through the cab.
const ENVELOPE=AABB(Vector3(-2.30,.50,-1.13),Vector3(4.60,7.0,10.63))

var car
var world
var main_id="cabin_standard"
var main_hp=100
var structures=[]
var extensions=[]
var inventory={}
var inventory_items={}
var next_structure=1
var next_extension=1
var grids={}
var zones={}
var thermal=Thermal.new()
var mass=0.
var dry_mass=0.
var moment=Vector3.ZERO
var overhang=Vector2.ZERO
var loaded_mass=0.
var cooldown=0.
var art
var selected_uid=""
var _building=false
var syncing=false

func _ready():
	car=get_parent()
	world=car.get_parent()
	car.rig=self
	inventory=DB.start_inventory()
	thermal.degrees=22.
	reset()

func reset():
	main_id="cabin_standard"
	main_hp=100
	structures.clear()
	extensions.clear()
	inventory=DB.start_inventory()
	inventory_items.clear()
	for id in inventory:
		var arr=[]
		for i in range(int(inventory[id])):arr.append(int(DB.extension(id).get("hp",100)))
		inventory_items[id]=arr
	next_structure=1
	next_extension=1
	selected_uid=""
	thermal.degrees=22.
	zones.clear()
	_setup_defaults()
	rebuild()
	reweigh()

func _setup_defaults():
	# A side door, a rear door and a window on each side, all through the same
	# placement path players use in the build editor.
	var b=main_box()
	var mid=(b.position.z+b.end.z)*.5
	_install_default("door_side","cabin","x+",Vector2(b.end.z-mid-(.92*.5+.46),0))
	_install_default("door_side","cabin","z+",Vector2(0,0))
	_install_default("window_travel","cabin","x+",Vector2(-.05, .24))
	_install_default("window_travel","cabin","x-",Vector2(-.05, .24))
	if DB.start_inventory().has("door_side"):
		# keep remaining stock explicit after placing the factory defaults
		pass

func _install_default(def_id:String,host:String,face:String,uv:Vector2):
	var plan=plan_extension(def_id,host,face,uv)
	if !plan.get("ok",false):
		# fall back to nearest valid point along the face
		var info=face_info(host,face)
		if info.is_empty():return
		var best=_nearest_valid_plan(def_id,host,face,uv)
		if not best.get("ok",false):return
		plan=best
	_commit_plan(plan,false)

# ---------------------------------------------------------------------------
# Host boxes, face coordinates and shared math
# ---------------------------------------------------------------------------
func has_main() -> bool:
	return main_id!=""

func main_def() -> Dictionary:
	return DB.extension(main_id) if main_id!="" else {}

func main_box() -> AABB:
	if !has_main():return AABB()
	var d=main_def()
	return d.get("box",AABB())

func inner_box() -> AABB:
	if !has_main():return AABB()
	var b=main_box()
	return AABB(b.position+Vector3(WALL,FLOOR_T,WALL),b.size-Vector3(WALL*2,FLOOR_T+ROOF_T,WALL*2))

func style() -> Dictionary:
	return main_def().get("style",DB.PALETTE_DEFAULT)

func host_box(host:String) -> AABB:
	if host=="cabin":return main_box()
	for s in structures:
		if s.uid==host:return AABB(s.pos-s.size*.5,s.size)
	return AABB()

func host_exists(host:String) -> bool:
	if host=="cabin":return has_main()
	for s in structures:
		if s.uid==host:return true
	return false

static func face_normal(face:String) -> Vector3:
	match face:
		"x+":return Vector3.RIGHT
		"x-":return Vector3.LEFT
		"y+":return Vector3.UP
		"y-":return Vector3.DOWN
		"z+":return Vector3.BACK
		"z-":return Vector3.FORWARD
	return Vector3.ZERO

const FACES=["x+","x-","y+","y-","z+","z-"]

# Right-handed face frame: X = tangent horizontal, Y = tangent vertical (or
# longitudinal for horizontal faces), Z = outward normal.
func face_info(host:String,face:String) -> Dictionary:
	var box=host_box(host)
	if box.size==Vector3.ZERO:return {}
	var c=box.get_center()
	var h=box.size*.5
	var n=face_normal(face)
	if n==Vector3.ZERO:return {}
	var origin=Vector3.ZERO
	var u=Vector3.ZERO
	var v=Vector3.ZERO
	var hu=0.
	var hv=0.
	match face:
		"x+","x-":
			origin=c+Vector3(n.x*h.x,0,0)
			v=Vector3.UP
			u=v.cross(n)
			hu=h.z
			hv=h.y
		"z+","z-":
			origin=c+Vector3(0,0,n.z*h.z)
			v=Vector3.UP
			u=v.cross(n)
			hu=h.x
			hv=h.y
		"y+","y-":
			origin=c+Vector3(0,n.y*h.y,0)
			v=Vector3(0,0,-1)
			u=v.cross(n)
			hu=h.x
			hv=h.z
	return {
		"host":host,"face":face,"normal":n,"origin":origin,
		"u_axis":u,"v_axis":v,"half_u":hu,"half_v":hv,
		"basis":Basis(u,v,n),"center":c,"box":box
	}

func floor_level(host:String) -> float:
	if host=="cabin":
		return main_box().position.y+FLOOR_T if has_main() else .72
	for s in structures:
		if s.uid==host:return s.pos.y-s.size.y*.5
	return main_box().position.y+FLOOR_T

func face_point(info:Dictionary,u:float,v:float) -> Vector3:
	return info.origin+info.u_axis*u+info.v_axis*v

func face_uv(info:Dictionary,p:Vector3) -> Vector2:
	var d=p-info.origin
	return Vector2(d.dot(info.u_axis),d.dot(info.v_axis))

func extension_uid(e:Dictionary) -> String:
	return e.get("uid","")

func get_extension(uid:String) -> Dictionary:
	for e in extensions:
		if e.uid==uid:return e
	return {}

func get_structure(uid:String) -> Dictionary:
	for s in structures:
		if s.uid==uid:return s
	return {}

func ext_def(e:Dictionary) -> Dictionary:
	return DB.extension(e.def)

func is_opening(e:Dictionary) -> bool:
	return ext_def(e).get("type","")=="opening"

func is_attachment(e:Dictionary) -> bool:
	return ext_def(e).get("type","")=="attachment"

func is_foldable(e:Dictionary) -> bool:
	return ext_def(e).get("fold",false)

# All rectangles that cut the host face: openings and attachment portals.
func host_openings(host:String,face:String,exclude_uid:String="",skip_uids:Array=[]) -> Array:
	var out=[]
	for e in extensions:
		if e.host!=host or e.face!=face or e.uid==exclude_uid:continue
		if e.uid in skip_uids:continue
		var d=ext_def(e)
		if d.get("type","")=="opening":
			out.append({"uid":e.uid,"rect":Rect2(e.u-e.w*.5,e.v-e.h*.5,e.w,e.h),"kind":d.get("opening","")})
		elif d.get("type","")=="attachment" and e.has("portal") and e.portal.size.x>.001:
			out.append({"uid":e.uid,"rect":e.portal,"kind":"portal"})
	return out

# Rectangles occupied in the face plane by attachments (prevent stacking in the
# same place while still allowing multiple modules side by side or stacked).
func host_occupancy(host:String,face:String,exclude_uid:String="",skip_uids:Array=[]) -> Array:
	var out=[]
	for e in extensions:
		if e.host!=host or e.face!=face or e.uid==exclude_uid:continue
		if e.uid in skip_uids:continue
		var d=ext_def(e)
		if d.get("type","")=="opening":
			out.append(Rect2(e.u-e.w*.5,e.v-e.h*.5,e.w,e.h).grow(.04))
		elif d.get("type","")=="attachment":
			out.append(Rect2(e.u-e.w*.5,e.v-e.h*.5,e.w,e.h).grow(.03))
			if e.has("portal") and e.portal.size.x>.001:out.append(e.portal.grow(.04))
	return out

static func rects_overlap(a:Rect2,b:Rect2,margin=.0) -> bool:
	return a.grow(margin).intersects(b)

# ---------------------------------------------------------------------------
# Serialization of world transforms for attachments
# ---------------------------------------------------------------------------
func ext_effective_depth(e:Dictionary) -> float:
	var d=ext_def(e)
	if d.get("type","")!="attachment":return 0.
	if d.get("fold",false) and e.get("folded",true):
		if d.id=="canopy_retract":return .12
		if d.id=="platform_fold":return .06
	return d.size.z

func ext_basis(e:Dictionary) -> Basis:
	var info=face_info(e.host,e.face)
	if info.is_empty():return Basis.IDENTITY
	return info.basis

func ext_center(e:Dictionary) -> Vector3:
	var info=face_info(e.host,e.face)
	if info.is_empty():return Vector3.ZERO
	var point=face_point(info,e.u,e.v)
	return point+info.normal*ext_effective_depth(e)*.5

func ext_box(e:Dictionary) -> AABB:
	var d=ext_def(e)
	if d.get("type","")!="attachment":return AABB()
	var half=d.size*.5
	var depth=ext_effective_depth(e)
	half.z=depth*.5
	return obb_aabb(ext_center(e),ext_basis(e),half)

static func obb_aabb(center:Vector3,basis:Basis,half:Vector3) -> AABB:
	var lo=Vector3(INF,INF,INF)
	var hi=Vector3(-INF,-INF,-INF)
	for i in 8:
		var s=Vector3(half.x if i&1 else -half.x,half.y if i&2 else -half.y,half.z if i&4 else -half.z)
		var p=center+basis*s
		lo=lo.min(p)
		hi=hi.max(p)
	return AABB(lo,hi-lo)

func ext_room(e:Dictionary) -> AABB:
	# Interior space created by an active bay or expanded canopy.
	var d=ext_def(e)
	if d.get("type","")!="attachment":return AABB()
	if !d.has("grid") or !(d.id=="bay_side" or d.id=="canopy_retract"):return AABB()
	if d.id=="canopy_retract" and e.get("folded",true):return AABB()
	var depth=ext_effective_depth(e)
	var t=WALL
	var half=Vector3(d.size.x*.5-t,d.size.y*.5-t,maxf(.001,(depth-t)*.5))
	var c=ext_center(e)-ext_basis(e)*Vector3(0,0,t*.5)
	return obb_aabb(c,ext_basis(e),half)

func ext_room_info(e:Dictionary) -> Dictionary:
	var d=ext_def(e)
	if d.get("type","")!="attachment":return {}
	var box=ext_room(e)
	if box.size==Vector3.ZERO:return {}
	var c=ext_center(e)
	return {"key":e.uid,"box":box,"center":c,"basis":ext_basis(e),"uid":e.uid,
		"floor":box.position.y,"ceiling":box.end.y,"moving":false,"ext":e}

func is_room_open(uid:String) -> bool:
	var e=get_extension(uid)
	if e.is_empty():return false
	var d=ext_def(e)
	if d.id=="bay_side":return true
	if d.id=="canopy_retract":return !e.get("folded",true)
	return false

# ---------------------------------------------------------------------------
# Inventory helpers
# ---------------------------------------------------------------------------
func stock(def_id:String) -> int:
	if DB.is_unlimited(def_id):return 999999
	return inventory_items.get(def_id,[]).size()

func _sync_inv_count(def_id:String):
	inventory[def_id]=inventory_items.get(def_id,[]).size()

# Individual installed parts carry their own durability into and out of the
# extension inventory. Returns the taken part's hp, or -1 when out of stock.
func take_from_stock(def_id:String) -> int:
	if DB.is_unlimited(def_id):return int(DB.extension(def_id).get("hp",100))
	var arr:Array=inventory_items.get(def_id,[])
	if arr.is_empty():return -1
	var hp=int(arr.pop_back())
	inventory_items[def_id]=arr
	_sync_inv_count(def_id)
	return hp

func consume_def(def_id:String) -> bool:
	if DB.is_unlimited(def_id):return true
	return take_from_stock(def_id)>=0

func return_def(def_id:String,hp:int=-1):
	if DB.is_unlimited(def_id):return
	if hp<0:hp=int(DB.extension(def_id).get("hp",100))
	var arr:Array=inventory_items.get(def_id,[])
	arr.append(clampi(hp,0,int(DB.extension(def_id).get("hp",100))))
	inventory_items[def_id]=arr
	_sync_inv_count(def_id)

# ---------------------------------------------------------------------------
# Placement planning and validation
# ---------------------------------------------------------------------------
func _bounds_rect(info:Dictionary,margin:float) -> Rect2:
	return Rect2(-info.half_u+margin,-info.half_v+margin,
		2*(info.half_u-margin),2*(info.half_v-margin))

func _overlaps_any(rect:Rect2,blockers:Array,margin=.0) -> bool:
	for b in blockers:
		if rects_overlap(rect,b,margin):return true
	return false

func _blocked_rects(host:String,face:String,exclude_uid:String="") -> Array:
	var out=[]
	for row in host_openings(host,face,exclude_uid):out.append(row.rect)
	for row in host_occupancy(host,face,exclude_uid):out.append(row)
	return out

# Clip an adaptive rectangle to the free span around a cursor.
func _fit_adaptive(info:Dictionary,cursor:Vector2,target:Vector2,min_s:Vector2,max_s:Vector2,blockers:Array,margin:float,fixed_bottom:bool,floor_v:float) -> Dictionary:
	var bounds=_bounds_rect(info,margin)
	if bounds.size.x<min_s.x or bounds.size.y<min_s.y:
		return {"ok":false,"reason":"可用安装面太小"}
	var gap=.06
	# Candidate vertical extent
	var h=clampf(target.y,min_s.y,max_s.y)
	var v0=bounds.position.y
	var v1=bounds.end.y
	if fixed_bottom:
		v0=maxf(v0,floor_v)
		h=minf(h,v1-v0)
		if h<min_s.y:return {"ok":false,"reason":"门洞高度不足"}
		cursor.y=v0+h*.5
	else:
		h=minf(h,bounds.size.y)
	# Find free horizontal interval at the current vertical span.
	var v_lo=cursor.y-h*.5
	var v_hi=cursor.y+h*.5
	var left=bounds.position.x
	var right=bounds.end.x
	for b in blockers:
		if b.end.y<=v_lo-gap or b.position.y>=v_hi+gap:continue
		if cursor.x>b.position.x-gap and cursor.x<b.end.x+gap:
			# cursor inside an obstacle band: snap above/below if possible
			if b.position.y-gap>=v_lo and b.position.y-gap-v0>=min_s.y:
				h=minf(h,b.position.y-gap-v0)
				cursor.y=v0+h*.5
				v_lo=cursor.y-h*.5
				v_hi=cursor.y+h*.5
				continue
			return {"ok":false,"reason":"与已有门窗或扩展重叠"}
		if b.end.x<=cursor.x:left=maxf(left,b.end.x+gap)
		else:right=minf(right,b.position.x-gap)
	var avail_w=right-left
	if avail_w<min_s.x:return {"ok":false,"reason":"可用墙面宽度不足"}
	var w=clampf(target.x,min_s.x,minf(max_s.x,avail_w))
	if !fixed_bottom:
		# Recompute vertical free span for the chosen horizontal band.
		var u_lo=clampf(cursor.x,left+w*.5,right-w*.5)-w*.5
		var u_hi=u_lo+w
		var bottom=bounds.position.y
		var top=bounds.end.y
		for b in blockers:
			if b.end.x<=u_lo-gap or b.position.x>=u_hi+gap:continue
			if b.end.y<=cursor.y:bottom=maxf(bottom,b.end.y+gap)
			else:top=minf(top,b.position.y-gap)
		var avail_h=top-bottom
		if avail_h<min_s.y:return {"ok":false,"reason":"可用墙面高度不足"}
		h=clampf(target.y,min_s.y,minf(max_s.y,avail_h))
		cursor.y=clampf(cursor.y,bottom+h*.5,top-h*.5)
	else:
		h=clampf(target.y,min_s.y,minf(max_s.y,v1-v0))
		cursor.y=v0+h*.5
		cursor.x=clampf(cursor.x,left+w*.5,right-w*.5)
		return {"ok":true,"center":Vector2(cursor.x,cursor.y),"size":Vector2(w,h),"rect":Rect2(cursor.x-w*.5,cursor.y-h*.5,w,h)}
	# For free adaptive items, recompute horizontal interval with final h.
	v_lo=cursor.y-h*.5
	v_hi=cursor.y+h*.5
	left=bounds.position.x
	right=bounds.end.x
	for b in blockers:
		if b.end.y<=v_lo-gap or b.position.y>=v_hi+gap:continue
		if cursor.x>b.position.x-gap and cursor.x<b.end.x+gap:return {"ok":false,"reason":"与已有门窗或扩展重叠"}
		if b.end.x<=cursor.x:left=maxf(left,b.end.x+gap)
		else:right=minf(right,b.position.x-gap)
	if right-left<min_s.x:return {"ok":false,"reason":"可用墙面宽度不足"}
	w=clampf(target.x,min_s.x,minf(max_s.x,right-left))
	cursor.x=clampf(cursor.x,left+w*.5,right-w*.5)
	return {"ok":true,"center":Vector2(cursor.x,cursor.y),"size":Vector2(w,h),"rect":Rect2(cursor.x-w*.5,cursor.y-h*.5,w,h)}

func plan_extension(def_id:String,host:String,face:String,uv:Vector2,exclude_uid:String="",skip_stock:=false,target_size:=Vector2.ZERO) -> Dictionary:
	var d=DB.extension(def_id)
	if d.is_empty():return {"ok":false,"reason":"未知组件"}
	var kind=d.get("type","")
	if kind=="main_cabin":
		if main_id==def_id:return {"ok":false,"reason":"该主车厢已安装"}
		if stock(def_id)<=0:return {"ok":false,"reason":"库存中没有该主车厢模板"}
		return {"ok":true,"kind":"main_cabin","def_id":def_id,"name":d.name,"def":d}
	if kind=="structure":
		return {"ok":false,"reason":"结构件通过结构工具创建"}
	if !has_main() and kind in ["structure","opening","attachment"]:
		return {"ok":false,"reason":"请先安装主车厢"}
	if !host_exists(host):return {"ok":false,"reason":"安装面已不存在"}
	if host=="cabin" and face=="z-":return {"ok":false,"reason":"车厢前端与驾驶室贯通，不能安装"}
	if !skip_stock and stock(def_id)<=0:return {"ok":false,"reason":"库存中没有该组件"}
	var info=face_info(host,face)
	if info.is_empty():return {"ok":false,"reason":"请对准可用安装面"}
	var n:Vector3=info.normal
	var self_is_window=kind=="opening" and d.get("resizable",false)
	# Existing resizable windows yield to a newly placed non-window component.
	var yield_list=[]
	var yield_uids=[]
	if kind=="opening" or kind=="attachment":
		if !self_is_window:
			for ex in extensions:
				if ex.host!=host or ex.face!=face or ex.uid==exclude_uid:continue
				var ed=ext_def(ex)
				if ed.get("type","")=="opening" and ed.get("resizable",false):
					yield_list.append(ex)
					yield_uids.append(ex.uid)
	var blockers=host_occupancy(host,face,exclude_uid,yield_uids)
	var openings=host_openings(host,face,exclude_uid,yield_uids)
	for row in openings:blockers.append(row.rect)
	var floor_v=floor_level(host)-info.origin.y
	var result={"ok":false,"reason":"无法安装","def_id":def_id,"host":host,"face":face,"name":d.name,"def":d,"info":info}
	if kind=="opening":
		var opening:String=d.get("opening","")
		var vertical=absf(n.y)<.5
		if opening=="hatch":
			if vertical:result.reason="天窗需要装在天花板或车顶";return result
			if face=="y-":result.reason="请从车顶外表面安装天窗";return result
		elif !vertical:
			result.reason="门窗需要安装在墙面";return result
		if d.get("adaptive",false):
			var fixed_bottom=opening=="door" or opening=="rollup"
			var target:Vector2=target_size if target_size.x>0. and target_size.y>0. else d.size
			var max_s:Vector2=d.get("max_size",Vector2(999.,999.))
			var edge_m=float(d.get("edge_margin",EXT_MARGIN))
			var fit=_fit_adaptive(info,uv,target,d.min_size,max_s,blockers,edge_m,fixed_bottom,floor_v)
			if !fit.get("ok",false):
				result.reason=fit.get("reason","安装面不足")
				return result
			if _rect_in_front_collar(info,fit.rect,host):
				result.reason="与车头过渡区重叠，请向后移动";return result
			var yw=_plan_window_yield(host,face,exclude_uid,fit.rect,Rect2(),yield_list,self_is_window)
			if !yw.get("ok",false):
				result.reason=str(yw.get("reason","窗户无法避让"));return result
			result.ok=true
			result.u=fit.center.x
			result.v=fit.center.y
			result.w=fit.size.x
			result.h=fit.size.y
			result.rect=fit.rect
			if yw.adjust.size()>0:result["window_adjust"]=yw.adjust
			result.reason=""
			return result
		var s:Vector2=d.size
		var u=clampf(uv.x,-info.half_u+s.x*.5+DOOR_MARGIN,info.half_u-s.x*.5-DOOR_MARGIN)
		var v=uv.y
		if opening=="door":
			v=floor_v+s.y*.5
			if v+s.y*.5>info.half_v-DOOR_MARGIN+.001:
				result.reason="墙面高度不足";return result
		else:
			v=clampf(v,-info.half_v+s.y*.5+DOOR_MARGIN,info.half_v-s.y*.5-DOOR_MARGIN)
		var rect=Rect2(u-s.x*.5,v-s.y*.5,s.x,s.y)
		if _overlaps_any(rect,blockers,.07):
			result.reason="与已有门窗或扩展重叠";return result
		if _rect_in_front_collar(info,rect,host):
			result.reason="与车头过渡区重叠，请向后移动";return result
		var yw2=_plan_window_yield(host,face,exclude_uid,rect,Rect2(),yield_list,self_is_window)
		if !yw2.get("ok",false):
			result.reason=str(yw2.get("reason","窗户无法避让"));return result
		result.ok=true
		result.u=u
		result.v=v
		result.w=s.x
		result.h=s.y
		result.rect=rect
		if yw2.adjust.size()>0:result["window_adjust"]=yw2.adjust
		result.reason=""
		return result
	if kind=="attachment":
		var attach:String=d.get("attach","any")
		var vertical=absf(n.y)<.5
		if attach=="side" and absf(n.x)<.9:
			result.reason="需要安装在左右侧壁";return result
		if !vertical and attach!="side":
			result.reason="需要安装在垂直墙面";return result
		var size:Vector3=d.size
		var half_w=size.x*.5
		var lo_u=-info.half_u+half_w+.04
		var hi_u=info.half_u-half_w-.04
		if lo_u>hi_u:
			result.reason="墙面宽度不足";return result
		var u=clampf(uv.x,lo_u,hi_u)
		var v=0.
		var portal=Rect2()
		var floor_align=d.id in ["bay_side","canopy_retract"]
		if floor_align:
			var bottom=floor_v-WALL*.5
			v=bottom+size.y*.5
			var pw=minf(d.get("portal",Vector2(.9,1.9)).x,size.x-.16)
			var ph=minf(d.get("portal",Vector2(.9,1.9)).y,size.y-.16)
			portal=Rect2(u-pw*.5,floor_v, pw, ph)
			if portal.end.y>info.half_v-.05 or portal.position.y<-info.half_v+.012:
				result.reason="墙面高度不足";return result
		else:
			var lo_v=-info.half_v+size.y*.5+.04
			var hi_v=info.half_v-size.y*.5-.04
			if lo_v>hi_v:
				result.reason="墙面高度不足";return result
			v=clampf(uv.y,lo_v,hi_v)
		var footprint=Rect2(u-size.x*.5,v-size.y*.5,size.x,size.y)
		for b in blockers:
			if footprint.grow(.02).intersects(b):result.reason="与已有门窗或扩展重叠";return result
			if portal.size.x>.001 and portal.grow(.05).intersects(b):result.reason="入口与已有开口重叠";return result
		if _rect_in_front_collar(info,footprint,host):
			result.reason="与车头过渡区重叠，请向后移动";return result
		var yw3=_plan_window_yield(host,face,exclude_uid,footprint,portal,yield_list,self_is_window)
		if !yw3.get("ok",false):
			result.reason=str(yw3.get("reason","窗户无法避让"));return result
		result.ok=true
		result.u=u
		result.v=v
		result.w=size.x
		result.h=size.y
		result.portal=portal
		result.rect=footprint
		if yw3.adjust.size()>0:result["window_adjust"]=yw3.adjust
		result.reason=""
		return result
	return result

func _ext_rect_local(e:Dictionary) -> Rect2:
	return Rect2(e.u-e.w*.5,e.v-e.h*.5,e.w,e.h)

func _shrink_window_rect(rect:Rect2,obstacles:Array,min_s:Vector2) -> Rect2:
	var best=Rect2()
	var best_area=0.
	var queue=[rect]
	var guard=0
	while !queue.is_empty() and guard<96:
		var cur:Rect2=queue.pop_front()
		guard+=1
		if cur.size.x<min_s.x-.001 or cur.size.y<min_s.y-.001:continue
		var hit:Rect2=Rect2()
		for o in obstacles:
			if cur.intersects(o):hit=o;break
		if hit.size.x<=0.:
			var area=cur.size.x*cur.size.y
			if area>best_area:
				best_area=area;best=cur
			continue
		if hit.position.x>cur.position.x+.001:
			var wl=minf(cur.end.x,hit.position.x)-cur.position.x
			if wl>=min_s.x-.001:queue.append(Rect2(cur.position,Vector2(wl,cur.size.y)))
		if hit.end.x<cur.end.x-.001:
			var x0=maxf(cur.position.x,hit.end.x)
			var wr=cur.end.x-x0
			if wr>=min_s.x-.001:queue.append(Rect2(Vector2(x0,cur.position.y),Vector2(wr,cur.size.y)))
		if hit.position.y>cur.position.y+.001:
			var hb=minf(cur.end.y,hit.position.y)-cur.position.y
			if hb>=min_s.y-.001:queue.append(Rect2(cur.position,Vector2(cur.size.x,hb)))
		if hit.end.y<cur.end.y-.001:
			var y0=maxf(cur.position.y,hit.end.y)
			var ht=cur.end.y-y0
			if ht>=min_s.y-.001:queue.append(Rect2(Vector2(cur.position.x,y0),Vector2(cur.size.x,ht)))
	return best

func _plan_window_yield(host:String,face:String,exclude_uid:String,new_rect:Rect2,portal:Rect2,yield_list:Array,self_is_window:bool) -> Dictionary:
	if self_is_window or yield_list.is_empty():return {"ok":true,"adjust":[]}
	var new_obs=[new_rect]
	if portal.size.x>.001:new_obs.append(portal)
	var conflict_ids={}
	for e in yield_list:
		var r=_ext_rect_local(e)
		for o in new_obs:
			if r.intersects(o.grow(WINDOW_GAP)):
				conflict_ids[e.uid]=true
				break
	if conflict_ids.is_empty():return {"ok":true,"adjust":[]}
	var yield_ids={}
	for e in yield_list:yield_ids[e.uid]=true
	var fixed_raw=[]
	for e in extensions:
		if e.host!=host or e.face!=face or e.uid==exclude_uid:continue
		if yield_ids.has(e.uid):continue
		var ed=ext_def(e)
		if ed.get("type","")=="opening":
			fixed_raw.append(_ext_rect_local(e))
		elif ed.get("type","")=="attachment":
			fixed_raw.append(_ext_rect_local(e))
			if e.has("portal") and e.portal.size.x>.001:fixed_raw.append(e.portal)
	var adjustments=[]
	for e in yield_list:
		if !conflict_ids.has(e.uid):continue
		var uid=str(e.uid)
		var obstacles=[]
		for r in fixed_raw:obstacles.append(r.grow(WINDOW_GAP))
		for o in new_obs:obstacles.append(o.grow(WINDOW_GAP))
		for oe in yield_list:
			if oe.uid==uid or conflict_ids.has(oe.uid):continue
			obstacles.append(_ext_rect_local(oe).grow(WINDOW_GAP))
		var ed=ext_def(e)
		var min_s:Vector2=ed.get("min_size",Vector2(.4,.3))
		var fitted=_shrink_window_rect(_ext_rect_local(e),obstacles,min_s)
		if fitted.size.x<min_s.x-.001 or fitted.size.y<min_s.y-.001:
			return {"ok":false,"reason":"与已有窗户间距不足，窗户无法缩小到最小尺寸"}
		adjustments.append({"uid":uid,"u":fitted.get_center().x,"v":fitted.get_center().y,"w":fitted.size.x,"h":fitted.size.y})
	return {"ok":true,"adjust":adjustments}

func _apply_window_adjusts(adjusts:Array):
	for adj in adjusts:
		var e=get_extension(str(adj.get("uid","")))
		if e.is_empty():continue
		e.u=float(adj.u);e.v=float(adj.v);e.w=float(adj.w);e.h=float(adj.h)

func _rect_in_front_collar(info:Dictionary,rect:Rect2,host:String) -> bool:
	if host!="cabin":return false
	var zmin=INF
	var zmax=-INF
	for a in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(-.5,.5),Vector2(.5,.5)]:
		var p=face_point(info,rect.get_center().x+rect.size.x*a.x,rect.get_center().y+rect.size.y*a.y)
		zmin=minf(zmin,p.z);zmax=maxf(zmax,p.z)
	return zmin<main_box().position.z+FRONT_COLLAR+.001 and zmax>main_box().position.z- .01

func _nearest_valid_plan(def_id:String,host:String,face:String,uv:Vector2) -> Dictionary:
	var info=face_info(host,face)
	if info.is_empty():return {"ok":false}
	for r in [.25,.5,.8,1.2,1.8,2.5]:
		for a in 12:
			var off=Vector2(cos(a*TAU/12.),sin(a*TAU/12.))*r
			var p=plan_extension(def_id,host,face,uv+off)
			if p.get("ok",false):return p
	return {"ok":false,"reason":"没有可用位置"}

func _commit_plan(plan:Dictionary,take_stock=true) -> Dictionary:
	var kind=plan.get("kind","")
	if kind=="main_cabin":
		return replace_main_cabin(plan.def_id,take_stock)
	var hp_installed=int(plan.def.get("hp",100))
	if take_stock:
		hp_installed=take_from_stock(plan.def_id)
		if hp_installed<0:return {"ok":false,"reason":"库存中没有该组件"}
	var e={
		"uid":"e%d"%next_extension,"def":plan.def_id,"host":plan.host,"face":plan.face,
		"u":plan.u,"v":plan.v,"w":plan.w,"h":plan.h,"hp":hp_installed,
		"open":false,"folded":plan.def.get("fold",false)
	}
	next_extension+=1
	if plan.has("portal"):e.portal=plan.portal
	if plan.def.get("attach","")=="side" and plan.def.get("fold",false)==false:
		e.open=false
	# Factory default doors start open.
	if plan.def.get("opening","") in ["door","rollup"] and !plan.has("_closed"):
		e.open=true
	extensions.append(e)
	_apply_window_adjusts(plan.get("window_adjust",[]))
	_refresh_host(plan.host,plan.face)
	rebuild()
	return {"ok":true,"uid":e.uid,"extension":e}

func install_extension(def_id:String,host:String,face:String,uv:Vector2) -> Dictionary:
	var plan=plan_extension(def_id,host,face,uv)
	if !plan.get("ok",false):return {"ok":false,"reason":plan.get("reason","无法安装")}
	return _commit_plan(plan)

func remove_extension(uid:String) -> Dictionary:
	var e=get_extension(uid)
	if e.is_empty():return {"ok":false,"reason":"组件不存在"}
	if get_extension_children(uid).size()>0:return {"ok":false,"reason":"请先拆除安装在该组件上的结构"}
	# Furniture standing on/against this extension is reflowed or warehoused.
	if world and car.cabin:
		car.cabin.on_extension_removed(uid)
	extensions.erase(e)
	return_def(e.def,e.hp)
	rebuild()
	return {"ok":true,"reason":"已回收到扩展仓库"}

func move_extension(uid:String, uv:Vector2) -> Dictionary:
	var e=get_extension(uid)
	if e.is_empty():return {"ok":false,"reason":"组件不存在"}
	if absf(e.u-uv.x)<.002 and absf(e.v-uv.y)<.002:return {"ok":true,"uid":uid,"unchanged":true}
	var plan=plan_extension(e.def,e.host,e.face,uv,uid,true,Vector2(e.w,e.h))
	if !plan.get("ok",false):return {"ok":false,"reason":plan.get("reason","无法移动到此处")}
	e.u=plan.u;e.v=plan.v;e.w=plan.w;e.h=plan.h
	if plan.has("portal"):e.portal=plan.portal
	_apply_window_adjusts(plan.get("window_adjust",[]))
	rebuild()
	return {"ok":true,"uid":uid}

func resize_opening(uid:String, rect:Rect2) -> Dictionary:
	var e=get_extension(uid)
	if e.is_empty():return {"ok":false,"reason":"组件不存在"}
	var d=ext_def(e)
	if d.get("type","")!="opening" or !d.get("resizable",false):
		return {"ok":false,"reason":"该组件不支持调整尺寸"}
	var min_s:Vector2=d.get("min_size",d.size*.6)
	if rect.size.x<min_s.x-.001 or rect.size.y<min_s.y-.001:
		return {"ok":false,"reason":"不能小于最小尺寸 %.2f × %.2f m"%[min_s.x,min_s.y]}
	if d.has("max_size"):
		var max_s:Vector2=d.max_size
		if rect.size.x>max_s.x+.001 or rect.size.y>max_s.y+.001:
			return {"ok":false,"reason":"不能超过最大尺寸 %.2f × %.2f m"%[max_s.x,max_s.y]}
	var info=face_info(e.host,e.face)
	if info.is_empty():return {"ok":false,"reason":"安装面已不存在"}
	var bounds=_bounds_rect(info,float(d.get("edge_margin",EXT_MARGIN)))
	if rect.position.x<bounds.position.x-.001 or rect.position.y<bounds.position.y-.001 or rect.end.x>bounds.end.x+.001 or rect.end.y>bounds.end.y+.001:
		return {"ok":false,"reason":"超出墙面可用范围"}
	if _rect_in_front_collar(info,rect,e.host):
		return {"ok":false,"reason":"与车头过渡区重叠，请向后调整"}
	var blockers=_blocked_rects(e.host,e.face,e.uid)
	if _overlaps_any(rect,blockers,.015):
		return {"ok":false,"reason":"与已有门窗或扩展重叠"}
	e.u=rect.get_center().x
	e.v=rect.get_center().y
	e.w=rect.size.x
	e.h=rect.size.y
	rebuild()
	return {"ok":true,"uid":uid,"rect":rect,"size":rect.size,"reason":"已调整窗户尺寸"}

func base_components() -> Array:
	var out=[]
	for id in DB.BASE_COMPONENTS:
		var d=DB.BASE_COMPONENTS[id].duplicate(true)
		if d.get("role","")=="wheel":
			for key in d.slots:
				if car and car.wheels.has(key):
					d["state_"+key]=car.wheels[key].tire.title+" · 耐久 %d%%"%car.wheels[key].tire.hp
		out.append(d)
	return out

func get_extension_children(uid:String) -> Array:
	var out=[]
	for e in extensions:
		if e.host==uid:out.append(e)
	return out

# Re-validate and adapt everything hosted by a changed face/host.
func _refresh_host(host:String,face:String="",skip_uid:String=""):
	for e in extensions.duplicate():
		if e.host!=host:continue
		if face!="" and e.face!=face:continue
		_refit_extension(e,skip_uid)

func _refit_extension(e:Dictionary,skip_uid:String=""):
	var d=ext_def(e)
	if d.get("type","")=="opening":
		if d.get("adaptive",false):
			var fixed_bottom=d.get("opening","") in ["door","rollup"]
			var plan=plan_extension(e.def,e.host,e.face,Vector2(e.u,e.v),e.uid,true,Vector2(e.w,e.h))
			if plan.get("ok",false):
				e.u=plan.u;e.v=plan.v;e.w=plan.w;e.h=plan.h
			else:
				_drop_extension_to_inventory(e)
		else:
			var plan=plan_extension(e.def,e.host,e.face,Vector2(e.u,e.v),e.uid,true)
			if plan.get("ok",false):
				e.u=plan.u;e.v=plan.v
			else:
				var fallback=_find_fit_near(e)
				if fallback.is_empty():_drop_extension_to_inventory(e)
				else:
					e.u=fallback.u;e.v=fallback.v
	elif d.get("type","")=="attachment":
		var plan=plan_extension(e.def,e.host,e.face,Vector2(e.u,e.v),e.uid,true)
		if plan.get("ok",false):
			e.u=plan.u;e.v=plan.v;e.w=plan.w;e.h=plan.h
			if plan.has("portal"):e.portal=plan.portal
		else:
			_drop_extension_to_inventory(e)

func _find_fit_near(e:Dictionary) -> Dictionary:
	for r in [.15,.3,.5,.8,1.2]:
		for a in 12:
			var p=plan_extension(e.def,e.host,e.face,Vector2(e.u,e.v)+Vector2(cos(a*TAU/12.),sin(a*TAU/12.))*r,e.uid)
			if p.get("ok",false):return p
	return {}

func _drop_extension_to_inventory(e:Dictionary):
	extensions.erase(e)
	return_def(e.def,int(e.get("hp",100)))
	if world and car.cabin and e.has("uid"):car.cabin.on_extension_removed(e.uid)

# ---------------------------------------------------------------------------
# Main cabin replacement
# ---------------------------------------------------------------------------
func replace_main_cabin(new_id:String,take_stock=true) -> Dictionary:
	var d=DB.extension(new_id)
	if d.is_empty() or d.get("type","")!="main_cabin":return {"ok":false,"reason":"未知主车厢模板"}
	if new_id==main_id and new_id!="":return {"ok":false,"reason":"该主车厢已安装"}
	var new_hp=int(d.get("hp",100))
	if take_stock:
		new_hp=take_from_stock(new_id)
		if new_hp<0:return {"ok":false,"reason":"库存中没有该主车厢模板"}
	var old=main_id
	var old_hp=main_hp
	if take_stock and old!="":return_def(old,old_hp)
	main_id=new_id
	main_hp=new_hp
	# Structures that no longer fit the new envelope/shell are folded away.
	_prune_structures_for_shell()
	# Extensions attached to the old cabin adapt or return to the warehouse.
	for e in extensions.duplicate():
		if e.host=="cabin":
			_refit_extension(e)
		elif !host_exists(e.host):
			_drop_extension_to_inventory(e)
	# Furniture tries adaptive re-layout first; impossible pieces go to warehouse.
	if world and car.cabin:car.cabin.on_shell_changed()
	rebuild()
	return {"ok":true,"reason":"已更换主车厢 · "+d.name}

func _prune_structures_for_shell():
	if !has_main():
		structures.clear()
		return
	for s in structures.duplicate():
		var b=AABB(s.pos-s.size*.5,s.size)
		var bad=b.position.x<ENVELOPE.position.x or b.end.x>ENVELOPE.end.x or b.position.z<ENVELOPE.position.z or b.end.z>ENVELOPE.end.z
		if b.intersects(main_box().grow(-.01)) and !inner_box().encloses(b) and !inner_box().intersects(b):
			# Structure outside/overlapping shell: drop.
			bad=true
		if bad:structures.erase(s)
	# Re-check hosted extensions of removed structures.
	for e in extensions.duplicate():
		if e.host!="cabin" and !host_exists(e.host):_drop_extension_to_inventory(e)

func _shell_slabs() -> Array:
	var out=[]
	if !has_main():return out
	var b=main_box()
	var c=b.get_center()
	out.append(AABB(Vector3(b.position.x,b.position.y,b.position.z),Vector3(b.size.x,FLOOR_T,b.size.z)))
	out.append(AABB(Vector3(b.position.x,b.end.y-ROOF_T,b.position.z),Vector3(b.size.x,ROOF_T,b.size.z)))
	out.append(AABB(Vector3(b.position.x,b.position.y,b.position.z),Vector3(WALL,b.size.y,b.size.z)))
	out.append(AABB(Vector3(b.end.x-WALL,b.position.y,b.position.z),Vector3(WALL,b.size.y,b.size.z)))
	# The front (z-) wall is intentionally open so the cabin connects directly
	# to the fixed cab without any blocking partition.
	out.append(AABB(Vector3(b.position.x,b.position.y,b.end.z-WALL),Vector3(b.size.x,b.size.y,WALL)))
	return out

# ---------------------------------------------------------------------------
# Parametric structural parts
# ---------------------------------------------------------------------------
func structure_def(def_id:String) -> Dictionary:
	return DB.extension(def_id)

func _clamp_structure(def_id:String,pos:Vector3,size:Vector3) -> Dictionary:
	var d=DB.extension(def_id)
	var mn:Vector3=d.min_size
	var mx:Vector3=d.max_size
	var axis:String=d.axis
	var s=Vector3(clampf(size.x,mn.x,mx.x),clampf(size.y,mn.y,mx.y),clampf(size.z,mn.z,mx.z))
	# The thin axis stays at its legal thickness range.
	if axis=="y":
		s.y=clampf(size.y,mn.y,mx.y)
	elif axis=="x":
		s.x=clampf(size.x,mn.x,mx.x)
	else:
		s.z=clampf(size.z,mn.z,mx.z)
	# Keep the whole slab inside the build envelope.
	var half=s*.5
	var p=pos
	for i in 3:
		var lo=ENVELOPE.position[i]+half[i]
		var hi=ENVELOPE.end[i]-half[i]
		if lo<=hi:p[i]=clampf(p[i],lo,hi)
		else:p[i]=(ENVELOPE.position[i]+ENVELOPE.end[i])*.5
	return {"pos":p,"size":s}

func add_structure(def_id:String,pos:Vector3,size=Vector3.ZERO,uid="") -> Dictionary:
	var d=DB.extension(def_id)
	if d.get("type","")!="structure":return {"ok":false,"reason":"未知结构件"}
	if !has_main():return {"ok":false,"reason":"请先安装主车厢"}
	if size==Vector3.ZERO:size=d.default_size
	var c=_clamp_structure(def_id,pos,size)
	var box=AABB(c.pos-c.size*.5,c.size)
	var conflict=_structure_conflict(box,uid)
	if conflict!="":return {"ok":false,"reason":conflict}
	if uid=="":
		uid="s%d"%next_structure
		next_structure+=1
	else:
		var n=int(uid.substr(1))
		next_structure=maxi(next_structure,n+1)
	var s={"uid":uid,"def":def_id,"pos":c.pos,"size":c.size,"hp":100}
	structures.append(s)
	refresh_surfaces()
	rebuild()
	return {"ok":true,"uid":uid,"structure":s}

func _structure_slabs(ignore_uid:String="") -> Array:
	var out=[]
	for s in structures:
		if s.uid==ignore_uid:continue
		out.append(AABB(s.pos-s.size*.5,s.size))
	# Main cabin shell slabs (thickened slightly to avoid z-fighting overlap).
	for b in _shell_slabs():out.append(b.grow(-.008))
	return out

func _structure_conflict(box:AABB,ignore_uid:String="") -> String:
	var inner=inner_box().grow(-.012)
	for b in _structure_slabs(ignore_uid):
		if b.intersects(box.grow(-.008)):return "与车体或已有结构重叠"
	# Slabs inside the cabin are allowed; outside they must stay in envelope.
	if !ENVELOPE.encloses(box.grow(-.001)):return "超出车辆可改造边界"
	return ""

func resize_structure(uid:String,new_pos:Vector3,new_size:Vector3) -> Dictionary:
	var s=get_structure(uid)
	if s.is_empty():return {"ok":false,"reason":"结构件不存在"}
	var c=_clamp_structure(s.def,new_pos,new_size)
	var box=AABB(c.pos-c.size*.5,c.size)
	var conflict=_structure_conflict(box,uid)
	if conflict!="":return {"ok":false,"reason":conflict}
	s.pos=c.pos
	s.size=c.size
	refresh_surfaces()
	rebuild()
	return {"ok":true,"structure":s}

func move_structure(uid:String,new_pos:Vector3) -> Dictionary:
	var s=get_structure(uid)
	if s.is_empty():return {"ok":false,"reason":"结构件不存在"}
	return resize_structure(uid,new_pos,s.size)

func remove_structure(uid:String) -> Dictionary:
	var s=get_structure(uid)
	if s.is_empty():return {"ok":false,"reason":"结构件不存在"}
	if world and car.cabin:car.cabin.on_host_removed(uid)
	for e in extensions.duplicate():
		if e.host==uid:_drop_extension_to_inventory(e)
	structures.erase(s)
	rebuild()
	return {"ok":true,"reason":"已移除结构件"}

func affected(box:AABB) -> Array:
	var out=[]
	if car and car.cabin:
		for k in car.cabin.pieces.size():
			if car.cabin.pieces[k].placed and box.intersects(car.cabin.piece_box(k)):out.append(k)
	return out

func near_open_door_local(eye_local:Vector3) -> bool:
	for pt in portals():
		if pt.kind!="door":continue
		var c=face_point(pt.info,pt.rect.get_center().x,pt.rect.get_center().y)
		if c.distance_to(eye_local)<3.6:return true
	return false

func aimed_extension(p) -> String:
	var from=p.eye()
	var to=from+p.aim()*3.9
	var q=PhysicsRayQueryParameters3D.create(from,to,G.INTERACT_MASK)
	var hit=get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider and hit.collider.has_meta("host"):
		var uid=String(hit.collider.get_meta("host"))
		if !get_extension(uid).is_empty():return uid
	return ""

func nearest_open_door(eye_world:Vector3,aim_world:Vector3) -> Dictionary:
	var eye=car.to_local(eye_world)
	var dir=car.global_basis.inverse()*aim_world
	var best={}
	var best_score=-1.
	for pt in portals():
		if pt.kind!="door":continue
		var info=pt.info
		var center=face_point(info,pt.rect.get_center().x,pt.rect.get_center().y)
		var to=(center-eye)
		var dist=to.length()
		if dist>3.6 or dist<.05:continue
		var dot=to.normalized().dot(dir)
		if dot<.35:continue
		var side=absf((eye-info.origin).dot(info.normal))
		if side>.95:continue
		var score=dot-dist*.08
		if score>best_score:
			best_score=score
			best={"uid":pt.uid,"info":info,"rect":pt.rect,"center":center}
	return best

func refresh_surfaces():
	# Re-fit adaptive openings and attachments hosted on every structure/cabin.
	for e in extensions.duplicate():
		_refit_extension(e)
	if car and car.cabin:car.cabin.on_geometry_changed()

# ---------------------------------------------------------------------------
# Extension interaction / state
# ---------------------------------------------------------------------------
func toggle_extension(uid:String,player=null) -> String:
	var e=get_extension(uid)
	if e.is_empty():return "组件不存在"
	var d=ext_def(e)
	if e.hp<=0:return "组件损坏 · 请先维修"
	if d.get("type","")=="opening" and d.get("opens",false):
		e.open=!e.open
		var animated=false
		if d.get("opening","")=="door" and art and is_instance_valid(art) and art.has_method("set_door_open"):
			animated=bool(art.set_door_open(e.uid,e.open))
		if animated:
			sync_car_doors()
		else:
			rebuild()
		return d.name+(" 已打开" if e.open else " 已关闭")
	if d.get("type","")=="attachment" and d.get("fold",false):
		return toggle_fold(uid,player)
	return ""

func toggle_fold(uid:String,player=null) -> String:
	var e=get_extension(uid)
	if e.is_empty():return "组件不存在"
	var d=ext_def(e)
	var folding=!e.get("folded",true)
	var old_depth=ext_effective_depth(e)
	e.folded=folding
	var new_depth=ext_effective_depth(e)
	var delta=face_normal(e.face)*(new_depth-old_depth)*.5
	# Swept volume between the old and new pose blocks retraction.
	if folding:
		var swept=ext_box(e)
		var old_box=_ext_box_with_depth(e,d.size,old_depth)
		swept=swept.merge(old_box)
		for p in world.players.values():
			if p.inside and !p.roof and swept.grow(.12).has_point(p.offset):
				e.folded=!folding
				return "请先离开伸缩区域"
		for b in world.cargo.goods.values():
			if b.get_meta("holder",0)==0 and swept.grow(.12).has_point(car.to_local(b.global_position)):
				e.folded=!folding
				return "请先移开伸缩区域内的货物"
		if car.cabin and !car.cabin.can_translate_attached(uid,delta):
			e.folded=!folding
			return "请先移开伸缩区域上的家具"
	if car.cabin and delta!=Vector3.ZERO:car.cabin.translate_attached(uid,delta)
	rebuild()
	reweigh()
	return d.name+(" 已收起" if folding else " 已展开")

func _ext_box_with_depth(e:Dictionary,def_size:Vector3,depth:float) -> AABB:
	var info=face_info(e.host,e.face)
	if info.is_empty():return AABB()
	var point=face_point(info,e.u,e.v)
	var center=point+info.normal*depth*.5
	var half=def_size*.5
	half.z=depth*.5
	return obb_aabb(center,ext_basis(e),half)

func toggle_door_group(group:String,open_value=null) -> bool:
	var changed=false
	var need_rebuild=false
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")!="opening" or !d.get("opens",false):continue
		var n=face_normal(e.face)
		var is_side=absf(n.x)>.9
		var is_rear=n.z>.9
		if group=="side" and !is_side:continue
		if group=="rear" and !is_rear:continue
		if group=="all" or (group!="side" and group!="rear"):pass
		var value=!e.open if open_value==null else open_value
		if e.open!=value:
			e.open=value
			changed=true
			var animated=false
			if d.get("opening","")=="door" and art and is_instance_valid(art) and art.has_method("set_door_open"):
				animated=bool(art.set_door_open(e.uid,value))
			if !animated:need_rebuild=true
	if changed:
		if need_rebuild:rebuild()
		else:sync_car_doors()
	return changed

func has_open_side() -> bool:
	for e in extensions:
		if ext_def(e).get("opens",false) and e.open and absf(face_normal(e.face).x)>.9:return true
	return false

func has_open_rear() -> bool:
	for e in extensions:
		if ext_def(e).get("opens",false) and e.open and face_normal(e.face).z>.9:return true
	return false

func door_groups_state() -> Vector2:
	return Vector2(1. if has_open_side() else 0., 1. if has_open_rear() else 0.)

func sync_car_doors():
	if !car:return
	var state=door_groups_state()
	if car.opened.size()<2:car.opened=[state.x>.5,state.y>.5]
	else:
		car.opened[0]=state.x>.5
		car.opened[1]=state.y>.5
	if car.opening.size()<2:car.opening=[state.x,state.y]
	else:
		car.opening[0]=state.x;car.opening[1]=state.y

# ---------------------------------------------------------------------------
# Rebuild visuals, colliders, cargo grids and weight
# ---------------------------------------------------------------------------
func rebuild():
	_building=true
	for grid in grids.values():
		if is_instance_valid(grid):grid.queue_free()
	grids.clear()
	if art and is_instance_valid(art):
		art.queue_free()
	art=Art.new()
	add_child(art)
	art.generate(self)
	_make_extension_grids()
	sync_car_doors()
	_building=false
	reweigh()
	if car and car.has_method("refresh_base_fit"):car.refresh_base_fit()
	if car and car.cabin and !syncing:car.cabin.on_geometry_changed()

func _make_extension_grids():
	for e in extensions:
		var d=ext_def(e)
		if !d.has("grid"):continue
		if d.get("type","")!="attachment":continue
		if d.id=="canopy_retract" and e.get("folded",true):continue
		if d.id=="platform_fold" and e.get("folded",true):continue
		if e.hp<=0:continue
		var size=d.size
		var cols=int(d.grid[0])
		var rows=int(d.grid[1])
		var grid=Grid.new()
		grid.configure(1,Vector3.ZERO,cols,rows)
		grid.set_meta("owner_uid",e.uid)
		add_child(grid)
		var basis=ext_basis(e)
		var floor_local=Vector3(0,-size.y*.5+WALL,0)
		if d.id=="platform_fold":
			floor_local=Vector3(0,size.y*.5+.007,0)
		var origin=ext_center(e)+basis*floor_local
		grid.transform=Transform3D(basis,origin)
		grids[e.uid]=grid
		var packed=e.get("grid_data",PackedByteArray())
		if packed.size()>0:grid.sync(packed)

func grid_for(uid:String):
	return grids.get(uid,null)

func active_grid(p):
	if p.held in world.cargo.goods:
		var k=world.cargo.goods[p.held].get_meta("kind")
		for grid in grids.values():
			if grid.aim(p,k,p.turn)>=0:return grid
	elif p.held<0:
		for grid in grids.values():
			if grid.pointed_load(p)>=0:return grid
	return world.grid

func can_reach_grid(p,uid:String) -> bool:
	if p.driving():return false
	var e=get_extension(uid)
	if e.is_empty():return false
	var box=ext_room(e) if e.hp>0 else ext_box(e)
	if box.size==Vector3.ZERO:return false
	var eye=p.eye()
	if box.has_point(eye):return true
	var closest=box.clamp(eye) if false else Vector3(clampf(eye.x,box.position.x,box.end.x),clampf(eye.y,box.position.y,box.end.y),clampf(eye.z,box.position.z,box.end.z))
	return eye.distance_to(closest)<=5.6

func sell() -> int:
	var amount=world.grid.sell()
	for grid in grids.values():amount+=grid.sell()
	reweigh()
	return amount

func reweigh():
	dry_mass=0.
	mass=0.
	moment=Vector3.ZERO
	overhang=Vector2.ZERO
	loaded_mass=0.
	add_mass(main_def().get("kg",0.),main_box().get_center())
	for s in structures:
		var d=structure_def(s.def)
		var area=s.size.x*s.size.z
		if d.get("axis","")=="x":area=s.size.y*s.size.z
		elif d.get("axis","")=="z":area=s.size.x*s.size.y
		add_mass(d.get("kg_m2",12.)*area,s.pos)
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")=="attachment":
			add_mass(d.get("kg",0.),ext_center(e))
			var b=ext_box(e)
			overhang.x=maxf(overhang.x,-b.position.x-1.55)
			overhang.y=maxf(overhang.y,b.end.x-1.55)
		else:
			add_mass(d.get("kg",0.),face_point(face_info(e.host,e.face),e.u,e.v))
	if world and car.cabin:
		for row in car.cabin.mass_entries():
			add_mass(row[0],row[1])
	dry_mass=mass
	for grid in grids.values():
		for i in grid.loads:
			var kg=Grid.Cargo.weight(grid.loads[i].kind)
			var at=grid.transform*grid.installed[i].position
			add_mass(kg,at)
			loaded_mass+=kg

func add_mass(kg:float,at:Vector3):
	mass+=kg
	moment+=(at-Vector3(0,1.18,1.25))*kg

const CHASSIS_MASS=1550.
func weight_report() -> Dictionary:
	var rated=820.
	if world and world.utility:rated=world.utility.rated
	var cargo_in_grids=0.
	for grid in grids.values():
		for i in grid.loads:cargo_in_grids+=Grid.Cargo.weight(grid.loads[i].kind)
	var cargo_loose=0.
	if world and world.cargo:
		for b in world.cargo.goods.values():
			var q=car.to_local(b.position)
			if absf(q.x)<2.4 and q.z>-.8 and q.z<8.8 and q.y>.6:
				cargo_loose+=b.mass
	var build_mass=dry_mass
	var cargo_total=cargo_in_grids+cargo_loose
	var total=build_mass+cargo_total
	var used_ratio=total/rated
	var cargo_allowance=maxf(0.,rated-build_mass)
	var cargo_room=maxf(0.,rated-total)
	var base_mass=0.
	for id in DB.BASE_COMPONENTS:
		var bd=DB.BASE_COMPONENTS[id]
		base_mass+=float(bd.get("kg",0.))*float(bd.get("count",1))
	return {
		"rated":rated,"build":build_mass,"cargo":cargo_total,
		"total":total,"dry":build_mass,"cargo_room":cargo_room,
		"cargo_allowance":cargo_allowance,
		"used_ratio":used_ratio,"cargo_ratio":clampf(cargo_room/rated,0.,1.),
		"chassis":CHASSIS_MASS,"base_mass":base_mass
	}

func degrees(p) -> float:
	if !p.inside or p.roof:return outdoor()
	var r=room_key_at(p.offset)
	if r=="cabin" or r=="":return thermal.degrees
	if zones.has(r) and is_instance_valid(zones[r]):return zones[r].degrees
	return thermal.degrees

func outdoor() -> float:
	return 22.-36.*smoothstep(290.,540.,-car.position.z)

func tick(dt:float):
	cooldown=maxf(0.,cooldown-dt)
	# Per-room climate simulation: main cabin + open bays/canopy.
	var room=car.cabin
	var main_effects=room.region_effects("cabin") if room else {"heat":0.,"cool":0.,"fan":false}
	var temps=[]
	for d in world.grid.loads.values():temps.append(Grid.Cargo.TYPES[d.kind].temperature)
	for uid in grids:
		for d in grids[uid].loads.values():temps.append(Grid.Cargo.TYPES[d.kind].temperature)
	thermal.simulate(dt,outdoor(),temps,has_open_side() or has_open_rear(),main_effects)
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")!="attachment":continue
		if d.id!="bay_side" and d.id!="canopy_retract":continue
		if !zones.has(e.uid) or !is_instance_valid(zones[e.uid]):zones[e.uid]=Thermal.new()
		var z:Thermal=zones[e.uid]
		if e.get("folded",true) and d.id=="canopy_retract":continue
		var inputs=[]
		if grids.has(e.uid):
			for row in grids[e.uid].loads.values():inputs.append(Grid.Cargo.TYPES[row.kind].temperature)
		var effect=room.region_effects(e.uid) if room else {"heat":0.,"cool":0.,"fan":false}
		z.simulate(dt,outdoor(),inputs,false,effect)
	if art and is_instance_valid(art):art.animate(dt)

# ---------------------------------------------------------------------------
# Damage and vehicle contact
# ---------------------------------------------------------------------------
func damage_extension(uid:String,amount:int):
	var e=get_extension(uid)
	if e.is_empty() or amount<=0:return
	e.hp=maxi(0,e.hp-amount)
	if e.hp<=0:
		e.open=false

func impact(strength:float):
	for grid in grids.values():grid.shock(strength)
	if strength<=3.:
		return
	var dmg=ceili((strength-3.)*.7)
	for e in extensions:
		damage_extension(e.uid,dmg)
	rebuild()

func obstacle(before:Vector3) -> bool:
	if before==car.position:return false
	for e in extensions:
		if ext_def(e).get("type","")!="attachment":continue
		if body_in(ext_box(e).grow(-.02),1|8):
			if cooldown<=0. and absf(car.speed)>2.:
				damage_extension(e.uid,ceili(absf(car.speed)*1.2))
				cooldown=.55
			return true
	return false

func strike(side:int,strength:float):
	if cooldown>0. or strength<3.:return
	cooldown=.55
	for e in extensions:
		if ext_def(e).get("type","")!="attachment":continue
		var b=ext_box(e)
		var reach=-b.position.x if side<0 else b.end.x
		if reach>1.55:damage_extension(e.uid,ceili(strength*1.4))

func body_in(box:AABB,mask:int) -> bool:
	var probe=BoxShape3D.new()
	probe.size=box.size
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=probe
	query.transform=car.global_transform*Transform3D(Basis.IDENTITY,box.get_center())
	query.collision_mask=mask
	return !get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func body_in_global(box:AABB,mask:int) -> bool:
	var probe=BoxShape3D.new()
	probe.size=box.size
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=probe
	query.transform=Transform3D(Basis.IDENTITY,box.get_center())
	query.collision_mask=mask
	return !get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

# ---------------------------------------------------------------------------
# Surfaces / rooms / solids exposed to FurnitureSystem, PlayerController, editor
# Surface frame is always right handed: u x v = normal.
# ---------------------------------------------------------------------------
func mk_surface(key:String,host:String,host_kind:String,face:String,origin:Vector3,normal:Vector3,u_want:Vector3,half_u:float,half_v:float,exterior:bool,tags:Array,extra={}) -> Dictionary:
	var n=normal.normalized()
	var u=u_want - n*(u_want.dot(n))
	if u.length()<.001:u=Vector3.RIGHT
	u=u.normalized()
	var v=n.cross(u).normalized()
	var d={
		"key":key,"host":host,"host_kind":host_kind,"face":face,
		"origin":origin,"normal":n,"u_axis":u,"v_axis":v,
		"half_u":half_u,"half_v":half_v,
		"bounds":Rect2(-half_u,-half_v,half_u*2.,half_v*2.),
		"exterior":exterior,"mount_tags":tags,"moving":false,"no_furniture":false
	}
	d.merge(extra,true)
	return d

func surfaces() -> Array:
	var out=[]
	if has_main():
		var ib=inner_box()
		var c=ib.get_center()
		var h=ib.size*.5
		var n_up=Vector3.UP
		out.append(mk_surface("cabin:floor","cabin","cabin","y+",Vector3(c.x,ib.position.y,c.z),n_up,Vector3.RIGHT,h.x,h.z,false,["floor"]))
		out.append(mk_surface("cabin:ceiling","cabin","cabin","y-",Vector3(c.x,ib.end.y,c.z),Vector3.DOWN,Vector3.RIGHT,h.x,h.z,false,["ceiling"]))
		for face in ["x+","x-","z+"]:
			var info=_inner_face(face)
			out.append(mk_surface("cabin:"+face,"cabin","cabin",face,info.origin,info.normal,info.u_axis,info.half_u,info.half_v,false,["wall"]))
		for face in ["x+","x-","z+","y+"]:
			var info=face_info("cabin",face)
			var tags=["exterior_wall"]
			if face=="y+":tags=["exterior_roof","exterior_floor"]
			out.append(mk_surface("cabin:out:"+face,"cabin","cabin",face,info.origin,info.normal,info.u_axis,info.half_u,info.half_v,true,tags))
	# Structure slabs: their two large faces
	for s in structures:
		var axis=structure_def(s.def).get("axis","y")
		var faces=[]
		if axis=="y":faces=["y+","y-"]
		elif axis=="x":faces=["x+","x-"]
		else:faces=["z+","z-"]
		for face in faces:
			var info=_struct_face(s,face)
			var outward=info.origin+info.normal*.05
			var exterior=!is_inside_any_room(outward)
			var tag=DB.surface_tag(info.normal,exterior)
			var tags=[tag]
			if tag=="exterior_roof":tags=["exterior_roof","exterior_floor"]
			out.append(mk_surface("struct:%s:%s"%[s.uid,face],s.uid,"structure",face,info.origin,info.normal,info.u_axis,info.half_u,info.half_v,exterior,tags))
	# Attachment surfaces
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")!="attachment":continue
		var basis=ext_basis(e)
		var ec=ext_center(e)
		var size=d.size
		var depth=ext_effective_depth(e)
		var up=basis.y
		if d.id=="bay_side" or (d.id=="canopy_retract" and !e.get("folded",true)):
			var ix=size.x*.5-WALL
			var iy=size.y*.5-WALL
			var iz=maxf(.001,(depth-WALL)*.5)
			var rc=ec-basis*Vector3(0,0,WALL*.5)
			var floor_origin=rc-basis*Vector3(0,iy,0)
			out.append(mk_surface("ext:%s:floor"%e.uid,e.uid,"attachment","",floor_origin,up,basis.x,ix,iz,false,["floor"],{"moving":true,"ext_uid":e.uid}))
			out.append(mk_surface("ext:%s:ceiling"%e.uid,e.uid,"attachment","",rc+basis*Vector3(0,iy,0),-up,basis.x,ix,iz,false,["ceiling"],{"moving":true,"ext_uid":e.uid}))
			for sx in [-1,1]:
				var sn=basis.x*sx
				out.append(mk_surface("ext:%s:side%d"%[e.uid,sx],e.uid,"attachment","",rc+basis*Vector3(sx*ix,0,0),sn,up.cross(sn),iz,iy,false,["wall"],{"moving":true,"ext_uid":e.uid}))
			var on=-basis.z
			out.append(mk_surface("ext:%s:outer"%e.uid,e.uid,"attachment","",rc+basis*Vector3(0,0,iz),on,up.cross(on),ix,iy,false,["wall"],{"moving":true,"ext_uid":e.uid}))
			# exterior faces of the module
			out.append(mk_surface("ext:%s:out_roof"%e.uid,e.uid,"attachment","",ec+basis*Vector3(0,size.y*.5,0),up,basis.x,size.x*.5,depth*.5,true,["exterior_roof","exterior_floor"],{"ext_uid":e.uid}))
			for sx in [-1,1]:
				var en=basis.x*sx
				out.append(mk_surface("ext:%s:out_side%d"%[e.uid,sx],e.uid,"attachment","",ec+basis*Vector3(sx*size.x*.5,0,0),en,en.cross(up),size.z*.5,size.y*.5,true,["exterior_wall"],{"ext_uid":e.uid}))
			out.append(mk_surface("ext:%s:out_end"%e.uid,e.uid,"attachment","",ec+basis*Vector3(0,0,size.z*.5),basis.z,up.cross(basis.z),size.x*.5,size.y*.5,true,["exterior_wall"],{"ext_uid":e.uid}))
		elif d.id=="platform_fold" and !e.get("folded",true):
			var top=ec+basis*Vector3(0,size.y*.5+.004,0)
			out.append(mk_surface("ext:%s:top"%e.uid,e.uid,"attachment","",top,up,basis.x,size.x*.5,size.z*.5,true,["exterior_floor"],{"moving":true,"ext_uid":e.uid}))
	return out

func _inner_face(face:String) -> Dictionary:
	var ib=inner_box()
	var c=ib.get_center();var h=ib.size*.5
	var out_n=face_normal(face)
	var n=-out_n
	var origin=Vector3.ZERO;var u=Vector3.ZERO;var v=Vector3.UP;var hu=0.;var hv=0.
	if absf(n.x)>.5:
		origin=c+Vector3(out_n.x*h.x,0,0)
		u=Vector3.UP.cross(n);v=n.cross(u);hu=h.z;hv=h.y
	elif absf(n.z)>.5:
		origin=c+Vector3(0,0,out_n.z*h.z)
		u=Vector3.UP.cross(n);v=n.cross(u);hu=h.x;hv=h.y
	return {"origin":origin,"u_axis":u,"v_axis":v,"normal":n,"half_u":hu,"half_v":hv}

func _struct_face(s:Dictionary,face:String) -> Dictionary:
	var box=AABB(s.pos-s.size*.5,s.size)
	var c=s.pos;var h=s.size*.5
	var n=face_normal(face)
	var origin=Vector3.ZERO;var u=Vector3.ZERO;var v=Vector3.ZERO;var hu=0.;var hv=0.
	if absf(n.x)>.5:
		origin=c+Vector3(n.x*h.x,0,0);v=Vector3.UP;u=v.cross(n);hu=h.z;hv=h.y
	elif absf(n.z)>.5:
		origin=c+Vector3(0,0,n.z*h.z);v=Vector3.UP;u=v.cross(n);hu=h.x;hv=h.y
	else:
		origin=c+Vector3(0,n.y*h.y,0);v=Vector3(0,0,-1);u=v.cross(n);hu=h.x;hv=h.z
	return {"origin":origin,"u_axis":u,"v_axis":v,"normal":n,"half_u":hu,"half_v":hv}

func solid_boxes() -> Array:
	var out=[]
	# Main cabin shell slabs (openings are checked separately by furniture).
	out.append_array(_shell_slabs())
	# Fixed cab / chassis / driver console collision shapes are real solids too.
	if car:
		for child in car.get_children():
			if child is CollisionShape3D and !child.disabled and child.shape is BoxShape3D:
				var sz:Vector3=child.shape.size
				out.append(AABB(child.position-sz*.5,sz))
	# Structural slabs
	for st in structures:
		out.append(AABB(st.pos-st.size*.5,st.size))
	# Attachment shells (individual panels, not the enclosed volume)
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")!="attachment":continue
		var basis=ext_basis(e)
		var ec=ext_center(e)
		var size=d.size
		var depth=ext_effective_depth(e)
		if d.id=="platform_fold" or (d.id=="canopy_retract" and e.get("folded",true)):
			out.append(ext_box(e))
			continue
		var t=WALL
		# side walls
		for sx in [-1,1]:
			out.append(obb_aabb(ec+basis*Vector3(sx*(size.x*.5-t*.5),0,0),basis,Vector3(t*.5,size.y*.5,depth*.5)))
		# roof / floor / outer end
		out.append(obb_aabb(ec+basis*Vector3(0,size.y*.5-t*.5,0),basis,Vector3(size.x*.5,t*.5,depth*.5)))
		out.append(obb_aabb(ec+basis*Vector3(0,-size.y*.5+t*.5,0),basis,Vector3(size.x*.5,t*.5,depth*.5)))
		out.append(obb_aabb(ec+basis*Vector3(0,0,depth*.5-t*.5),basis,Vector3(size.x*.5,size.y*.5,t*.5)))
	return out

func pick_surface(origin:Vector3,dir:Vector3,reach:=999.) -> Dictionary:
	var best={}
	var best_t=reach
	for surface in surfaces():
		if surface.get("no_furniture",false):continue
		var n:Vector3=surface.normal
		var den=dir.dot(n)
		if den>=-.0001:continue
		var t=(surface.origin-origin).dot(n)/den
		if t<0. or t>best_t:continue
		var pt=origin+dir*t
		var uv=face_uv(surface,pt) if false else Vector2((pt-surface.origin).dot(surface.u_axis),(pt-surface.origin).dot(surface.v_axis))
		if absf(uv.x)>surface.half_u+.001 or absf(uv.y)>surface.half_v+.001:continue
		best={"surface":surface,"at":pt,"uv":uv,"t":t}
		best_t=t
	return best

func inside_room_volume(p:Vector3) -> String:
	return room_key_at(p)

func is_inside_any_room(p:Vector3) -> bool:
	if has_main() and inner_box().grow(.01).has_point(p):return true
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")!="attachment":continue
		if d.id=="bay_side" or (d.id=="canopy_retract" and !e.get("folded",true)):
			var room=ext_room(e)
			if room.size!=Vector3.ZERO and room.grow(.01).has_point(p):return true
	return false

func rooms() -> Array:
	var out=[]
	if has_main():
		out.append({"key":"cabin","box":inner_box(),"floor":inner_box().position.y,"ceiling":inner_box().end.y,"moving":false})
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")!="attachment":continue
		if d.id=="bay_side" or (d.id=="canopy_retract" and !e.get("folded",true)):
			var r=ext_room_info(e)
			if !r.is_empty():out.append(r)
	return out

func room_key_at(p:Vector3) -> String:
	for e in extensions:
		var d=ext_def(e)
		if d.get("type","")!="attachment":continue
		if d.id=="bay_side" or (d.id=="canopy_retract" and !e.get("folded",true)):
			var r=ext_room(e)
			if r.size!=Vector3.ZERO and r.grow(.02).has_point(p):return e.uid
	if has_main():
		var ib=inner_box()
		if ib.grow(.02).has_point(p):return "cabin"
		if p.z>=CAB_MIN_Z-.03 and p.z<=ib.position.z+.03 and p.y>=ib.position.y-.25 and p.y<=ib.end.y and absf(p.x)<1.35:
			return "cabin"
	elif p.z>=CAB_MIN_Z-.03 and p.z<=-.72 and p.y>=-.25 and p.y<=2.0 and absf(p.x)<1.35:
		return "cabin"
	return ""

func room_box(key:String) -> AABB:
	if key=="cabin" or key=="":
		return inner_box() if has_main() else AABB(Vector3(-1.25,.72,-1.13),Vector3(2.5,1.8,.38))
	var e=get_extension(key)
	if e.is_empty():return inner_box()
	var r=ext_room(e)
	return r if r.size!=Vector3.ZERO else inner_box()

func room_floor(key:String) -> float:
	if key=="cabin" or key=="":return inner_box().position.y
	var b=room_box(key)
	return b.position.y

# Portals connect rooms or rooms to outside through open doors.
func portals() -> Array:
	var out=[]
	for e in extensions:
		var d=ext_def(e)
		var info=face_info(e.host,e.face)
		if info.is_empty():continue
		if d.get("type","")=="opening":
			if !d.get("opens",false) or !e.open:continue
			out.append({"uid":e.uid,"host":e.host,"face":e.face,"info":info,
				"rect":Rect2(e.u-e.w*.5,e.v-e.h*.5,e.w,e.h),"target":"outside","kind":"door"})
		elif d.get("type","")=="attachment" and d.id=="bay_side":
			var rect=e.portal if e.has("portal") else Rect2(e.u-.5,e.v-.9,1.,1.8)
			out.append({"uid":e.uid,"host":e.host,"face":e.face,"info":info,
				"rect":rect,"target":e.uid,"kind":"portal"})
		elif d.get("type","")=="attachment" and d.id=="canopy_retract" and !e.get("folded",true):
			var rect=e.portal if e.has("portal") else Rect2(e.u-.9,e.v-.9,1.8,1.8)
			out.append({"uid":e.uid,"host":e.host,"face":e.face,"info":info,
				"rect":rect,"target":e.uid,"kind":"portal"})
	return out

# Try to move inside from previous to desired q. Returns {exit, point, q, room}
func inside_move(prev:Vector3,q:Vector3,from_room:String) -> Dictionary:
	var room=from_room if from_room!="" else room_key_at(prev)
	if room=="":room="cabin"
	# Portals are checked with player-radius tolerance because the room clamp
	# stops the player centre ~0.21 m before the wall surface.
	for pt in portals():
		var info=pt.info
		var n:Vector3=info.normal
		var s0=(prev-info.origin).dot(n)
		var s1=(q-info.origin).dot(n)
		if room=="cabin" and pt.host=="cabin":
			if s1>s0+.0005 and s1>=-.30 and s0<.30:
				var on_plane=q-n*s1
				var uv=face_uv(info,on_plane)
				if pt.rect.grow(.10).has_point(uv):
					if pt.target=="outside":
						return {"exit":true,"point":on_plane+n*.34,"room":"","portal":pt}
					var tgt=room_box(pt.target)
					var into=on_plane+n*.24
					into.y=tgt.position.y
					return {"exit":false,"q":into,"room":pt.target,"portal":pt}
		elif room!="cabin" and pt.target==room:
			if s1<s0-.0005 and s1<=.34 and s0>-.34:
				var on_plane2=q-n*s1
				var uv2=face_uv(info,on_plane2)
				if pt.rect.grow(.10).has_point(uv2):
					var cab=room_box("cabin")
					var into2=on_plane2-n*.26
					into2.x=clampf(into2.x,cab.position.x+.22,cab.end.x-.22)
					into2.z=clampf(into2.z,cab.position.z+.22,cab.end.z-.22)
					into2.y=cab.position.y
					return {"exit":false,"q":into2,"room":"cabin","portal":pt}
	# clamp inside current room
	var box=room_box(room)
	var r=q
	if room=="cabin":
		var xmin=box.position.x+.21
		var xmax=box.end.x-.21
		var zmax=box.end.z-.21 if has_main() else box.end.z
		# Rear cab aisle is part of the same walkable main room.
		r.z=clampf(r.z,CAB_MIN_Z,zmax)
		if r.z<-1.08:
			r.x=clampf(r.x,0.09,0.81)
		elif r.z<-.77:
			r.x=clampf(r.x,-0.28,1.18)
		else:
			r.x=clampf(r.x,xmin,xmax)
		r.y=clampf(r.y,box.position.y,box.end.y)
		return {"exit":false,"q":r,"room":room,"portal":{}}
	r.x=clampf(r.x,box.position.x+.21,box.end.x-.21)
	r.z=clampf(r.z,box.position.z+.21,box.end.z-.21)
	r.y=clampf(r.y,box.position.y,box.end.y)
	return {"exit":false,"q":r,"room":room,"portal":{}}

# Try to enter from outside local position moving inward through an open door.
func try_enter(local_pos:Vector3,move:Vector3) -> Dictionary:
	for pt in portals():
		if pt.kind!="door" or pt.host!="cabin":continue
		var info=pt.info
		var n:Vector3=info.normal
		var s0=(local_pos-info.origin).dot(n)
		var s1=s0+move.dot(n)
		if s0>-.10 and s0<1.05 and s1<s0 and local_pos.y>-1.25 and local_pos.y<1.35:
			var on_plane=local_pos-n*s0
			# Outside the vehicle the feet are lower than the cabin floor; test the
			# door's horizontal span at its own vertical centre instead.
			var probe=Vector3(on_plane.x,info.origin.y+pt.rect.get_center().y,on_plane.z)
			var uv=face_uv(info,probe)
			if !pt.rect.grow(.12).has_point(uv):continue
			var cab=room_box("cabin")
			var entry=on_plane-n*.24
			entry.x=clampf(entry.x,cab.position.x+.22,cab.end.x-.22)
			entry.z=clampf(entry.z,cab.position.z+.22,cab.end.z-.22)
			entry.y=cab.position.y
			return {"enter":true,"q":entry,"room":"cabin","portal":pt}
	return {}

func floor_below(p:Vector3,room:String,head_y:float) -> float:
	var f=room_floor(room)
	# Structural floors and expanded platforms can carry the player.
	for s in structures:
		var d=structure_def(s.def)
		if d.get("axis","")!="y":continue
		var top=s.pos.y+s.size.y*.5
		if top<=head_y+.18 and top>f and absf(p.x-s.pos.x)<=s.size.x*.5 and absf(p.z-s.pos.z)<=s.size.z*.5:
			f=top
	for e in extensions:
		var d=ext_def(e)
		if d.get("type")!="attachment" or e.get("folded",true):continue
		if d.id!="platform_fold":continue
		var box=ext_box(e)
		if box.has_point(Vector3(p.x,p.y,p.z))==false:
			var top=box.end.y
			if top<=head_y+.18 and top>f and p.x>=box.position.x and p.x<=box.end.x and p.z>=box.position.z and p.z<=box.end.z:
				f=top
	return f

func inside_blocked(q:Vector3,room:String) -> bool:
	# Structure slabs can partition rooms; openings carved into cabin shell do not block.
	for s in structures:
		var b=AABB(s.pos-s.size*.5,s.size)
		if b.intersects(AABB(q-Vector3(.21,0,.21),Vector3(.42,1.75,.42))):return true
	return false

func height_at(q:Vector3) -> float:
	var f=0.
	if world and world.grid:f=world.grid.height_at(q)
	for e in extensions:
		var d=ext_def(e)
		if d.get("type")!="attachment" or e.get("folded",true):continue
		var box=ext_box(e)
		if q.x>=box.position.x and q.x<=box.end.x and q.z>=box.position.z and q.z<=box.end.z:
			f=maxf(f,box.end.y-inner_box().position.y)
	return f

# Roof step compatibility: player can walk on cabin roof and expanded modules.
func roof_step(q:Vector3,previous:Vector3,lift:float) -> Vector3:
	var ib=inner_box()
	var b=main_box()
	if absf(q.x)<=b.size.x*.5-.2 and q.z>=-.5 and q.z<=b.end.z-.2:
		return Vector3(q.x,b.end.y+.023+lift,q.z)
	for e in extensions:
		var d=ext_def(e)
		if d.get("type")!="attachment" or e.get("folded",true):continue
		if d.id=="platform_fold":continue
		var box=ext_box(e)
		if q.x>box.position.x and q.x<box.end.x and q.z>box.position.z and q.z<box.end.z:
			return Vector3(q.x,box.end.y+.023+lift,q.z)
	# allow bay roof
	for e in extensions:
		var d=ext_def(e)
		if d.get("type")!="attachment" or d.id!="bay_side":continue
		var box=ext_box(e)
		if q.x>box.position.x and q.x<box.end.x and q.z>box.position.z and q.z<box.end.z:
			return Vector3(q.x,box.end.y+.023+lift,q.z)
	return previous

func cabin_step(q:Vector3,previous:Vector3,through_door) -> Vector3:
	return q

# ---------------------------------------------------------------------------
# Editor queries / analytic picking against all mountable faces
# ---------------------------------------------------------------------------
func pick_face(origin:Vector3,dir:Vector3,max_dist:=999.) -> Dictionary:
	var best=null
	var best_t=max_dist
	# Main cabin outer faces
	for face in FACES:
		if face=="y-":continue
		var info=face_info("cabin",face)
		var hit=_ray_face(info,origin,dir)
		if hit and hit.t<best_t:
			best={"host":"cabin","face":face,"info":info,"at":hit.point,"uv":hit.uv,"t":hit.t,"kind":"cabin"}
			best_t=hit.t
	# Structure faces
	for s in structures:
		var axis=structure_def(s.def).get("axis","y")
		var faces=["y+","y-"] if axis=="y" else (["x+","x-"] if axis=="x" else ["z+","z-"])
		for face in faces:
			var info=_struct_face(s,face)
			var hit=_ray_face(info,origin,dir)
			if hit and hit.t<best_t:
				best={"host":s.uid,"face":face,"info":info,"at":info.origin+info.u_axis*hit.uv.x+info.v_axis*hit.uv.y,"uv":hit.uv,"t":hit.t,"kind":"structure"}
				best_t=hit.t
	# Attachment outer surfaces (outer roof/end/sides) for stacking platforms etc.
	for e in extensions:
		var d=ext_def(e)
		if d.get("type")!="attachment" or e.get("folded",true):continue
		var basis=ext_basis(e)
		var ec=ext_center(e)
		var size=d.size
		if d.id=="platform_fold":
			var info={"host":e.uid,"face":"up","normal":basis.y,"origin":ec+basis*Vector3(0,size.y*.5,0),
				"u_axis":basis.x,"v_axis":basis.z,"half_u":size.x*.5,"half_v":size.z*.5,"basis":basis}
			var hit=_ray_face(info,origin,dir)
			if hit and hit.t<best_t:
				best={"host":e.uid,"face":"up","info":info,"at":info.origin+info.u_axis*hit.uv.x+info.v_axis*hit.uv.y,"uv":hit.uv,"t":hit.t,"kind":"attachment","ext":e}
				best_t=hit.t
	return best if best else {}

func _ray_face(info:Dictionary,origin:Vector3,dir:Vector3) -> Variant:
	var n:Vector3=info.normal
	var den=dir.dot(n)
	if den>=-.0001:return null
	var t=((info.origin-origin).dot(n))/den
	if t<0.:return null
	var p=origin+dir*t
	var uv=face_uv(info,p)
	if absf(uv.x)>info.half_u+.001 or absf(uv.y)>info.half_v+.001:return null
	return {"t":t,"point":p,"uv":uv}

func snap_value(v:float,snap:float) -> float:
	return snappedf(v,snap) if snap>0. else v

func snap_face_uv(info:Dictionary,uv:Vector2,snap:float) -> Vector2:
	if snap<=0.:return uv
	var s=snap
	return Vector2(clampf(snappedf(uv.x,s),-info.half_u,info.half_u),clampf(snappedf(uv.y,s),-info.half_v,info.half_v))

# ---------------------------------------------------------------------------
# Detached component helpers (editor ground staging / group movement)
# ---------------------------------------------------------------------------
func extract_extension(uid:String) -> Dictionary:
	var e=get_extension(uid)
	if e.is_empty():return {}
	var data=e.duplicate(true)
	if grids.has(uid) and is_instance_valid(grids[uid]):data["grid_data"]=grids[uid].pack()
	extensions.erase(e)
	rebuild()
	return data

func restore_extension(data:Dictionary,host:String,face:String,uv:Vector2) -> Dictionary:
	# Instances detached from the vehicle keep their current dimensions (e.g. a
	# resized window); only a fresh warehouse instance falls back to def.size.
	var target_sz=Vector2.ZERO
	if data.has("w") and data.has("h"):
		target_sz=Vector2(float(data.w),float(data.h))
	var plan=plan_extension(str(data.get("def","")),host,face,uv,"",true,target_sz)
	if !plan.get("ok",false):return {"ok":false,"reason":plan.get("reason","无法安装")}
	var e=data.duplicate(true)
	var uid=String(e.get("uid",""))
	if uid=="" or !get_extension(uid).is_empty():
		uid="e%d"%next_extension
		next_extension+=1
	else:
		var n=int(uid.trim_prefix("e"))
		next_extension=maxi(next_extension,n+1)
	e.uid=uid
	e.host=host;e.face=face;e.u=plan.u;e.v=plan.v;e.w=plan.w;e.h=plan.h
	if plan.has("portal"):e.portal=plan.portal
	extensions.append(e)
	_apply_window_adjusts(plan.get("window_adjust",[]))
	_refresh_host(host,face)
	rebuild()
	return {"ok":true,"uid":uid}

func extract_structure(uid:String) -> Dictionary:
	var s=get_structure(uid)
	if s.is_empty():return {}
	var data=s.duplicate(true)
	structures.erase(s)
	rebuild()
	return data

func car_cabin_group_aabb() -> AABB:
	var box=AABB()
	var has=false
	if has_main():box=main_box();has=true
	for s in structures:
		var b=AABB(s.pos-s.size*.5,s.size)
		if !has:box=b;has=true
		else:box=box.merge(b)
	for e in extensions:
		if ext_def(e).get("type","")=="attachment":
			var b=ext_box(e)
			if !has:box=b;has=true
			else:box=box.merge(b)
	if car and car.cabin:
		for k in car.cabin.pieces.size():
			if car.cabin.pieces[k].placed:
				var b=car.cabin.piece_box(k)
				if !has:box=b;has=true
				else:box=box.merge(b)
	return box if has else AABB(Vector3(-1.4,.7,-1.1),Vector3(2.8,2.2,6.0))

func detach_cabin_snapshot() -> Dictionary:
	if !has_main():return {}
	var snap={
		"main":main_id,"main_hp":main_hp,"thermal":thermal.degrees,
		"structures":structures.duplicate(true),
		"extensions":[],
		"furniture":[]
	}
	for e in extensions:
		var d=e.duplicate(true)
		if grids.has(e.uid) and is_instance_valid(grids[e.uid]):d["grid_data"]=grids[e.uid].pack()
		snap.extensions.append(d)
	if car and car.cabin:snap.furniture=car.cabin.extract_placed_snapshot()
	main_id=""
	main_hp=0
	structures.clear()
	extensions.clear()
	zones.clear()
	rebuild()
	return snap

func restore_cabin_snapshot(snap:Dictionary) -> void:
	if snap.is_empty():return
	clear_cabin_to_warehouse(false)
	main_id=str(snap.get("main",""))
	main_hp=int(snap.get("main_hp",100))
	thermal.degrees=float(snap.get("thermal",22.))
	structures.clear()
	for row in snap.get("structures",[]):
		structures.append(row.duplicate(true))
		var n=int(String(row.uid).trim_prefix("s"))
		next_structure=maxi(next_structure,n+1)
	extensions.clear()
	for row in snap.get("extensions",[]):
		var e=row.duplicate(true)
		extensions.append(e)
		var n2=int(String(e.uid).trim_prefix("e"))
		next_extension=maxi(next_extension,n2+1)
	if car and car.cabin:car.cabin.restore_snapshot_pieces(snap.get("furniture",[]))
	var prev=syncing
	syncing=true
	rebuild()
	syncing=prev
	reweigh()

func dispose_cabin_snapshot(snap:Dictionary) -> void:
	if snap.is_empty():return
	if str(snap.get("main",""))!="":return_def(str(snap.main),int(snap.get("main_hp",100)))
	if car and car.cabin:car.cabin.dispose_snapshot_pieces(snap.get("furniture",[]))
	rebuild()

func clear_cabin_to_warehouse(do_rebuild:=true):
	if has_main():return_def(main_id,main_hp)
	main_id=""
	main_hp=0
	structures.clear()
	for e in extensions:return_def(e.def,e.hp)
	extensions.clear()
	zones.clear()
	if car and car.cabin:car.cabin.send_all_to_warehouse()
	if do_rebuild:rebuild()
	reweigh()

# ---------------------------------------------------------------------------
# Persistence / network
# ---------------------------------------------------------------------------
func pack() -> Dictionary:
	var struct_rows=[]
	for s in structures:
		struct_rows.append([s.uid,s.def,s.pos.x,s.pos.y,s.pos.z,s.size.x,s.size.y,s.size.z])
	var ext_rows=[]
	for e in extensions:
		var grid=grids.get(e.uid,null)
		var gdata=Array(e.get("grid_data",PackedByteArray()))
		if grid and is_instance_valid(grid):gdata=Array(grid.pack())
		ext_rows.append({"uid":e.uid,"def":e.def,"host":e.host,"face":e.face,
			"u":e.u,"v":e.v,"w":e.w,"h":e.h,"open":e.get("open",false),
			"folded":e.get("folded",false),"hp":e.hp,"grid":gdata,
			"portal":[e.portal.position.x,e.portal.position.y,e.portal.size.x,e.portal.size.y] if e.has("portal") else []})
	var inv_rows=[]
	var item_rows=[]
	for id in inventory:inv_rows.append([id,int(inventory[id])])
	for id in inventory_items:
		var arr=[]
		for hp in inventory_items[id]:arr.append(int(hp))
		item_rows.append([id,arr])
	var zone_rows=[]
	for uid in zones:
		if is_instance_valid(zones[uid]):zone_rows.append([uid,zones[uid].degrees])
	var wflags=[];var wstock=[]
	if car:
		for key in car.SLOTS:wflags.append(bool(car.wheel_installed.get(key,false)))
		for t in car.wheel_stock:wstock.append(t.pack())
	return {
		"v":2,"main":main_id,"main_hp":main_hp,"next_s":next_structure,"next_e":next_extension,
		"structures":struct_rows,"extensions":ext_rows,"inventory":inv_rows,
		"inventory_items":item_rows,"zones":zone_rows,
		"wheels_installed":wflags,"wheel_stock":wstock,
		"cab_installed":car.cab_installed if car else true,
		"chassis_installed":car.chassis_installed if car else true,
		"fuel_tank_installed":car.fuel_tank_installed if car else true,
		"fuel_tank_pos":([car.fuel_tank_pos.x,car.fuel_tank_pos.y,car.fuel_tank_pos.z] if car else [.55,.50,1.55])
	}

func sync(data,restore=false):
	if !(data is Dictionary) or !data.has("main"):return
	# Preserve live cargo grid contents when a compatible grid survives.
	var old_grids={}
	for uid in grids:
		if is_instance_valid(grids[uid]):old_grids[uid]=grids[uid].pack()
	main_id=str(data.get("main","cabin_standard"))
	main_hp=int(data.get("main_hp",100))
	next_structure=int(data.get("next_s",1))
	next_extension=int(data.get("next_e",1))
	structures.clear()
	for row in data.get("structures",[]):
		structures.append({"uid":str(row[0]),"def":str(row[1]),
			"pos":Vector3(row[2],row[3],row[4]),"size":Vector3(row[5],row[6],row[7]),"hp":100})
	extensions.clear()
	for row in data.get("extensions",[]):
		var e={"uid":str(row.uid),"def":str(row.def),"host":str(row.host),"face":str(row.face),
			"u":float(row.u),"v":float(row.v),"w":float(row.w),"h":float(row.h),
			"open":bool(row.get("open",false)),"folded":bool(row.get("folded",false)),
			"hp":int(row.get("hp",100))}
		var pr=row.get("portal",[])
		if pr is Array and pr.size()==4:e.portal=Rect2(pr[0],pr[1],pr[2],pr[3])
		var gd=row.get("grid",[])
		if gd is Array and gd.size()>0:
			if old_grids.has(e.uid):
				var probe=PackedByteArray(gd)
				if old_grids[e.uid].size()==probe.size():e.grid_data=old_grids[e.uid];e.set_meta("keep_grid",true)
			if !e.has("grid_data"):e.grid_data=PackedByteArray(gd)
		extensions.append(e)
	inventory.clear()
	for row in data.get("inventory",[]):inventory[str(row[0])]=int(row[1])
	inventory_items.clear()
	if data.has("inventory_items"):
		for row in data.get("inventory_items",[]):
			var arr=[]
			for hp in row[1]:arr.append(int(hp))
			inventory_items[str(row[0])]=arr
	else:
		for id in inventory:
			var arr=[]
			for i in range(int(inventory[id])):arr.append(int(DB.extension(id).get("hp",100)))
			inventory_items[id]=arr
	for id in inventory:_sync_inv_count(id)
	zones.clear()
	for row in data.get("zones",[]):
		var z=Thermal.new();z.degrees=float(row[1]);zones[str(row[0])]=z
	var prev_sync=syncing
	syncing=true
	rebuild()
	syncing=prev_sync
	# Apply preserved cargo grid contents after grids are recreated.
	for uid in old_grids:
		if grids.has(uid) and is_instance_valid(grids[uid]):grids[uid].sync(old_grids[uid])
	if car and car.has_method("set_wheel_state"):
		car.set_wheel_state(data.get("wheels_installed",[true,true,true,true]),data.get("wheel_stock",[]),
			bool(data.get("cab_installed",true)),bool(data.get("chassis_installed",true)))
		if car.has_method("set_fuel_tank_installed"):
			var fp=data.get("fuel_tank_pos",[.55,.50,1.55])
			if fp is Array and fp.size()==3 and car.has_method("set_fuel_tank_pos"):
				car.fuel_tank_pos=Vector3(fp[0],fp[1],fp[2])
			car.set_fuel_tank_installed(bool(data.get("fuel_tank_installed",true)))
			if car.has_method("refresh_base_fit"):car.refresh_base_fit()
	reweigh()

# Compatibility helpers used by utility and UI
func extension_name(uid:String) -> String:
	var e=get_extension(uid)
	if e.is_empty():return ""
	return ext_def(e).get("name",e.def)

func extension_at_face_uv(host:String,face:String,uv:Vector2,radius:=.3) -> Dictionary:
	for e in extensions:
		if e.host!=host or e.face!=face:continue
		var r=Rect2(e.u-e.w*.5,e.v-e.h*.5,e.w,e.h)
		if r.grow(radius).has_point(uv):return e
	return {}

func paint_with_style(node:Node3D):
	pass
