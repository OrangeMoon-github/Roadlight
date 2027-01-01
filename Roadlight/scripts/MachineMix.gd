extends RefCounted
## Original mono foley. Integer cycles per loop keep rotors phase-continuous.
const LOOPS=["fan","track","reactor"]
const CLIPS=["fan","track","reactor","scan","radio","servo","ignite","burn","charge","launch","weld","shock","fault","crash","strike","lock","impact","reload","ping","vent"]
const ATTACK=["","strike","charge","launch","launch","weld","","ignite","burn","servo","lock","shock"]
var clips={}
var motors={}
var pool=[]
var memory={}
var interval=0.
var time=0.
var warm=0
var level=1.
var polyphony=14

static func clip(id):
	var loop=id in LOOPS
	var wav=AudioStreamWAV.new()
	wav.mix_rate=22050
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	var duration=1. if loop else .79 if id in ["crash","reactor","burn","shock"] else .48 if id in ["scan","radio","charge","lock","ignite"] else .24
	var count=roundi(22050*duration)
	var bytes=PackedByteArray()
	bytes.resize(count*2)
	var random=RandomNumberGenerator.new()
	random.seed=id.hash()
	var low=0.
	var high=0.
	for i in count:
		var t=i/22050.
		var u=t/duration
		var p=TAU*t
		var n=random.randf_range(-1.,1.)
		low+=.046*(n-low)
		high+=.48*(n-high)
		var fizz=high-low
		var q=0.
		match id:
			"fan":q=(.27*sin(86*p+.65*sin(3*p))+.14*sin(172*p)+.08*sin(419*p)+.55*low+.18*fizz)*(.84+.16*sin(18*p))
			"track":q=.24*sin(60*p)+(.3*sin(230*p)+.46*sin(87*p)+fizz)*exp(-5.*fmod(t*12.,1.))+.27*low
			"reactor":q=.36*sin(47*p)+.19*sin(49*p)+.09*sin(141*p+sin(p*2))+.25*low+.07*sin(p*393)
			"scan":q=(sin(p*(1360.-920.*u))+.28*sin(p*(2100.-1350.*u)))*.26*exp(-2.6*u)+.12*fizz*sin(PI*u)
			"radio":q=.35*fizz+.26*sin(p*(476.+85.*floorf(4.*u)))*smoothstep(-.2,.4,sin(p*8.))
			"servo":q=(.21*sin(p*(284.+226.*sin(u*PI)))+.32*fizz)*sin(PI*u)+.32*high*exp(-absf(u-.89)*82.)
			"ignite":q=.53*fizz*exp(-t*13.)+.79*low*u+.24*sin(p*68.)*u
			"burn","vent":q=(1.62*low+.48*fizz+.15*sin(p*47.))*(1.-u*.68)
			"charge":q=.33*sin(p*(82.+134.*u))+.14*sin(p*(240.+135.*u))+.4*low
			"launch","strike":q=(.75*sin(p*(78.+110.*exp(-t*42.)))+.92*low+.68*fizz)*exp(-t*14.)
			"weld","fault":q=fizz*(.14+1.36*pow(maxf(0.,sin(p*49.)*sin(p*21.)),3.))+.12*sin(338.*p)*sin(p*54.)
			"shock":q=.44*sin(p*(112.-51.*u)+sin(p*22.))*exp(-u*2.8)+.65*low
			"crash":q=(2.7*low+.8*high+.62*sin(p*(82.-55.*u)))*exp(-u*5.)+.18*sin(p*496.)*exp(-absf(t-.21)*21.)
			"lock":q=.32*sin(p*(623. if u<.5 else 927.))*smoothstep(.04,.19,fmod(u,.5))*(1.-smoothstep(.34,.46,fmod(u,.5)))
			"impact":q=(.38*sin(p*321.)+.56*high+.35*sin(p*762.))*exp(-t*27.)
			"reload":q=(.7*high+.36*sin(p*283.))*(exp(-t*60.)+exp(-absf(t-.135)*81.))
			"ping":q=.38*(sin(p*1006.)+.33*sin(p*1524.))*exp(-t*17.)
		if !loop:q*=minf(1.,t*630.)*(1.-smoothstep(.77,1.,u))
		bytes.encode_s16(i*2,int(tanh(q*1.24)*30700.))
	wav.data=bytes
	if loop:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_end=count
	return wav

