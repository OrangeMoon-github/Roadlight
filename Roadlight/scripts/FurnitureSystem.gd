extends Node3D
## Furniture system (non-structural installables).
## Placement is computed against the real surfaces and collision geometry
## exported by RVBuild. Pieces may translate freely on a surface and rotate to
## any angle around the surface normal. No hard-coded cabin zones remain.
const DB=preload("res://scripts/Installables.gd")
const Art=preload("res://scripts/FurnitureArt.gd")
const Inventory=preload("res://scripts/Inventory.gd")
const Packing=preload("res://scripts/Packing.gd")
const FWork=preload("res://scripts/FurnitureWork.gd")
const G=preload("res://scripts/Geo.gd")

const LABEL=["木质岛台","单人床","暖光顶灯","循环风扇","电子温度计","折叠矮凳","短壁挂吊柜","长条吊柜","立式储物边柜","抽屉地柜","集成灶台","车载冰箱","简易太阳能板","布面遮阳篷","恒温风扇","装饰挂画","薄型冷机","光伏阵列","折叠靠椅","开放置物架","枪械改造台"]
const QUALITY=DB.QUALITY
const SIZE=[Vector3(.72,.92,1.62),Vector3(.92,.54,2.06),Vector3(.46,.15,.46),Vector3(.54,.26,.54),
	Vector3(.30,.22,.07),Vector3(.42,.44,.42),Vector3(1.34,.35,.46),Vector3(2.28,.35,.46),
	Vector3(.42,.50,.59),Vector3(1.03,.60,.44),Vector3(.72,.92,.64),Vector3(.58,.86,.53),
	Vector3(.74,.085,1.16),Vector3(2.19,.15,.13),Vector3(.54,.26,.54),Vector3(.63,.45,.05),
	Vector3(.72,.54,.25),Vector3(1.42,.095,1.06),Vector3(.46,.78,.50),Vector3(1.10,.62,.26),Vector3(1.08,1.19,.56)]
const ROT_STEP=TAU/24. # 15 degree steps: 24 positions cover 360 degrees

var car
var world
var build
var work=FWork.new()
var zone
var pieces=[]
var models=[]
var lockers={}
var STORAGE=[]
var selected=-1
var highlighted=-1
var ghost
var ghost_mat=StandardMaterial3D.new()
var outline=ShaderMaterial.new()
var _reflowing=false
var _models_root

func _ready():
	car=get_parent()
	world=car.get_parent()
	build=car.rig
	zone=build.thermal if build else null
	outline.shader=preload("res://shaders/outline.gdshader")
	reset()

func reset():
	if build and is_instance_valid(build):zone=build.thermal
	pieces.clear()
	lockers.clear()
	STORAGE.clear()
	if models:for m in models:
		if is_instance_valid(m):m.queue_free()
	models.clear()
	work.jobs.clear()
	for k in DB.furniture_count():
		var d=DB.furniture_def(k)
		pieces.append({
			"pos":Vector3.ZERO,"normal":Vector3.UP,"angle":0.,"basis":Basis.IDENTITY,
			"host":"","surface_key":"","placed":false,"on":false,
			"grade":d.get("grade",0),"hp":d.get("hp",80),"paid":false,"sold":false,
			"stored":true,"grounded":false,"attached_ext":"","moving":false
		})
		if d.has("locker"):
			lockers[k]=Inventory.new()
			STORAGE.append(k)
	if build:
		_place_defaults()
	_rebuild_models()

# ---------------------------------------------------------------------------
# Catalog / accessory helpers
# ---------------------------------------------------------------------------
func def_of(k:int) -> Dictionary:
	return DB.furniture_def(k)

func piece_box(k:int) -> AABB:
	var p=pieces[k]
	if !p.placed:return AABB()
	return _obb_aabb(p.pos,p.basis,SIZE[k]*.5)

func bounds(k:int,_pos=null,_rot=null) -> AABB:
	return piece_box(k)

static func _obb_aabb(center:Vector3,basis:Basis,half:Vector3) -> AABB:
	var lo=Vector3(INF,INF,INF)
	var hi=Vector3(-INF,-INF,-INF)
	for i in 8:
		var s=Vector3(half.x if i&1 else -half.x,half.y if i&2 else -half.y,half.z if i&4 else -half.z)
		var q=center+basis*s
		lo=lo.min(q);hi=hi.max(q)
	return AABB(lo,hi-lo)

static func _obb_overlap(c1:Vector3,b1:Basis,h1:Vector3,c2:Vector3,b2:Basis,h2:Vector3) -> bool:
	var axes=[b1.x,b1.y,b1.z,b2.x,b2.y,b2.z]
	for i in 3:
		for j in 3:axes.append(b1[i].cross(b2[j]))
	var d=c2-c1
	for axis in axes:
		if axis.length_squared()<.00000001:continue
		var a=axis.normalized()
		var r1=absf(b1.x.dot(a))*h1.x+absf(b1.y.dot(a))*h1.y+absf(b1.z.dot(a))*h1.z
		var r2=absf(b2.x.dot(a))*h2.x+absf(b2.y.dot(a))*h2.y+absf(b2.z.dot(a))*h2.z
		if absf(d.dot(a))>r1+r2-.012:return false
	return true

func _basis_for(surface:Dictionary,angle:float) -> Basis:
	var n:Vector3=surface.normal
	if absf(n.y)>.5:
		var y=n
		var x:Vector3=surface.u_axis.rotated(n,angle).normalized()
		var z=x.cross(y).normalized()
		return Basis(x,y,z)
	var z=n
	var y:Vector3=surface.v_axis.rotated(n,angle).normalized()
	var x=y.cross(z).normalized()
	return Basis(x,y,z)

func _uv_of_point(surface:Dictionary,p:Vector3) -> Vector2:
	var d=p-surface.origin
	return Vector2(d.dot(surface.u_axis),d.dot(surface.v_axis))

func _point_of_uv(surface:Dictionary,uv:Vector2) -> Vector3:
	return surface.origin+surface.u_axis*uv.x+surface.v_axis*uv.y

func _center_for(surface:Dictionary,uv:Vector2,basis:Basis,k:int) -> Vector3:
	var pt=_point_of_uv(surface,uv)
	var size=SIZE[k]
	var n:Vector3=surface.normal
	if absf(n.y)>.5:return pt+n*(size.y*.5)
	return pt+n*(size.z*.5)

