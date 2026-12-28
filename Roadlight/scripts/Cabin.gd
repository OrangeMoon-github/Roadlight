extends Node3D
const G=preload("res://scripts/Geo.gd")
const F=preload("res://scripts/Fixtures.gd")
const Packing=preload("res://scripts/Packing.gd")
const Mount=preload("res://scripts/Mount.gd")
const Spec=preload("res://scripts/Furnishing.gd")
var work=preload("res://scripts/FurnitureWork.gd").new()
const LABEL=Packing.NAMES
const QUALITY=["三级","二级","一级","特级"]
const MOUNT=["地面","墙壁","天花板","嵌入侧面","嵌入台面","车外壁"]
const MODE=[0,0,2,1,1,0,1,1,0,3,4,0,0,5,1,1]
const STORAGE=[9,1,6,7,8,11]
const Inventory=preload("res://scripts/Inventory.gd")
var lockers={}
const CURTAIN=16
const SKY=CURTAIN+5
const STEPS=SKY+1
const SIZE=[Vector3(.67,1.18,1.64),Vector3(.84,.78,2.06),Vector3(.45,.17,.45),Vector3(.28,.54,.54),Vector3(.11,.37,.3),Vector3(.42,.44,.42),Vector3(.456,.356,2.28),Vector3(.456,.356,1.34),Vector3(.59,.5,.421),Vector3(.436,.588,1.03),Vector3(.496,.094,.668),Vector3(.576,.86,.525),Vector3(.74,.084,1.16),Vector3(.13,.15,2.19),Vector3(.28,.54,.54),Vector3(.05,.45,.63)]
var WINDOWS=[Vector3(1.39,2.07,-2.105),Vector3(-1.39,2.07,-2.105),Vector3(-1.39,2.13,.225),Vector3(1.39,2.13,4.275),Vector3(-1.39,2.13,4.275)]
const HATCH=Vector3(0,2.91,1.30)
var pieces=[]
var models=[]
var colliders=[]
var curtains=[]
var rails=[]
var shades=0
var open=false
var hatch
var ladder
var ladder_hit
const LADDER_TOP=Vector3(0,2.89,1.72)
const LADDER_HEIGHT=2.146
var hatch_hit
var extension=0.
var outline=ShaderMaterial.new()
var highlighted
var corners
var ghost
var ghost_mat=StandardMaterial3D.new()
var zone=preload("res://scripts/Thermal.gd").new()
var car
var world

func _ready():
	car=get_parent()
	world=car.get_parent()
	F.trim(self)
	outline.shader=preload("res://shaders/outline.gdshader")
	for k in SIZE.size():
		var n=G.group(self)
		F.build(n,k)
		models.append(n)
		colliders.append(G.collider(car,Vector3.ZERO,SIZE[k]))
	for i in WINDOWS.size():
		var n=G.group(self,WINDOWS[i])
		var half=.83 if i<2 else .755 if i==2 else 1.
		var h=.63 if i<2 else .51
		F.rod(n,Vector3(0,h,-half),Vector3(0,h,half),.018,"e6b657")
		var fold=G.group(n)
		for j in 16:
			var z=half*((j+.5)/8.-1.)
			G.part(fold,Vector3(.012*(j%2),0,z),Vector3(.035,h*2,half/8.+.006),"488880" if j%2 else "346760","hide",.01)
		curtains.append(fold)
		rails.append(half)
	hatch=G.group(self,Vector3(0,3.012,1.88))
	G.part(hatch,Vector3(0,0,-.58),Vector3(1.10,.065,1.21),"2a4956")
	G.part(hatch,Vector3(0,0,-.58),Vector3(.94,.084,1.03),"5e969e")
	G.part(hatch,Vector3(0,-.086,-.96),Vector3(.34,.075,.067),"ffb145")
	hatch_hit=G.collider(car,HATCH,Vector3(1.04,.16,1.16))
	ladder=G.group(self,LADDER_TOP)
	ladder_hit=G.collider(car,LADDER_TOP,Vector3(.736,LADDER_HEIGHT,.10))
	for x in [-.34,.34]:G.part(ladder,Vector3(x,-1.073,0),Vector3(.046,2.146,.063),"aec4c1","steel")
	for i in 7:G.part(ladder,Vector3(0,-.18-i*.30,0),Vector3(.71,.045,.088),"eeab49","alloy")
	for s in [-1,1]:
		G.part(self,HATCH+Vector3(s*.55,.109,0),Vector3(.065,.05,1.18),"edaf5e")
		G.part(self,HATCH+Vector3(0,.109,s*.594),Vector3(1.12,.05,.052),"edaf5e")
	corners=G.group(self)
	var ink=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color("61ffcc")
	for i in 24:
		var edge=G.box(corners,Vector3.ZERO,Vector3.ONE,"61ffcc")
		edge.material_override=ink
		edge.cast_shadow=0
	corners.hide()
	ghost=G.box(self,Vector3.ZERO,Vector3.ONE,"75ecbb")
	ghost_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override=ghost_mat
	ghost.cast_shadow=0
	reset()

