extends Node3D
const G = preload("res://scripts/Geo.gd")
const END = -GameState.DISTANCE
var rotors = []
var meadow=preload("res://scripts/Meadow.gd").new()
var yard
var post
var sand
var last_road=[]

func _ready():
	add_child(meadow)
	G.wall(self,Vector3(0,-.1,-90),Vector3(500,.2,900))
	G.box(self,Vector3(0,-.075,-90),Vector3(11,.14,810),"656b71")
	for s in [-1,1]:
		G.box(self,Vector3(s*4.93,.001,-90),Vector3(.15,.01,810),"f4e3bd")
		G.box(self,Vector3(s*.13,.001,-90),Vector3(.085,.01,810),"f4af4d")
		G.box(self,Vector3(s*6,-.048,-90),Vector3(1.05,.06,810),"c6ae77")
		for i in range(-5,22):
			var z = i*-12.0
			if s<0 or absf(z-END)>22:
				G.box(self,Vector3(5.95*s,.43,z),Vector3(.14,.9,.17),"f6e2bc")
				G.box(self,Vector3(5.95*s,.71,z),Vector3(.15,.18,.18),"ac4332")
			if s<0 and i%2 == 0:
				pole(Vector3(-8.5,0,z-6))
		for i in range(3):
			turbine(Vector3(s*(31+12*i),-4,64 if i==0 else 26-109*i))
	for i in [45,105,153]:
		var p=Vector3(6.7,0,-i)
		G.box(self,p+Vector3(0,1.4,0),Vector3(.14,2.8,.16),"683f37")
		G.box(self,p+Vector3(0,2.35,0),Vector3(2.8,1.35,.11),"fff9d6")
		G.box(self,p+Vector3(0,2.35,.057),Vector3(2.7,1.25,.02),"146367")
		G.sign_text(self,p+Vector3(0,2.35,.073),"DEPOT\n%d m  ↗" % (180-i),"fff5d9",.39)
	build_yard()

func pole(p):
	G.cyl(self,p+Vector3(0,4,0),.139,8.1,"794741")
	G.box(self,p+Vector3(0,7.56,0),Vector3(3,.18,.2),"683d3a")
	for x in [-1.22,1.22]:
		G.cyl(self,p+Vector3(x,7.78,0),.107,.32,"374752")
		for i in range(4):
			var wire=G.box(self,p+Vector3(x,7.93-[.33,.78,.78,.33][i],i*6+3),Vector3(.042,.042,6.055),"403641")
			wire.rotation.x=[.11,.04,-.04,-.11][i]

func turbine(p):
	G.cyl(self,p+Vector3(0,13,0),.6,26,"fcdbac",.48)
	var n=G.group(self,p+Vector3(0,26,.7))
	rotors.append(n)
	n.rotation.z=p.x
	G.oval(n,Vector3.ZERO,Vector3.ONE*1.68,"ee8850")
	for i in range(3):
		var arm=G.group(n)
		arm.rotation.z=TAU*i/3
		G.cyl(arm,Vector3(0,5.6,0),.62,10.8,"ffebc8",.13,5)

func _process(d):
	set_road()
	for r in rotors:
		r.rotation.z+=d*.3

func build_yard():
	yard=G.group(self,Vector3(0,0,END))
	G.box(yard,Vector3(15,-.069,0),Vector3(19,.12,29),"ce9977")
	for z in [-11,11]:
		G.box(yard,Vector3(15,.32,z),Vector3(17,.72,.45),"b15c42")
		G.wall(yard,Vector3(15,.32,z),Vector3(17,.72,.45))
		for i in range(12):
			G.box(yard,Vector3(7.18+i*1.36,.34,z),Vector3(.42,.68,.47),"f9ce82").rotation.z=-.34
	for x in [11.5,19.5]:
		for z in [-6,6]:
			G.box(yard,Vector3(x,2.3,z),Vector3(.28,4.6,.31),"246063")
			G.box(yard,Vector3(x,.52,z),Vector3(.66,1.04,.66),"e49c4e")
			G.wall(yard,Vector3(x,2.3,z),Vector3(.65,4.6,.65))
	G.box(yard,Vector3(15.5,4.7,0),Vector3(10,.42,14),"174a53")
	G.box(yard,Vector3(15.5,4.97,0),Vector3(10.1,.13,14.1),"ffb44c")
	G.box(yard,Vector3(15.5,5.08,0),Vector3(10.1,.09,14.1),"dd5336")
	G.box(yard,Vector3(21.5,1.8,0),Vector3(3,3.6,14),"b54c39")
	G.wall(yard,Vector3(21.5,1.8,0),Vector3(3,3.6,14))
	for z in [-3.3,3.3]:
		G.box(yard,Vector3(19.93,1.38,z),Vector3(.2,2.76,5.68),"2b5355")
		for i in range(8):
			G.box(yard,Vector3(19.813,.2+i*.32,z),Vector3(.05,.265,5.52),"50807b")
	for i in [-1,1]:
		G.box(yard,Vector3(10.51,5.78,i*1.8),Vector3(.18,1.7,.14),"523a38")
	G.box(yard,Vector3(10.51,6.07,0),Vector3(.31,1.64,6.6),"f2b453")
	post=G.sign_text(yard,Vector3(10.34,6.07,0),"SCRAP   /   01","342e37",.83,-PI/2)
	for i in range(3):
		for z in [-1,1]:
			var p=Vector3(14+i*1.22,.51,z*8.6)
			G.box(yard,p,Vector3(1.17,1.02,1.17),"97563f")
			G.wall(yard,p,Vector3(1.17,1.02,1.17))
			for k in [-.34,.34]:
				G.box(yard,p+Vector3(k,0,0),Vector3(.1,1.07,1.23),"64433a")

func set_road():
	var key=[GameState.seed_id,GameState.leg,GameState.scenic,GameState.parked]
	if last_road==key:
		return
	last_road=key
	if sand:
		sand.queue_free()
	sand=G.group(self)
	if GameState.parked:
		return
	for point in GameState.sand_patches():
		var n=G.group(sand,Vector3(point.x,0,point.y))
		G.oval(n,Vector3.ZERO,Vector3(4.42,.19,7.3),"bf6a3e")
		for i in 3:
			G.oval(n,Vector3(.28*(i-1),.042,1.65*i-1.65),Vector3(3.8,.22,2.7),"e7974c")
		for i in [-1,1]:
			var cone=G.group(n,Vector3(1.9*i,0,3.61))
			G.box(cone,Vector3(0,.066,0),Vector3(.55,.132,.55),"303443")
			G.cyl(cone,Vector3(0,.415,0),.238,.71,"ec562a",.19,12)
			G.cyl(cone,Vector3(0,.464,0),.158,.132,"fff2c8",.76,12)