# Half-extents of the piece's footprint projected onto a surface's u/v axes.
func _foot_extents(basis:Basis,half:Vector3,surface:Dictionary) -> Vector2:
	var u:Vector3=surface.u_axis
	var v:Vector3=surface.v_axis
	var eu=absf(u.dot(basis.x))*half.x+absf(u.dot(basis.y))*half.y+absf(u.dot(basis.z))*half.z
	var ev=absf(v.dot(basis.x))*half.x+absf(v.dot(basis.y))*half.y+absf(v.dot(basis.z))*half.z
	return Vector2(eu,ev)

func _surface_allowed(k:int,surface:Dictionary) -> bool:
	if surface.get("no_furniture",false):return false
	for tag in surface.mount_tags:
		if DB.furniture_fits_mount(k,tag):return true
	return false

func _holes_for_surface(surface:Dictionary) -> Array:
	var out=[]
	var host:String=surface.host
	if host=="cabin" or surface.host_kind=="structure":
		for row in build.host_openings(host,surface.face):
			var r:Rect2=row.rect
			var info=build.face_info(host,surface.face)
			if info.is_empty():continue
			var c=info.origin+info.u_axis*r.get_center().x+info.v_axis*r.get_center().y
			var uv=_uv_of_point(surface,c)
			# opening width is along horizontal tangent; map w/h to surface axes
			var wu=absf(info.u_axis.dot(surface.u_axis))
			var wv=absf(info.u_axis.dot(surface.v_axis))
			var hu=absf(info.v_axis.dot(surface.u_axis))
			var hv=absf(info.v_axis.dot(surface.v_axis))
			out.append(Rect2(uv.x-(r.size.x*wu+r.size.y*hu)*.5,uv.y-(r.size.x*wv+r.size.y*hv)*.5,
				r.size.x*wu+r.size.y*hu,r.size.x*wv+r.size.y*hv))
	return out

func _validate_at(k:int,surface:Dictionary,uv:Vector2,angle:float,ignore_self:=true) -> Dictionary:
	var d=DB.furniture_def(k)
	var size=SIZE[k]
	var half=size*.5
	if !_surface_allowed(k,surface):
		return {"ok":false,"reason":"不能安装在此表面"}
	var basis=_basis_for(surface,angle)
	var ext=_foot_extents(basis,half,surface)
	if ext.x*2.>surface.half_u*2.0001 or ext.y*2.>surface.half_v*2.0001:
		return {"ok":false,"reason":"安装面空间不足"}
	var clamped=Vector2(clampf(uv.x,-surface.half_u+ext.x,surface.half_u-ext.x),clampf(uv.y,-surface.half_v+ext.y,surface.half_v-ext.y))
	var center=_center_for(surface,clamped,basis,k)
	# Real opening cuts block furniture.
	var prect=Rect2(clamped.x-ext.x,clamped.y-ext.y,ext.x*2.,ext.y*2.)
	for hole in _holes_for_surface(surface):
		if prect.grow(-.015).intersects(hole):return {"ok":false,"reason":"被门窗开洞占用","uv":clamped,"pos":center,"basis":basis}
	# Real solid geometry collision.
	for sb in build.solid_boxes():
		var box:AABB=sb if sb is AABB else sb.box
		var sc=box.get_center()
		var sh=box.size*.5-Vector3.ONE*.018
		if sh.x<=0 or sh.y<=0 or sh.z<=0:continue
		if _obb_overlap(center,basis,half-Vector3.ONE*.008,sc,Basis.IDENTITY,sh):
			return {"ok":false,"reason":"与车体或结构碰撞","uv":clamped,"pos":center,"basis":basis}
	# Other installed furniture.
	for j in DB.furniture_count():
		if j==k:continue
		var o=pieces[j]
		if !o.placed:continue
		if _obb_overlap(center,basis,half-Vector3.ONE*.012,o.pos,o.basis,SIZE[j]*.5-Vector3.ONE*.012):
			return {"ok":false,"reason":"与"+DB.furniture_def(j).name+"重叠","uv":clamped,"pos":center,"basis":basis}
	# Loose cargo bodies inside the vehicle.
	if !world or !world.cargo:return {"ok":true,"reason":"","surface":surface,"uv":clamped,"pos":center,"basis":basis,"angle":angle,"tag":surface.mount_tags[0] if surface.mount_tags.size()>0 else ""}
	for body in world.cargo.goods.values():
		var kind=body.get_meta("kind")
		var csize=world.cargo.dimensions(kind)
		var bp=car.to_local(body.global_position)
		if _obb_overlap(center,basis,half-Vector3.ONE*.015,bp,Basis.IDENTITY,csize*.5):
			return {"ok":false,"reason":"有货物阻挡","uv":clamped,"pos":center,"basis":basis}
	return {"ok":true,"reason":"","surface":surface,"uv":clamped,"pos":center,"basis":basis,"angle":angle,"tag":surface.mount_tags[0] if surface.mount_tags.size()>0 else ""}

func _ray_surface(origin:Vector3,dir:Vector3,reach:float,k:int) -> Dictionary:
	var best={}
	var best_t=reach
	var first_blocked={}
	for surface in build.surfaces():
		if surface.get("no_furniture",false):continue
		var n:Vector3=surface.normal
		var den=dir.dot(n)
		if den>=-.0001:continue
		var t=(surface.origin-origin).dot(n)/den
		if t<0. or t>reach:continue
		var pt=origin+dir*t
		var uv=_uv_of_point(surface,pt)
		if absf(uv.x)>surface.half_u+.001 or absf(uv.y)>surface.half_v+.001:continue
		if t<best_t:
			var allowed=_surface_allowed(k,surface)
			if allowed:
				best={"surface":surface,"at":pt,"uv":uv,"t":t}
				best_t=t
			elif first_blocked.is_empty() or t<first_blocked.t:
				first_blocked={"surface":surface,"at":pt,"uv":uv,"t":t}
	if best.is_empty() and !first_blocked.is_empty():
		return {"blocked":true,"reason":"该"+_surface_name(first_blocked.surface)+"不能安装"+DB.furniture_def(k).name,"surface":first_blocked.surface,"at":first_blocked.at,"uv":first_blocked.uv}
	return best

func _surface_name(surface:Dictionary) -> String:
	for tag in surface.mount_tags:
		if DB.MOUNT_LABELS.has(tag):return DB.MOUNT_LABELS[tag]
	return "表面"

