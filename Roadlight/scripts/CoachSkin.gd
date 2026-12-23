extends RefCounted
# Build each wall from its unbroken surface minus currently installed openings.
# Coordinates on the two side walls are longitudinal Z and vertical Y.
const G=preload("res://scripts/Geo.gd")
const DEFAULTS=[[1,2.07,-2.105],[-1,2.07,-2.105],[-1,2.13,.225],[1,2.13,4.275],[-1,2.13,4.275]]
var rig
var frames=[null,null]
var cab_glass=[[],[]]
var plugs=[null,null]
var car
var lights=[]
var bay_glass=true
var side=1
var center=-.51

func _init(owner_rig):
	rig=owner_rig
	car=rig.car
	for node in car.shell.find_children("*","Node3D",true,false):
		if node.name.begins_with("DoorRebate"):frames[1 if node.position.z>4 else 0]=node
		if node.name.begins_with("CabPlug"):plugs[0 if node.position.x>0 else 1]=node
		if (node.name.begins_with("Pane") or node.name.begins_with("WindowSeal")) and absf(node.position.x)>1.:
			cab_glass[0 if node.position.x>0 else 1].append(node)
	reset()

func reset():
	lights=DEFAULTS.duplicate(true)
	bay_glass=true
	side=1
	center=-.51

func pack():
	return [side,center,lights.duplicate(true),bay_glass]

func sync(data):
	bay_glass=data[3]
	side=int(data[0])
	center=data[1]
	lights=data[2].duplicate(true)
	for row in lights:row[0]=int(row[0])

func pane(i,loc):
	var s=Vector3(.117,1.15 if i<2 else .88,1.60 if i<2 else 1.48 if i==2 else 1.94)
	return AABB(Vector3(loc[0]*1.498,loc[1],loc[2])-s*.5,s)

func doorway(signum,z):
	return AABB(Vector3(signum*1.50-.06,.67,z-.51),Vector3(.12,2.12,1.02))

func access(signum,z):
	return AABB(Vector3(1.06 if signum>0 else -1.69,.658,z-.519),Vector3(.63,2.13,1.038))

func anchor(signum,z):
	return Transform3D(Basis(Vector3.UP,PI if signum<0 else 0.),Vector3(1.637*signum,1.73,z+.51*signum))

func side_pass(q):
	return rig.doors[0]>=0 and car.opening[0]>.85 and absf(q.z-center)<.365

func bay_pane(z):
	return AABB(Vector3(-2.81,1.608,z-.797),Vector3(.133,.796,1.594))

func window_index(point):
	if bay_glass and rig.bay() and bay_pane(rig.bay().pos.z).has_point(point):return 5
	for i in 5:
		if lights[i][0] and pane(i,lights[i]).grow(.086).has_point(point):return i
	return -1

func aperture_free(box):
	for i in 5:
		if lights[i][0] and pane(i,lights[i]).grow(.05).intersects(box):return false
	if rig.bay() and rig.portal(rig.bay().pos.z).intersects(box):return false
	return true

