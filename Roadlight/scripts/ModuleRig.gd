extends Node3D
# IDs belong to individual parts, including a part in storage. Swapping never repairs it.
const G=preload("res://scripts/Geo.gd")
const Grid=preload("res://scripts/VehicleGrid.gd")
const Art=preload("res://scripts/ModuleArt.gd")
const NAMES=["标准旅行舱","侧挂货舱","折叠平台","折叠平台","薄型冷机","薄型冷机","高顶保温舱","标准侧门","标准尾门","加固侧门","加固尾门","右驾驶窗","左驾驶窗","旅行窗","全景窗","全景窗","侧舱窗","光伏阵列"]
const MASS=[0.,295.,61.,61.,44.,44.,152.,0.,0.,19.,34.,0.,0.,0.,0.,0.,0.,26.]
const Mount=preload("res://scripts/Mount.gd")
const Thermal=preload("res://scripts/Thermal.gd")
# Preserve M6 serials. Further IDs interleave the four families so that
# stored components retain their type and damage even after a reload.
const FAMILIES=[1,2,3,7]
const LEGACY=[[],[1],[2,3],[4,5],[],[],[],[17]]
const TOOL=["检查组件","侧挂货舱","折叠平台","薄型冷机","更换主车厢","安装车门","安装车窗","光伏阵列","维修焊枪"]
const BAY=1
const DECK=2
const PUMP=3
const COACH=4
const DOOR=5
const WINDOW=6
const SOLAR=7
const WELD=8
var skin
var car
var world
var variants=[]
var ceiling=[]
var armor=[]
var art
var parts={}
var grids={}
var hp=[]
var doors=[]
var coach=0
var stored=[]
var thermal=preload("res://scripts/Thermal.gd").new()
var mass=0.
var moment=Vector3.ZERO
var overhang=Vector2.ZERO
var cooldown=0.
var probe=BoxShape3D.new()
var previous_widths={}
var shed=[]
var loaded_mass=0.

func _ready():
	car=get_parent()
	world=car.get_parent()
	car.rig=self
	skin=preload("res://scripts/CoachSkin.gd").new(self)
	for n in car.shell.find_children("*","MeshInstance3D",true,false):
		if n.name in [&"CoachTour",&"CoachAlpine"] or (n.position.z>3.1 and (n.name.begins_with("RoofVent") or n.name.begins_with("VentSlot"))):
			variants.append(n)
	for n in car.cabin.get_children():
		if n.has_meta("ceiling"):ceiling.append(n)
	for i in 2:
		var plate=G.group(car.doors[i],Vector3(.51 if i==0 else .81,-.669,-.067))
		armor.append(plate)
		var w=.956 if i==0 else 1.55
		G.part(plate,Vector3.ZERO,Vector3(w,.498,.042),"283f49","steel")
		for j in 4:
			G.part(plate,Vector3(0,j*.105-.155,.026),Vector3(w-.081,.069,.018),"76918f","alloy")
		for s in [-1,1]:G.part(plate,Vector3(s*(w*.5-.056),0,.05),Vector3(.054,.471,.033),"f2a43e")
	reset()

func reset():
	coach=0
	shed.clear()
	previous_widths.clear()
	skin.reset()
	hp=[]
	for i in NAMES.size():hp.append(100)
	doors=[7,8]
	parts.clear()
	stored.clear()
	thermal.degrees=22.
	cooldown=0.
	rebuild({})

func bay():
	return parts[1] if parts.has(1) and !parts[1].fold else {}

func pods():
	return parts.values().filter(func(d):return d.k==BAY and !d.fold)

func pod_at(q):
	for d in pods():
		if q.x*d.side>1.5 and absf(q.z-d.pos.z)<1. and absf(q.x)<2.83:return d
	return {}

func temperature(q):
	var pod=pod_at(q)
	return pod.zone.degrees if pod else car.cabin.zone.degrees

static func template(id):
	return id if id<NAMES.size() else LEGACY[FAMILIES[(id-NAMES.size())%4]][0]

static func title(id):
	return NAMES[template(id)]

static func port(id):
	return id+20 if id<18 else id+10000

func available(k):
	if k not in FAMILIES:return -1
	for i in LEGACY[k]:
		if !parts.has(i):return i
	var id=NAMES.size()+FAMILIES.find(k)
	while parts.has(id):id+=4
	return id

func ensure_id(id):
	while hp.size()<=id:hp.append(100)