func candidate(p,k:int) -> Dictionary:
	if k<0 or k>=DB.furniture_count():return {}
	if !build:return {}
	var eye=car.to_local(p.eye())
	var dir=car.global_basis.inverse()*p.aim()
	var hit=_ray_surface(eye,dir,(1.9 if p.inside else 3.6),k)
	if hit.is_empty():return {}
	if hit.get("blocked",false):
		return {"ok":false,"reason":hit.reason,"surface":hit.surface,"pos":hit.at,"uv":hit.uv}
	var val=_validate_at(k,hit.surface,hit.uv,float(p.place_rot))
	if !val.get("ok",false):
		val["surface"]=hit.surface
	return val

func _find_surface(key:String) -> Dictionary:
	for s in build.surfaces():
		if s.key==key:return s
	return {}

func _uv_near(surface:Dictionary,world_pos:Vector3) -> Vector2:
	var rel=world_pos-surface.origin
	return Vector2(rel.dot(surface.u_axis),rel.dot(surface.v_axis))

# ---------------------------------------------------------------------------
# Default layout & models
# ---------------------------------------------------------------------------
func _place_defaults():
	var placed_indices=[0,1,2,3,4,6,10,11,12]
	# Position by surface coordinates (vehicle local points are projected onto
	# the surface, so a different main cabin template still adapts them).
	var wants={
		0:{"surface":"cabin:floor","at":Vector3(1.04,.72,1.02),"angle":0.},
		1:{"surface":"cabin:floor","at":Vector3(-.62,.72,4.08),"angle":0.},
		10:{"surface":"cabin:floor","at":Vector3(1.05,.72,2.42),"angle":0.},
		11:{"surface":"cabin:floor","at":Vector3(-1.08,.72,.52),"angle":0.},
		2:{"surface":"cabin:ceiling","at":Vector3(.1,2.86,2.15),"angle":0.},
		3:{"surface":"cabin:x+","at":Vector3(1.44,2.28,4.55),"angle":0.},
		4:{"surface":"cabin:x+","at":Vector3(1.44,2.05,1.15),"angle":0.},
		6:{"surface":"cabin:x-","at":Vector3(-1.44,2.24,1.75),"angle":0.},
		12:{"surface":"cabin:out:y+","at":Vector3(-.25,2.92,1.35),"angle":0.}
	}
	for k in placed_indices:
		var w=wants.get(k,{})
		if w.is_empty():continue
		var s=_find_surface(w.surface)
		if s.is_empty():continue
		var uv=_uv_near(s,w.at)
		var val=_validate_at(k,s,uv,float(w.angle),true)
		if val.get("ok",false):
			_apply_piece(k,val)
		else:
			# Try nearby offsets before leaving it in the warehouse.
			var ok=false
			for r in [.25,.5,.8,1.2]:
				for a in 8:
					var q=uv+Vector2(cos(a*TAU/8.),sin(a*TAU/8.))*r
					var v2=_validate_at(k,s,q,float(w.angle),true)
					if v2.get("ok",false):
						_apply_piece(k,v2)
						ok=true
						break
				if ok:break

func _apply_piece(k:int,val:Dictionary):
	var p=pieces[k]
	var surface:Dictionary=val.surface
	p.pos=val.pos
	p.basis=val.basis
	p.normal=surface.normal
	p.angle=float(val.angle)
	p.host=surface.host
	p.surface_key=surface.key
	p.attached_ext=surface.get("ext_uid","")
	p.moving=surface.get("moving",false)
	p.placed=true
	p.stored=false
	p.on=false
	if k in [2]:p.on=true

func _rebuild_models():
	if _models_root and is_instance_valid(_models_root):_models_root.queue_free()
	_models_root=G.group(self)
	models.clear()
	for k in DB.furniture_count():
		models.append(null)
		if pieces[k].placed:_make_model(k)
	_refresh_ghost()

func _make_model(k:int):
	if models[k] and is_instance_valid(models[k]):
		models[k].queue_free()
	var p=pieces[k]
	var n=Node3D.new()
	_models_root.add_child(n)
	n.transform=Transform3D(p.basis,p.pos)
	Art.build(k,n,DB.furniture_def(k),p.normal)
	n.set_meta("furn_k",k)
	models[k]=n
	_refresh_piece_visual(k)

func _refresh_piece_visual(k:int):
	var p=pieces[k]
	var d=DB.furniture_def(k)
	var m=models[k]
	if !m or !is_instance_valid(m):
		if p.placed:_make_model(k)
		return
	m.visible=p.placed
	if not p.placed:return
	m.transform=Transform3D(p.basis,p.pos)
	if d.has("interact"):
		if d.interact=="lamp":
			var light=m.find_child("Light",true,false)
			if light:light.visible=p.on and p.hp>0
			var bulbs:Array=m.find_children("Bulb*","MeshInstance3D",true,false)
			for bulb in bulbs:
				if bulb.material_override:
					bulb.material_override.emission_enabled=p.on and p.hp>0
		elif d.interact=="awning":
			var sail=m.find_child("Sail",true,false)
			if sail:sail.scale.x=.04 if !p.on else 1.
		elif d.interact=="lamp" or d.interact=="fan" or d.interact=="cooler":
			pass
	# Outline when selected in inspection/hammer
	for node in m.find_children("*","MeshInstance3D",true,false):
		node.material_overlay=outline if k==highlighted else null

func refresh(k:int):
	if pieces[k].placed:
		if !models[k] or !is_instance_valid(models[k]):_make_model(k)
		else:_refresh_piece_visual(k)
	elif models[k] and is_instance_valid(models[k]):
		models[k].queue_free()
		models[k]=null

func _refresh_ghost():
	if !ghost:
		ghost=G.box(self,Vector3.ZERO,Vector3.ONE,"75ecbb")
		ghost_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost.material_override=ghost_mat
		ghost.cast_shadow=0
	ghost.hide()

# ---------------------------------------------------------------------------
# Hit testing / cards / interaction
# ---------------------------------------------------------------------------
func _ray_obb(origin:Vector3,dir:Vector3,center:Vector3,basis:Basis,half:Vector3) -> float:
	var o=basis.inverse()*(origin-center)
	var d=basis.inverse()*dir
	var tmin=-INF
	var tmax=INF
	for i in 3:
		if absf(d[i])<.00001:
			if absf(o[i])>half[i]:return -1.
		else:
			var t1=(-half[i]-o[i])/d[i]
			var t2=(half[i]-o[i])/d[i]
			if t1>t2:
				var tmp=t1;t1=t2;t2=tmp
			tmin=maxf(tmin,t1);tmax=minf(tmax,t2)
			if tmin>tmax:return -1.
	return tmin if tmin>0. else tmax if tmax>0. else -1.

