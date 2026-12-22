extends RefCounted
# Each module owns a separate instance. Temperature transfer stays internal.
var degrees=22.
func step(dt,outside,temperatures,vent,fan):
	var target=lerpf(22.,outside,.56 if vent else .32)
	for c in temperatures:
		target+=(c-22.)*(.14 if vent else .24)
	if fan:target-=12.
	degrees=lerpf(degrees,clampf(target,-25.,70.),1.-exp(-dt*.084))
