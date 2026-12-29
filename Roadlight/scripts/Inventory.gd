extends RefCounted
const LAUNCHER=30
const EQUIPMENT=[5,6,7,8,LAUNCHER]
const BAG=Vector2i(8,5)
const NAMES=["燕麦棒","蔬菜罐头","旅行便当","急救包","饮用水","重力枪","小锤","维修焊枪","接线器","野营食谱","燕麦浓汤","蔬菜炖饭","杂烩","热麦饮",
"余晖琥珀艾尔","蜂蜜小麦啤酒","湖湾晨雾拉格","码头小麦啤","红岩赤霞珠","坡地设拉子","雾湖白诗南","晨雾起泡","冷杉金酒","松烟利口酒","桶陈朗姆","港湾威士忌","7号黑麦威士忌","公路波本","荆条花蜂蜜酒","灯塔山苹果酒","土豆发射器"]
const SIZES=[Vector2i(1,2),Vector2i(2,2),Vector2i(3,2),Vector2i(2,1),Vector2i(1,3),Vector2i(2,2),Vector2i(1,2),Vector2i(2,1),Vector2i.ONE,Vector2i.ONE,Vector2i(2,1),Vector2i(2,1),Vector2i(2,1),Vector2i.ONE,
Vector2i(1,2),Vector2i(1,2),Vector2i(1,2),Vector2i(1,2),Vector2i(1,3),Vector2i(1,3),Vector2i(1,3),Vector2i(1,3),Vector2i(1,2),Vector2i(1,2),Vector2i(1,3),Vector2i(1,2),Vector2i(1,2),Vector2i(1,3),Vector2i(1,2),Vector2i(1,2),Vector2i(3,2)]
const COLORS=["e7b55a","80ceb3","f09764","ee7674","73bee1","69d8c0","ffc178","f49360","95cffa","eee4ba","f4c473","8cdb91","d99572","e7ba67",
"e09a4a","e3b25a","5fb5a7","3a8f8a","b4543c","8c3a3f","9bb8a5","c9b77a","c17a45","c17a45","b68a4a","c99a55","c79a52","d9a45b","d9a441","e0b25c","ffbc6c"]
const EFFECT=[14,25,38,24,10,0,0,0,0,0,32,45,21,24,12,14,12,14,9,10,9,8,10,10,10,10,10,10,14,12,0]
# Drinks (kinds 14..29) are non-perishable tavern bottles: restore a little energy, sometimes health, and give a warming buff.
const DRINK_BUFF=[0,0,0,0,0,0,0,0,0,0,0,0,0,0,18,20,18,20,30,34,28,26,36,30,40,38,42,40,34,24,0]
const DRINK_HEAL=[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,6,4,4,0,0,0,0,0,0,4,2,0]
# kind, upper left tile, rotation. The host owns both consumption and moves.
var items=[]
var batch={}
const QUALITY=["三级","二级","一级","特级"]

static func edible(kind):
	return kind in [0,1,2,10,11,12,13]

static func drink(kind):
	return kind>=14 and kind<=29

static func consumable(kind):
	return edible(kind) or drink(kind)

func has_kind(kind):
	return items.any(func(row):return row[0]==kind)

func stats(row):
	return batch.get(row[1],[0,100.])

func perish(dt,chilled=false):
	for row in items:
		if !edible(row[0]):continue
		var data=stats(row)
		data[1]=maxf(0.,data[1]-dt*(.006 if chilled else .055)/(1.+data[0]*.22))
		batch[row[1]]=data

func erase_item(index):
	var row=items[index]
	batch.erase(row[1])
	items.remove_at(index)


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
	var meta=stats(items[index])
	batch.erase(items[index][1])
	batch[cell]=meta
	items[index]=row
	return true

func add(kind,grade=0,fresh=100.):
	for turn in 2:
		for i in 40:
			var row=[kind,i,turn]
			if fits(row):
				items.append(row)
				batch[i]=[grade,fresh]
				return true
	return false

func pack_items():
	var bytes=PackedByteArray([254,0])
	for row in items:
		var meta=stats(row)
		bytes.append_array(PackedByteArray([row[0]+32*row[2],row[1],meta[0],ceili(meta[1])]))
	return bytes

func sync_items(data):
	items.clear()
	batch.clear()
	var modern=data.size()>=2 and data[0]==254
	var stride=4 if modern else 2
	var factor=32 if modern else 8
	for i in range(2 if modern else 0,data.size()-stride+1,stride):
		var code=int(data[i])
		var row=[code%factor,int(data[i+1]),code/factor]
		if code<0 or code>=factor*2 or row[0]>=SIZES.size() or !fits(row):continue
		items.append(row)
		if modern:batch[row[1]]=[clampi(int(data[i+2]),0,3),clampf(data[i+3],0.,100.)]

# A request names the original item and tile, not its mutable list index.
static func command(k,source,target,row,cell,turn):
	return (row[0]>>3)<<24 | cell | turn<<6 | row[1]<<7 | (row[0]&7)<<13 | row[2]<<16 | source<<17 | target<<18 | k<<19

static func original(code):
	return [((code>>13)&7)|((code>>24)<<3),(code>>7)&63,(code>>16)&1]

static func transfer(bag,locker,code):
	var pair=[bag,locker]
	var src=pair[(code>>17)&1]
	var dst=pair[(code>>18)&1]
	var kind=original(code)[0]
	var index=src.items.find(original(code))
	if index<0:return false
	var cell=code&63
	var turn=(code>>6)&1
	if src==dst:return src.move(index,cell,turn)
	var row=[kind,cell,turn]
	if !dst.fits(row):return false
	dst.batch[cell]=src.stats(src.items[index])
	src.erase_item(index)
	dst.items.append(row)
	return true