func hit(p) -> int:
	if p.driving():return -1
	var eye=car.to_local(p.eye())
	var dir=car.global_basis.inverse()*p.aim()
	var best=-1
	var best_t=3.65
	for k in DB.furniture_count():
		var q=pieces[k]
		if !q.placed:continue
		var t=_ray_obb(eye,dir,q.pos,q.basis,SIZE[k]*.5)
		if t>0. and t<best_t:
			best_t=t;best=k
	return best

func blocked(q:Vector3) -> bool:
	var pb=AABB(q-Vector3(.21,0,.21),Vector3(.42,1.75,.42))
	var pc=pb.get_center()
	var ph=pb.size*.5
	for k in DB.furniture_count():
		var p=pieces[k]
		if !p.placed:continue
		if _obb_overlap(p.pos,p.basis,SIZE[k]*.5,pc,Basis.IDENTITY,ph):return true
	return false

func piece_hit_distance(p,k:int) -> float:
	var eye=car.to_local(p.eye())
	var dir=car.global_basis.inverse()*p.aim()
	return _ray_obb(eye,dir,pieces[k].pos,pieces[k].basis,SIZE[k]*.5)

func region_of_piece(k:int) -> String:
	var p=pieces[k]
	if !p.placed:return ""
	var d=DB.furniture_def(k)
	if p.attached_ext!="" and p.attached_ext!="cabin":
		if build.is_room_open(p.attached_ext):return p.attached_ext
	if d.has("interact") and d.interact=="cooler":
		var probe=p.pos-p.normal*(SIZE[k].z*.5+.12)
		var r=build.room_key_at(probe)
		if r!="":return r
		return "cabin"
	var r2=build.room_key_at(p.pos-p.normal*(SIZE[k].z*.5+.08))
	if r2!="":return r2
	if p.surface_key.begins_with("cabin:"):return "cabin"
	if p.attached_ext!="" and build.is_room_open(p.attached_ext):return p.attached_ext
	return "cabin"

func region_effects(region:String) -> Dictionary:
	var cool=0.
	var heat=0.
	var fan_active=false
	var util=world.utility if world else null
	for k in DB.furniture_count():
		var p=pieces[k]
		if !p.placed or p.hp<=0:continue
		var d=DB.furniture_def(k)
		if region_of_piece(k)!=region:continue
		var act=d.get("interact","")
		if act=="cook":
			if util and !util.jobs.is_empty():heat+=d.get("heat",0.)
		elif act in ["fan","cooler"]:
			if p.on:
				cool=maxf(cool,d.get("cool",0.))
				fan_active=true
	return {"heat":heat,"cool":cool,"fan":fan_active}

func temperature_of_region(region:String) -> float:
	if region=="cabin" or region=="":return build.thermal.degrees if build else 22.
	if build.zones.has(region) and is_instance_valid(build.zones[region]):return build.zones[region].degrees
	return build.thermal.degrees

func mask_of_region(region:String) -> String:
	return "车外" if region=="" else "侧挂货舱" if region!="cabin" else "主舱"

func reading(k=4) -> String:
	if k<0 or !pieces[k].placed:return "—"
	var r=region_of_piece(k)
	return mask_of_region(r)+"    %.1f °C"%temperature_of_region(r)

func drawer(p,k:int) -> bool:
	return k>=0 and k in lockers and pieces[k].placed

func interaction(p,k:int) -> String:
	var d=DB.furniture_def(k)
	if d.get("interact","")=="sleep":return "睡觉"
	if d.has("locker"):return "打开储物柜"
	match d.get("interact",""):
		"sleep":return "睡觉"
		"lamp":return "关灯" if pieces[k].on else "开灯"
		"fan":return "关风扇" if pieces[k].on else "开风扇"
		"gunsmith":return "改造土豆发射器"
		"cook":return "烹饪"
		"thermometer":return "读取温度"
		"cooler":return "关冷机" if pieces[k].on else "开冷机"
		"awning":return "收起遮阳篷" if pieces[k].on else "展开遮阳篷"
	return d.get("desc","")

func inspect_piece(k:int) -> Dictionary:
	var p=pieces[k]
	var d=DB.furniture_def(k)
	var state="完好"
	var electric=d.has("watts") or d.has("generate")
	if pieces[k].placed:
		if electric:
			var pw=world.utility.powered(k)
			var running=p.on or (d.get("interact","")=="cook" and !world.utility.jobs.is_empty())
			state="未通电" if !pw else "运行" if running else "待机"
		else:
			state="已展开" if p.on and d.get("interact","")=="awning" else "已收起" if d.get("interact","")=="awning" else "运行"
		if d.has("interact") and d.interact=="thermometer":state=reading(k)
	if !p.placed:state="仓库"
	if !p.hp:state="已损坏"
	var rows=[" · ".join(d.roles)+"    /    "+DB.mount_text(k),
		"%d kg     耐久 %d / %d     %s号箱"%[d.kg,p.hp,d.hp,DB.CRATE_SIZE_TEXT[d.crate]]]
	if electric:
		if d.has("watts"):rows.append("需要通电  ·  能耗 %d W"%d.watts)
		if d.has("generate"):rows.append("接入生活电源  ·  发电 %d W"%int(d.generate))
	if d.has("tags"):rows.append(" · ".join(d.tags))
	rows.append(d.desc)
	rows.append("状态   "+state)
	return {"title":d.name,"grade":QUALITY[clampi(p.grade,0,3)],"tint":Color(DB.FURNITURE[k].get("color","78c6b1")),"rows":rows,"info":state,"mount":rows[0]}

# ---------------------------------------------------------------------------
# Actions (hammer installation/removal driven by FurnitureWork)
# ---------------------------------------------------------------------------
func cycle(p,direction=1):
	for j in DB.furniture_count():
		p.plan=posmod(p.plan+direction,DB.furniture_count())
		if p.plan<0:continue
		var q=pieces[p.plan]
		if !q.placed and !q.sold and !q.get("grounded",false) and !Packing.boxed(self,p.plan):return
	p.plan=-1

