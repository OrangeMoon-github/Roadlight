extends RefCounted
const G=preload("res://scripts/Geo.gd")
const TEAL="225363"
const IRON="9faaa4"
const WOOD="c58750"
const GOLD="e9a649"
const CREAM="ffebbc"

static func rod(n,a,b,r,col):
	var part=G.cyl(n,(a+b)*.5,r,a.distance_to(b),col,1.,10)
	part.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return part

static func build(n,k):
	match k:
		0:
			G.part(n,Vector3(0,-.442,0),Vector3(.49,.066,1.01),"193e4a")
			G.part(n,Vector3(0,-.025,0),Vector3(.53,.77,1.05),TEAL)
			G.part(n,Vector3(0,.365,0),Vector3(.64,.09,1.16),WOOD,"oak",.031)
			for side in [-1,1]:
				for i in 3:
					G.part(n,Vector3(side*.277,.19-.209*i,0),Vector3(.03,.195,.96),"3d8280")
					G.part(n,Vector3(side*.301,.2-.209*i,0),Vector3(.018,.026,.26),GOLD,"steel")
			G.part(n,Vector3(0,.426,.23),Vector3(.43,.03,.51),"ffe0a6","oak")
			G.cyl(n,Vector3(.12,.442,-.28),.058,.065,CREAM)
		1:
			# A sagging woven sling with suspension cords and a pillow.
			for i in 24:
				var z=(i-11.5)*.073
				var panel=G.part(n,Vector3(0,-.22+z*z*.43,z),Vector3(.58,.056,.087),["ce6a42","e58c50","f2d693","e58c50"][i%4],"hide",.012)
				panel.rotation.x=-atan(.86*z)
			for side in [-1,1]:
				rod(n,Vector3(-.287,.1,side*.87),Vector3(.287,.1,side*.87),.03,WOOD)
				for i in 5:rod(n,Vector3(i*.128-.256,.1,side*.87),Vector3(-.28,.39,side*1.045),.009,CREAM)
			G.part(n,Vector3(0,.02,-.59),Vector3(.49,.15,.32),"ffe4ac","hide",.07).rotation.x=.49
		2:
			G.cyl(n,Vector3(0,.046,0),.224,.077,TEAL,1.,40)
			G.cyl(n,Vector3(0,.003,0),.225,.031,GOLD,1.,40)
			var glass=G.oval(n,Vector3(0,-.006,0),Vector3(.386,.148,.386),CREAM)
			glass.name="Bulb"
			glass.material_override=glass.material_override.duplicate()
			glass.material_override.emission=Color("ffcc84")
			glass.material_override.emission_energy_multiplier=2.4
			var l=OmniLight3D.new()
			l.name="Light"
			l.light_color=Color("ffdb99")
			l.light_energy=2.2
			l.omni_range=4.
			l.position.y=-.21
			n.add_child(l)
		3:
			G.part(n,Vector3(-.077,0,0),Vector3(.124,.53,.53),"788677","alloy",.04)
			G.cyl(n,Vector3(-.009,0,0),.246,.084,TEAL,1.,44).rotation.z=PI/2
			var rotor=G.group(n,Vector3(.053,0,0))
			rotor.name="Rotor"
			for i in 5:
				var a=i*TAU/5.
				G.oval(rotor,Vector3(0,.121,0).rotated(Vector3.RIGHT,a),Vector3(.032,.212,.086),"cb964e").rotation.x=a+.21
			G.cyl(n,Vector3(.097,0,0),.062,.061,GOLD).rotation.z=PI/2
			for i in 8:
				var v=Vector3(0,.24,0).rotated(Vector3.RIGHT,i*PI/8)
				rod(n,Vector3(.12,0,0)-v,Vector3(.12,0,0)+v,.006,IRON)
			for r in [.123,.23]:
				var ring=TorusMesh.new()
				ring.inner_radius=r-.007
				ring.outer_radius=r+.007
				G.shape(n,ring,Vector3(.124,0,0),Vector3.ONE,IRON).rotation.z=PI/2
		4:
			G.part(n,Vector3.ZERO,Vector3(.073,.37,.3),CREAM)
			G.part(n,Vector3(.04,0,0),Vector3(.018,.29,.255),"102934","rubber")
			var l=G.sign_text(n,Vector3(.051,0,0),"22°C","89ffe4",.071,PI/2)
			l.name="Degrees"
			l.shaded=false
		5:
			for s in [-1,1]:
				for t in [-1,1]:G.part(n,Vector3(s*.136,-.024,t*.136),Vector3(.045,.38,.045),WOOD,"oak")
			G.part(n,Vector3(0,.17,0),Vector3(.42,.1,.42),GOLD,"hide",.043)

static func hammer(camera):
	var n=G.group(camera,Vector3(.277,-.22,-.48))
	G.part(n,Vector3.ZERO,Vector3(.045,.42,.048),WOOD,"oak")
	G.part(n,Vector3(0,-.086,0),Vector3(.052,.18,.057),TEAL,"rubber")
	G.part(n,Vector3(0,.196,0),Vector3(.089,.089,.232),"6b8289","steel")
	G.part(n,Vector3(0,.196,0),Vector3(.098,.1,.082),GOLD)
	n.rotation.z=-.2
	n.hide()
	return n
