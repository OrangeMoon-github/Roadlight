extends RefCounted
const BAG=Vector2i(8,5)
const NAMES=["燕麦棒","蔬菜罐头","旅行便当","急救包","饮用水"]
const SIZES=[Vector2i(1,2),Vector2i(2,2),Vector2i(3,2),Vector2i(2,1),Vector2i(1,3)]
const COLORS=["e7b55a","80ceb3","f09764","ee7674","73bee1"]
const EFFECT=[14,25,38,24,10]
# kind, upper left tile, rotation. The host owns both consumption and moves.
var items=[]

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

func pack_items():
	var bytes=PackedByteArray()
	for row in items:bytes.append_array(PackedByteArray([row[0]+8*row[2],row[1]]))
	return bytes

func sync_items(data):
	items.clear()
	for i in range(0,data.size()-1,2):
		var code=int(data[i])
		var row=[code%8,int(data[i+1]),code/8]
		if code>=0 and code<16 and row[0]<SIZES.size() and fits(row):items.append(row)

# A request names the original item and tile, not its mutable list index.
static func command(k,source,target,row,cell,turn):
	return cell | turn<<6 | row[1]<<7 | row[0]<<13 | row[2]<<16 | source<<17 | target<<18 | k<<19

static func original(code):
	return [(code>>13)&7,(code>>7)&63,(code>>16)&1]

static func transfer(bag,locker,code):
	var pair=[bag,locker]
	var src=pair[(code>>17)&1]
	var dst=pair[(code>>18)&1]
	var kind=(code>>13)&7
	var index=src.items.find(original(code))
	if index<0:return false
	var cell=code&63
	var turn=(code>>6)&1
	if src==dst:return src.move(index,cell,turn)
	var row=[kind,cell,turn]
	if !dst.fits(row):return false
	src.items.remove_at(index)
	dst.items.append(row)
	return true
