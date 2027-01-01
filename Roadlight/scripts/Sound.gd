extends Node
var engine=AudioStreamPlayer.new()
var tone=AudioStreamPlayer.new()
var sfx_players:Array=[]
var sfx_streams={}
func _ready():
	add_child(engine)
	add_child(tone)
	engine.stream=wave(true)
	tone.stream=wave(false)
	tone.volume_db=-16
	for i in 4:
		var pl=AudioStreamPlayer.new()
		pl.volume_db=-9
		add_child(pl)
		sfx_players.append(pl)
	sfx_streams["swing"]=sfx_wave("swing")
	sfx_streams["bash"]=sfx_wave("bash")
	for i in 3:
		sfx_streams["fire%d"%i]=_discharge(i)
		sfx_streams["paint%d"%i]=_discharge(i,true)
	sfx_streams["hit"]=sfx_wave("hit")
	sfx_streams["bounce"]=sfx_wave("bounce")

# Air valve crack, decaying pressure and a delayed brass latch. Local RNG
# avoids changing projectile dispersion or loot when building these sounds.
var report=0
func _discharge(variant,marker=false):
	var wavelet=AudioStreamWAV.new()
	wavelet.mix_rate=44100
	wavelet.format=AudioStreamWAV.FORMAT_16_BITS
	var raw=PackedByteArray()
	raw.resize(2*9702)
	var rnd=RandomNumberGenerator.new()
	rnd.seed=2730+variant
	var bass=0.
	var mid=0.
	var high=0.
	for i in 9702:
		var t=i/44100.
		var n=rnd.randf_range(-1.,1.)
		high+=.56*(n-high)
		mid+=.155*(high-mid)
		bass+=.043*(mid-bass)
		var crack=(high-mid)*1.43*exp(-t*175.)+(mid-bass)*1.75*exp(-t*48.)
		var pressure=sin(TAU*(99.*t+.71*(1.-exp(-230.*t))))*.65*exp(-t*32.)
		var air=(bass*2.+mid*.42)*exp(-t*19.)
		var dt=t-.029-variant*.0017
		var latch=0.
		if dt>0.:
			latch=(.23*sin(TAU*2350.*dt)+.14*sin(TAU*3721.*dt)+.54*(high-mid))*exp(-dt*155.)
		if marker:
			# A short air pop, the piston hitting its stop and a much quieter
			# return clack. Keep the low body when playing repeated shots.
			var seal=sin(TAU*(161.*t+.86*(1.-exp(-354.*t))))
			pressure=.83*pressure+.47*seal*exp(-87.*t)
			crack*=1.18
			air=.74*air+.67*(mid-bass)*exp(-absf(t-.022)*65.)
			var slide=t-.008
			if slide>0.:
				pressure+=.53*sin(TAU*(75.*slide+.43*(1.-exp(-182.*slide))))*exp(-30.*slide)
			var back=t-.079-variant*.002
			if back>0.:
				latch+=(.22*sin(TAU*638.*back)+.39*high)*exp(-back*140.)
		var sample=tanh(crack+pressure+air+latch)*minf(1.,t*6600.)*(1.-smoothstep(.17,.22,t))
		raw.encode_s16(i*2,int(30200.*sample))
	wavelet.data=raw
	return wavelet

