extends Node3D
const G=preload("res://scripts/Geo.gd")
const S=preload("res://scripts/Survival.gd")
const KINDS=[1,4,0]
var goods=[]
var taken=0

func _ready():
	for i in GameState.STOPS+1:
		var stand=Vector3(6.55,0.,-i*GameState.DISTANCE+2.55)
		G.part(self,stand+Vector3.UP*.39,Vector3(.61,.78,1.54),"1f545b","enamel")
		G.part(self,stand+Vector3.UP*.79,Vector3(.68,.064,1.61),"c08252","oak")
		G.wall(self,stand+Vector3.UP*.41,Vector3(.68,.82,1.61))
		G.sign_text(self,stand+Vector3(-.31,.46,0),"SUPPLIES","f8dc97",.17,-PI/2)
		for j in 3:
			var dim=SIZES[KINDS[j]]
			var at=stand+Vector3(0,.825+dim.y*.5,(j-1)*.47)
			var item=get_parent().props.make(S.NAMES[KINDS[j]],at,WEIGHTS[KINDS[j]],dim,j<2)
			item.set_meta("supply",goods.size())
			goods.append(item)
			model(G.group(item,Vector3.DOWN*dim.y*.5),KINDS[j])

func model(item,kind):
	if kind>=5:
		var size=SIZES[kind]
		G.part(item,Vector3.UP*size.y*.5,size,S.COLORS[kind])
		G.part(item,Vector3.UP*size.y*.5,Vector3(.054,size.y+.006,size.z+.006),"253e48")
		return
	match kind:
		1:
			G.cyl(item,Vector3.UP*.123,.12,.246,"449781")
			for y in [.012,.24]:G.cyl(item,Vector3.UP*y,.126,.022,"d5d7c8")
			G.cyl(item,Vector3.UP*.12,.121,.055,"ffe3aa")
		4:
			G.cyl(item,Vector3.UP*.15,.093,.30,"5bbbd9")
			G.cyl(item,Vector3.UP*.14,.095,.1,"ebf6ec")
			G.cyl(item,Vector3.UP*.33,.094,.063,"5bbbd9",.47)
			G.cyl(item,Vector3.UP*.38,.046,.04,"126d94")
		0:
			G.part(item,Vector3.UP*.05,Vector3(.167,.10,.30),"f0a74e","hide")
			G.part(item,Vector3.UP*.05,Vector3(.17,.11,.095),"ffecbc","hide")
		2:
			G.part(item,Vector3.UP*.061,Vector3(.315,.12,.218),"864832","rubber",.036)
			G.part(item,Vector3.UP*.125,Vector3(.328,.04,.229),"f3a561","enamel",.017)
			G.part(item,Vector3.UP*.142,Vector3(.115,.01,.232),"feeccf","hide")
		3:
			G.part(item,Vector3.UP*.071,Vector3(.316,.14,.195),"b93c32","hide",.032)
			for size in [Vector3(.124,.006,.039),Vector3(.039,.006,.124)]:
				G.box(item,Vector3.UP*.142,size,"fff0d8")
	var marker=G.sign_text(item,Vector3.UP*.56,"+","96ffdb",.128)
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.outline_size=6
	marker.visibility_range_end=16.

func sync(mask):
	if taken==mask:return
	taken=mask
	for i in goods.size():
		var item=goods[i]
		item.visible=!(mask&(1<<i))
		item.collision_layer=4 if item.visible else 0
		item.collision_mask=G.INTERACT_MASK|G.SECURED_LAYER if item.visible else 0
		item.freeze=!item.visible or !get_parent().props.authority

func target(p):
	if p.driving() or p.hammer or p.held>=0:return -1
	var origin=p.eye()
	var nearest=-1
	var best=3.
	for i in goods.size():
		var item=goods[i]
		if !item.visible or item.get_meta("holder",0):continue
		var center=item.global_position
		var d=center-origin
		var depth=d.dot(p.aim())
		if depth<=0. or depth>best or (d-p.aim()*depth).length()>.216:continue
		var ray=PhysicsRayQueryParameters3D.create(origin,center,G.INTERACT_MASK)
		var hit=get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and hit.collider==item:
			best=depth
			nearest=i
	return nearest

func pickup(p,i):
	if !p.life.add(KINDS[i%3]):return "背包空间不足"
	sync(taken|(1<<i))
	return S.NAMES[KINDS[i%3]]+" 已放入背包"

# Dynamic drops use stable IDs even when another player collects an older item.
# Cabin and roof items ride in the car frame until explicitly lifted.
const LIMIT=48
const FIRST_DROP=360
const SIZES=[Vector3(.17,.108,.30),Vector3(.248,.25,.248),Vector3(.328,.146,.23),Vector3(.316,.147,.195),Vector3(.19,.40,.19),Vector3(.31,.2,.23),Vector3(.21,.16,.26),Vector3(.26,.16,.26),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22)]
const WEIGHTS=[.31,.45,.53,.84,.65,1.2,.8,1.,.5,.2,.36,.38,.38,.25]
var dropped=[]
var loose=[]

