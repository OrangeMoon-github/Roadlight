extends RefCounted
# A fan shifts this module's passive equilibrium, never the previous reading.
var degrees=22.
var humidity=0.

func simulate(dt,outside,temperatures,vent,output):
	var target=lerpf(22.,outside,.56 if vent else .32)
	for c in temperatures:
		target+=(c-22.)*(.14 if vent else .24)
	target=clampf(target,-25.,70.)
	var damp=humidity>=.7 and output.fan
	target+=output.heat-output.cool*(1.25 if damp else 1.)
	degrees=lerpf(degrees,target,1.-exp(-dt*(.11 if damp else .084)))
