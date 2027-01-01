extends RefCounted
## Electrical / engine / cooking / control wiring.
## Endpoints: 0 house battery, 1 engine alternator, 2..N-1 furniture serials,
## 40/41 side & rear door group, 42 lights, 43 horn, 100..107 dashboard controls.
const G=preload("res://scripts/Geo.gd")
const DB=preload("res://scripts/Installables.gd")
const Packing=preload("res://scripts/Packing.gd")
const KEYS=["side","rear","lamp","interior","fan","horn","aux1","aux2"]
const BANK=Vector3(1.364,1.89,3.01)
const MOTOR=Vector3(0,1.01,-3.61)
const CAP=1200.
var w
var car
var room
var cables=[]
var bindings=[]
var charge=840.
var production=0.
var demand=0.
var alternator=0
var engine_temp=22.
var wear=[100.,100.]
var console=false
var panel
var screen
var hood
var block
var opened=false
var aux
var engine_type=1
var drop_meta={}
var jobs={}
var book
var ballast=0.
var rated=820.

func _init(world):
	w=world
	car=w.car
	room=car.cabin
	panel=G.group(car,BANK)
	G.part(panel,Vector3.ZERO,Vector3(.145,.435,.385),"204651","enamel",.027)
	G.part(panel,Vector3(-.071,.025,0),Vector3(.024,.238,.336),"10232c")
	screen=G.sign_text(panel,Vector3(-.09,.024,0),"","90ffe1",.055,-PI/2)
	for i in 4:
		G.cyl(panel,Vector3(-.085,-.157,(i-1.5)*.077),.022,.026,"eeb861" if i<2 else "79d7b1").rotation.z=PI/2
	hood=G.group(car,Vector3(0,1.28,-3.602))
	G.part(hood,Vector3(0,-.25,-.054),Vector3(1.21,.50,.075),"20414b","steel",.033)
	for i in 6:G.part(hood,Vector3(0,-.064-i*.073,-.099),Vector3(1.134,.023,.025),"809595","alloy",.009)
	block=G.group(car,MOTOR)
	G.part(block,Vector3.ZERO,Vector3(.99,.41,.12),"222e3a","steel")
	for s in [-1,1]:
		for j in 4:
			G.part(block,Vector3(s*(.13+j*.09),.022,-.069),Vector3(.08,.263,.047),"af784a","alloy").rotation.z=s*.25
		G.cyl(block,Vector3(.08*s,.01,-.103),.056,.02,"809599").rotation.x=PI/2
	aux=G.group(car,Vector3(.666,1.53,-2.584))
	G.part(aux,Vector3.ZERO,Vector3(.335,.142,.088),"254c52")
	for i in 2:
		var x=(i-.5)*.15
		G.part(aux,Vector3(x,0,.055),Vector3(.122,.10,.038),"519b92")
		G.sign_text(aux,Vector3(x,0,.078),"A"+str(i+1),"fff4d8",.046)
		car.control(KEYS[6+i],aux.position+Vector3(x,0,.078),.074)
	book=G.group(w,Vector3(6.24,.93,3.262))
	G.part(book,Vector3.ZERO,Vector3(.144,.22,.158),"ce873d","oak")
	G.sign_text(book,Vector3(-.081,0,0),"MENU","fff6d1",.041,-PI/2)
	reset()

func reset():
	cables=[1,2,3,10,11,12]
	bindings=[[40],[41],[42],[2],[3],[43],[],[]]
	charge=840.
	alternator=0
	engine_temp=22.
	wear=[100.,100.]
	console=false
	opened=false
	engine_type=1
	jobs.clear()
	drop_meta.clear()
	aux.visible=false
	block.visible=true

func state():
	return [cables.duplicate(),bindings.duplicate(true),charge,alternator,engine_temp,wear.duplicate(),console,opened,engine_type,drop_meta.duplicate(true)]

func restore(data):
	if data.size()!=10:return
	cables=data[0].map(func(v):return int(v))
	for i in 8:bindings[i]=data[1][i].map(func(v):return int(v))
	charge=clampf(data[2],0.,CAP)
	alternator=clampi(int(data[3]),0,3)
	engine_temp=data[4]
	wear=data[5].duplicate()
	console=data[6]
	opened=data[7]
	engine_type=clampi(int(data[8]),1,2)
	drop_meta=data[9].duplicate(true)
	aux.visible=console