func door_plan(hit,reinforced):
	var at=hit.at
	var i=hit.leaf
	if absf(at.x)>1.78 and i<0:return {"why":"请选择主车厢外壁"}
	var signum=side
	var z=center
	var swapping=i>=0
	if !swapping:
		if at.z>5.54 and absf(at.x)<1.22:i=1
		elif absf(at.x)>1.32 and at.z>=-1.23 and at.z<=3.22:
			i=0
			signum=int(signf(at.x))
			z=clampf(at.z,-.714,2.704)
		else:return {"why":"对准车厢侧壁或车尾平面"}
		if rig.doors[i]>=0:return {"why":"先右键回收原车门，再选择新位置"}
	if car.hinges[i].holder:return {"why":"请先松开门板"}
	var id=(9 if reinforced else 7)+i
	if swapping and id==rig.doors[i]:return {"why":"当前已安装 · R 切换门型"}
	var b=doorway(signum,z) if !i else rig.path_box(1,0.)
	var result={"id":id,"leaf":i,"box":b,"z":z,"sign":signum,"why":"","store":[]}
	if swapping:return result
	if !i and !aperture_free(b):result.why="请避开窗户和侧舱通道"
	if !i and signum>0 and z>-.34:result.why="请给油箱盖留出开门空间"
	if !i and signum<0 and z<.37:result.why="前轮和驾驶位没有足够的开门空间"
	var corridor=access(signum,z) if !i else b.grow(.12)
	if rig.occupied(corridor):result.why="请先清空出入口"
	for player in rig.world.players.values():
		if player.sleeping:result.why="请先起床"
	var pivot=anchor(signum,z)
	for j in 25:
		var swing=rig.path_box(i,j/24.)
		if !i:
			var rot=pivot.basis*Basis(Vector3.UP,PI*(.5-j/24.))
			swing=Transform3D(rot,pivot.origin+rot*Vector3(.51,0,-.137))*AABB(Vector3(-.503,-1.053,-.051),Vector3(1.006,2.106,.102))
		for d in rig.parts.values():
			if swing.grow(.095).intersects(d.box):result.why="组件挡住了车门展开路径"
	result.store=rig.affected(corridor)
	return result

func glass_plan(hit,wide):
	var at=hit.at
	var s=int(signf(at.x))
	if absf(at.x)<1.33 or at.z>5.46:return {"why":"瞄准侧壁 · 右键回收已有车窗"}
	if window_index(at)>=0:return {"why":"右键回收车窗后可重新定位"}
	if rig.bay() and hit.id==1 and at.x< -2.65:
		if bay_glass:return {"why":"瞄准侧舱玻璃，右键回收"}
		var panel=bay_pane(rig.bay().pos.z)
		var plan={"id":16,"box":panel,"why":"","store":rig.affected(panel.grow(.077))}
		for part in rig.parts.values():
			if part.parent==1 and part.box.intersects(panel.grow(.024)):plan.why="组件挡住了侧舱玻璃"
		return plan
	if absf(at.x)>1.69 or rig.parts.has(hit.id):return {"why":"请对准空白车壁"}
	var i=0 if s>0 else 1
	var loc=DEFAULTS[i].duplicate()
	if at.z>=-1.23:
		i=-1
		for j in ([3,4,2] if wide else [2,3,4]):
			if !lights[j][0]:
				i=j
				break
		if i<0:return {"why":"请先右键回收一扇车厢窗"}
		var w=.74 if i==2 else .97
		loc=[s,clampf(at.y,2.074,2.29),clampf(at.z,-1.18+w,5.40-w)]
	elif lights[i][0] or at.z< -2.94:return {"why":"请对准可安装的侧壁"}
	var b=pane(i,loc)
	var result={"id":11+i,"window":loc,"box":b,"why":"","store":[]}
	if !aperture_free(b) or (rig.doors[0]>=0 and doorway(side,center).grow(.052).intersects(b)):result.why="与车门、窗户或通道重叠"
	for d in rig.parts.values():
		if b.grow(.095).intersects(d.box):result.why="外侧有组件遮挡"
	if i>=2:
		var area=b.grow(.135)
		result.store=rig.affected(area)
		if rig.occupied(area):result.why="请先清空窗边"
	return result

