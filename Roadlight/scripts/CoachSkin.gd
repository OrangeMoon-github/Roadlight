extends RefCounted
# Build each wall from its unbroken surface minus currently installed openings.
# Coordinates on the two side walls are longitudinal Z and vertical Y.
const G=preload("res://scripts/Geo.gd")
const DEFAULTS=[[1,2.07,-2.105],[-1,2.07,-2.105],[-1,2.13,.225],[1,2.13,4.275],[-1,2.13,4.275]]
const Mount=preload("res://scripts/Mount.gd")
var rig
var frames=[null,null]
var cab_glass=[[],[]]
var plugs=[null,null]
var car
var lights=[]
var bay_glass=true
var side=1
var center=-.51
var rear=0.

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
	extra=[]
	rear=0.
	lights=DEFAULTS.duplicate(true)
	bay_glass=true
	side=1
	center=-.51

func pack():
	return [side,center,lights.duplicate(true),bay_glass,extra.duplicate(true),rear]

func sync(data):
	rear=data[5] if data.size()>5 else 0.
	extra=data[4].duplicate(true) if data.size()>4 else []
	for row in extra:
		if row:
			for i in [0,1,5]:row[i]=int(row[i])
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

func rear_pass(x):
	if rig.doors[1]>=0 and car.opening[1]>.8 and absf(x-rear)<.48:return true
	for i in tracks:
		var d=extra[i]
		if d[1]==2 and !d[0] and tracks[i].f>.94 and absf(x-d[3])<.36:return true
	return false

func access(signum,z):
	if signum==2:return AABB(Vector3(z-.519,.658,5.18),Vector3(1.038,2.13,.72))
	return AABB(Vector3(1.06 if signum>0 else -1.69,.658,z-.519),Vector3(.63,2.13,1.038))

func anchor(signum,z):
	return Transform3D(Basis(Vector3.UP,PI if signum<0 else 0.),Vector3(1.637*signum,1.73,z+.51*signum))

func side_pass(q):
	return rig.doors[0]>=0 and car.opening[0]>.85 and absf(q.z-center)<.365

func bay_pane(z,signum=-1):
	return AABB(Vector3(-2.81 if signum<0 else 2.677,1.608,z-.797),Vector3(.133,.796,1.594))

func window_index(point):
	for pod in rig.pods():
		if pod.glazed and bay_pane(pod.pos.z,pod.side).has_point(point):return 5
	for i in 5:
		if lights[i][0] and pane(i,lights[i]).grow(.086).has_point(point):return i
	return -1