func _furniture_endpoint(id:int) -> bool:
	return id>=2 and id<DB.furniture_count()

func name_of(id):
	if id<0:return "未选择"
	if id==0:return "生活电源"
	if id==1:return "发电机"
	if _furniture_endpoint(id):return room.LABEL[id]
	if id>=40 and id<44:return ["侧门","尾门","车灯","喇叭"][id-40]
	if id>=100 and id<108:return ["前门键","尾门键","车灯键","顶灯键","风扇键","喇叭键","A1","A2"][id-100]
	return "端点"

func at(id):
	if id==0:return BANK
	if id==1:return MOTOR
	if _furniture_endpoint(id):return room.pieces[id].pos
	if id in [40,41]:
		# nearest openable door surface (fallback to old lever area)
		for e in w.rig.extensions:
			var d=w.rig.ext_def(e)
			if d.get("type","")=="opening" and d.get("opens",false):
				var n=w.rig.face_normal(e.face)
				if (id==41 and n.z>.9) or (id==40 and absf(n.x)>.9):
					var info=w.rig.face_info(e.host,e.face)
					return w.rig.face_point(info,e.u,e.v)
		return Vector3(1.49,1.64,-1.15) if id==40 else Vector3(.2,1.6,5.7)
	if id in [42,43]:return Vector3(.2,1.1,-3.535)
	if id>=100 and id<108:
		for c in car.controls:
			if c.key==KEYS[id-100] and c.p.z< -2.:return c.p
	return Vector3.ZERO

func installed(id):
	if id in [0,1,42,43]:return true
	if id in [40,41]:
		for e in w.rig.extensions:
			var d=w.rig.ext_def(e)
			if d.get("type","")=="opening" and d.get("opens",false):
				var n=w.rig.face_normal(e.face)
				if (id==40 and absf(n.x)>.9) or (id==41 and n.z>.9):return true
		return false
	if id>=100:return id<106 or console
	if _furniture_endpoint(id):
		var p=room.pieces[id]
		return p.placed and p.hp>0
	return false

func disconnect_device(id):
	cables.erase(id)
	for row in bindings:row.erase(id)

func powered(id):
	return cables.has(id) and charge>0.01 and installed(id)

func aim_box(p,center,size,reach=3.6):
	var a=car.to_local(p.eye())
	var dir=car.global_basis.inverse()*p.aim()
	return AABB(center-size*.5,size).intersects_segment(a,a+dir*reach)!=null

func socket(p):
	var ctrl=car.aimed_control(p)
	if ctrl and ctrl.key in KEYS and ctrl.p.z< -2.:return 100+KEYS.find(ctrl.key)
	if p.inside and aim_box(p,BANK,Vector3(.21,.48,.42)):return 0
	if !p.inside and car.to_local(p.position).z< -3.45 and aim_box(p,MOTOR,Vector3(1.24,.64,.4),4.6):return 1
	var k=room.hit(p)
	if k>=2 and k<DB.furniture_count():
		var d=DB.furniture_def(k)
		if d.has("watts") or d.has("generate") or d.get("interact","") in ["lamp","fan","cook","cooler","awning"]:return k
	return -1

func wire(p,id):
	if id<0:return "瞄准接线端子"
	if p.pin_a<0:
		p.pin_a=id
		return name_of(id)+"  ·  选择另一端"
	var first=p.pin_a
	p.pin_a=-1
	if first==id or !installed(first) or !installed(id):return "端点无效"
	if p.signal_mode:
		var key=id if id>=100 and id<108 else first
		if key<100 or key>107:return "控制线一端须为按钮"
		var endpoint=first if key==id else id
		if endpoint<2 or endpoint>=100 or !_furniture_endpoint(endpoint):return "请选择可控设备"
		var line=bindings[key-100]
		if endpoint in line:
			line.erase(endpoint)
			return "已断开 "+name_of(endpoint)
		line.append(endpoint)
		return "已连接 "+name_of(first)+"  ·  "+name_of(id)
	# Power wiring
	var endpoint=id if first==0 else first
	if id!=0 and first!=0:return "电力线一端须为生活电源"
	if endpoint==0:return "端点无效"
	if endpoint==1:
		pass # engine generator to house battery
	elif !_furniture_endpoint(endpoint):return "请选择可接电的家具设备"
	if endpoint in cables:
		cables.erase(endpoint)
		return "已断开 "+name_of(endpoint)
	cables.append(endpoint)
	return "已连接 "+name_of(first)+"  ·  "+name_of(id)