func reset():
	zone.degrees=22.
	pieces.clear()
	work.jobs.clear()
	for k in STORAGE:lockers[k]=Inventory.new()
	lockers[0]=lockers[9]
	var positions=[Vector3(1.093,1.31,1.383),Vector3(-.994,1.11,.694),Vector3(.48,2.775,2.336),Vector3(1.305,2.19,1.788),Vector3(1.39,2.13,.48),Vector3.ZERO,
		Vector3(1.217,2.682,1.29),Vector3(-1.217,2.682,1.78),Vector3(-1.106,.97,-1.16),Vector3(.94,1.19,1.383),Vector3(1.093,1.614,1.70),Vector3(-1.107,1.15,2.31),Vector3(.91,3.16,-.08),Vector3(1.653,2.685,1.18),Vector3.ZERO,Vector3.ZERO]
	for k in SIZE.size():
		pieces.append({"pos":positions[k],"rot":2 if k in [3,4,6] else 0,"on":k in [2,11],"wear":0,"placed":k not in [5,14,15],"grade":Spec.SPECS[k].get("grade",0),"hp":Spec.SPECS[k].hp,"paid":false,"sold":false,"exterior":k==13 or k==12})
		refresh(k)
	open=false
	shades=0
	set_extension(0.)
	ghost.hide()
	select(null)

func refresh(k):
	var d=pieces[k]
	var n=models[k]
	n.visible=d.placed
	n.position=d.pos
	n.rotation.y=d.rot*PI*.5
	colliders[k].transform=n.transform
	colliders[k].disabled=!d.placed
	if k in [0,9,10] and pieces.size()>=11:F.island(self)
	if k==2:
		n.get_node("Light").visible=d.on
		n.get_node("Bulb").material_override.emission_enabled=d.on

func select(n):
	if n==highlighted:return
	for obj in [highlighted,n]:
		if obj:
			for child in obj.find_children("*","MeshInstance3D",true,false):
				child.material_overlay=outline if obj==n else null
	highlighted=n
	var k=models.find(n)
	corners.visible=k>=0
	if k<0:return
	var b=bounds(k,n.position,pieces[k].rot).grow(.018)
	for i in 8:
		var dir=Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)
		for axis in 3:
			var edge=corners.get_child(i*3+axis)
			var dim=Vector3.ONE*.011
			dim[axis]=minf(.098,b.size[axis]*.34)
			edge.scale=dim
			edge.position=n.position+dir*(b.size-dim)*.5

func _process(dt):
	for child in get_children():
		if child.has_meta("backsplash"):child.visible=pieces[0].placed and pieces[0].pos.x>1. and absf(pieces[0].pos.z-1.383)<.01
	var sail=models[13].get_node("Sail")
	sail.scale.x=move_toward(sail.scale.x,1. if pieces[13].on else .01,dt*.82)
	for signum in [-1,1]:
		var leaf=models[9].get_node("Leaf"+str(signum))
		var opened=world.tablet and world.tablet.opened and world.tablet.locker==9
		leaf.rotation.y=move_toward(leaf.rotation.y,signum*1.32 if opened else 0.,dt*4.)
	if pieces[14].on:models[14].get_node("Rotor").rotation.x+=dt*18.
	if pieces[3].on:models[3].get_node("Rotor").rotation.x+=dt*14.
	models[4].get_node("Degrees").text="%.1f°C"%meter_temperature() if pieces[4].hp else "—"
	for i in curtains.size():
		var n=curtains[i]
		n.scale.z=move_toward(n.scale.z,1. if shades&(1<<i) else .105,dt*1.9)
		n.position.z=(1.-n.scale.z)*rails[i]

