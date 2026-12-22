extends RefCounted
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
const BAG=Vector2i(8,5)
const NAMES=["燕麦棒","蔬菜罐头","旅行便当","急救包","饮用水"]
const SIZES=[Vector2i(1,2),Vector2i(2,2),Vector2i(3,2),Vector2i(2,1),Vector2i(1,3)]
const COLORS=["e7b55a","80ceb3","f09764","ee7674","73bee1"]
const EFFECT=[14,25,38,24,10]
# kind, upper left tile, rotation. The host owns both consumption and moves.
var items=[[0,0,0],[1,2,0],[2,13,0],[3,25,0],[4,20,0],[0,31,0]]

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

func dimensions(kind,turn):
	var s=SIZES[kind]
	return Vector2i(s.y,s.x) if turn%2 else s

func bounds(row):
	return Rect2i(Vector2i(row[1]%8,row[1]/8),dimensions(row[0],row[2]))

func fits(row,ignore=-1):
	if row[1]<0 or row[1]>=40:return false
	var rect=bounds(row)
	if !Rect2i(Vector2i.ZERO,BAG).encloses(rect):return false
	for j in items.size():
		if j!=ignore and bounds(items[j]).intersects(rect):return false
	return true

func move(index,cell,turn):
	if index<0 or index>=items.size():return false
	var row=[items[index][0],cell,turn%2]
	if !fits(row,index):return false
	items[index]=row
	return true

func add(kind):
	for turn in 2:
		for i in 40:
			var row=[kind,i,turn]
			if fits(row):
				items.append(row)
				return true
	return false

func consume(index):
	if index<0 or index>=items.size():return false
	var kind=items[index][0]
	if kind==3:
		if hp>=cap():return false
		hp=minf(cap(),hp+EFFECT[kind])
	else:
		if kind==4 and (burning>0. or heat_time>0.):
			burning=0.
			heat_time=0.
		elif food>=FULL-.1:return false
		food=minf(FULL,food+EFFECT[kind])
	items.remove_at(index)
	return true

func pack():
	var bytes=PackedByteArray()
	for row in items:bytes.append_array(PackedByteArray([row[0]+8*row[2],row[1]]))
	return [hp,food,climate,bytes,heat_time,burning]

func sync(data):
	hp=data[0]
	food=data[1]
	climate=data[2]
	heat_time=data[4]
	burning=data[5]
	items.clear()
	for i in range(0,data[3].size()-1,2):
		var code=int(data[3][i])
		var row=[code%8,int(data[3][i+1]),code/8]
		if row[0]<SIZES.size() and fits(row):items.append(row)