func switch_device(id):
	if !installed(id):return
	if id in [40,41]:w.rig.toggle_door_group("side" if id==40 else "rear")
	elif id==42:car.operate("lamp")
	elif id==43:car.operate("horn")
	elif _furniture_endpoint(id):
		var d=DB.furniture_def(id)
		var p=room.pieces[id]
		if d.get("interact","")=="awning":
			p.on=!p.on
			room.refresh(id)
			return
		if !powered(id):return
		if d.get("interact","")=="sleep":return
		p.on=!p.on
		room.refresh(id)

func button(key):
	for id in bindings[KEYS.find(key)]:switch_device(id)

func targets(key):
	var names=[]
	for id in bindings[KEYS.find(key)]:
		if installed(id):names.append(name_of(id))
	return "、".join(names) if names else "未绑定"

func operation(p,id):
	var d=DB.furniture_def(id)
	if id==10:
		if !powered(10):return "厨具未通电"
		p.cook=[0,0,-1,0.,0,0.]
		return "烹饪台"
	if d.get("interact","")=="awning":
		var piece=room.pieces[id]
		piece.on=!piece.on
		room.refresh(id)
		return name_of(id)+(" 已展开" if piece.on else " 已收起")
	if !powered(id):return "请将设备接入有电的生活电源"
	switch_device(id)
	return name_of(id)+(" 已开启" if room.pieces[id].on else " 已关闭")

func capacity():
	rated=820. if engine_type==1 else 1720.
	var report=w.rig.weight_report()
	ballast=report.total
	return ballast/rated

func factor():
	if wear[engine_type-1]<=0 or engine_temp>=123. or GameState.fuel<=0:return 0.
	return clampf(1.-maxf(0.,ballast/rated-.7)*.85,0.,1.)*clampf((126.-engine_temp)/24.,0.,1.)

func tick(dt):
	for row in w.supplies.dropped:
		if !room.Inventory.edible(row[0]):continue
		var food=drop_meta.get(str(row[5]))
		if food!=null:food[1]=maxf(0.,food[1]-dt*.055)
	var load_ratio=capacity()
	var running=absf(car.speed)>.25 or alternator>0
	var gen=alternator*260. if cables.has(1) and GameState.fuel>0 and wear[engine_type-1]>0 and engine_temp<123. else 0.
	GameState.fuel=maxf(0.,GameState.fuel-dt*gen*.00012)
	var thermal=22.+(56.+load_ratio*27.+gen*.044 if running and engine_temp<124. else 0.)
	engine_temp=lerpf(engine_temp,thermal,1.-exp(-dt*.035))
	if running:wear[engine_type-1]=maxf(0.,wear[engine_type-1]-dt*(.003+maxf(0.,engine_temp-98.)*.018))
	production=gen
	# Solar furniture generates when wired and healthy.
	for k in DB.furniture_count():
		var d=DB.furniture_def(k)
		if !d.has("generate"):continue
		var piece=room.pieces[k]
		if piece.placed and piece.hp>0 and powered(k):production+=d.generate
	demand=0.
	for k in DB.furniture_count():
		var d=DB.furniture_def(k)
		if !d.has("watts"):continue
		var piece=room.pieces[k]
		if !powered(k) and piece.on:
			piece.on=false
			room.refresh(k)
		if piece.placed and (piece.on or (k==10 and !jobs.is_empty())):demand+=d.watts
	charge=clampf(charge+dt*(production*.9-demand/.92)/3600.,0.,CAP)
	for p in w.players.values():
		if p.cook:
			if !powered(10) or p.position.distance_to(car.to_global(at(10)))>4.:
				cancel_cook(p)
			elif p.cook[0]==2:p.cook[3]=fmod(p.cook[3]+dt*.84,2.)

func animate(dt):
	screen.text="%d%%\n%d W"%[roundi(charge/CAP*100),roundi(production-demand)]
	hood.rotation.x=move_toward(hood.rotation.x,1.65 if opened else 0.,dt*2.6)
	block.position.y=1.01+sin(Time.get_ticks_msec()*.065)*minf(absf(car.speed)*.00021,.004)

func cancel_cook(p):
	jobs.erase(p.peer)
	p.cook=[]

func ingredients(p):
	return p.life.items.filter(func(row):return row[0] in [0,1,2,4] and p.life.stats(row)[1]>0.)