func sfx_wave(kind:String)->AudioStreamWAV:
	var w=AudioStreamWAV.new()
	w.mix_rate=22050
	w.format=AudioStreamWAV.FORMAT_16_BITS
	var dur=.20 if kind=="fire" else .24 if kind=="hit" else .10
	var count=int(22050*dur)
	var buf=PackedByteArray()
	buf.resize(count*2)
	var noise=RandomNumberGenerator.new()
	noise.seed=751
	var wind=0.
	for i in count:
		var t=float(i)/22050.0
		var a=0.0
		match kind:
			"swing":
				wind=lerpf(wind,noise.randf_range(-1.,1.),.18)
				a=wind*pow(sin(t*PI*10.),2.)*.86
			"bash":
				a=sin(TAU*(126.-525.*t)*t)*.92*exp(-t*33.)+noise.randf_range(-.73,.73)*exp(-t*97.)
				a+=(sin(TAU*1021.*t)+sin(TAU*1430.*t))*.19*exp(-t*40.)
			"hit":
				a=(sin(TAU*68*t)*.62+sin(TAU*136*t)*.28+sin(TAU*310*t)*.18)*exp(-t*17.0)*minf(1.0,t*300.0)
			_:
				a=(sin(TAU*340*t)*.36+sin(TAU*520*t)*.20)*exp(-t*48.0)*minf(1.0,t*600.0)
		buf.encode_s16(i*2,clampi(int(24000.0*a),-32767,32767))
	w.data=buf
	return w

func _play_sfx(kind:String,pitch:=1.0,vol:=0.0):
	if DisplayServer.get_name()=="headless":return
	var pl:AudioStreamPlayer=null
	for q in sfx_players:
		if !q.playing:pl=q;break
	if pl==null:pl=sfx_players[0]
	pl.stream=sfx_streams.get(kind)
	if pl.stream==null:return
	pl.pitch_scale=pitch
	pl.volume_db=-9.0+vol
	pl.play()

func swing():
	_play_sfx("swing",1.,-2.)

func bash_hit():
	_play_sfx("bash",1.,2.)

func cannon_fire(tone:=1.):
	report=(report+1)%3
	_play_sfx("fire%d"%report,tone*randf_range(.985,1.015),1.5)

func marker_fire(id):
	report=(report+1)%3
	var pitch=[1.07,1.32,.84,.97,1.19][id-37]
	_play_sfx("paint%d"%report,pitch*randf_range(.982,1.018),.35 if id==41 else 1.5)

func cannon_hit(kill:=false,pitch:=1.0):
	_play_sfx("hit",(.72 if kill else 1.0)*pitch,2.0)

func cannon_bounce(v:=.5):
	_play_sfx("bounce",.85+v*.55,-5.0)

func wave(loop):
	var w=AudioStreamWAV.new()
	w.mix_rate=22050
	w.format=AudioStreamWAV.FORMAT_16_BITS
	var count=22050 if loop else 4430
	var buf=PackedByteArray()
	buf.resize(count*2)
	for i in count:
		var t=i/22050.0
		var a=sin(TAU*65*t)*.52+sin(TAU*130*t)*.2+sin(TAU*193*t)*.13+sin(TAU*31*t)*.12
		if !loop:
			a=sin(TAU*(660 if t<.08 else 880)*t)*exp(-16*t)
		buf.encode_s16(i*2,int(29000*a))
	w.data=buf
	if loop:
		w.loop_mode=AudioStreamWAV.LOOP_FORWARD
		w.loop_end=count
	return w

func cue():
	if DisplayServer.get_name()!="headless":
		tone.play()

func motor(speed):
	if DisplayServer.get_name()=="headless":
		return
	if speed<.3:
		engine.stop()
		return
	if !engine.playing:
		engine.play()
	engine.pitch_scale=.6+speed*.063
	engine.volume_db=-26+speed*.27

func horn():
	if DisplayServer.get_name()=="headless":return
	var n=AudioStreamPlayer3D.new()
	get_parent().car.add_child(n)
	n.unit_size=8
	var w=AudioStreamWAV.new()
	w.mix_rate=22050
	w.format=AudioStreamWAV.FORMAT_16_BITS
	var buf=PackedByteArray()
	buf.resize(17640)
	for i in 8820:
		var t=i/22050.
		var a=sin(TAU*349*t)+.67*sin(TAU*440*t)+.22*sin(TAU*698*t)
		buf.encode_s16(i*2,int(10500*a*minf(1.,minf(t*100,(.4-t)*16))))
	w.data=buf
	n.stream=w
	n.finished.connect(n.queue_free)
	n.play()
