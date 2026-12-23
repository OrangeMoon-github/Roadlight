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
			var item=G.group(self,stand+Vector3(0,.822,(j-1)*.47))
			goods.append(item)
			model(item,KINDS[j])

func model(item,kind):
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
	for i in goods.size():goods[i].visible=!(mask&(1<<i))

func target(p):
	if p.inside or p.hammer or p.held>=0:return -1
	var origin=p.eye()
	var nearest=-1
	var best=3.
	for i in goods.size():
		var item=goods[i]
		if !item.visible:continue
		var center=item.global_position+Vector3.UP*.14
		var d=center-origin
		var depth=d.dot(p.aim())
		if depth<=0. or depth>best or (d-p.aim()*depth).length()>.216:continue
		var ray=PhysicsRayQueryParameters3D.create(origin,center,G.INTERACT_MASK)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			best=depth
			nearest=i
	return nearest

func pickup(p,i):
	if !p.life.add(KINDS[i%3]):return "背包空间不足"
	sync(taken|(1<<i))
	return S.NAMES[KINDS[i%3]]+" 已放入背包"

# Each loose supply uses a fixed car-local or world-space resting position.
# The server replicates only the small ordered list, never the render nodes.
const LIMIT=48
var dropped=[]
var loose=[]

func sync_drops(rows):
	if rows==dropped:return
	for n in loose:n.queue_free()
	loose.clear()
	dropped=rows.duplicate(true)
	for row in dropped:
		var parent=get_parent().car if row[1] else self
		var item=G.group(parent,Vector3(row[2],row[3],row[4]))
		model(item,int(row[0]))
		loose.append(item)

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
		if dropped[i][1]!=mode:continue
		var center=loose[i].global_position+Vector3.UP*.111
		var d=center-p.eye()
		var depth=d.dot(p.aim())
		var error=(d-p.aim()*depth).length()
		if depth<=0. or depth>3. or error>best:continue
		if clear_path(p.eye(),center):
			best=error
			result=i
	return result

func recover(p,i):
	var kind=int(dropped[i][0])
	if !p.life.add(kind):return "背包空间不足"
	var rows=dropped.duplicate()
	rows.remove_at(i)
	sync_drops(rows)
	return S.NAMES[kind]+" 已放入背包"