# The rigid-body collider, local walking and interaction all use this envelope.
func ladder_bounds(progress):
	var height=LADDER_HEIGHT*(.04+.96*progress)
	return AABB(LADDER_TOP-Vector3(.368,height,.05),Vector3(.736,height,.10))

func set_extension(value):
	extension=value
	hatch.rotation.x=extension*1.65
	hatch_hit.disabled=extension>.8
	ladder.scale.y=.04+.96*extension
	ladder.visible=extension>.03
	ladder_hit.disabled=!ladder.visible
	var box=ladder_bounds(extension)
	ladder_hit.shape.size=box.size
	ladder_hit.position=box.get_center()

func advance_ladder(dt):
	var next=move_toward(extension,1. if open else 0.,dt*1.43)
	if next==extension:return
	if next>extension:
		for p in world.players.values():
			if p.inside and !p.roof and p.climb==0. and ladder_bounds(next).intersects(player_box(p.offset)):
				open=false
				world.note(p,"梯子下方有人，自动收回")
				return
	set_extension(next)

func player_box(q):
	return AABB(q-Vector3(.21,0,.21),Vector3(.42,1.75,.42))

func behind_ladder(p):
	return !p.roof and p.offset.z>LADDER_TOP.z

func bounds(k,pos,rot):
	var s=SIZE[k]
	if rot%2:s=Vector3(s.z,s.y,s.x)
	return AABB(pos-s*.5,s)

func outdoors(i):
	var d=pieces[i]
	if d.exterior or i==13 or (d.pos.y>=3. and i!=2):return true
	if !car.rig:return false
	for base in car.rig.parts.values():
		if base.k==2 and base.box.grow(.035).intersects(bounds(i,d.pos,d.rot)):return true
	return false

func hit(p):
	if p.driving():return -1
	var a=to_local(p.eye())
	var b=a+global_basis.inverse()*p.aim()*3.25
	var best=INF
	var result=-1
	for i in range(STEPS+1):
		var box
		if i<CURTAIN:
			var d=pieces[i]
			if !d.placed or (outdoors(i)!=(p.roof or !p.inside)):continue
			box=bounds(i,d.pos,d.rot)
		elif i<SKY:
			if p.roof or !p.inside:continue
			var j=i-CURTAIN
			if !curtains[j].get_parent().visible:continue
			var span=Vector3(.12,1.28 if j<2 else 1.03,rails[j]*2)
			box=AABB(WINDOWS[j]-span*.5,span)
		elif !p.inside:continue
		elif i==SKY:
			box=AABB(HATCH-Vector3(.56,.14,.61),Vector3(1.12,.32,1.22))
		else:
			if !ladder.visible or p.roof:continue
			box=ladder_bounds(extension)
		var pt=box.intersects_segment(a,b)
		if i in [9,10] and pt!=null and result==0:best=INF
		if pt!=null and pt.distance_squared_to(a)<best:
			result=i
			best=pt.distance_squared_to(a)
	return result

func blocked(q):
	var person=player_box(q)
	if ladder.visible and ladder_bounds(extension).intersects(person):return true
	for i in pieces.size():
		var d=pieces[i]
		if !d.placed:continue
		var b=bounds(i,d.pos,d.rot)
		if b.intersects(person):return true
	return false

func meter_temperature():
	return environment_at(4).temperature if car.rig else zone.degrees

func reading():
	return ("车外" if outdoors(4) else "侧挂货舱" if car.rig and car.rig.pod_at(pieces[4].pos) else "主货区")+"    %.1f °C"%meter_temperature()