func _voice(w):
	var n=AudioStreamPlayer3D.new()
	n.unit_size=4.6
	n.max_db=-3.
	n.max_distance=50.
	n.attenuation_filter_cutoff_hz=10500.
	n.attenuation_filter_db=-9.
	w.add_child(n)
	return n

func _play(w,n,id,pos,gain,pitch,blocked):
	if !clips.has(id):clips[id]=clip(id)
	n.global_position=pos
	n.volume_db=gain+linear_to_db(maxf(.0001,level))-(10. if blocked else 0.)
	n.attenuation_filter_cutoff_hz=1850. if blocked else 10500.
	n.pitch_scale=pitch
	if !n.playing or n.stream!=clips[id]:
		n.stream=clips[id]
		n.play()

func cue(w,id,pos,pitch=1.,priority=1,gain=-8.):
	if DisplayServer.get_name()=="headless" or !w.camera or level<=0.:return
	var dist=w.camera.global_position.distance_to(pos)
	if dist>50.:return
	var score=priority*12.-dist
	var choice=null
	for v in pool:
		if !v.playing:
			choice=v
			break
		if v.get_meta("score")<score and (!choice or v.get_meta("score")<choice.get_meta("score")):choice=v
	if (!choice or choice.playing) and pool.size()<polyphony:
		choice=_voice(w)
		pool.append(choice)
	if !choice:return
	choice.stop()
	choice.set_meta("score",score)
	var blocked=dist>2. and !w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(w.camera.global_position,pos,1|2|32)).is_empty()
	_play(w,choice,id,pos,gain,pitch,blocked)

func clear():
	for n in motors.values():n.queue_free()
	for v in pool:v.stop()
	motors.clear()
	memory.clear()

func step(c,dt):
	if DisplayServer.get_name()=="headless":return
	time+=dt
	if warm<CLIPS.size():
		var id=CLIPS[warm]
		if !clips.has(id):clips[id]=clip(id)
		warm+=1
	interval-=dt
	if interval>0.:return
	interval=.08
	var w=c.w
	var here=w.camera.global_position
	var near=[]
	for e in c.enemies:
		if is_instance_valid(e) and !e.dead and here.distance_squared_to(e.global_position)<2304.:near.append(e)
	near.sort_custom(func(a,b):return here.distance_squared_to(a.global_position)<here.distance_squared_to(b.global_position))
	for e in memory.keys():
		if e not in near:memory.erase(e)
	for e in motors.keys():
		if e not in near or near.find(e)>=7:
			motors[e].queue_free()
			motors.erase(e)
	for i in near.size():
		var e=near[i]
		var t=e.tactics
		var a=e.global_position
		var data=memory.get(e,[false,0,false,false,e.visual_yaw,a,0.,0.,0.])
		var rpm=clampf(a.distance_to(data[5])/.30,0.,1.)
		var pitch=clampf(1.15-sqrt(e.mass)*.045,.62,1.18)
		if t.kind=="scout":pitch=1.32
		if i<7:
			if !motors.has(e):motors[e]=_voice(w)
			if time>=data[7]:
				data[7]=time+.35
				data[8]=!w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(here,a,1|2|32)).is_empty()
			var hum="reactor" if t.kind=="tyrant" else ("track" if t.vehicle else "fan")
			var db=-21.+rpm*7.+(4. if t.memory>0. else 0.)
			if e.frost>0. or e.nozzle_off>0.:db-=17.
			_play(w,motors[e],hum,a,db,pitch*(.83+rpm*.45),data[8])
		var scanning=t.radar.moving
		if scanning and !data[0]:cue(w,"scan",a,pitch,2)
		if t.state!=data[1] and t.state in range(ATTACK.size()) and ATTACK[t.state]!="":
			cue(w,ATTACK[t.state],a,pitch,3,-4.)
		var contact=t.radar.reporting>0.
		if contact and !data[2]:cue(w,"radio",a,pitch,2)
		if t.memory>0. and !data[3]:cue(w,"lock",a,pitch,2)
		if absf(wrapf(e.visual_yaw-data[4],-PI,PI))>.24 and data[6]<time:
			cue(w,"servo",a,pitch,0,-15.)
			data[6]=time+.68
		memory[e]=[scanning,t.state,contact,t.memory>0.,e.visual_yaw,a,data[6],data[7],data[8]]
