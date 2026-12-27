extends Node
const MapDB=preload("res://scripts/MapDB.gd")
const DISTANCE = 180.0
const DRIVE_HALF = 8.0
# Open seamless New Zealand map block bounds (x, z) shared by vehicle/player terrain.
# Map v2: 16 x 10 km block, Lakeside town at the origin, north is -Z.
const WORLD_MIN_X = -7940.0
const WORLD_MAX_X = 8040.0
const WORLD_MIN_Z = -2900.0
const WORLD_MAX_Z = 7075.0
const SERVICE_RADIUS = 95.0
const STATION_RADIUS = 150.0
# 湖湾镇 / 金草镇 / 南岸牧场 (world coords baked from docs/design v2)
const STATIONS = [
	{"id":"lakeside","name":"湖湾镇","en":"LAKESIDE","pos":Vector3(25.0,0.0,-37.5),"main":Vector3(15.0,0.0,-37.5)},
	{"id":"tussock","name":"金草镇","en":"TUSSOCK CREEK","pos":Vector3(4075.0,183.527,1475.0),"main":Vector3(4065.0,183.527,1475.0)},
	{"id":"southfield","name":"南岸牧场","en":"SOUTHFIELD","pos":Vector3(3575.0,-27.593,5350.0),"main":Vector3(3565.0,-27.593,5350.0)},
]
var leg := 0
var map_node = null
var seed_id := 0
var credits := 0
var fuel := 60.0
var motor := 1
var scenic := false
var parked := false
var current_map := "nz_south"
var unlocked_maps := ["nz_south"]

func reset():
	leg = 0
	current_map = MapDB.first_map()
	unlocked_maps = [MapDB.first_map()]
	seed_id = randi_range(1, 999999)
	credits = 0
	fuel = 60
	motor = 1
	scenic = false
	parked = false

func fare():
	return 16 if scenic else 10

func upgrade_price():
	return 40 * motor

func pack():
	return [leg,seed_id,credits,fuel,motor,scenic,parked]

func unpack(a):
	leg = int(a[0])
	seed_id = int(a[1])
	credits = int(a[2])
	fuel = a[3]
	motor = int(a[4])
	scenic = a[5]
	parked = a[6]

func map_state() -> Dictionary:
	return {"current":current_map,"unlocked":unlocked_maps.duplicate()}

func map_unlocked(id:String) -> bool:
	return id in unlocked_maps and MapDB.MAPS.has(id)

func unlock_map(id:String) -> bool:
	if !MapDB.MAPS.has(id) or id in unlocked_maps:return false
	unlocked_maps.append(id)
	return true

func current_map_def() -> Dictionary:
	return MapDB.map_def(current_map)

func pack_maps() -> Dictionary:
	return {"current":current_map,"unlocked":unlocked_maps.duplicate()}

func unpack_maps(d):
	if !(d is Dictionary):return
	var cur=str(d.get("current",MapDB.first_map()))
	if !MapDB.MAPS.has(cur):cur=MapDB.first_map()
	var ids=[]
	var raw=d.get("unlocked",[MapDB.first_map()])
	if raw is Array:
		for id in raw:
			var sid=str(id)
			if MapDB.MAPS.has(sid) and !(sid in ids):ids.append(sid)
	if !(MapDB.first_map() in ids):ids.push_front(MapDB.first_map())
	if !(cur in ids):ids.append(cur)
	current_map=cur
	unlocked_maps=ids

func sand_patches():
	return []

# ---------------- open-world map helpers ----------------
func height_at(x:float,z:float) -> float:
	if map_node and is_instance_valid(map_node):
		return map_node.height_at(x,z)
	return 0.0

func is_deep_water(pos:Vector3) -> bool:
	if map_node and is_instance_valid(map_node):
		return map_node.is_deep_water(pos)
	return false

func station_count() -> int:
	return STATIONS.size()

func town_def(i:int) -> Dictionary:
	return STATIONS[clampi(i,0,STATIONS.size()-1)]

func station_position(i:int) -> Vector3:
	if map_node and is_instance_valid(map_node):
		return map_node.town_world_pos(i)
	return STATIONS[clampi(i,0,STATIONS.size()-1)].pos

func supply_position(i:int) -> Vector3:
	match i:
		0:return Vector3(10.35,0.06,34.0)
		1:return station_position(1)+Vector3(8.0,0.0,10.0)
		2:return station_position(2)+Vector3(10.0,0.0,10.0)
		_:return Vector3(120.0,0.0,-20.0)


func station_flat_distance(pos:Vector3,i:int) -> float:
	var p:Vector3=station_position(i)
	return Vector2(pos.x-p.x,pos.z-p.z).length()

func nearest_station(pos:Vector3) -> int:
	var best=0;var bd=INF
	for i in station_count():
		var d=station_flat_distance(pos,i)
		if d<bd:bd=d;best=i
	return best

func station_distance(pos:Vector3) -> float:
	var best=INF
	for i in station_count():
		best=minf(best,station_flat_distance(pos,i))
	return best

func in_service_zone(pos:Vector3) -> bool:
	return station_distance(pos)<=SERVICE_RADIUS

func sand_patches_legacy():
	var points=[]
	for i in STOPS:
		var s=1 if (seed_id+i)%2 else -1
		for d in ([48,95,139] if scenic else [63,121]):
			points.append(Vector2(1.22*s,-i*DISTANCE-d))
			s=-s
	return points

const STOPS = 3
const LAST = DISTANCE * STOPS
const START_Z = 16.0
const END_Z = -LAST-25.0

func nearest(z:float) -> int:
	return clampi(roundi(-z/DISTANCE),1,STOPS)

func yard_distance(z:float) -> float:
	return absf(z+DISTANCE*nearest(z))

# Legacy query kept for tools/tests: map ground height along world x=0.
func elevation(z:float) -> float:
	return height_at(0.0,z)

func fuel_cost(distance:float, extra_mass:float=0.0) -> float:
	return distance * float(fare()) / 5000.0 * (1.0+extra_mass/2100.0)