func make_part(id,k,parent,side,at,turn,fold=false):
	var size=Vector3(1.30,2.46,2.0)
	if k==DECK:
		size=Vector3(1.22,.14,1.56)
		if turn:size=Vector3(size.z,size.y,size.x)
		if fold:size=Vector3(.154,.14,size.z)
	if k==SOLAR:
		size=Vector3(1.06,.095,1.42) if !turn else Vector3(1.42,.095,1.06)
		if side:size=Vector3(size.y,size.x,size.z)
	if k==PUMP:
		size=Vector3(.54,.251,.72) if !turn else Vector3(.72,.251,.54)
		if side:size=Vector3(size.y,size.x,size.z)
	var pos=at+Vector3.RIGHT*side*size.x*.5 if side else at+Vector3.UP*size.y*.5
	if abs(side)==2:
		size=Vector3(size.z,size.y,size.x)
		pos=at+Vector3.BACK*signf(side)*size.z*.5
	if k==BAY:
		if fold:size.x=.29
		pos=Vector3(side*(1.496+size.x*.5),1.76,at.z)
	var part={"id":id,"k":k,"parent":parent,"side":side,"at":at,"pos":pos,"turn":turn,"fold":fold,"on":false,"box":AABB(pos-size*.5,size)}

	if k==BAY:
		part.zone=thermal if id==1 else Thermal.new()
		part.glazed=skin.bay_glass if id==1 else true
	return part

func racks():
	var rows={}
	for i in grids:rows[i]=grids[i].pack()
	return rows

func rebuild(loads):
	if art:
		# Preserve the real extension width on a mid-stroke reversal or rebuild.
		for id in art.travel:
			if !previous_widths.has(id):continue
			var tween=art.travel[id]
			previous_widths[id]=lerpf(tween[0],previous_widths[id],smoothstep(0.,1.,tween[1]))
		art.clear_parts()
	for grid in grids.values():
		grid.clear_all()
		grid.queue_free()
	grids.clear()
	for i in 2:
		var installed=doors[i]>=0
		car.doors[i].visible=installed
		car.leaf_hits[i].disabled=!installed
		armor[i].visible=doors[i]==9+i
		if !installed:
			car.opening[i]=0.
			car.opened[i]=false
	car.refresh_controls()
	art=Art.new()
	add_child(art)
	art.build(self)
	for d in parts.values():
		if previous_widths.has(d.id) and !is_equal_approx(previous_widths[d.id],d.box.size[2 if abs(d.side)==2 else 0]):art.phase(d,previous_widths[d.id])
	previous_widths.clear()
	for d in parts.values():previous_widths[d.id]=d.box.size[2 if abs(d.side)==2 else 0]
	car.refresh_controls()
	for d in parts.values():
		if d.k in [PUMP,SOLAR] or d.fold:continue
		var grid=Grid.new()
		var b=d.box
		var at=Vector3(d.pos.x,.719 if d.k==BAY else b.end.y+.013,d.pos.z)
		var cols=3 if d.k==BAY else 5 if b.size.x>b.size.z else 4
		var rows=5 if d.k==BAY or b.size.x<b.size.z else 4
		grid.configure(d.id,at,cols,rows)
		car.add_child(grid)
		grid.damaged.connect(world.report_damage)
		grid.broken.connect(world.break_load)
		grids[d.id]=grid
		for other in parts.values():
			if other.parent!=d.id or other.side or d.k!=DECK:continue
			for j in grid.COUNT:
				var center=at+grid.at(j)
				if other.box.grow(.154).has_point(center):grid.excluded.append(j)
		grid.sync(loads.get(d.id,[]))
	reweigh()

func reweigh():
	mass=0.
	moment=Vector3.ZERO
	overhang=Vector2.ZERO
	for k in car.cabin.pieces.size():
		var item=car.cabin.pieces[k]
		if item.placed:add_mass(car.cabin.Spec.SPECS[k].kg,item.pos)
	add_mass(MASS[coach],Vector3(0,2.66,3.93))
	for row in skin.extra:
		if row:add_mass(35. if !row[0] else 14.,skin.wall_point(row))
	for i in 2:
		if doors[i]>=0:add_mass(MASS[doors[i]],car.leaf_hits[i].position)
	for d in parts.values():
		add_mass(MASS[template(d.id)],d.pos)
		overhang.x=maxf(overhang.x,-d.box.position.x-1.55)
		overhang.y=maxf(overhang.y,d.box.end.x-1.55)
	loaded_mass=0.
	for grid in grids.values():
		for i in grid.loads:
			var kg=Grid.Cargo.weight(grid.loads[i].kind)
			add_mass(kg,grid.position+grid.installed[i].position)
			loaded_mass+=kg

func add_mass(kg,at):
	mass+=kg
	moment+=(at-Vector3(0,1.18,1.25))*kg

func body_in(box,mask):
	probe.size=box.size
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=probe
	query.transform=car.global_transform*Transform3D(Basis.IDENTITY,box.get_center())
	query.collision_mask=mask
	return !get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func occupied(box):
	for p in world.players.values():
		var q=car.to_local(p.position)
		if box.intersects(car.cabin.player_box(q)):return true
	return body_in(box,1|4|8|16)

func portal(z,side=-1):
	return AABB(Vector3(-1.56 if side<0 else .39,.68,z-.51),Vector3(1.17,2.14,1.02))

func reserved(box):
	if skin.conflicts(box.grow(.17)):return true
	if doors[0]>=0 and skin.access(skin.side,skin.center).intersects(box):return true
	if doors[1]>=0 and path_box(1,0.).grow(.13).intersects(box):return true
	for pod in pods():
		if portal(pod.pos.z,pod.side).intersects(box):return true
	return coach==6 and box.intersects(AABB(Vector3(-1.13,2.70,2.58),Vector3(2.26,.25,2.7)))