func aperture_free(box):
	if conflicts(box):return false
	for i in 5:
		if lights[i][0] and pane(i,lights[i]).grow(.05).intersects(box):return false
	for pod in rig.pods():
		if rig.portal(pod.pos.z,pod.side).intersects(box):return false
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
		if rig.doors[i]>=0:return more_plan(at,0,reinforced) if i==0 else {"why":"车尾已安装门板"}
	if i==1 and !swapping and (absf(at.x)>.81 or conflicts(Mount.face(Vector3(0,1.73,5.695),Vector2(2.2,2.12),2))):
		return more_plan(at,0,reinforced)
	if car.hinges[i].holder:return {"why":"请先松开门板"}
	var id=(9 if reinforced else 7)+i
	if swapping and id==rig.doors[i]:return {"why":"当前已安装 · R 切换门型"}
	var x=rear if swapping else clampf(at.x,-.29,.29)
	var b=doorway(signum,z) if !i else Mount.face(Vector3(x,1.73,5.695),Vector2(1.62,2.12),2)
	var result={"id":id,"leaf":i,"rear":x,"box":b,"z":z,"sign":signum,"why":"","store":[]}
	if swapping:return result
	if !i and !aperture_free(b):result.why="请避开窗户和侧舱通道"
	if !i and b.grow(.09).intersects(Mount.FUEL):result.why="请给油箱盖留出开门空间"
	if !i and signum<0 and z-.51< -1.37:result.why="前轮和驾驶位没有足够的开门空间"
	var corridor=access(signum,z) if !i else b.grow(.12)
	if rig.occupied(corridor):result.why="请先清空出入口"
	for player in rig.world.players.values():
		if player.sleeping:result.why="请先起床"
	var pivot=anchor(signum,z)
	for j in 25:
		var swing=rig.path_box(i,j/24.)
		if i:swing.position.x+=x-rear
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
	if at.z>5.60 and absf(at.x)<1.23:return more_plan(at,1,false)
	if absf(at.x)<1.33 or at.z>5.46:return {"why":"瞄准侧壁 · 右键回收已有车窗"}
	if window_index(at)>=0:return {"why":"右键回收车窗后可重新定位"}
	var pod=rig.parts.get(hit.id,{})
	if pod and pod.k==rig.BAY and !pod.fold and absf(at.x)>2.65:
		if pod.glazed:return {"why":"瞄准侧舱玻璃，右键回收"}
		var panel=bay_pane(pod.pos.z,pod.side)
		var plan={"id":16,"pod":pod.id,"box":panel,"why":"","store":rig.affected(panel.grow(.077))}
		for part in rig.parts.values():
			if part.parent==pod.id and part.box.intersects(panel.grow(.024)):plan.why="组件挡住了侧舱玻璃"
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
		if i<0:return more_plan(at,1,false)
		var w=.74 if i==2 else .97
		loc=[s,glass_height(at,w*2.),clampf(at.z,-1.18+w,5.40-w)]
	elif lights[i][0] or at.z< -2.94:return {"why":"请对准可安装的侧壁"}
	var b=pane(i,loc)
	var result={"id":11+i,"window":loc,"box":b,"why":"","store":[]}
	if b.intersects(Mount.FUEL):result.why="与油箱盖重叠"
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
	car.doors[1].position.x=rear-.81
	frames[1].position.x=rear-.81
	car.fittings[1].position.x=rear
	var pivot=anchor(side,center)
	car.doors[0].position=pivot.origin
	car.hinges[0].base_angle=PI if side<0 else 0.
	frames[0].position=Vector3(1.5*side,1.73,pivot.origin.z)
	frames[0].rotation.y=side*PI*.5
	car.fittings[0].transform=Transform3D(pivot.basis,Vector3(0,0,center+.51*side))
	for c in car.controls:
		if c.has("fitting"):c.p=car.fittings[c.fitting].transform*c.node.position
	tracks.clear()
	var cut=[Rect2(rear-.81,.67,1.62,2.12)] if rig.doors[1]>=0 else []
	for j in extra.size():
		if extra_live(j) and extra[j][1]==2:
			var b=extra_box(j)
			cut.append(Rect2(b.position.x,b.position.y,b.size.x,b.size.y))
			build_extra(art,j)
	for rect in Mount.subtract(Rect2(-1.10,.67,2.20,2.12),cut):
		var c=rect.get_center()
		art.slab(Vector3(c.x,c.y,5.695),Vector3(rect.size.x,rect.size.y,.11),art.IVORY,"enamel",.002)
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
		for j in extra.size():
			if extra_live(j) and extra[j][1]==signum:
				cuts.append(extra_box(j))
				build_extra(art,j)
		if rig.doors[0]>=0 and side==signum:cuts.append(doorway(side,center))
		for pod in rig.pods():
			if pod.side==signum:cuts.append(AABB(Vector3(1.5*signum-.08,.695,pod.pos.z-.47),Vector3(.16,2.085,.94)))
		for i in range(2,5):
			if lights[i][0]==signum:cuts.append(pane(i,lights[i]))
		fill(art,signum,Rect2(-1.23,.67,4.45,.92),cuts)
		fill(art,signum,Rect2(-1.23,1.59,6.69,1.2),cuts)

func fill(art,signum,rect,cuts):
	var openings=[]
	for cut in cuts:openings.append(Rect2(cut.position.z,cut.position.y,cut.size.z,cut.size.y))
	var pieces=Mount.subtract(rect,openings)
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

# Compact roll-up doors and windows use the same skin cutter as factory units.
var extra=[]
var tracks={}
func extra_live(i):
	return i>=0 and i<extra.size() and !extra[i].is_empty()

func wall_point(d):
	return Vector3(d[3],d[2],5.695) if d[1]==2 else Vector3(1.5*d[1],d[2],d[3])

func extra_center(i):
	return wall_point(extra[i])

func opening(d):
	if d[1]==2:return Mount.face(wall_point(d),Vector2(1.48,.88) if d[0] else Vector2(1.02,2.12),2)
	return doorway(d[1],d[3]) if d[0]==0 else pane(2,[d[1],d[2],d[3]])

func extra_box(i):
	return opening(extra[i])

func conflicts(b):
	for i in extra.size():
		if extra_live(i) and extra_box(i).grow(.081).intersects(b):return true
	return false

