extends RefCounted
## A site is a building or a work area. Slots are local to the site's frame.
## Sample without replacement, then validate support and a clear pickup approach.
const POOLS={
	"aid":["spray","medkit","lens","spray","flare","chip"],
	"shop":["fragile","scrap","spray","coil","fragile","medkit"],
	"work":["scrap","battery","coil","heavy","chip","siren","battery"],
	"signal":["chip","lens","beacon","coil","siren","flare"],
	"freight":["heavy","coil","battery","scrap","siren","flare","beacon"]
}
const SHOPS={
	"supply":["shop",7.75,13.],"clinic":["aid",7.,12.],"motor":["work",10.,17.],
	"post":["signal",8.,13.],"market":["shop",8.,13.],"boat":["freight",8.,13.],
	"book":["signal",7.3,12.],"coffee":["shop",7.5,12.],"cinema":["signal",8.5,14.],
	"record":["signal",7.,12.]
}
const TYPES={"garage":"work","coop":"freight","museum":"signal","station":"signal",
	"warehouse":"freight","clinic":"aid","ferry":"freight"}
# [plan x, plan y, purpose] at the pump yard, silo, camp and rail siding.
const YARDS=[
	[[207,200,"work"],[244,64,"aid"],[239,226,"signal"]],
	[[194,146,"work"],[205,158,"aid"],[192,168,"freight"],[191,94,"freight"]],
	[[195,90,"work"],[203,116,"aid"],[192,116,"freight"],[99,94,"freight"]]
]

static func _site(sites,frame,tag,pool,slots,indoor=false):
	sites.append({"frame":frame,"tag":tag,"pool":pool,"slots":slots,"indoor":indoor})

static func catalogue(map,stage):
	var sites=[]
	var town=map.town_by_id(["lakeside","tussock","southfield"][stage])
	if stage==0:
		for key in SHOPS:
			var shop=map.get_node_or_null("SouthernQuay/"+key)
			if !shop:continue
			var info=SHOPS[key]
			var slots=[]
			for side in [-1.,1.]:
				for depth in [1.45,3.4,5.35,7.3,9.25]:
					slots.append(Vector3(side*(info[1]-1.65),0,-depth))
					slots.append(Vector3(side*3.15,0,-depth))
				for x in [1.2,3.5,5.6]:
					slots.append(Vector3(side*x,0,1.25))
					slots.append(Vector3(side*x,0,1.3-info[2]))
			_site(sites,shop.global_transform,key,info[0],slots,true)
		# Riva pier, along the two edges, keeping the boarding lane clear.
		var pier=[]
		for x in [-405.,-411.,-419.,-429.,-439.]:
			for side in [-1.,1.]:pier.append(Vector3(x,0,-36.+side*1.42))
		_site(sites,Transform3D(Basis.IDENTITY,Vector3(0,-6.35,0)),"pier","freight",pier)
	else:
		for building in map.get_meta("salvage_"+town.id,[]):
			var slots=[]
			for side in [-1.,1.]:
				for along in [.24,.5,.76]:
					# Side walls and the forecourt, clear of centre doorways.
					slots.append(Vector3(building.front*(building.width*.5+1.65),0,side*building.depth*.5*along))
					slots.append(Vector3(side*building.width*.5*along,0,building.depth*.5+1.65))
					slots.append(Vector3(side*building.width*.5*along,0,-building.depth*.5-1.65))
			_site(sites,building.frame,building.kind,TYPES.get(building.kind,"shop"),slots)
	for yard in YARDS[stage]:
		var center=Vector3((0. if stage==0 else town.main_x)+yard[0]-150.,town.y,town.main_z+125.-yard[1])
		var slots=[]
		for side in [-1.,1.]:
			for x in [-3.8,-1.9,0.,1.9,3.8]:
				slots.append(Vector3(x,0,side*2.1))
		_site(sites,Transform3D(Basis.IDENTITY,center),"yard_%d"%yard[0],yard[2],slots)
	return sites

static func _surface(space,at):
	var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.32,at-Vector3.UP*.65,1|2|4|32)
	var hit=space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<.96 or hit.collider.collision_layer & 6:return null
	return hit.position

static func _seat(run,site,slot,small,used):
	var at=site.frame*slot
	var space=run.w.get_world_3d().direct_space_state
	var floor_pt:Variant=_surface(space,at)
	if floor_pt==null or run.edge_info(floor_pt,6.).x<0.:return null
	if floor_pt.y-at.y>(1.15 if small and site.indoor and slot.z<0 else .32):return null
	if site.tag!="pier" and run.w.desert.is_deep_water(floor_pt):return null
	for pos in used:
		if pos.distance_squared_to(floor_pt)<2.25:return null
	# Reject ledges, narrow rails and surfaces without clearance for the prop.
	var radius=.18 if small else .36
	for axis in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var support:Variant=_surface(space,at+axis*radius)
		if support==null or absf(support.y-floor_pt.y)>.04:return null
	var q=PhysicsShapeQueryParameters3D.new()
	q.collision_mask=1|2|4|32
	var box=BoxShape3D.new()
	box.size=Vector3(radius*2.,.72,radius*2.)
	q.shape=box
	q.transform=Transform3D(site.frame.basis,floor_pt+Vector3.UP*.41)
	if !space.intersect_shape(q,1).is_empty():return null
	# Require a standing space with an unobstructed line to the item.
	var body=CapsuleShape3D.new()
	body.height=1.72
	body.radius=.29
	q.shape=body
	for axis in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var near:Variant=_surface(space,at+axis*.73)
		if near==null or absf(near.y-at.y)>.32:continue
		q.transform=Transform3D(Basis.IDENTITY,near+Vector3.UP*.91)
		if !space.intersect_shape(q,1).is_empty():continue
		var ray=PhysicsRayQueryParameters3D.create(near+Vector3.UP*1.59,floor_pt+Vector3.UP*.14,1|2|4|32)
		if !space.intersect_ray(ray).is_empty():continue
		ray.from=near+Vector3.UP*1.09
		if space.intersect_ray(ray).is_empty():return [floor_pt+Vector3.UP*.012,near]
	return null

static func populate(run):
	var sites=catalogue(run.w.desert,run.stage)
	var remaining=run.profile(run.stage).loot
	var used=[]
	var rng=run.rng
	# Round-robin keeps every district useful. Never fall back to open terrain.
	while remaining>0:
		var before=remaining
		for site in sites:
			if remaining==0:break
			var pool=POOLS[site.pool]
			while !site.slots.is_empty():
				var slot=site.slots.pop_at(rng.randi_range(0,site.slots.size()-1))
				var kind=pool[rng.randi_range(0,pool.size()-1)]
				var data=run.LOOT_DEFS[kind]
				var small=data.size=="small"
				var spot:Variant=_seat(run,site,slot,small,used)
				if spot==null:continue
				var value=int(data.value) if small else roundi(rng.randi_range(data.vmin,data.vmax)*run.profile(run.stage).yield_pct*.01)
				var item=run._make_loot(kind,spot[0],value)
				item.site=site.tag
				item.approach=spot[1]
				item.rot=Vector3.UP*(site.frame.basis.get_euler().y+rng.randf_range(-.24,.24))
				run.next_loot_id+=1
				run.loot[item.id]=item
				run.loot_order.append(item.id)
				run.loot_nodes[item.id]=run._spawn_loot_node(kind,item.pos,item.rot)
				used.append(item.pos)
				remaining-=1
				break
		if before==remaining:break