func candidate(p,k):
	var a=to_local(p.eye())
	var ray=global_basis.inverse()*p.aim()
	if k in [9,10]:return inset(k,a,ray) if outdoors(0)==(p.roof or !p.inside) else {}
	if k==13 or p.roof or !p.inside:return outside(p,k)
	var mode=MODE[k]
	if Spec.SPECS[k].has("modes") and ray.y<-.015:
		var floor_hit=Mount.cast(a,ray,1,.72)
		if floor_hit!=null and absf(floor_hit.x)<1.44 and floor_hit.z<5.64:mode=0
	var axis=0 if mode==1 else 1
	var plane=1.445*signf(ray.x) if axis==0 else .72 if mode==0 else 2.86
	var t=(plane-a[axis])/ray[axis] if absf(ray[axis])>=.015 else INF
	var pod=car.rig.pod_at(a)
	if !pod and axis==0 and t>0 and t<4.5:
		for candidate_pod in car.rig.pods():
			if ray.x*candidate_pod.side>0 and absf(a.z+t*ray.z-candidate_pod.pos.z)<.47:pod=candidate_pod
	if axis==0 and pod:
		t=(pod.side*2.68-a.x)/ray.x if ray.x*pod.side>.015 else INF
		if absf(ray.z)>.015:
			var end_wall=(pod.pos.z+signf(ray.z)*.888-a.z)/ray.z
			if end_wall>0 and end_wall<t:
				axis=2
				t=end_wall
	elif axis==1 and MODE[k]==2 and ray.y>.015:
		if car.rig.pod_at(a+ray*t):t=(2.81-a.y)/ray.y
		elif car.rig.coach and (a+ray*t).z>2.60:t=(3.40-a.y)/ray.y
	elif axis==0 and ray.z>.015:
		var rear=(5.64-a.z)/ray.z
		if rear<t:
			t=rear
			axis=2
	if t<0 or t>3.8:return {}
	var pos=a+ray*t
	var rot=p.place_rot if axis==1 else (1 if ray.z>0 else 3) if axis==2 else 2 if ray.x>0 else 0
	pos[axis]-=signf(ray[axis])*(SIZE[k].y if axis==1 else SIZE[k].x)*.5
	var box=bounds(k,pos,rot)
	return {"pos":pos,"rot":rot,"size":box.size,"ok":valid(box,k)}

func valid(box,k=-1):
	if car.rig and car.rig.reserved(box):return false
	if world.utility and box.intersects(AABB(world.utility.BANK-Vector3(.093,.22,.20),Vector3(.19,.44,.4))):return false
	var pod=car.rig.pod_at(box.get_center()) if car.rig else {}
	if pod:
		var z=pod.pos.z
		var side=pod.side
		if !AABB(Vector3(-2.682 if side<0 else 1.556,.719,z-.89),Vector3(1.126,2.093,1.78)).encloses(box):return false
		if pod.glazed and car.rig.skin.bay_pane(z,side).grow(.077).intersects(box):return false
		var meter=Vector3(side*2.065,1.96,z+side*.849)
		if box.intersects(AABB(meter-Vector3(.255,.16,.061),Vector3(.51,.32,.122))):return false
		if box.intersects(AABB(Vector3(-1.92 if side<0 else 1.45,.71,z-.33),Vector3(.47,1.83,.66))):return false
		if car.rig.body_in(box,16):return false
		return clear_of_contents(box)
	if car.rig and car.rig.coach and k>=0 and MODE[k]==2:
		var high=AABB(Vector3(-1.09,2.86,2.63),Vector3(2.18,.55,2.58))
		if high.encloses(box):return clear_of_contents(box)
	if !AABB(Vector3(-1.446,.719,-2.50),Vector3(2.892,2.142,8.141)).encloses(box):return false
	# Reserve driver equipment, boarding, door levers and ladder clearance.
	# Only the removable side cabinet fits under the driver's armrest.
	var recess=AABB(Vector3(-1.438,.715,-1.373),Vector3(.668,.536,.45))
	var driver_zone=AABB(Vector3(-1.45,.70,-2.51),Vector3(1.53,1.53,1.70))
	if driver_zone.intersects(box) and !(k==8 and recess.encloses(box)):return false
	for obstacle in [
		AABB(Vector3(-.10,.71,-2.52),Vector3(.84,.83,.654)),
		AABB(Vector3(-.14,2.80,-2.41),Vector3(.28,.06,1.50)),
		AABB(Vector3(1.04,.71,-2.81),Vector3(.41,.61,1.50)),
		AABB(Vector3(-.03,.70,-1.41),Vector3(.50,1.81,1.49)),
		AABB(Vector3(car.rig.skin.rear-.30,.70,5.21),Vector3(.60,1.81,.45)) if car.rig and car.rig.doors[1]>=0 else AABB(),
		AABB(Vector3(-.28,.70,.25),Vector3(.56,2.16,.5))]:
		if box.intersects(obstacle):return false
	for c in car.controls:
		if c.has("fitting") and !car.fittings[c.fitting].visible:continue
		if c.key in ["side","rear"] and box.grow(.13).has_point(c.p):return false
	if box.intersects(AABB(Vector3(-.55,.70,.69),Vector3(1.10,2.25,1.22))):return false
	if car.rig and car.rig.body_in(box,16):return false
	for side in [-1,1]:
		if box.intersects(AABB(Vector3(1.15 if side>0 else -1.45,.70,3.80),Vector3(.30,.62,1.52))):return false
	for i in WINDOWS.size():
		if !curtains[i].get_parent().visible:continue
		var s=Vector3(.18,1.31 if i<2 else 1.04,rails[i]*2)
		if box.intersects(AABB(WINDOWS[i]-s*.5,s)):return false
	return clear_of_contents(box)