func next_id(rows):
	var id=FIRST_DROP
	while rows.any(func(row):return row[5]==id):id+=1
	return id

func sync_drops(rows):
	if rows==dropped:return
	var props=get_parent().props
	var keep={}
	var normalized=[]
	for src in rows:
		var row=src.duplicate()
		if row.size()==5:row.append(next_id(normalized))
		normalized.append(row)
		keep[row[5]]=row
	for i in loose.size():
		var b=loose[i]
		var id=dropped[i][5]
		if keep.has(id) and keep[id]==dropped[i]:continue
		b.collision_layer=0
		b.collision_mask=0
		b.queue_free()
		props.bodies.erase(id)
		props.homes.erase(id)
		props.changed.erase(id)
	loose.clear()
	dropped=normalized
	for row in dropped:
		var k=int(row[0])
		var id=int(row[5])
		if props.bodies.has(id):
			loose.append(props.bodies[id])
			continue
		var at=Vector3(row[2],row[3],row[4])+Vector3.UP*SIZES[k].y*.5
		var item=props.make(S.NAMES[k],at,WEIGHTS[k],SIZES[k],k in [1,4],id)
		item.set_meta("drop",id)
		item.set_meta("supply",true)
		model(G.group(item,Vector3.DOWN*SIZES[k].y*.5),k)
		if row[1]:
			item.reparent(get_parent().car,false)
		else:
			item.freeze=!props.authority
			item.sleeping=false
		loose.append(item)

func detach(item):
	var idx=loose.find(item)
	if idx<0 or !dropped[idx][1]:return
	var props=get_parent().props
	var row=dropped[idx]
	var pos=item.global_position-Vector3.UP*SIZES[row[0]].y*.5
	dropped[idx]=[row[0],0,pos.x,pos.y,pos.z,row[5]]
	item.reparent(props,true)
	props.homes[row[5]]=Transform3D(Basis.IDENTITY,item.position)
	item.freeze=false
	item.linear_velocity=Vector3.FORWARD.rotated(Vector3.UP,get_parent().car.rotation.y)*get_parent().car.speed

func drop(p,kind):
	if dropped.size()>=LIMIT:return false
	var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
	var origin=p.offset if p.inside else p.position
	var mode=2 if p.roof else 1 if p.inside else 0
	for distance in [.84,1.25,.47]:
		for angle in [0.,.66,-.66,1.36,-1.36,2.3,-2.3,PI]:
			var pos=origin+forward.rotated(Vector3.UP,angle)*distance
			if p.inside:
				if absf(pos.x)>1.035 or pos.z< -1.1 or pos.z>5.29:continue
				if p.roof:
					if absf(pos.x)<.78 and (absf(pos.z-1.3)<.91 or absf(pos.z-3.65)<.66 or pos.z<-.69):continue
					pos.y=3.04
				else:
					pos.y=.72
					if p.car.cabin.blocked(pos) or get_parent().grid.height_at(pos)>0.:continue
			else:
				var ray=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.75,pos-Vector3.UP*3.,G.INTERACT_MASK)
				var hit=get_world_3d().direct_space_state.intersect_ray(ray)
				if !hit or hit.normal.y<.84 or hit.collider==p.car or hit.collider.has_meta("cid"):continue
				pos=hit.position
				if !clear_path(p.eye(),pos+Vector3.UP*.12):continue
			var at=p.car.to_global(pos) if mode else pos
			if loose.any(func(n):return n.global_position.distance_to(at)<.39):continue
			var rows=dropped.duplicate()
			rows.append([kind,mode,pos.x,pos.y,pos.z])
			sync_drops(rows)
			return true
	return false

func clear_path(a,b):
	var ray=PhysicsRayQueryParameters3D.create(a,b,G.INTERACT_MASK)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func ground_target(p):
	if p.hammer or p.held>=0 or p.driving() or p.sleeping or p.climb!=0.:return -1
	var best=.226
	var result=-1
	var mode=2 if p.roof else 1 if p.inside else 0
	for i in loose.size():
		if dropped[i][1] and dropped[i][1]!=mode:continue
		if loose[i].get_meta("holder",0):continue
		var center=loose[i].global_position
		var d=center-p.eye()
		var depth=d.dot(p.aim())
		var error=(d-p.aim()*depth).length()
		if depth<=0. or depth>3. or error>best:continue
		var ray=PhysicsRayQueryParameters3D.create(p.eye(),center,G.INTERACT_MASK)
		var hit=get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.collider==loose[i]:
			best=error
			result=i
	return result

func recover(p,i):
	var kind=int(dropped[i][0])
	var meta=get_parent().utility.drop_meta
	var key=str(dropped[i][5])
	var food=meta.get(key,[0,100.])
	if !p.life.add(kind,int(food[0]),food[1]):return "背包空间不足"
	meta.erase(key)
	var rows=dropped.duplicate()
	rows.remove_at(i)
	sync_drops(rows)
	return S.NAMES[kind]+" 已放入背包"