func cook(p,key):
	var c=p.cook
	var list=ingredients(p)
	if key in ["drop","throw"] or list.size()<2 or c[1]>=list.size() or c[2]>=list.size():
		cancel_cook(p)
		return "已取消 · 需要两份新鲜原料"
	if c[0]<2:
		if key in ["next","prev"]:c[1]=posmod(c[1]+(1 if key=="next" else -1),list.size())
		if key=="rotate" and p.life.known:
			var a=list.filter(func(v):return v[0]==0)
			var b=list.filter(func(v):return v[0]==1)
			if !a or !b:return "燕麦浓汤需要燕麦棒和蔬菜罐头"
			c[2]=list.find(a[0])
			c[1]=list.find(b[0])
			c[0]=1
		elif key not in ["use","grab"]:return ""
		if c[0]==0:
			c[0]=1
			c[2]=c[1]
			c[1]=(c[1]+1)%list.size()
			return ""
		if c[2]==c[1]:return "请选择另一份食材"
		if jobs:return "灶台正在使用"
		jobs[p.peer]=true
		c[0]=2
		return ""
	if key not in ["use","grab"]:return ""
	c[5]+=maxf(0.,1.-absf(absf(c[3]-1.)-.5)*3.)
	c[4]+=1
	c[3]=0.
	if c[4]<3:return ""
	var a=list[c[2]]
	var b=list[c[1]]
	var pair=[a[0],b[0]]
	pair.sort()
	var kind=10 if pair==[0,1] else 11 if pair==[1,2] else 13 if pair==[0,4] else 12
	var bag=p.life
	var backup=bag.pack_items()
	var grade=clampi(roundi(DB.furniture_def(10).watts*0+DB.furniture_def(10).get("skill",.1)+minf(1.,bag.ability*.08)+c[5]*.64),0,3)
	for row in [a,b]:bag.erase_item(bag.items.find(row))
	cancel_cook(p)
	if !bag.add(kind,grade):
		bag.sync_items(backup)
		return "没有空间放料理，已退回食材"
	bag.ability+=1
	return room.QUALITY[grade]+" · "+bag.NAMES[kind]+" 已放入背包"

func tool(p):
	if w.combat and w.combat.cannon_active and p==w.combat.local_player():return w.combat.weapon_id
	if p.hammer:return 6
	if p.gear==w.rig.WELD:return 7
	if p.wire_tool:return 8
	return 5 if p.field_active and p.life.has_kind(5) else -1

func equip(p,k):
	if p.hauling or p.downed or !p.life.has_kind(k) or p.driving() or p.held>=0 or p.sleeping or p.climb:return
	if k in p.life.GUNS and !p.life.launcher_ready(k):return
	p.field_active=k==5
	if w.combat and p==w.combat.local_player():
		if k in p.life.GUNS:w.combat.switch_to(k)
		w.combat.set_cannon(k in p.life.GUNS)
		if k==5:w.combat.exp_manual_stow=true
	p.pin_a=-1
	p.plan=-1
	p.spin=false
	p.hammer=k==6
	p.gear=w.rig.WELD if k==7 else -1
	p.wire_tool=k==8
	p.signal_mode=false

func cargo_target(p):
	var q=PhysicsRayQueryParameters3D.create(p.eye(),p.eye()+p.aim()*3.6,G.INTERACT_MASK|16)
	var h=w.get_world_3d().direct_space_state.intersect_ray(q)
	if h and h.collider.has_meta("cid") and !h.collider.get_meta("holder",0):return h.collider
	return null

func book_aim(p):
	return !p.inside and p.eye().distance_to(book.position)<3. and (book.position-p.eye()).normalized().dot(p.aim())>.992

func hood_aim(p):
	return !p.inside and car.to_local(p.position).z< -3.41 and aim_box(p,MOTOR,Vector3(1.32,.79,.51),4.5)

func fit_motor(p,body,kind):
	if !opened:return "先打开车头检修盖"
	if body.position.distance_to(car.to_global(MOTOR))>1.48:return "将引擎靠近检修口"
	if absf(car.speed)>.15:return "发动机运转中，先停车"
	var new_type=kind-Packing.ENGINE+1
	if new_type==engine_type:return "已安装同款引擎"
	var old=engine_type
	engine_type=new_type
	GameState.motor=1 if engine_type==1 else 3
	wear[engine_type-1]=minf(wear[engine_type-1],body.hp)
	var original=body.position
	w.Gun.release(p,w.cargo.goods,false)
	w.cargo.remove(body.get_meta("cid"))
	var spare=w.cargo.create(w.cargo.free_id(),Packing.ENGINE+old-1,original)
	spare.hp=maxi(1,roundi(wear[old-1]))
	engine_temp=22.
	return "更换完成，旧引擎已取出"