func clear_of_contents(box):
	if car.rig and !Mount.clear(box,car.rig.furniture_boxes(),.008):return false
	for p in world.players.values():
		if p.sleeping and box.intersects(AABB(p.bed_return-Vector3(.23,0,.23),Vector3(.46,1.78,.46))):return false
		if p.inside and !p.roof and box.intersects(AABB(p.offset-Vector3(.23,0,.23),Vector3(.46,1.78,.46))):return false
	for body in world.cargo.goods.values():
		var size=world.cargo.dimensions(body.get_meta("kind"))
		var body_bounds=global_transform.affine_inverse()*body.global_transform*AABB(-size*.5,size)
		if box.intersects(body_bounds.grow(.015)):return false
	return true

func cycle(p,direction=1):
	for j in pieces.size()+1:
		p.plan=posmod(p.plan+1+direction,pieces.size()+1)-1
		if p.plan<0 or (!pieces[p.plan].placed and !pieces[p.plan].sold and !Packing.boxed(self,p.plan)):return

func action(p,act):
	var k=hit(p)
	if p.hammer:
		if act=="rotate":
			p.place_rot=(p.place_rot+1)%4
			return
		if act in ["next","prev"]:
			cycle(p,1 if act=="next" else -1)
			return
		if act=="throw":
			p.plan=-1
			return
		if act in ["use","grab"] and p.plan>=0:
			work.begin(p,work.INSTALL,p.plan,act)
		elif act=="grab" and k>=0 and k<CURTAIN:
			work.begin(p,work.REMOVE,k,act)
		return
	if k<0 or act not in ["grab","use"]:return
	if k<CURTAIN and !pieces[k].hp:
		world.note(p,"家具损坏 · V 装备焊枪")
		return
	if k==SKY or k==STEPS:
		if k==STEPS and !open:return
		if open and (p.roof or (k==STEPS and !behind_ladder(p))):
			if extension<.98:return
			p.climb=-1. if p.roof else 1.
			p.progress=0.
		else:
			for other in world.players.values():
				if other.roof or other.climb!=0.:return
			open=!open
	elif k>=CURTAIN:shades^=1<<(k-CURTAIN)
	elif k==1:
		if act=="grab" and drawer(p,1):
			world.open_storage(p,1)
			return
		for other in world.players.values():
			if other.sleeping:return
		p.sleeping=true
		p.bed_return=p.offset
		p.offset=pieces[1].pos+Vector3.UP*.30
		p.update_pose()
	elif drawer(p,k):
		world.open_storage(p,k)
	elif k in [2,3,10,13,14]:world.note(p,world.utility.operation(p,k))
	elif k==4:world.note(p,reading())
	elif k==0:
		world.note(p,"岛台 · 对准嵌入柜或厨具操作")
		return

func finish_work(p,k,spot):
	var d=pieces[k]
	if spot:
		d.placed=true
		d.exterior=spot.get("exterior",false)
		d.pos=spot.pos
		d.rot=spot.rot
		car.rig.stored.erase(k)
		refresh(k)
		p.plan=-1
		world.note(p,LABEL[k]+" 已安装")
		return
	d.placed=false
	refresh(k)
	if !Packing.pack(self,k,p):
		d.placed=true
		refresh(k)
		world.note(p,"没有落箱空间，请先清空附近")
		return
	d.on=false
	if k>=2:world.utility.disconnect_device(k)
	if k==0:car.rig.store_furniture([9,10].filter(func(i):return pieces[i].placed))
	world.note(p,LABEL[k]+" 已打包 · 对准箱子用小锤按 E 拆包")

