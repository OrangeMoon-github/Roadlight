extends Node3D
const G=preload("res://scripts/Geo.gd")
const S=preload("res://scripts/Survival.gd")
const KINDS=[1,4,0]
var goods=[]
var taken=0

func _ready():
	for i in GameState.STOPS+1:
		var stand=GameState.supply_position(i)
		stand.y=GameState.height_at(stand.x,stand.z)+(stand.y if i==0 else 0.)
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
	build_drink_tray()

func build_drink_tray():
	# small walnut tasting tray on the Lakeside Tavern bar top (all 16 fictional brands available in rotation)
	var base=drink_spot-Vector3(0,.16,0)
	drink_tray=G.group(self,base)
	G.part(drink_tray,Vector3(0,.025,0),Vector3(.32,.05,.64),"7b4d2d","oak",.022)
	G.part(drink_tray,Vector3(0,.054,0),Vector3(.26,.016,.56),"99623a","oak",.008)
	for i in 4:
		var b=G.group(drink_tray,Vector3(0,.065,-.21+i*.14))
		G.cyl(b,Vector3.UP*.09,.030,.18,DRINK_GLASS[(i*3+2)%DRINK_COUNT],1.,16)
		G.cyl(b,Vector3.UP*.21,.013,.06,DRINK_GLASS[(i*3+2)%DRINK_COUNT],1.,12)
		G.cyl(b,Vector3.UP*.245,.017,.022,"b68a4a",1.,12)
		G.cyl(b,Vector3.UP*.09,.032,.075,DRINK_LABEL[(i*3+2)%DRINK_COUNT],1.,16)
		G.cyl(b,Vector3.UP*.115,.033,.016,DRINK_ACCENT[(i*3+2)%DRINK_COUNT],1.,16)

func next_drink():
	return DRINK_START+drink_cursor%DRINK_COUNT

func drink_target(p):
	if p.driving() or p.hammer or p.held>=0 or p.sleeping or p.climb!=0.:return false
	var origin=p.eye()
	var d=drink_spot-origin
	var depth=d.dot(p.aim())
	if depth<=0. or depth>2.7:return false
	return (d-p.aim()*depth).length()<.30

func drink_pickup(p):
	var kind=next_drink()
	if !p.life.add(kind):return "背包空间不足"
	drink_cursor=(drink_cursor+1)%DRINK_COUNT
	return S.NAMES[kind]+" 已放入背包"

func model(item,kind):
	if kind in S.GUNS:
		var holder=G.group(item,Vector3(0,.184,.175))
		holder.scale=Vector3.ONE*.72
		var kit=get_parent().combat.parts
		if kind==S.LAUNCHER:preload("res://scripts/WeaponModel.gd").build(holder,kit.barrel,kit.body,kit.mag,kit)
		else:preload("res://scripts/PaintRig.gd").build(holder,kind,0,0)
		for part in holder.find_children("*","VisualInstance3D",true,false):part.layers=1
		return
	if S.drink(kind):
		var hi=kind-14
		var h=SIZES[kind].y; var r=SIZES[kind].x*.30
		var g=G.group(item,Vector3.DOWN*h*.5)
		G.cyl(g,Vector3.UP*h*.34,r,h*.62,DRINK_GLASS[hi],1.,16)
		G.cyl(g,Vector3.UP*h*.77,r*.45,h*.26,DRINK_GLASS[hi],1.,12)
		G.cyl(g,Vector3.UP*h*.93,r*.52,h*.055,DRINK_ACCENT[hi],1.,12)
		G.cyl(g,Vector3.UP*h*.36,r*1.02,h*.26,DRINK_LABEL[hi],1.,16)
		G.cyl(g,Vector3.UP*h*.36,r*1.03,h*.045,DRINK_ACCENT[hi],1.,16)
		return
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
const SIZES=[Vector3(.17,.108,.30),Vector3(.248,.25,.248),Vector3(.328,.146,.23),Vector3(.316,.147,.195),Vector3(.19,.40,.19),Vector3(.31,.2,.23),Vector3(.21,.16,.26),Vector3(.26,.16,.26),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22),Vector3(.2,.16,.22),
Vector3(.16,.46,.16),Vector3(.16,.46,.16),Vector3(.16,.46,.16),Vector3(.16,.46,.16),Vector3(.16,.62,.16),Vector3(.16,.62,.16),Vector3(.16,.62,.16),Vector3(.16,.62,.16),Vector3(.16,.46,.16),Vector3(.16,.46,.16),Vector3(.16,.62,.16),Vector3(.16,.46,.16),Vector3(.16,.46,.16),Vector3(.16,.62,.16),Vector3(.16,.46,.16),Vector3(.16,.46,.16),Vector3(.25,.34,.85),Vector3(.15,.15,.15),Vector3(.15,.15,.15),Vector3(.15,.15,.15),Vector3(.15,.15,.15),Vector3(.15,.15,.15),Vector3(.15,.15,.15),Vector3(.24,.31,.89),Vector3(.24,.31,.89),Vector3(.24,.31,.89),Vector3(.24,.31,.89),Vector3(.24,.31,.89)]
const WEIGHTS=[.31,.45,.53,.84,.65,1.2,.8,1.,.5,.2,.36,.38,.38,.25,
.9,.95,.9,.95,1.15,1.2,1.1,1.05,1.0,1.0,1.25,1.1,1.05,1.2,1.05,1.0,3.6,.5,.5,.5,.5,.5,.5,2.2,1.8,2.8,3.1,4.2]
const DRINK_GLASS=["8f4b20","8f4b20","2f5e3c","27585a","234d37","55242b","c3d0c9","bccbc4","2f5e3c","27585a","213740","8f4b20","8f4b20","bccbc4","8f4b20","bccbc4"]
const DRINK_LABEL=["efe7d3","efe7d3","efe7d3","efe7d3","efe3cc","5a2328","efece0","2b4741","1e3b30","efe5cf","1b303c","e6dac3","2a2622","eee3ce","f2e7c9","352a1f"]
const DRINK_ACCENT=["e09a4a","e09a4a","2e7772","2e7772","b4543c","d9a45b","5f897c","c9b77a","c17a45","c17a45","b68a4a","b68a4a","c79a52","c79a52","d9a441","d9a441"]
const DRINK_START=14
const DRINK_COUNT=16
var drink_cursor=0
var drink_spot=Vector3(12.05,1.53,-6.37)
var drink_tray:Node3D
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