func action(p,key,value):
	if p.cook:
		var msg=cook(p,key)
		if msg:w.note(p,msg)
		return true
	if key=="favorite":
		var k=value/4
		if k not in p.life.EQUIPMENT or !p.life.has_kind(k):return true
		var prev=p.life.favorites.find(k)
		if prev>=0:p.life.favorites[prev]=p.life.favorites[value%4]
		p.life.favorites[value%4]=k
		w.note(p,"已收藏 · "+str(value%4+1))
		return true
	if key=="slot" and value in range(4):
		var kind=p.life.favorites[value]
		if !p.life.has_kind(kind):w.note(p,"该收藏装备不在背包中")
		else:equip(p,kind)
		return true
	if key in ["hammer","rig","weld","wire"]:
		if p.hauling or p.held>=0:return true
		var k={"hammer":6,"rig":5,"weld":7,"wire":8}[key]
		if !p.life.has_kind(k):
			w.note(p,"背包中没有该装备")
			return true
		p.field_active=false
		if key=="wire":
			if p.wire_tool:p.wire_tool=false
			else:equip(p,8)
			return true
		p.wire_tool=false
		p.pin_a=-1
	if p.wire_tool:
		if key in ["drop","throw"]:
			if p.pin_a!=-1:p.pin_a=-1
			else:p.wire_tool=false
		if key=="rotate":
			p.signal_mode=!p.signal_mode
			p.pin_a=-1
		if key in ["grab","use"]:w.note(p,wire(p,socket(p)))
		return key!="jump"
	if p.gear==w.rig.WELD and key=="grab" and hood_aim(p) and opened:
		if p.welding<=0.:
			wear[engine_type-1]=minf(100.,wear[engine_type-1]+15.)
			p.welding=.33
		return true
	if p.gear>=0:return false
	if p.hammer and key=="use" and p.plan<0:
		var body=cargo_target(p)
		if body and Packing.is_package(body.get_meta("kind")):
			var k=Packing.piece_id(body.get_meta("kind"))
			w.cargo.remove(body.get_meta("cid"))
			p.plan=k
			w.note(p,room.LABEL[k]+" · 已收纳，选择位置后按 E")
			return true
	if p.hammer:return false
	if key=="console":
		if p.inside and !console and GameState.credits>=60:
			console=true
			aux.show()
			GameState.credits-=60
			w.note(p,"中控已升级 · 新增 A1 / A2")
		else:w.note(p,"车内购买升级控制台 · $60" if !console else "已安装扩展控制台")
		return true
	if p.held in w.cargo.goods and key=="use":
		var body=w.cargo.goods[p.held]
		var kind=body.get_meta("kind")
		if kind in [Packing.ENGINE,Packing.ENGINE+1] and hood_aim(p):
			w.note(p,fit_motor(p,body,kind))
			return true
		if kind==Packing.CELL and aim_box(p,BANK,Vector3(.27,.59,.5)) and charge<CAP and body.position.distance_to(car.to_global(BANK))<1.8:
			charge=minf(CAP,charge+420.*body.hp/100.)
			w.Gun.release(p,w.cargo.goods,false)
			w.cargo.remove(body.get_meta("cid"))
			w.note(p,"动力电池已接入")
			return true
	if p.held>=0:return false
	if key=="use" and book_aim(p):
		if !p.life.known and !p.life.has_kind(9) and p.life.add(9):w.note(p,"获得食谱 · 背包中阅读")
		else:w.note(p,"已有食谱或背包空间不足")
		return true
	if key=="use" and hood_aim(p):
		opened=!opened
		return true
	if p.inside and aim_box(p,BANK,Vector3(.22,.45,.41)) and key in ["use","grab"]:
		alternator=(alternator+1)%4
		w.note(p,"发动机充电档位 · %d / 3"%alternator)
		return true
	if key in ["use","grab"]:
		var ctrl=car.aimed_control(p)
		if ctrl and ctrl.key in KEYS and ctrl.p.z< -2.:
			button(ctrl.key)
			return true
	return false