func furniture_boxes():
	var boxes=[]
	var room=car.cabin
	for i in room.pieces.size():
		var item=room.pieces[i]
		if item.placed:boxes.append(room.bounds(i,item.pos,item.rot))
	return boxes

func affected(d):
	var result=[]
	var room=car.cabin
	for i in room.pieces.size():
		var piece=room.pieces[i]
		if piece.placed and d.intersects(room.bounds(i,piece.pos,piece.rot)):result.append(i)
	return result

func store_furniture(indices):
	if 0 in indices:
		for child in [9,10]:
			if car.cabin.pieces[child].placed and !indices.has(child):indices.append(child)
	for k in indices:
		var piece=car.cabin.pieces[k]
		piece.on=false
		piece.placed=false
		if k>=2:world.utility.disconnect_device(k)
		car.cabin.refresh(k)
		if !stored.has(k):stored.append(k)

func path_box(i,f):
	var hit=car.leaf_hits[i]
	return car.hinges[i].pose(f)*AABB(-hit.shape.size*.5,hit.shape.size)

func interferes(i,box):
	for step in 31:
		if path_box(i,step/30.).grow(.095).intersects(box):return true
	return false

func target(p):
	var start=p.eye()
	var query=PhysicsRayQueryParameters3D.create(start,start+p.aim()*10.,G.INTERACT_MASK|G.SECURED_LAYER)
	var hit=get_world_3d().direct_space_state.intersect_ray(query)
	if !hit or hit.collider!=car:return {}
	var shape=car.shape_owner_get_owner(car.shape_find_owner(hit.shape))
	var leaf=shape.get_meta("leaf",-1)
	var at=car.to_local(hit.position)
	var normal=car.global_basis.inverse()*hit.normal
	var id=shape.get_meta("module",coach)
	if id==0:id=coach
	if leaf>=0:id=doors[leaf]
	elif parts.has(id) and parts[id].k==BAY and !parts[id].fold and parts[id].glazed and skin.bay_pane(parts[id].pos.z,parts[id].side).grow(.012).has_point(at):
		return {"id":16,"pod":id,"leaf":-1,"at":at,"side":parts[id].side}
	elif !parts.has(id) and skin.window_index(at)>=0:id=11+skin.window_index(at)
	if shape.has_meta("extra"):return {"id":coach,"at":at,"side":int(signf(at.x)),"leaf":-1,"extra":shape.get_meta("extra")}
	if shape.has_meta("wheel_slot"):return {}
	var side=0 if normal.y>.8 else int(signf(normal.x)) if absf(normal.x)>.8 else int(signf(normal.z))*2 if absf(normal.z)>.8 else 3
	return {"id":id,"leaf":leaf,"at":at,"side":side}

func plan(p,hit):
	var k=p.gear
	if !hit:return {"why":"瞄准车身外壁或车顶"}
	if hit.has("extra"):return {"why":"右键回收附加门窗"}
	if k==DOOR:return skin.door_plan(hit,p.spin)
	if k==WINDOW:return skin.glass_plan(hit,p.spin)
	if k==COACH:
		if hit.id!=coach or hit.at.z< -1.13:return {"why":"对准驾驶室后方的车厢"}
		for other in world.players.values():
			if other.roof or other.climb or other.sleeping:return {"why":"请先离开车顶、梯子或床"}
		var top=AABB(Vector3(-1.29,2.85,2.39),Vector3(2.58,.8,3.08))
		for d in parts.values():
			if d.parent==0 and !d.side and top.intersects(d.box):return {"why":"先拆下后半部车顶组件"}
		if occupied(top):return {"why":"请清空后舱顶部"}
		return {"id":6-coach,"box":top,"store":affected(AABB(Vector3(-1.13,2.7,2.58),Vector3(2.26,.25,2.7))) if !coach else affected(top),"why":""}
	if k not in [BAY,DECK,PUMP,SOLAR]:return {"why":""}
	var id=available(k)
	if hit.has("pod"):return {"why":"请避开侧舱车窗"}
	if hit.leaf>=0:return {"why":"保留门板活动空间"}
	var side=hit.side
	var parent=hit.id if parts.has(hit.id) else 0
	if side==3 or (side==-2 and !parent):return {"why":"选择平整的外壁或上表面"}
	var at=hit.at
	if hit.id==16:return {"why":"请避开侧舱车窗"}
	if k==BAY:
		if abs(side)!=1 or parent or at.x*side<1.4:return {"why":"请瞄准侧壁"}
		at=Vector3(side*1.5,1.76,at.z)
	elif parent:
		var mount=parts[parent]
		if !hp[parent] or mount.fold or mount.k not in [BAY,DECK]:return {"why":"该组件无法承重"}
		if side and mount.k!=BAY:return {"why":"请选择组件的承重面"}
		if abs(side)==2:
			at.z=mount.pos.z+signf(side)*(mount.box.size.z*.5+.034)
		elif side:
			if side!=mount.side:return {"why":"请选择组件的承重面"}
			at.x=mount.pos.x+side*(mount.box.size.x*.5+.013)
		else:at.y=mount.box.end.y+.014
	else:
		if side==2:
			if at.z<5.60:return {"why":"选择平整的外壁或上表面"}
			at.z=5.765
		elif side:
			if at.x*side<1.39:return {"why":"请从车外安装"}
			at.x=side*1.583
		else:
			if at.y<2.8:return {"why":"请对准车顶"}
			at.y=3.116 if at.y<3.4 else 3.625
	var d=make_part(id,k,parent,side,at,p.spin)
	if parent:
		var shift=Mount.align(parts[parent].box,d.box,Mount.axis(side))
		if shift!=Vector3.ZERO:d=make_part(id,k,parent,side,at+shift,p.spin)
	var out={"id":id,"d":d,"box":d.box,"store":[],"why":""}
	if k==BAY:out.store=affected(portal(at.z,side))
	out.why=invalid(d)
	return out

