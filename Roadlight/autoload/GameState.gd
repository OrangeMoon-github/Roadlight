extends Node
const DISTANCE = 180.0
var leg := 0
var seed_id := 0
var credits := 0
var fuel := 60.0
var motor := 1
var scenic := false
var parked := false

func reset():
	leg = 0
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

func sand_patches():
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

# Road, ground collision and roadside dressing all share the same profile.
func elevation(z:float) -> float:
	var d=fposmod(-z,DISTANCE)
	var crest=4.2*(smoothstep(17.,46.,d)-smoothstep(50.,81.,d))
	var ramp=1.55*(smoothstep(98.,112.,d)-smoothstep(113.,121.,d))
	return crest+ramp+.14*sin((d-130.)*1.4)*smoothstep(130.,134.,d)*(1.-smoothstep(140.,144.,d))