func damage(k,amount):
	var d=pieces[k]
	d.hp=maxi(0,d.hp-maxi(0,amount))
	if !d.hp:
		d.on=false
		refresh(k)

func region(k):
	var d=pieces[k]
	return -1 if outdoors(k) else car.rig.pod_at(d.pos).get("id",0)

# Environmental input for future planting, aquaculture and humidity systems.
func environment_at(k):
	var id=region(k)
	if id<0:return {"temperature":outdoor(),"humidity":0.}
	var climate=zone if !id else car.rig.parts[id].zone
	return {"temperature":climate.degrees,"humidity":climate.humidity}

func wet(k):
	return environment_at(k).humidity>=.7

func effects(id):
	var cool=0.
	var heat=0.
	var active=false
	for k in [3,10,14]:
		var d=pieces[k]
		if !d.placed or !d.hp or region(k)!=id:continue
		var spec=Spec.SPECS[k]
		if k==10:
			if !world.utility.jobs.is_empty():heat+=spec.heat
		elif d.on:
			active=true
			cool=maxf(cool,spec.cool)
	return {"heat":heat,"cool":cool,"fan":active}

func tick(dt,grid):
	var temps=[]
	for d in grid.loads.values():temps.append(grid.Cargo.TYPES[d.kind].temperature)
	zone.simulate(dt,outdoor(),temps,true in car.opened or open,effects(0))

func outdoor():
	return 22.-36.*smoothstep(290.,540.,-car.position.z)

func pack():
	var rows=[open,shades,zone.degrees]
	for d in pieces:rows.append([d.pos.x,d.pos.y,d.pos.z,d.rot,d.on,0,d.placed,d.grade,d.hp,d.paid,d.sold,d.exterior])
	return rows

func restore_legacy(data):
	# Keep old switches, grades, wear and reclaimed furniture. Replace obsolete
	# kitchen and hammock transforms, then validate custom placements in order.
	reset()
	var defaults=pack()
	for k in [0,1,2,3,4,5,9,10]:pieces[k].placed=false
	for k in 6:
		var row=data[k+3]
		if !row[6]:continue
		var at=Vector3(row[0],row[1],row[2])
		if k<2 or !valid(bounds(k,at,int(row[3]))):
			var fallback=defaults[k+3]
			at=Vector3(fallback[0],fallback[1],fallback[2])
			for j in 4:row[j]=fallback[j]
			if k==5 or !valid(bounds(k,at,int(row[3]))):
				row[6]=false
				row[4]=false
				continue
		pieces[k].pos=at
		pieces[k].rot=int(row[3])
		pieces[k].placed=true
	reset()
	sync(data)

func sync(data):
	open=data[0]
	shades=int(data[1])
	zone.degrees=data[2]
	for k in mini(pieces.size(),data.size()-3):
		var r=data[k+3]
		var d=pieces[k]
		var pos=Vector3(r[0],r[1],r[2])
		if d.pos!=pos or d.rot!=r[3] or d.on!=r[4] or d.placed!=r[6]:
			d.pos=pos
			d.rot=int(r[3])
			d.on=r[4]
			d.placed=r[6]
			refresh(k)
		d.wear=0
		d.hp=clampi(int(r[8]),0,Spec.SPECS[k].hp) if r.size()>=12 else Spec.SPECS[k].hp
		d.paid=r.size()>=12 and r[9]
		d.sold=r.size()>=12 and r[10]
		d.exterior=r[11] if r.size()>=12 else k==13 or (pos.y>=3. and k!=2)
		d.grade=clampi(int(r[7]),0,QUALITY.size()-1)

	if data.size()<=12:
		for k in [9,10]:
			pieces[k].placed=pieces[0].placed
			pieces[k].pos=models[0].transform*(Vector3(-.153,-.12,0) if k==9 else Vector3(0,.304,.317))
			pieces[k].rot=pieces[0].rot
			refresh(k)
		# Existing players may already have occupied the new equipment locations.
		for k in [11,12,13]:
			var box=bounds(k,pieces[k].pos,pieces[k].rot)
			for j in 9:
				if pieces[j].placed and box.intersects(bounds(j,pieces[j].pos,pieces[j].rot)):
					pieces[k].placed=false
					pieces[k].on=false
					refresh(k)
					break