func invalid(d):
	var b=d.box
	if skin.conflicts(b.grow(.08)):return "与门窗重叠"
	if !Mount.clear(b,furniture_boxes()):return "与家具重叠"
	if d.parent:
		var carrier=parts[d.parent]
		if carrier.k==BAY and carrier.glazed and skin.bay_pane(carrier.pos.z,carrier.side).grow(.024).intersects(b):return "请避开侧舱车窗"
		var base=parts[d.parent].box.grow(.013)
		if !Mount.supported(base,b,Mount.axis(d.side)):return "底座太小 · 移向中心或按 R 转向"
	elif d.side==2:
		if !Mount.supported(AABB(Vector3(-1.37,.67,5.6),Vector3(2.74,2.12,.2)),b,2):return "超出车尾承重面"
		for signum in [-1,1]:
			if b.intersects(AABB(Vector3(signum*1.21-.093,.946,5.7),Vector3(.186,.49,.16))):return "请避开车灯"
	elif d.k==BAY:
		if b.position.z<Mount.FLANK.position.z or b.end.z>Mount.FLANK.end.z or d.pos.z+.51>3.22:return "入口超出侧壁"
		if d.side>0 and b.intersects(Mount.FUEL):return "请避开油箱盖"
	elif d.side:
		if !Mount.supported(Mount.FLANK,b,0):return "超出承重侧壁"
		if d.side>0 and b.intersects(Mount.FUEL):return "请避开油箱盖"
		if b.position.y<1.38 and b.end.z>3.73 and b.position.z<5.3:return "请避开轮拱"
		for i in 5:
			if skin.lights[i][0] and skin.pane(i,skin.lights[i]).grow(.1).intersects(b):return "请避开车窗"
	elif !d.side:
		if absf(d.at.x)>1.38 or b.position.z< -2.87 or b.end.z>5.56:return "超出车顶承重面"
		if b.intersects(AABB(Vector3(-.64,2.8,.6),Vector3(1.28,1.6,1.44))):return "请避开天窗及梯子"
		for z in [-1.35,3.65]:
			if z>0 and coach:continue
			if b.intersects(AABB(Vector3(-.68,2.85,z-.495),Vector3(1.36,.54,.99))):return "请避开车顶通风口"
		if coach:
			var raised=AABB(Vector3(-1.29,2.98,2.39),Vector3(2.58,.64,3.08))
			if b.intersects(raised):return "高顶边缘不平整"
			if d.at.y>3.4 and !raised.grow(.6).has_point(d.pos):return "请对准高顶"
	for i in 2:
		if doors[i]>=0 and interferes(i,b):return "请避开车门展开路径"
	for other in parts.values():
		if other.id!=d.id and other.id!=d.parent and b.grow(.012).intersects(other.box):return "与已安装组件重叠"
	if b.intersects(AABB(Vector3(1.29,1.67,2.81),Vector3(.23,.45,.4))):return "与电源重叠"
	if occupied(b.grow(-.013)):return "有人员、货物或场景物件阻挡"
	if d.k==BAY:
		var access=portal(d.pos.z,d.side)
		for i in 5:
			if skin.lights[i][0] and skin.pane(i,skin.lights[i]).grow(.025).intersects(b):return "请避开窗户或先回收车窗"
		if occupied(access):return "请清空侧舱入口"
		for p in world.players.values():
			if p.sleeping:return "请先起床"
	return ""

# The removable end fairing yields to functional attachments and openings.
func flare(d,signum,lower=false):
	# Fit the root against the actual clear strip, not a fixed socket.
	var width=.77 if signum<0 else .63
	var obstacles=furniture_boxes()
	if d.side>0:obstacles.append(Mount.FUEL)
	for i in 5:
		if skin.lights[i][0]:obstacles.append(skin.pane(i,skin.lights[i]))
	for j in skin.extra.size():
		if skin.extra_live(j):obstacles.append(skin.extra_box(j))
	for other in parts.values():
		if other.id!=d.id:obstacles.append(other.box)
	for i in 2:
		if doors[i]<0:continue
		for step in 19:obstacles.append(path_box(i,step/18.).grow(.065))
	var area=AABB(Vector3(d.pos.x-.67,.49,d.pos.z+(1. if signum>0 else -1.-width)),Vector3(1.34,1.03 if lower else 2.53,width))
	for other in obstacles:
		if !area.intersects(other):continue
		var edge=other.position.z if signum>0 else other.end.z
		width=minf(width,(edge-d.pos.z)*signum-1.056)
	return maxf(width,0.)

