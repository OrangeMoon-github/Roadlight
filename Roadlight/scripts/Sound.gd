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
	sfx_streams["fire"]=sfx_wave("fire")
	sfx_streams["hit"]=sfx_wave("hit")
	sfx_streams["bounce"]=sfx_wave("bounce")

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
			"fire":
				a=(sin(TAU*92*t)*.55+sin(TAU*184*t)*.25+sin(TAU*430*t)*.22+sin(TAU*760*t)*.12)*exp(-t*26.0)*minf(1.0,t*420.0)
				a+=noise.randf_range(-.52,.52)*exp(-t*125.)+sin(TAU*(176.-410.*t)*t)*.27*exp(-t*39.)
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
	_play_sfx("fire",tone*randf_range(.97,1.03),1.0)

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
