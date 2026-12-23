extends "res://scripts/Inventory.gd"
# HP and nourishment share the same three 30-point intervals.
const FULL=90.
const STEP=30.
var hp=FULL
var food=FULL
var rest=0.
var climate=22.
var cold_time=0.
var heat_time=0.
var burning=0.
signal cold_exposure(seconds:float) # Optional freeze mechanic can subscribe here.
func _init():
	items=[[0,0,0],[1,2,0],[2,13,0],[3,25,0],[4,20,0],[0,31,0]]

func cap():
	return STEP*clampi(ceili(food/STEP),1,3)

func hurt(amount):
	if amount<=0:return
	hp=maxf(0.,hp-amount)
	rest=0.

func tick(dt,temp,running,sleeping):
	climate=temp
	var cold=temp<5.
	var hot=temp>36.
	food=maxf(0.,food-dt*(.045+(1.12 if running else 0.)+(.24 if hot else 0.)))
	hp=minf(hp,cap())
	if cold:
		cold_time+=dt
		cold_exposure.emit(cold_time)
	else:cold_time=0.
	heat_time=heat_time+dt if temp>=52. else 0.
	burning=maxf(0.,burning-dt)
	if heat_time>=8.:burning=6.
	if burning>0.:hurt(dt*2.)
	if cold or hot or food<=0. or burning>0.:
		hurt(dt*((.48 if cold else .62 if hot else 0.)+(.65 if food<=0. else 0.)))
	else:
		rest+=dt
		if sleeping:hp=minf(cap(),hp+dt*2.)
		elif rest>5.:hp=minf(cap(),minf(ceilf(hp/STEP)*STEP,hp+dt*.85))

func consume(index,inventory=self):
	if index<0 or index>=inventory.items.size():return false
	var kind=inventory.items[index][0]
	if kind==3:
		if hp>=cap():return false
		hp=minf(cap(),hp+EFFECT[kind])
	else:
		if kind==4 and (burning>0. or heat_time>0.):
			burning=0.
			heat_time=0.
		elif food>=FULL-.1:return false
		food=minf(FULL,food+EFFECT[kind])
	inventory.items.remove_at(index)
	return true

func pack():
	return [hp,food,climate,pack_items(),heat_time,burning]

func sync(data):
	hp=data[0]
	food=data[1]
	climate=data[2]
	heat_time=data[4]
	burning=data[5]
	sync_items(data[3])