func supported_items(d):
	if d.fold or d.k not in [BAY,DECK]:return []
	var b=d.box
	return affected(AABB(Vector3(b.position.x,b.end.y,b.position.z),Vector3(b.size.x,.027,b.size.z)))

func locked(id):
	if id not in parts:return "请对准已安装的组件"
	for d in parts.values():
		if d.parent==id:return "请先拆除上面的组件"
	if grids.has(id) and grids[id].loads:return "请先取下固定货物"
	var box=parts[id].box
	var headroom=box.expand(box.end+Vector3.UP*1.83) if parts[id].k==DECK else box
	if occupied(headroom.grow(.01)):return "请先移开人员和物件"
	if parts[id].k==BAY and occupied(portal(parts[id].pos.z,parts[id].side)):return "请离开侧舱通道"
	return ""

func commit(plan_data,k):
	if plan_data.why!="":return plan_data.why
	var id=plan_data.id
	store_furniture(plan_data.get("store",[]))
	if plan_data.has("extra"):
		skin.extra.append(plan_data.extra)
	elif k==COACH:coach=id
	elif k==DOOR:
		var i=plan_data.leaf
		if i:skin.rear=plan_data.rear
		if doors[i]<0:
			car.opening[i]=0.
			car.opened[i]=false
		if !i:
			skin.side=plan_data.sign
			skin.center=plan_data.z
		doors[i]=id
		car.hinges[i].reset()
	elif k==WINDOW:
		if id==16:
			parts[plan_data.pod].glazed=true
			if plan_data.pod==1:skin.bay_glass=true
		else:skin.lights[id-11]=plan_data.window
	else:
		ensure_id(id)
		parts[id]=plan_data.d
	rebuild(racks())
	var count=plan_data.get("store",[]).size()
	return "已安装 "+title(id)+(" · %d 件家具已暂存"%count if count else "")

func remove(hit):
	if !hit:return "请瞄准组件"
	if hit.has("extra"):
		if occupied(skin.extra_box(hit.extra).grow(.07)):return "请清空门口"
		skin.extra[hit.extra]=[]
		world.utility.disconnect_device(200+hit.extra)
	elif hit.leaf>=0:
		var i=hit.leaf
		if occupied(path_box(i,0.).grow(.055)):return "请清空门口"
		if car.hinges[i].holder:return "请先松开车门"
		doors[i]=-1
		car.hinges[i].reset()
	elif hit.id==16:
		parts[hit.get("pod",1)].glazed=false
		if hit.get("pod",1)==1:skin.bay_glass=false
	elif hit.id in range(11,16):
		skin.lights[hit.id-11][0]=0
	else:
		var reason=locked(hit.id)
		if reason:return reason
		if parts[hit.id].k==BAY:store_furniture(affected(parts[hit.id].box))
		store_furniture(supported_items(parts[hit.id]))
		world.utility.disconnect_device(port(hit.id))
		parts.erase(hit.id)
	rebuild(racks())
	return "已收入车辆组件库"

func interact(id):
	var d=parts[id]
	if !hp[id]:return "组件损坏 · V 切换焊枪"
	if d.k==PUMP:
		if !d.on and !world.utility.powered(port(id)):return "冷机未接电"
		d.on=!d.on
		return "冷机已开启" if d.on else "冷机已关闭"
	if d.k in [DECK,BAY] and d.side:
		var reason=locked(id)
		if reason:return reason
		var next=make_part(id,d.k,d.parent,d.side,d.at,d.turn,!d.fold)
		if d.k==BAY:
			next.zone=d.zone
			next.glazed=d.glazed
			if !d.fold:
				store_furniture(affected(d.box))
				store_furniture(supported_items(d))
			else:
				if occupied(portal(d.pos.z,d.side)):return "请清空侧舱通道"
				if invalid(next):return invalid(next)
				store_furniture(affected(portal(d.pos.z,d.side)))
			parts[id]=next
			rebuild(racks())
			return "侧舱已收起" if next.fold else "侧舱已展开"
		reason=invalid(next)
		if reason:return reason
		if !d.fold:store_furniture(supported_items(d))
		parts[id]=next
		rebuild(racks())
		return "平台已收起" if next.fold else "平台已展开"
	return "使用牵引手套搬运货物"