func action(p,act):
	var k=hit(p)
	if p.hammer:
		if act=="rotate":
			p.place_rot=fposmod(float(p.place_rot)+ROT_STEP,TAU)
			return
		if act in ["next","prev"]:
			cycle(p,1 if act=="next" else -1)
			return
		if act in ["throw"]:
			p.plan=-1
			return
		if act=="use" and p.plan>=0:
			work.begin(p,work.INSTALL,p.plan,act)
		elif act=="grab" and p.plan>=0:
			work.begin(p,work.INSTALL,p.plan,act)
		elif act=="grab" and k>=0:
			work.begin(p,work.REMOVE,k,act)
		return
	if k<0 or act not in ["grab","use"]:return
	var q=pieces[k]
	if !q.hp:
		world.note(p,"家具损坏 · V 装备焊枪")
		return
	var d=DB.furniture_def(k)
	if d.get("interact","")=="sleep":
		if act=="grab":
			# left click on the bed still opens its under-bed storage drawer
			if d.has("locker"):world.open_storage(p,k)
			return
		for other in world.players.values():
			if other.sleeping:return
		p.sleeping=true
		p.bed_return=p.offset
		p.offset=q.pos+Vector3.UP*(SIZE[k].y*.5+.04)
		p.update_pose()
		return
	if d.has("locker"):
		world.open_storage(p,k)
		return
	match d.get("interact",""):
		"sleep":
			pass
		"gunsmith":
			if act=="use" and p.peer==multiplayer.get_unique_id():world.open_bench(p,k)
		"thermometer":
			world.note(p,reading(k))
		"awn":
			pass
		"awning","cook","cooler","lamp","fan":
			world.note(p,world.utility.operation(p,k))
		_:
			world.note(p,d.desc)

# ---------------------------------------------------------------------------
# Work completion (called by FurnitureWork)
# ---------------------------------------------------------------------------
func install_piece(p,k:int,spot:Dictionary) -> bool:
	if k<0 or k>=DB.furniture_count():return false
	var q=pieces[k]
	if q.placed or q.sold or Packing.boxed(self,k):return false
	var ang=float(spot.get("angle",q.angle))
	var val=_validate_at(k,spot.surface,spot.uv,ang,true)
	if !val.get("ok",false):return false
	_apply_piece(k,val)
	# Prefer explicit surface key from candidate
	q.surface_key=spot.surface.key
	q.host=spot.surface.host
	q.attached_ext=spot.surface.get("ext_uid","")
	q.moving=spot.surface.get("moving",false)
	_make_model(k)
	p.plan=-1
	world.note(p,DB.furniture_def(k).name+" 已安装")
	build.reweigh()
	return true

func remove_piece(p,k:int) -> bool:
	var q=pieces[k]
	if !q.placed:return false
	if !Packing.pack(self,k,p):return false
	q.placed=false;q.on=false;q.stored=true;q.attached_ext="";q.moving=false
	if q.pos!=Vector3.ZERO:pass
	if world.utility:world.utility.disconnect_device(k)
	if models[k] and is_instance_valid(models[k]):
		models[k].queue_free();models[k]=null
	world.note(p,DB.furniture_def(k).name+" 已打包 · 对准箱子用小锤按 E 拆包")
	build.reweigh()
	return true

func damage(k:int,amount:int):
	if k<0 or k>=DB.furniture_count():return
	var p=pieces[k]
	p.hp=maxi(0,p.hp-maxi(0,amount))
	if !p.hp:
		p.on=false
		if world.utility:world.utility.disconnect_device(k)
		_refresh_piece_visual(k)

func finish_work(p,k,spot):
	pass

# ---------------------------------------------------------------------------
# God-view furniture editor helpers (drag from warehouse / detach / install)
# ---------------------------------------------------------------------------
func editor_available(k:int) -> bool:
	if k<0 or k>=pieces.size():return false
	var p=pieces[k]
	if p.placed or p.sold or p.get("grounded",false):return false
	if !p.get("stored",true):return false
	if Packing.boxed(self,k):return false
	return true

func editor_piece_state(k:int) -> Dictionary:
	if k<0 or k>=pieces.size():return {}
	return pieces[k]

func editor_detach(k:int) -> Dictionary:
	if k<0 or k>=pieces.size():return {}
	var p=pieces[k]
	if !p.placed:return {}
	var snap=p.duplicate(true)
	p.placed=false
	p.on=false
	p.attached_ext=""
	p.moving=false
	if models[k] and is_instance_valid(models[k]):
		models[k].queue_free()
		models[k]=null
	build.reweigh()
	return {"k":k,"state":snap,"from_installed":true}

func editor_restore_detached(data:Dictionary) -> bool:
	var k=int(data.get("k",-1))
	if k<0 or k>=pieces.size():return false
	var st=data.get("state",{})
	if !(st is Dictionary) or st.is_empty():return false
	var p=pieces[k]
	for key in st:p[key]=st[key]
	p.placed=true
	p.stored=false
	p.grounded=false
	if models[k]==null or !is_instance_valid(models[k]):_make_model(k)
	else:_refresh_piece_visual(k)
	build.reweigh()
	return true

func editor_install(data:Dictionary,surface:Dictionary,uv:Vector2,angle:float) -> Dictionary:
	var k=int(data.get("k",-1))
	if k<0 or k>=pieces.size():return {"ok":false,"reason":"未知家具"}
	var p=pieces[k]
	if p.sold:return {"ok":false,"reason":"该家具已出售"}
	if p.placed:return {"ok":false,"reason":"该家具已安装"}
	var val=_validate_at(k,surface,uv,angle,true)
	if !val.get("ok",false):return {"ok":false,"reason":val.get("reason","无法安装")}
	var keep_on=p.on
	var from_inst=bool(data.get("from_installed",false))
	if from_inst:
		var st=data.get("state",{})
		if st is Dictionary:
			keep_on=bool(st.get("on",keep_on))
			p.hp=int(st.get("hp",p.hp))
			p.grade=int(st.get("grade",p.grade))
			p.paid=bool(st.get("paid",p.paid))
	_apply_piece(k,val)
	p.surface_key=surface.key
	p.host=surface.host
	p.attached_ext=surface.get("ext_uid","")
	p.moving=surface.get("moving",false)
	p.stored=false
	p.grounded=false
	if from_inst:p.on=keep_on
	if models[k]==null or !is_instance_valid(models[k]):_make_model(k)
	else:_refresh_piece_visual(k)
	build.reweigh()
	return {"ok":true,"k":k,"val":val}

func editor_store(k:int) -> Dictionary:
	if k<0 or k>=pieces.size():return {"ok":false,"reason":"未知家具"}
	var p=pieces[k]
	if p.sold:return {"ok":false,"reason":"该家具已出售"}
	_warehouse(k)
	p.grounded=false
	p.placed=false
	p.stored=true
	build.reweigh()
	return {"ok":true,"k":k}

