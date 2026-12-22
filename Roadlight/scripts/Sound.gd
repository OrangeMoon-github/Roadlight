extends Node
var engine=AudioStreamPlayer.new()
var tone=AudioStreamPlayer.new()
func _ready():
	add_child(engine)
	add_child(tone)
	engine.stream=wave(true)
	tone.stream=wave(false)
	tone.volume_db=-16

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
