extends RefCounted
# A fan shifts this module's passive equilibrium, never the previous reading.
const FAN_DROP=[3.,5.,8.,12.] # 三级、二级、一级、特级
var degrees=22.

func fan_limit(grade):
	return FAN_DROP[clampi(grade,0,FAN_DROP.size()-1)]

func step(dt,outside,temperatures,vent,fan,grade=0):
	var target=lerpf(22.,outside,.56 if vent else .32)
	for c in temperatures:
		target+=(c-22.)*(.14 if vent else .24)
	target=clampf(target,-25.,70.)
	if fan:target-=fan_limit(grade)
	degrees=lerpf(degrees,target,1.-exp(-dt*.084))