func action(p,key):
	if key in ["rig","weld"]:
		if p.driving() or p.held>=0 or p.sleeping or p.climb!=0.:return true
		p.hammer=false
		p.plan=-1
		p.gear=-1 if (key=="rig" and p.gear in range(WELD)) or (key=="weld" and p.gear==WELD) else WELD if key=="weld" else BAY
		p.spin=false
		return true
	if p.gear<0:
		if key=="use" and !p.driving() and !p.hammer and p.held<0:
			var hit=target(p)
			if hit and hit.has("extra"):
				skin.toggle_extra(hit.extra)
				return true
			if hit and parts.has(hit.id) and ((parts[hit.id].k==BAY and !p.inside) or parts[hit.id].k==PUMP or (parts[hit.id].k==DECK and parts[hit.id].side)):
				world.note(p,interact(hit.id) )
				return true
		return false
	if key=="hammer":
		p.gear=-1
		return false
	if key=="jump":return false
	if key=="drop":p.gear=-1
	if key=="rotate":p.spin=!p.spin
	if key in ["next","prev"] and p.gear!=WELD:
		p.gear=posmod(p.gear+(1 if key=="next" else -1),WELD)
		p.spin=false
	if key not in ["grab","throw","use"]:return true
	var hit=target(p)
	if p.gear==WELD:
		if key=="throw":p.gear=-1
		elif hit and hit.id>=0 and p.welding<=0.:
			if hit.has("extra") and car.to_global(hit.at).distance_to(p.eye())<=3.8:
				var d=skin.extra[hit.extra]
				d[5]=mini(100,d[5]+25)
				p.welding=.33
			elif car.to_global(hit.at).distance_to(p.eye())>3.8:world.note(p,"请靠近受损组件")
			elif hp[hit.id]==100:world.note(p,"组件完好")
			else:
				p.welding=.33
				hp[hit.id]=mini(100,hp[hit.id]+25)
				world.note(p,title(hit.id)+"  ·  耐久 %d / 100"%hp[hit.id])
		return true

	var msg="← → / 滚轮选择组件，右键拆下"
	if key=="throw":msg=remove(hit)
	elif p.gear>0:
		var spec=plan(p,hit)
		msg=spec.why if spec.why else commit(spec,p.gear)
	world.note(p,msg)
	SaveSystem.save_station(world.grid,world.cargo)
	return true

func cabin_step(q,previous,through_door):
	var exit_side=skin.passage(q) if through_door else 0
	for pod in pods():
		var side=pod.side
		var center=pod.pos.z
		var depth=previous.x*side
		if depth>1.18 and absf(previous.z-center)<.97:
			var half=.66 if depth>1.78 else .236
			q.z=clampf(q.z,center-half,center+half)
			if absf(q.z-center)>.236:q.x=side*maxf(q.x*side,1.79)
		if art.travel.has(pod.id):continue
		if q.x*side>1.18 and absf(q.z-center)<=.66 and (depth>1.18 or absf(q.z-center)<=.237):
			q.x=side*minf(2.445,q.x*side)
			return q
	q.x=clampf(q.x,-1.7 if exit_side<0 else -1.18,1.7 if exit_side>0 else 1.18)
	return q

func roof_step(q,previous,lift):
	var roof=absf(q.x)<=1.22 and q.z>=-2.85 and q.z<=5.35
	for pod in pods():
		if absf(q.z-pod.pos.z)<.85 and q.x*pod.side<=1.55 and q.x*pod.side>1.2:roof=true
	if coach and q.z>2.36 and q.z<5.47 and absf(q.x)<1.27:
		if previous.y<3.35 and lift<.18:return previous
		q.y=3.63+lift
	for d in parts.values():
		if d.fold:continue
		var b=d.box
		if q.x<b.position.x or q.x>b.end.x or q.z<b.position.z or q.z>b.end.z:continue
		if d.k==PUMP and !d.side and b.end.y>3.1:return previous
		if d.k==BAY or (d.k==DECK and b.end.y>=2.93):
			roof=true
			q.y=b.end.y+.023+lift
			if d.k==DECK:q.y+=grids[d.id].height_at(q-grids[d.id].position)
	if !roof:return previous
	return q

func height_at(q):
	var pod=pod_at(q)
	if pod:return grids[pod.id].height_at(q-grids[pod.id].position)
	return world.grid.height_at(q)

func active_grid(p):
	if p.held in world.cargo.goods:
		for grid in grids.values():
			if grid.aim(p,world.cargo.goods[p.held].get_meta("kind"),p.turn)>=0:return grid
	elif p.held<0:
		for grid in grids.values():
			if grid.pointed_load(p)>=0:return grid
	return world.grid

func sell():
	var amount=world.grid.sell()
	for grid in grids.values():amount+=grid.sell()
	reweigh()
	return amount

func degrees(p):
	if !p.inside or p.roof:return car.cabin.outdoor()
	return temperature(p.offset)