func editor_stage_ground(k:int) -> void:
	if k<0 or k>=pieces.size():return
	var p=pieces[k]
	p.placed=false
	p.stored=false
	p.grounded=true
	p.on=false
	p.attached_ext=""
	p.moving=false
	if models[k] and is_instance_valid(models[k]):
		models[k].queue_free()
		models[k]=null
	build.reweigh()

# ---------------------------------------------------------------------------
# Packing helper used by Packing.gd
# ---------------------------------------------------------------------------
func drop_position_for_crate(k:int) -> Vector3:
	var q=pieces[k]
	var pos=q.pos
	if q.placed and q.normal.y>.5:pos.y+=SIZE[k].y*.5+.35
	elif q.placed:pos+=q.normal*.45
	# Clamp inside the main cabin so the parcel is recoverable.
	var ib=build.inner_box()
	if ib.has_point(pos)==false:
		pos.x=clampf(pos.x,ib.position.x+.3,ib.end.x-.3)
		pos.z=clampf(pos.z,ib.position.z+.3,ib.end.z-.3)
		pos.y=maxf(pos.y,ib.position.y+.45)
	return car.to_global(pos)

func mass_entries() -> Array:
	var out=[]
	for k in DB.furniture_count():
		var p=pieces[k]
		if p.placed:
			out.append([DB.furniture_def(k).kg,p.pos])
	return out

func total_mass() -> float:
	var m=0.
	for k in DB.furniture_count():
		if pieces[k].placed:m+=DB.furniture_def(k).kg
	return m

# ---------------------------------------------------------------------------
# Adaptive reflow (main cabin replacement / structural edits / extension fold)
# ---------------------------------------------------------------------------
func _still_valid(k:int) -> Dictionary:
	var p=pieces[k]
	if !p.placed:return {"ok":true}
	var surface=_find_surface(p.surface_key)
	if surface.is_empty():return {"ok":false}
	var uv=_uv_of_point(surface,p.pos)
	# verify the piece's exact transform is still supported by this surface
	var basis=_basis_for(surface,p.angle)
	var ext=_foot_extents(basis,SIZE[k]*.5,surface)
	if absf(uv.x)+ext.x>surface.half_u+.02 or absf(uv.y)+ext.y>surface.half_v+.02:return {"ok":false}
	var val=_validate_at(k,surface,uv,p.angle,true)
	if val.get("ok",false) and val.pos.distance_to(p.pos)<.08:return val
	return {"ok":false}

func _surfaces_sorted_by_distance(target:Vector3,angle_old:float,k:int) -> Array:
	var list=[]
	for s in build.surfaces():
		if !_surface_allowed(k,s):continue
		var uv=_uv_of_point(s,target)
		var cl=Vector2(clampf(uv.x,-s.half_u,s.half_u),clampf(uv.y,-s.half_v,s.half_v))
		var p=_point_of_uv(s,cl)
		var d=p.distance_to(target)
		var same=0 if s.key==pieces[k].surface_key else 1
		list.append({"s":s,"uv":uv,"d":d,"same":same})
	list.sort_custom(func(a,b):return (a.same*.35+a.d)<(b.same*.35+b.d))
	return list

func reflow_piece(k:int) -> bool:
	var p=pieces[k]
	if !p.placed:return false
	if _reflowing:return false
	_reflowing=true
	var old_pos=p.pos
	var old_angle=p.angle
	var candidates=_surfaces_sorted_by_distance(old_pos,old_angle,k)
	var placed=false
	for row in candidates:
		var s:Dictionary=row.s
		var base_uv:Vector2=row.uv
		# Try the projected point first, then a spiral of nearby positions.
		for r in [0.,.18,.35,.55,.8,1.1]:
			var steps=1 if r==0. else 8
			for a in steps:
				var off=Vector2.ZERO if r==0. else Vector2(cos(a*TAU/steps),sin(a*TAU/steps))*r
				var val=_validate_at(k,s,base_uv+off,old_angle,true)
				if val.get("ok",false):
					_apply_piece(k,val)
					p.surface_key=s.key;p.host=s.host;p.attached_ext=s.get("ext_uid","");p.moving=s.get("moving",false)
					_make_model(k)
					placed=true
					break
			if placed:break
		if placed:break
	if !placed:
		_warehouse(k)
	else:
		build.reweigh()
	_reflowing=false
	return placed

func _warehouse(k:int):
	# Move a furniture serial into the furniture warehouse. Condition, quality
	# and locker contents are preserved.
	var p=pieces[k]
	p.placed=false
	p.on=false
	p.stored=true
	p.attached_ext=""
	p.moving=false
	if world and world.utility:world.utility.disconnect_device(k)
	if models[k] and is_instance_valid(models[k]):
		models[k].queue_free()
		models[k]=null

func on_geometry_changed():
	if _reflowing:return
	_reflowing=true
	var moved=false
	for k in DB.furniture_count():
		if !pieces[k].placed:continue
		var v=_still_valid(k)
		if v.get("ok",false):
			# refresh host references if surface key changed
			pieces[k].surface_key=v.surface.key
			pieces[k].host=v.surface.host
			continue
		_reflowing=false
		reflow_piece(k)
		_reflowing=true
		moved=true
	for k in DB.furniture_count():
		if pieces[k].placed and models[k]==null:_make_model(k)
	_reflowing=false
	if moved:build.reweigh()

func on_shell_changed():
	on_geometry_changed()

func on_host_removed(host:String):
	for k in DB.furniture_count():
		if pieces[k].placed and (pieces[k].host==host or pieces[k].surface_key.begins_with("struct:"+host)):
			reflow_piece(k)

func on_extension_removed(uid:String):
	for k in DB.furniture_count():
		if pieces[k].placed and (pieces[k].attached_ext==uid or pieces[k].surface_key.begins_with("ext:"+uid)):
			reflow_piece(k)

func translate_attached(uid:String,delta:Vector3):
	for k in DB.furniture_count():
		var p=pieces[k]
		if p.placed and p.attached_ext==uid:
			p.pos+=delta
			if models[k] and is_instance_valid(models[k]):models[k].position=p.pos
	build.reweigh()