func contents():
	var rows=[]
	for k in STORAGE:rows.append(lockers[k].pack_items())
	return rows

func restore_contents(data):
	for i in mini(STORAGE.size(),data.size()):lockers[STORAGE[i]].sync_items(data[i])

func drawer(p,k):
	if k==0 or k not in lockers or !pieces[k].placed:return false
	if k>=6:return true
	var a=to_local(p.eye())
	var b=a+global_basis.inverse()*p.aim()*3.25
	var pt=bounds(k,pieces[k].pos,pieces[k].rot).intersects_segment(a,b)
	return pt!=null and pt.y<pieces[k].pos.y+(.18 if k==0 else -.025)

func inspect_piece(k):
	return Spec.card(self,k)

func interaction(p,k):
	var running=pieces[k].on
	var verb=["查看岛台","睡觉","关灯" if running else "开灯","关风扇" if running else "开风扇","读取温度",""][k] if k<6 else "打开柜子"
	if k in [10,12,13,14,15]:verb={10:"烹饪",12:"查看发电板",13:"收放遮阳篷",14:"温控",15:"查看挂画"}[k]
	if drawer(p,k) and k!=1:verb="打开储物柜"
	if k==1:verb="睡觉"
	return verb

func describe(p,ui):
	ghost.hide()
	if p.sleeping or p.climb!=0.:
		select(null)
		ui.detail.text="床上休息中 · 生命缓慢恢复" if p.sleeping else "攀爬中"
		ui.bottom.text="E 起身" if p.sleeping else "正在穿过天窗"
		ui.inspector.clear()
		return
	if p.held>=0 or p.driving():
		select(null)
		return
	var k=ui.inspector.cabin_focus
	if p.hammer:
		ui.bottom.text="长按左键 拆装   ← → 选家具   右键 拆除模式   R 旋转   长按 E 安装   H 收锤"
		ui.detail.text="小锤 · 拆除模式"
		if p.plan>=0:
			select(null)
			var spot=candidate(p,p.plan)
			ui.detail.text=LABEL[p.plan]+"  /  "+Spec.mount_text(p.plan)
			if !spot.is_empty():
				ghost.show()
				ghost.position=spot.pos
				ghost.scale=spot.size
				ghost_mat.albedo_color=Color("49f5b580" if spot.ok else "ff624480")
				ui.detail.text+="   ·   "+("可安装" if spot.ok else "空间不足")
			return
	select(models[k] if p.hammer and k>=0 and k<CURTAIN else null)
	if k<0:return
	if k<CURTAIN:
		if p.hammer:
			ui.detail.text="长按左键拆卸   ·   小锤耐久 %d%%"%p.life.condition(6)
			return
		if !pieces[k].hp:
			ui.bottom.text="V 维修焊枪   ·   H 小锤拆卸"
			return
		var verb=interaction(p,k)
		ui.detail.text=""
		ui.bottom.text=("E "+verb+"     " if verb else "")+"H 拆装   ·   V 维修   ·   F 工坊"
	elif !p.hammer:
		if k<SKY:
			ui.detail.text="窗帘  ·  "+("拉开" if shades&(1<<(k-CURTAIN)) else "合上")
		elif p.roof:ui.detail.text="下到车内"
		elif k==STEPS and !behind_ladder(p):ui.detail.text="爬上车顶" if extension>=.98 else "梯子伸缩中"
		else:ui.detail.text="关闭天窗并收梯" if open else "开启天窗并放下伸缩梯"
		ui.bottom.text="E / 左键 互动"

