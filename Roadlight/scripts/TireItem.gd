extends Resource
# The tire travels with its condition. The hub, steering and damper stay on the car.
const RADIUS=.52
const WIDTH=.33
const QUALITY=["三级","二级","一级","特级"]
@export var title="公路轮胎"
@export_range(0,3) var grade:int=0
@export_range(0,100) var hp:int=100

func pack():
	return [title,grade,hp]

static func valid(row):
	return row is Array and row.size()==3 and row[0] is String and row[0].length() in range(1,13) and \
		typeof(row[1]) in [TYPE_INT,TYPE_FLOAT] and int(row[1])==row[1] and row[1]>=0 and row[1]<=3 and \
		typeof(row[2]) in [TYPE_INT,TYPE_FLOAT] and row[2]>=0 and row[2]<=100 and int(row[2])==row[2]

func restore(row):
	title=row[0]
	grade=int(row[1])
	hp=int(row[2])