func tick(dt):
	skin.animate(dt)
	for id in shed.duplicate():
		if parts.has(id) and hp[id]<=0 and locked(id)=="":
			var d=parts[id]
			if d.k==BAY:store_furniture(affected(d.box))
			store_furniture(supported_items(d))
			world.utility.disconnect_device(port(id))
			parts.erase(id)
			rebuild(racks())
			fracture(d)
		shed.erase(id)
	cooldown=maxf(0.,cooldown-dt)
	for i in stored.duplicate():
		if car.cabin.pieces[i].placed:stored.erase(i)
	var cold={}
	for d in parts.values():
		if d.k==PUMP and d.on:
			if !hp[d.id] or !world.utility.powered(port(d.id)):d.on=false
			else:
				var parent=d.parent
				while parent and parts[parent].k!=BAY:parent=parts[parent].parent
				cold[parent]=true

	# The main and side cabins never exchange heat. Limit the shift of the
	# equilibrium temperature instead of subtracting degrees once per frame.
	var room=car.cabin
	if coach==6 and hp[coach]>0:
		room.zone.degrees=lerpf(room.zone.degrees,22.,1.-exp(-dt*.076))
	if cold.has(0):room.zone.degrees-=8.*(1.-exp(-dt*(.16 if coach else .084)))
	for pod in pods():
		var inputs=[]
		for load_data in grids[pod.id].loads.values():inputs.append(Grid.Cargo.TYPES[load_data.kind].temperature)
		var output=room.effects(pod.id)
		if cold.has(pod.id):output.cool=maxf(output.cool,8.)
		pod.zone.simulate(dt,room.outdoor(),inputs,false,output)
	art.animate(dt,parts,thermal.degrees,hp)

func damage(id,amount):
	if id<0 or hp[id]<=0 or amount<=0:return
	hp[id]=maxi(0,hp[id]-amount)
	if parts.has(id):
		for other in parts.values():
			if other.parent==id:damage(other.id,ceili(amount*.45) if hp[id] else 100)
	if !hp[id]:
		if parts.has(id):
			parts[id].on=false
			if !shed.has(id):shed.append(id)
		world.toast(title(id)+" 受损 · V 维修焊枪")

func strike(side,strength):
	if cooldown>0. or strength<3.:return
	cooldown=.55
	var edge=overhang.x if side<0 else overhang.y
	if edge<=0.:return
	for d in parts.values():
		var reach=-d.box.position.x if side<0 else d.box.end.x
		if reach>=1.54+edge:damage(d.id,ceili(strength*1.8))

func obstacle(before):
	if !parts or before==car.position:return false
	for d in parts.values():
		if body_in(d.box.grow(-.02),1|8):
			if cooldown<=0. and absf(car.speed)>2.:
				damage(d.id,ceili(absf(car.speed)*1.7))
				cooldown=.55
			return true
	return false

func impact(strength):
	for grid in grids.values():grid.shock(strength)
	if strength<=4.:return
	for row in skin.extra:
		if row:row[5]=maxi(0,row[5]-ceili(strength*(.42 if row[6] else .8)))
	for j in 5:
		if skin.lights[j][0]:damage(j+11,ceili((strength-4.)*.45))
	if pods().any(func(d):return d.glazed):damage(16,ceili((strength-4.)*.45))
	damage(coach,ceili((strength-4.)*.77))
	for i in 2:
		if doors[i]>=0:damage(doors[i],ceili((strength-4.)*(.42 if doors[i]>8 else .92)))
	for d in parts.values():damage(d.id,ceili((strength-4.)*(1.+d.pos.y*.13)))

func pack():
	var rows=[]
	for d in parts.values():
		rows.append([d.id,d.k,d.parent,d.side,d.at.x,d.at.y,d.at.z,d.turn,d.fold,d.on,Array(grids[d.id].pack()) if grids.has(d.id) else [],d.zone.degrees if d.k==BAY else 0.,d.get("glazed",false)])
	return [coach,doors.duplicate(),hp.duplicate(),stored.duplicate(),thermal.degrees,rows,skin.pack()]

static func integer(n):
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and is_finite(n) and int(n)==n

static func valid(data):
	if !(data is Array) or data.size()!=7 or !integer(data[0]) or int(data[0]) not in [0,6]:return false
	for i in [1,2,3,5]:
		if !(data[i] is Array):return false
	if data[1].size()!=2 or data[2].size()<17:return false
	if !integer(data[1][0]) or !integer(data[1][1]) or int(data[1][0]) not in [-1,7,9] or int(data[1][1]) not in [-1,8,10]:return false
	if typeof(data[4]) not in [TYPE_INT,TYPE_FLOAT] or !is_finite(data[4]):return false
	for v in data[2]:
		if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or v<0 or v>100:return false
	for k in data[3]:
		if !integer(k) or int(k) not in range(16):return false
	var wall=data[6]
	if !(wall is Array) or wall.size() not in [4,5,6] or !(wall[3] is bool) or !integer(wall[0]) or absf(wall[0])!=1.:return false
	if typeof(wall[1]) not in [TYPE_INT,TYPE_FLOAT] or !is_finite(wall[1]) or absf(wall[1])>3.:return false
	if !(wall[2] is Array) or wall[2].size()!=5:return false
	for loc in wall[2]:
		if !(loc is Array) or loc.size()!=3:return false
		for v in loc:
			if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or !is_finite(v) or absf(v)>6.:return false
		if absf(loc[0])>1:return false
	if wall.size()==6 and (typeof(wall[5]) not in [TYPE_INT,TYPE_FLOAT] or !is_finite(wall[5]) or absf(wall[5])>.291):return false
	if wall.size()>=5:
		if !(wall[4] is Array):return false
		for row in wall[4]:
			if !(row is Array) or (row.size()!=0 and (row.size()!=7 or !integer(row[0]) or !integer(row[1]) or int(row[1]) not in [-1,1,2] or !(row[4] is bool) or !integer(row[5]))):return false
	var seen=[0]
	for row in data[5]:
		if !(row is Array) or row.size() not in [11,13]:return false
		if row.size()==13 and (typeof(row[11]) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(row[11]) or !(row[12] is bool)):return false
		for i in 7:
			if typeof(row[i]) not in [TYPE_INT,TYPE_FLOAT] or !is_finite(row[i]) or (i>=4 and absf(row[i])>1000.):return false
		for j in 4:
			if !integer(row[j]):return false
		if int(row[1]) not in [1,2,3,7] or row[0]<1 or row[0]>=data[2].size() or template(int(row[0])) not in LEGACY[int(row[1])] or int(row[0]) in seen or int(row[2]) not in seen or int(row[3]) not in [-2,-1,0,1,2]:return false
		if row[1]==BAY and (row[2] or absf(row[3])!=1):return false
		if row[3]==-2 and !row[2]:return false
		if !(row[7] is bool) or !(row[8] is bool) or !(row[9] is bool):return false
		if !(row[10] is Array) or row[10].size()%3 or row[10].size()>60:return false
		for n in row[10]:
			if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or n<0 or n>100:return false
		for j in range(0,row[10].size(),3):
			if row[10][j]>=20 or Grid.decode_kind(int(row[10][j+1]))>=Grid.Cargo.TYPES.size():return false
		seen.append(int(row[0]))
	return true