func assemble(art):
	var room=car.cabin
	for i in 2:
		frames[i].visible=rig.doors[i]>=0
		car.fittings[i].visible=rig.doors[i]>=0
		for n in cab_glass[i]:n.visible=lights[i][0]!=0
		plugs[i].visible=lights[i][0]==0
	var pivot=anchor(side,center)
	car.doors[0].position=pivot.origin
	car.hinges[0].base_angle=PI if side<0 else 0.
	frames[0].position=Vector3(1.5*side,1.73,pivot.origin.z)
	frames[0].rotation.y=side*PI*.5
	car.fittings[0].transform=Transform3D(pivot.basis,Vector3(0,0,center+.51*side))
	for c in car.controls:
		if c.has("fitting"):c.p=car.fittings[c.fitting].transform*c.node.position
	if rig.doors[1]<0:
		art.slab(Vector3(0,1.73,5.695),Vector3(1.621,2.121,.11),art.IVORY,"enamel",.002)
	for i in 5:
		var loc=lights[i]
		var node=room.curtains[i].get_parent()
		node.visible=loc[0]!=0
		if !loc[0]:continue
		room.WINDOWS[i]=Vector3(1.39*loc[0],loc[1],loc[2])
		node.position=room.WINDOWS[i]
		if i>=2:glass(art,i,loc)
	for signum in [-1,1]:
		var cuts=[]
		if rig.doors[0]>=0 and side==signum:cuts.append(doorway(side,center))
		if rig.bay() and signum==-1:cuts.append(AABB(Vector3(-1.59,.695,rig.bay().pos.z-.47),Vector3(.16,2.085,.94)))
		for i in range(2,5):
			if lights[i][0]==signum:cuts.append(pane(i,lights[i]))
		fill(art,signum,Rect2(-1.23,.67,4.45,.92),cuts)
		fill(art,signum,Rect2(-1.23,1.59,6.69,1.2),cuts)

func fill(art,signum,rect,cuts):
	var pieces=[rect]
	for cut in cuts:
		var next=[]
		var hole=Rect2(cut.position.z,cut.position.y,cut.size.z,cut.size.y)
		for region in pieces:
			var overlap=region.intersection(hole)
			if !overlap.has_area():
				next.append(region)
				continue
			var a=region.position
			var b=region.end
			var x=overlap.position
			var y=overlap.end
			for part in [Rect2(a.x,a.y,x.x-a.x,b.y-a.y),Rect2(y.x,a.y,b.x-y.x,b.y-a.y),Rect2(x.x,a.y,y.x-x.x,x.y-a.y),Rect2(x.x,y.y,y.x-x.x,b.y-y.y)]:
				if part.size.x>.001 and part.size.y>.001:next.append(part)
		pieces=next
	for r in pieces:
		var mid=r.get_center()
		art.solid(Vector3(signum*1.4975,mid.y,mid.x),Vector3(.105,r.size.y,r.size.x))
		G.box(art,Vector3(signum*1.4975,mid.y,mid.x),Vector3(.105,r.size.y,r.size.x),art.IVORY).material_override=G.finish(art.IVORY,"enamel")
		if r.position.y<1.23 and r.end.y>1.47:
			art.panel(Vector3(signum*1.55,1.359,mid.x),Vector3(.013,.189,r.size.x),art.MINT)
			art.panel(Vector3(signum*1.55,1.247,mid.x),Vector3(.012,.016,r.size.x),art.INK)
			art.panel(Vector3(signum*1.434,1.12,mid.x),Vector3(.027,.795,r.size.x),"bb8452","oak")

func glass(art,i,loc):
	var b=pane(i,loc)
	var mid=b.get_center()
	var w=b.size.z
	art.owner_id=i+11
	art.solid(mid,b.size)
	var pane_mesh=G.box(art,mid,Vector3(.012,.864,w-.044),art.INK)
	pane_mesh.material_override=car.glass
	pane_mesh.cast_shadow=0
	for s in [-1,1]:
		art.panel(mid+Vector3.UP*s*.426,Vector3(.148,.071,w+.036),art.INK)
		art.panel(mid+Vector3.BACK*s*(w*.5-.017),Vector3(.146,.816,.069),art.INK)
	art.panel(mid+Vector3.BACK*.175,Vector3(.047,.838,.038),art.INK)
	art.panel(mid+Vector3(.06*loc[0],.472,0),Vector3(.113,.062,w+.064),art.IVORY)
	art.panel(mid+Vector3(-.098*loc[0],-.475,0),Vector3(.124,.038,w+.036),"b57b4d","oak")
	art.owner_id=0
