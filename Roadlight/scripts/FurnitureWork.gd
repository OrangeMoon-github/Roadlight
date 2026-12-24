extends RefCounted
const F=preload("res://scripts/Furnishing.gd")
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

func begin(p,mode,k,key):
	var room=p.car.cabin
	var d=room.pieces[k]
	var w=room.world
	var tool=7 if mode==REPAIR else 6
	if jobs.has(p.peer):return
	for other in jobs.values():
		if other.k==k:
			w.note(p,"其他人正在操作这件家具")
			return
	if !p.life.has_kind(tool):return
	var spot={}
	if mode==INSTALL:
		spot=room.candidate(p,k)
		if !spot.get("ok",false) or d.placed or d.sold or room.Packing.boxed(room,k):
			w.note(p,"位置被占用或安装面不符")
			return
	elif mode==REPAIR:
		if d.hp>=F.SPECS[k].hp:
			w.note(p,"家具完好")
			return
		if p.life.certificate<d.grade:
			w.note(p,"需要%s维修证书 · 可到终点付费修理"%room.QUALITY[d.grade])
			return
		if !d.paid and p.life.parts<F.PARTS[d.grade]:
			w.note(p,"需要 %d 个零件"%F.PARTS[d.grade])
			return
	jobs[p.peer]={"mode":mode,"k":k,"tool":tool,"key":key,"time":0.,"spent":0,"spot":spot,"initial":d.hp}
	p.work=[mode,k,0.]

func step(p,dt):
	if !jobs.has(p.peer):return
	var j=jobs[p.peer]
	var room=p.car.cabin
	var w=room.world
	var d=room.pieces[j.k]
	var repair=j.mode==REPAIR
	var valid=p.gear==w.rig.WELD if repair else p.hammer
	if !valid or p.driving() or p.sleeping or p.held>=0 or p.climb or !p.life.has_kind(j.tool) or (p.peer!=1 and Time.get_ticks_msec()-p.last_input>500):
		cancel(p)
		return
	if j.mode==INSTALL:
		var next=room.candidate(p,j.k)
		if p.plan!=j.k or d.placed or d.sold or !next.get("ok",false) or next.rot!=j.spot.rot or next.pos.distance_to(j.spot.pos)>.08:
			cancel(p)
			return
		j.spot=next
	elif !d.placed or room.hit(p)!=j.k or (j.k==1 and w.players.values().any(func(o):return o.sleeping)):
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
			if !d.paid:
				p.life.parts-=F.PARTS[d.grade]
				d.paid=true
			d.hp=j.initial+floori((F.SPECS[j.k].hp-j.initial)*float(j.spent)/COST[REPAIR])
			if d.hp>=F.SPECS[j.k].hp:d.paid=false
		if !p.life.has_kind(j.tool):
			p.hammer=false
			p.gear=-1
			p.plan=-1
			w.note(p,"工具已损坏 · 回收站可补领")
			if j.spent<COST[j.mode]:
				cancel(p)
				return
	if t<1.:return
	cancel(p)
	if repair:w.note(p,"已修复 "+room.LABEL[j.k])
	else:room.finish_work(p,j.k,j.spot)
	w.rig.reweigh()
	SaveSystem.save_station(w.grid,w.cargo)
