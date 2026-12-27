extends RefCounted
## Long-press furniture work: install (hammer), remove (hammer) and repair
## (welding torch). Old save/work semantics are preserved against the new
## surface based furniture system.
const DB=preload("res://scripts/Installables.gd")
const F=DB
const Packing=preload("res://scripts/Packing.gd")
const INSTALL=0
const REMOVE=1
const REPAIR=2
const LABEL=["安装","拆卸","维修"]
const COST=[7,7,12]
const DURATION=5.
var jobs={}

func cancel(p):
	jobs.erase(p.peer)
	p.work=[]

func begin(p,mode:int,k:int,key:String):
	if k<0 or k>=DB.furniture_count():return
	var room=p.car.cabin
	var build=p.car.rig
	var d=DB.furniture_def(k)
	var piece=room.pieces[k]
	var tool=7 if mode==REPAIR else 6
	if jobs.has(p.peer):return
	for other in jobs.values():
		if other.k==k:
			p.get_parent().note(p,"其他人正在操作这件家具")
			return
	if !p.life.has_kind(tool):return
	var spot={}
	if mode==INSTALL:
		spot=room.candidate(p,k)
		if !spot.get("ok",false) or piece.placed or piece.sold or Packing.boxed(room,k):
			p.get_parent().note(p,spot.get("reason","位置被占用或安装面不符") if !spot.get("ok",false) else "位置被占用或安装面不符")
			return
	elif mode==REMOVE:
		if !piece.placed or room.hit(p)!=k:
			p.get_parent().note(p,"请对准要拆卸的家具")
			return
	elif mode==REPAIR:
		if !piece.placed or piece.hp>=d.hp:
			p.get_parent().note(p,"家具完好" if piece.placed else "家具未安装")
			return
		if p.life.certificate<piece.grade:
			p.get_parent().note(p,"需要%s维修证书 · 可到终点付费修理"%room.QUALITY[piece.grade])
			return
		if !piece.paid and p.life.parts<F.PARTS[piece.grade]:
			p.get_parent().note(p,"需要 %d 个零件"%F.PARTS[piece.grade])
			return
	jobs[p.peer]={"mode":mode,"k":k,"tool":tool,"key":key,"time":0.,"spent":0,
		"spot":spot,"initial":piece.hp,"surface_key":spot.get("surface",{}).get("key","") if mode==INSTALL else "",
		"angle":piece.angle if mode!=INSTALL else float(p.place_rot)}
	p.work=[mode,k,0.]

func step(p,dt):
	if !jobs.has(p.peer):return
	var j=jobs[p.peer]
	var room=p.car.cabin
	var build=p.car.rig
	var d=DB.furniture_def(j.k)
	var piece=room.pieces[j.k]
	var repair=j.mode==REPAIR
	var valid=p.gear==build.WELD if repair else p.hammer
	if !valid or p.driving() or p.sleeping or p.held>=0 or p.climb or !p.life.has_kind(j.tool) or (p.peer!=1 and Time.get_ticks_msec()-p.last_input>500):
		cancel(p)
		return
	if j.mode==INSTALL:
		var next=room.candidate(p,j.k)
		var next_key=next.get("surface",{}).get("key","") if next.get("ok",false) else ""
		if p.plan!=j.k or piece.placed or piece.sold or !next.get("ok",false) or next_key!=j.spot.surface.key or next.pos.distance_to(j.spot.pos)>.10 or absf(wrapf(float(p.place_rot)-float(j.angle),-PI,PI))>.02:
			cancel(p)
			return
		j.spot=next
	elif !piece.placed or room.hit(p)!=j.k or (j.k==1 and p.get_parent().players.values().any(func(o):return o.sleeping)):
		cancel(p)
		return
	j.time+=dt
	var t=minf(1.,j.time/DURATION)
	if t>.99999:t=1.
	p.work[2]=t
	if repair:p.welding=.25
	elif p.strike<=0.:p.strike=.32
	var wear=floori(COST[j.mode]*t)
	if wear>j.spent:
		var paid=p.life.spend_tool(j.tool,wear-j.spent)
		j.spent+=paid
		if repair and paid>0:
			if !piece.paid:
				p.life.parts-=F.PARTS[piece.grade]
				piece.paid=true
			piece.hp=j.initial+floori((d.hp-j.initial)*float(j.spent)/COST[REPAIR])
			if piece.hp>=d.hp:piece.paid=false
		if !p.life.has_kind(j.tool):
			p.hammer=false
			p.gear=-1
			p.plan=-1
			p.get_parent().note(p,"工具已损坏 · 回收站可补领")
			if j.spent<COST[j.mode]:
				cancel(p)
				return
	if t<1.:return
	var mode=j.mode
	var spot=j.spot
	var k=j.k
	cancel(p)
	if repair:
		room.refresh(k)
		p.get_parent().note(p,"已修复 "+room.LABEL[k])
	elif mode==INSTALL:
		if !room.install_piece(p,k,spot):
			p.get_parent().note(p,"安装位置已失效")
	else:
		room.remove_piece(p,k)
	build.reweigh()
	SaveSystem.save_station(p.get_parent().grid,p.get_parent().cargo)