func sync(data,restore=false):
	if !valid(data):return
	var next_doors=[int(data[1][0]),int(data[1][1])]
	var changed=restore or skin.pack()!=data[6] or coach!=data[0] or doors!=next_doors or parts.size()!=data[5].size()
	skin.sync(data[6])
	doors=next_doors
	coach=int(data[0])
	hp.resize(maxi(NAMES.size(),data[2].size()))
	if data[2].size()==17:hp[17]=100
	for i in data[2].size():hp[i]=int(data[2][i])
	stored.clear()
	for k in data[3]:stored.append(int(k))
	thermal.degrees=data[4]
	var incoming={}
	var loads={}
	for row in data[5]:
		var id=int(row[0])
		var d=make_part(id,int(row[1]),int(row[2]),int(row[3]),Vector3(row[4],row[5],row[6]),row[7],row[8])
		d.on=row[9]
		if d.k==BAY and row.size()==13:
			d.glazed=row[12]
			if id!=1:d.zone.degrees=row[11]
			if parts.has(id) and parts[id].get("glazed")!=d.glazed:changed=true
		if !parts.has(id) or parts[id].box!=d.box or parts[id].parent!=d.parent or parts[id].turn!=d.turn:changed=true
		incoming[id]=d
		loads[id]=row[10]
	parts=incoming
	if changed:rebuild(loads)
	else:
		for i in grids:grids[i].sync(loads[i])
		reweigh()

func free_surface(box,k,base_id=0,wall=0):
	if occupied(box) or !Mount.clear(box,furniture_boxes()):return false
	if skin.conflicts(box.grow(.1)):return false
	if wall or k==13:
		if wall==2:
			if !Mount.supported(AABB(Vector3(-1.10,.67,5.6),Vector3(2.2,2.12,.2)),box,2):return false
		elif !Mount.supported(Mount.FLANK,box,0) or box.intersects(Mount.FUEL):return false
		elif box.position.y<1.38 and box.end.z>3.73 and box.position.z<5.3:return false
		for i in 5:
			if skin.lights[i][0] and skin.pane(i,skin.lights[i]).grow(.09).intersects(box):return false
		for i in 2:
			if doors[i]>=0 and interferes(i,box):return false
	elif !parts.has(base_id):
		if box.position.z< -2.88 or box.end.z>5.49 or maxf(absf(box.end.x),absf(box.position.x))>1.51:return false
		if box.intersects(AABB(Vector3(-.59,2.8,.63),Vector3(1.18,1.04,1.43))):return false
		for z in [-1.35,3.65]:
			if !(coach and z>0) and box.intersects(AABB(Vector3(-.66,2.9,z-.47),Vector3(1.32,.42,.94))):return false
	for d in parts.values():
		if box.intersects(d.box):return false
	return true

func fracture(d):
	# Debris is transient. Keep the broken part at zero HP in the module stock.
	for j in 5:
		var rb=RigidBody3D.new()
		world.add_child(rb)
		rb.position=car.to_global(d.pos+Vector3(0,.13*(j-2),.09*(j-2)))
		rb.mass=2.
		rb.collision_layer=0
		rb.collision_mask=1|8
		rb.linear_velocity=-car.global_basis.z*car.speed+Vector3(d.side*2.,1.+j*.2,j-2.)
		rb.angular_velocity=Vector3(2,j-2,4)
		var size=Vector3(.127,.115,.37)
		G.part(rb,Vector3.ZERO,size,"8a9389" if j%2 else "336965","steel")
		G.collider(rb,Vector3.ZERO,size)
		var fade=rb.create_tween()
		fade.tween_interval(4.)
		fade.tween_callback(rb.queue_free)