func glass_height(at,width):
	var above_wheel=at.z<5.60 and at.z+width*.5>3.22
	return clampf(at.y,2.074 if above_wheel else 1.16,2.29)

func more_plan(at,kind,armored):
	var s=int(signf(at.x))
	var y=1.73 if !kind else glass_height(at,1.48)
	var z=clampf(at.z,-.70,2.70) if !kind else clampf(at.z,-.44,4.66)
	if at.z>5.60:
		if rig.doors[1]>=0:return {"why":"请先回收尾门"}
		s=2
		var half=.36 if kind else .59
		z=clampf(at.x,-half,half)
	var box=opening([kind,s,y,z])
	var area=access(s,z) if !kind else box.grow(.127)
	var data={"id":13 if kind else 9 if armored else 7,"box":box,"extra":[kind,s,y,z,false,100,armored],"why":"","store":rig.affected(area)}
	if !aperture_free(box) or (rig.doors[0]>=0 and doorway(side,center).grow(.08).intersects(box)):data.why="安装面已有开口"
	if box.intersects(Mount.FUEL):data.why="与油箱盖重叠"
	if rig.occupied(area):data.why="请清空开口附近"
	for p in rig.world.players.values():
		if p.sleeping and 1 in data.store:data.why="床上有人"
	for part in rig.parts.values():
		if box.grow(.08).intersects(part.box):data.why="与外部组件重叠"
	return data

func passage(q):
	if rig.doors[0]>=0 and car.opening[0]>.85 and absf(q.z-center)<.365 and (absf(q.x)<.7 or q.x*side>0):return side
	for i in tracks:
		var d=extra[i]
		if d[1]!=2 and d[0]==0 and tracks[i].f>.94 and absf(q.z-d[3])<.36 and (absf(q.x)<.7 or q.x*d[1]>0):return d[1]
	return 0

func toggle_extra(i):
	var d=extra[i]
	if d[5]<=0 or (!d[0] and d[4] and rig.occupied(access(d[1],d[3]))):return
	d[4]=!d[4]

func build_extra(art,i):
	var d=extra[i]
	var b=extra_box(i)
	var mid=b.get_center()
	var slide=G.group(art,mid)
	var hit=art.solid(mid,b.size)
	hit.set_meta("extra",i)
	var side_sign=1 if d[1]==2 else d[1]
	var half=(b.size.x if d[1]==2 else b.size.z)*.5
	var frame=G.group(art,mid)
	if d[1]==2:
		frame.rotation.y=-PI*.5
		slide.rotation.y=-PI*.5
	for s in [-1,1]:
		G.part(frame,Vector3.BACK*(half+.005)*s,Vector3(.157,b.size.y,.055),art.INK)
		G.part(frame,Vector3.UP*(b.size.y*.5-.018)*s,Vector3(.147,.045,2.*half),art.ALLOY)
	if d[0]:
		var glass=G.box(frame,Vector3.ZERO,Vector3(.018,.88,1.48),art.INK)
		glass.material_override=car.glass
		glass.cast_shadow=0
		G.part(slide,Vector3(-.088*side_sign,0,0),Vector3(.026,.86,1.43),art.MINT,"hide")
	else:
		for j in 16:
			G.part(slide,Vector3(0,.99375-j*.1325,0),Vector3(.103,.132,.99),art.MINT if j in [10,11] else "9aaeb5" if d[6] else art.IVORY,"steel",.009)
		for s in [-1,1]:
			var button=mid+frame.basis*Vector3(s*.087,-.084,.456)
			art.panel(button,Vector3(.063,.245,.094),art.GOLD)
			art.solid(button,Vector3(.125,.261,.074) if d[1]==2 else Vector3(.074,.261,.125)).set_meta("extra",i)
		G.part(frame,Vector3(.16*side_sign,-1.34,0),Vector3(.428,.074,.934),art.INK)
	tracks[i]={"node":slide,"hit":hit,"f":float(d[4])}

func animate(dt):
	for i in tracks:
		var d=extra[i]
		var t=tracks[i]
		if !d[0] and !d[4] and t.f>.05 and rig.occupied(access(d[1],d[3])):d[4]=true
		t.f=move_toward(t.f,float(d[4]),dt*1.5)
		var mid=extra_center(i)
		t.node.scale.y=maxf(.026,1.-t.f)
		t.node.position.y=mid.y+t.f*(.43 if d[0] else 1.025)
		if !d[0]:
			t.hit.position.y=t.node.position.y
			t.hit.shape.size.y=2.12*t.node.scale.y