func inset(k,a,ray):
	if !pieces[0].placed:return {}
	var base=models[0].transform
	var local=base.affine_inverse()*a
	var dir=base.basis.inverse()*ray
	var top=k==10
	if (top and dir.y>=0) or (!top and dir.x<=0):return {}
	var at=Mount.cast(local,dir,1 if top else 0,.303 if top else -.32)
	if at==null:return {}
	if top:
		at.y=.304
		at.x=clampf(at.x,-.065,.065)
		at.z=clampf(at.z,-.462,.462)
	else:
		at.x=-.153
		at.y=clampf(at.y,-.18,-.097)
		at.z=clampf(at.z,-.249,.249)
	var pos=base*at
	var rot=pieces[0].rot
	var box=bounds(k,pos,rot)
	return {"pos":pos,"rot":rot,"size":box.size,"ok":!car.rig.occupied(box),"exterior":outdoors(0)}

func outside(p,k):
	var hit=car.rig.target(p)
	if !hit or hit.leaf>=0:return {}
	var at=hit.at
	var rot=p.place_rot
	var wall=MODE[k] in [1,5] and hit.side!=0
	if wall:
		if hit.id!=car.rig.coach or hit.has("extra"):return {}
		if abs(hit.side)==1:
			rot=0 if hit.side==1 else 2
			at.x=hit.side*(1.588+SIZE[k].x*.5)
		elif hit.side==2 and at.z>5.6 and k!=13:
			rot=3
			at.z=5.766+SIZE[k].x*.5
		else:return {}
	elif 0 in Spec.SPECS[k].get("modes",[MODE[k]]) and hit.side==0 and (at.y>2.8 or car.rig.parts.has(hit.id)):
		at.y+=SIZE[k].y*.5+.009
	else:return {}
	var box=bounds(k,at,rot)
	if hit.id in car.rig.parts and k!=13:
		at+=Mount.align(car.rig.parts[hit.id].box,box,1)
		box=bounds(k,at,rot)
	var ok=car.rig.free_surface(box,k,hit.id,hit.side if wall else 0)
	if hit.id in car.rig.parts and k!=13:
		var support=car.rig.parts[hit.id]
		ok=ok and support.k in [1,2] and !support.fold and Mount.supported(support.box,box,1)
	return {"pos":at,"rot":rot,"size":box.size,"ok":ok,"exterior":true}

# Content sources hand off an existing serial. A packed or placed serial
# cannot also be awarded to the warehouse.
func acquire(k,source):
	if source not in ["purchase","quest","loot","craft"] or k not in range(pieces.size()):return false
	var d=pieces[k]
	if !d.sold or d.placed or Packing.boxed(self,k):return false
	d.sold=false
	if k not in car.rig.stored:car.rig.stored.append(k)
	return true

func at_depot():
	return GameState.parked and GameState.in_service_zone(car.position)

func service(p,code):
	if !at_depot() or p.driving() or p.sleeping or p.held>=0 or p.position.distance_to(car.global_position)>12.:return "请停靠起点或回收站"
	if code<0 or code>=80:return "无效选择"
	var k=code%16
	var op=int(code/16)
	var d=pieces[k]
	if op==0:
		if d.sold:
			if GameState.credits<30:return "购买需要 $30"
			if !acquire(k,"purchase"):return "家具已在使用"
			GameState.credits-=30
		else:
			if d.placed or Packing.boxed(self,k):return "先用锤子拆下并拆包"
			if k in STORAGE and !lockers[k].items.is_empty():return "先清空柜子"
			for other in world.players.values():
				if other.plan==k or (other.work and other.work[1]==k):return "先退出安装模式"
			GameState.credits+=20
			d.sold=true
			car.rig.stored.erase(k)
	elif op==1:
		if absf(car.position.z+GameState.LAST)>=13.:return "城市维修点在最后一站"
		if d.sold or d.hp>=Spec.SPECS[k].hp:return "没有需要修理的家具"
		if GameState.credits<15:return "维修需要 $15"
		if world.players.values().any(func(o):return o.work and o.work[1]==k):return "家具正在施工"
		GameState.credits-=15
		d.hp=Spec.SPECS[k].hp
		d.paid=false
		refresh(k)
	elif op==2:
		if p.life.certificate>=3:return "已持有特级证书"
		p.life.certificate+=1
	elif op==3:
		p.life.parts+=10
	else:
		for tool in [6,7]:
			if !p.life.has_kind(tool) and !p.life.add(tool):return "背包空间不足"
	SaveSystem.save_station(world.grid,world.cargo)
	return ["已购入" if !d.sold else "已出售","家具已修复","已领取维修证书","已领取 10 零件","已检查工具"][op]
