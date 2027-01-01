extends "res://scripts/Inventory.gd"
# HP and nourishment share the same three 30-point intervals.
const FULL=90.
const STEP=30.
var launcher_pending=false
var favorites=[5,6,7,8]
var certificate=0
var parts=30
var known=false

func spend_tool(kind,amount):
	for i in items.size():
		var row=items[i]
		if row[0]!=kind:continue
		var meta=stats(row)
		var take=mini(amount,int(meta[1]))
		meta[1]-=take
		if meta[1]<=0:erase_item(i)
		else:batch[row[1]]=meta
		return take
	return 0

func condition(kind):
	for row in items:
		if row[0]==kind:return int(stats(row)[1])
	return 0

var ability=0
var buff=0.
var hp=FULL
var food=FULL
var rest=0.
var climate=22.
var cold_time=0.
var heat_time=0.
var burning=0.
signal cold_exposure(seconds:float) # Optional freeze mechanic can subscribe here.
func _init():
	items=[[0,0,0],[1,2,0],[2,13,0],[3,34,0],[4,20,0],[0,31,0],[5,29,0],[6,1,0],[7,5,0],[8,4,0],[LAUNCHER,16,0]]

var valves=[0,0,0,0,0]
func launcher_ready(kind=-1):
	if kind>=0:return kind in GUNS and kind in favorites and has_kind(kind)
	for id in favorites:
		if id in GUNS and has_kind(id):return true
	return false

func deliver_launcher():
	if launcher_pending and (has_kind(LAUNCHER) or add(LAUNCHER)):
		launcher_pending=false

func cap():
	return STEP*clampi(ceili(food/STEP),1,3)

func hurt(amount):
	if amount<=0:return
	hp=maxf(0.,hp-amount)
	rest=0.

func tick(dt,temp,running,sleeping):
	perish(dt)
	buff=maxf(0.,buff-dt)
	climate=temp
	var cold=temp<5.
	var hot=temp>36.
	# 体力值暂改为独立体力槽（PlayerController.stamina），食物/饥饿数值暂不消耗
	food=FULL
	hp=minf(hp,cap())
	if cold:
		cold_time+=dt
		cold_exposure.emit(cold_time)
	else:cold_time=0.
	heat_time=heat_time+dt if temp>=52. else 0.
	burning=maxf(0.,burning-dt)
	if heat_time>=8.:burning=6.
	if burning>0.:hurt(dt*2.)
	if cold or hot or burning>0.:
		hurt(dt*((.48 if cold else .62 if hot else 0.)))
	else:
		rest+=dt
		if sleeping:hp=minf(cap(),hp+dt*2.)
		elif rest>5.:hp=minf(cap(),minf(ceilf(hp/STEP)*STEP,hp+dt*.85))

func consume(index,inventory=self):
	if index<0 or index>=inventory.items.size():return false
	var kind=inventory.items[index][0]
	var meta=inventory.stats(inventory.items[index])
	if kind in EQUIPMENT:return false
	if kind>=31:
		if kind==35:
			if hp>=cap():return false
			hp=minf(cap(),hp+25.)
			inventory.erase_item(index)
			return true
		return false
	if drink(kind):
		if food>=FULL-.1 and hp>=cap() and buff>0.:return false
		food=minf(FULL,food+EFFECT[kind])
		hp=minf(cap(),hp+DRINK_HEAL[kind])
		buff=maxf(buff,DRINK_BUFF[kind])
		inventory.erase_item(index)
		return true
	if meta[1]<=0:return false
	if kind==9:
		if known:return false
		known=true
	elif kind==3:
		if hp>=cap():return false
		hp=minf(cap(),hp+EFFECT[kind])
	else:
		if kind==4 and (burning>0. or heat_time>0.):
			burning=0.
			heat_time=0.
		elif food>=FULL-.1:return false
		food=minf(FULL,food+EFFECT[kind]*(1.+meta[0]*.18))
	if kind>=10:buff=45.+meta[0]*20.
	inventory.erase_item(index)
	return true

func pack():
	return [hp,food,climate,pack_items(),heat_time,burning,favorites.duplicate(),known,ability,buff,certificate,parts,launcher_pending,valves.duplicate()]

func sync(data):
	hp=data[0]
	food=data[1]
	climate=data[2]
	heat_time=data[4]
	burning=data[5]
	sync_items(data[3])
	if data.size()>=12:
		certificate=clampi(int(data[10]),0,3)
		parts=maxi(0,int(data[11]))
	if data.size()>=10:
		favorites=data[6].map(func(n):return int(n))
		known=data[7]
		ability=int(data[8])
		buff=data[9]
	else:
		for k in range(5,9):
			if !has_kind(k):add(k)
	# Before the equipment update the launcher lived outside the bag.
	# Only move the starter first-aid kit if it still occupies its old slot.
	if data.size()>13 and data[13] is Array and data[13].size()==5:valves=data[13].map(func(x):return clampi(int(x),0,7))
	launcher_pending=bool(data[12]) if data.size()>12 else !has_kind(LAUNCHER)
	if data.size()<=12:
		deliver_launcher()
		var med=items.find([3,25,0])
		if launcher_pending and med>=0 and fits([LAUNCHER,16,0],med):
			move(med,34,0)
		deliver_launcher()
