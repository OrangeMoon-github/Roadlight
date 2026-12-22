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
	var s=1 if (seed_id+leg)%2 else -1
	if scenic:
		return [Vector2(1.22*s,-48),Vector2(-1.22*s,-95),Vector2(1.22*s,-139)]
	return [Vector2(1.22*s,-63),Vector2(-1.22*s,-121)]