func can_translate_attached(uid:String,delta:Vector3) -> bool:
	for k in DB.furniture_count():
		var p=pieces[k]
		if !p.placed or p.attached_ext!=uid:continue
		var np=p.pos+delta
		var half=SIZE[k]*.5
		for sb in build.solid_boxes():
			var box:AABB=sb
			if _obb_overlap(np,p.basis,half-Vector3.ONE*.015,box.get_center(),Basis.IDENTITY,box.size*.5-Vector3.ONE*.02):
				return false
		for j in DB.furniture_count():
			if j==k or !pieces[j].placed:continue
			var o=pieces[j]
			if o.attached_ext==uid:continue
			if _obb_overlap(np,p.basis,half-Vector3.ONE*.015,o.pos,o.basis,SIZE[j]*.5-Vector3.ONE*.015):return false
		# new host room must exist
		if !build.is_room_open(uid):return false
	return true

# ---------------------------------------------------------------------------
# Power / climate / lockers / ticks
# ---------------------------------------------------------------------------
func _auto_controls():
	for k in DB.furniture_count():
		var p=pieces[k]
		if !p.placed:continue
		var d=DB.furniture_def(k)
		if !d.has("watts"):
			p.on=false if p.on and !world.utility.powered(k) else p.on
			continue
		var pw=world.utility.powered(k)
		if d.has("start"):
			if pw:
				var temp=temperature_of_region(region_of_piece(k))
				if temp>d.start and !p.on:
					p.on=true;_refresh_piece_visual(k)
				if temp<d.stop and p.on:
					p.on=false;_refresh_piece_visual(k)
		if p.on and !pw:
			p.on=false
			_refresh_piece_visual(k)

func tick(dt,grid=null):
	if !build:return
	_auto_controls()
	# Rotors / fans / awning / thermometer
	for k in DB.furniture_count():
		var p=pieces[k]
		if !p.placed:continue
		var d=DB.furniture_def(k)
		var m=models[k]
		if !m or !is_instance_valid(m):continue
		var act=d.get("interact","")
		if act=="fan":
			var rotor=m.find_child("Rotor",true,false)
			if rotor and p.on and p.hp>0:rotor.rotation.z+=dt*14.
		elif act=="awning":
			var sail=m.find_child("Sail",true,false)
			if sail:sail.scale.x=move_toward(sail.scale.x,1. if p.on else .04,dt*.9)
		elif act=="thermometer":
			var deg=m.find_child("Degrees",true,false)
			if deg:
				# GLB models keep Degrees as an anchor node with the readout below it.
				var lbl:Array=[deg] if deg is Label3D else deg.find_children("*","Label3D",true,false)
				for t in lbl:t.text=("—" if !p.hp else "%.1f°C"%temperature_of_region(region_of_piece(k)))
	# Chilled / normal lockers spoil food
	for k in STORAGE:
		var chilled=k==11 and pieces[k].placed and pieces[k].on and world.utility.powered(k)
		lockers[k].perish(dt,chilled)

func environment_at(k:int) -> Dictionary:
	var r=region_of_piece(k) if k>=0 and k<DB.furniture_count() and pieces[k].placed else "cabin"
	if r=="" or r=="exterior":return {"temperature":build.outdoor() if build else 22.,"humidity":0.}
	return {"temperature":temperature_of_region(r),"humidity":0.}

func wet(k:int) -> bool:
	return environment_at(k).get("humidity",0.)>=.7

func describe(p,ui):
	if ghost:ghost.hide()
	highlighted=-1
	if p.sleeping or p.climb!=0.:
		if p.sleeping:
			if world!=null and world.sleep_skip_active:
				ui.detail.text="睡眠中… 正在快进时间"
				ui.bottom.text="睡眠中"
			else:
				ui.detail.text="床上休息 · E 选择睡醒时间   Q 起身"
				ui.bottom.text="E 睡觉（选择睡醒时间）   Q 起身"
		else:
			ui.detail.text="攀爬中";ui.bottom.text="正在穿过天窗"
		ui.inspector.clear()
		return
	if p.held>=0 or p.driving():
		ui.inspector.clear()
		return
	var k=ui.inspector.cabin_focus
	if p.hammer:
		ui.bottom.text="长按左键 拆装   ← → 选家具   R 旋转 15°   长按 E 安装   H 收锤"
		ui.detail.text="小锤 · 拆除模式" if p.plan<0 else ""
		if p.plan>=0:
			var spot=candidate(p,p.plan)
			ui.detail.text=LABEL[p.plan]+"  /  "+DB.mount_text(p.plan)
			if !spot.is_empty():
				if spot.get("surface",{}).size()>0:
					var sz=SIZE[p.plan]
					var c=spot.get("pos",Vector3.ZERO)
					var b=spot.get("basis",Basis.IDENTITY)
					_show_ghost(c,b,sz,spot.get("ok",false))
				if !spot.get("ok",false):ui.detail.text+="   ·   "+spot.get("reason","空间不足")
				else:ui.detail.text+="   ·   可安装"
			return
	highlighted=k
	for i in DB.furniture_count():
		if models[i] and is_instance_valid(models[i]):
			for node in models[i].find_children("*","MeshInstance3D",true,false):
				node.material_overlay=outline if i==highlighted else null
	if k<0:return
	var d=DB.furniture_def(k)
	if p.hammer:
		ui.detail.text="长按左键拆卸   ·   小锤耐久 %d%%"%p.life.condition(6)
		return
	if !pieces[k].hp:
		ui.bottom.text="V 维修焊枪   ·   H 小锤拆卸"
		return
	var verb=interaction(p,k)
	ui.detail.text=""
	var dd=DB.furniture_def(k)
	var extra="左键 床下储物抽屉     " if dd.get("interact","")=="sleep" and dd.has("locker") else ""
	ui.bottom.text=("E "+verb+"     " if verb else "")+extra+"H 拆装   ·   V 维修   ·   F 工坊"

func _show_ghost(c:Vector3,b:Basis,size:Vector3,ok:bool):
	if !ghost:_refresh_ghost()
	ghost.show()
	ghost.transform=Transform3D(b,c)
	ghost.scale=size
	ghost_mat.albedo_color=Color("49f5b580" if ok else "ff624480")

# ---------------------------------------------------------------------------
# Service station (buy / sell / certificate / parts / tools)
# ---------------------------------------------------------------------------
func at_depot() -> bool:
	return GameState.parked and GameState.in_service_zone(car.position)

func service(p,code):
	if !at_depot() or p.driving() or p.sleeping or p.held>=0 or p.position.distance_to(car.global_position)>12.:return "请停靠起点或回收站"
	if code<0 or code>=200:return "无效选择"
	var k=code%DB.furniture_count()
	var op=int(code/DB.furniture_count())
	if k<0 or k>=DB.furniture_count():return "无效选择"
	var q=pieces[k]
	var d=DB.furniture_def(k)
	if op==0:
		if q.sold:
			if GameState.credits<30:return "购买需要 $30"
			q.sold=false;GameState.credits-=30
			return "已购入"
		if q.placed or Packing.boxed(self,k):return "先用小锤拆下并拆包"
		if d.has("locker") and !lockers[k].items.is_empty():return "先清空柜子"
		for other in world.players.values():
			if other.plan==k:return "先退出安装模式"
		GameState.credits+=20;q.sold=true;q.stored=false
	elif op==1:
		if absf(car.position.z+GameState.LAST)>=13.:return "城市维修点在最后一站"
		if q.sold or q.hp>=d.hp:return "没有需要修理的家具"
		if GameState.credits<15:return "维修需要 $15"
		if world.players.values().any(func(o):return o.work and o.work[1]==k):return "家具正在施工"
		GameState.credits-=15;q.hp=d.hp;q.paid=false
		if q.placed:_refresh_piece_visual(k)
	elif op==2:
		if p.life.certificate>=3:return "已持有特级证书"
		p.life.certificate+=1
	elif op==3:
		p.life.parts+=10
	else:
		for tool in [6,7]:
			if !p.life.has_kind(tool) and !p.life.add(tool):return "背包空间不足"
	SaveSystem.save_station(world.grid,world.cargo)
	return ["已购入" if q.sold else "已出售","家具已修复","已领取维修证书","已领取 10 零件","已检查工具"][op]

# ---------------------------------------------------------------------------
# Detached cabin group helpers (editor ground staging)
# ---------------------------------------------------------------------------
func extract_placed_snapshot() -> Array:
	var rows=[]
	for k in DB.furniture_count():
		var p=pieces[k]
		if !p.placed:continue
		rows.append({"k":k,"state":p.duplicate(true)})
		p.placed=false
		p.grounded=true
		p.on=false
		p.attached_ext=""
		p.moving=false
		if world and world.utility:world.utility.disconnect_device(k)
		if models[k] and is_instance_valid(models[k]):
			models[k].queue_free()
			models[k]=null
	build.reweigh()
	return rows

func restore_snapshot_pieces(rows:Array):
	for row in rows:
		var k=int(row.k)
		if k<0 or k>=DB.furniture_count():continue
		var p=pieces[k]
		var st:Dictionary=row.state
		for key in st:p[key]=st[key]
		p.placed=true
		p.grounded=false
		p.stored=false
		if models[k]==null or !is_instance_valid(models[k]):_make_model(k)
		else:_refresh_piece_visual(k)
	build.reweigh()

func dispose_snapshot_pieces(rows:Array):
	for row in rows:
		var k=int(row.k)
		if k<0 or k>=DB.furniture_count():continue
		var p=pieces[k]
		var st:Dictionary=row.state
		p.hp=int(st.get("hp",p.hp))
		p.grade=int(st.get("grade",p.grade))
		p.paid=bool(st.get("paid",p.paid))
		p.placed=false
		p.stored=true
		p.grounded=false
		p.on=false
		p.attached_ext=""
		p.moving=false
		if world and world.utility:world.utility.disconnect_device(k)
		if models[k] and is_instance_valid(models[k]):
			models[k].queue_free()
			models[k]=null

func any_placed() -> bool:
	for p in pieces:
		if p.placed:return true
	return false

func send_all_to_warehouse():
	for k in DB.furniture_count():
		var p=pieces[k]
		if p.placed or p.get("grounded",false):_warehouse(k)

# ---------------------------------------------------------------------------
# Persistence / network
# ---------------------------------------------------------------------------
func contents() -> Array:
	var rows=[]
	for k in STORAGE:rows.append(lockers[k].pack_items())
	return rows

func restore_contents(data):
	for i in mini(STORAGE.size(),data.size()):
		lockers[STORAGE[i]].sync_items(data[i])

func pack() -> Array:
	var rows=[int(build.thermal.degrees if build else 22.)]
	for k in DB.furniture_count():
		var p=pieces[k]
		rows.append([
			p.pos.x,p.pos.y,p.pos.z,
			p.basis.x.x,p.basis.x.y,p.basis.x.z,p.basis.y.x,p.basis.y.y,p.basis.y.z,p.basis.z.x,p.basis.z.y,p.basis.z.z,
			p.angle,p.host,p.surface_key,p.placed,p.on,p.grade,p.hp,p.paid,p.sold,p.stored,p.attached_ext,p.moving,
			p.normal.x,p.normal.y,p.normal.z
		])
	# Keep old format shape: [open, shades, degrees, rows...] for Main compatibility.
	return rows

func sync(data,restore=false):
	if !(data is Array) or data.size()<2:return
	if data.size()>1 and build:
		build.thermal.degrees=float(data[0])
	for k in mini(DB.furniture_count(),data.size()-1):
		var r=data[k+1]
		if !(r is Array) or r.size()<12:continue
		var p=pieces[k]
		var pos=Vector3(r[0],r[1],r[2])
		var bx=Vector3(r[3],r[4],r[5]);var by=Vector3(r[6],r[7],r[8]);var bz=Vector3(r[9],r[10],r[11])
		var placed=bool(r[15]) if r.size()>15 else bool(r[6])
		var changed=(p.pos.distance_to(pos)>.001) or p.placed!=placed or p.on!=(bool(r[16]) if r.size()>16 else bool(r[4]))
		p.pos=pos
		if r.size()>=27:
			p.basis=Basis(bx,by,bz)
			p.angle=float(r[12]);p.host=str(r[13]);p.surface_key=str(r[14])
			p.on=bool(r[16]);p.grade=clampi(int(r[17]),0,3);p.hp=int(r[18]);p.paid=bool(r[19]);p.sold=bool(r[20]);p.stored=bool(r[21])
			p.attached_ext=str(r[22]);p.moving=bool(r[23]);p.normal=Vector3(r[24],r[25],r[26])
		else:
			p.angle=float(r[3]) if r.size()>3 else 0.
			p.attached_ext="";p.moving=false
		p.placed=placed
		if changed:
			if placed:
				if models[k]==null or !is_instance_valid(models[k]):_make_model(k)
				else:_refresh_piece_visual(k)
			else:
				if models[k] and is_instance_valid(models[k]):models[k].queue_free()
				models[k]=null
	if build:build.reweigh()

func advance_ladder(_dt):
	pass

func set_extension(_v):
	pass

var extension=0.
