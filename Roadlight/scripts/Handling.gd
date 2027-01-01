extends RefCounted
## Camera-relative choreography. Only one magazine is ever credited as ammo.
## The second mesh lets the support hand retain the partial one during a swap.
var spare:Node3D
var feed:Node3D
var origin:Transform3D
var anchor:Vector3
var tilt:float
var side_feed=false
var fixed_cap=false
var empty=false
var duration=0.
var progress=0.
var step_id=0
var hand_target=null
var relax=0.
var climb=0.
var drift=0.
var follow=0.
var cycle=0
var since=1.
var brace=0.

func bind(rig,id,kind):
	spare=null
	side_feed=id>=39
	fixed_cap=id==30 and kind=="mag_single"
	feed=rig.get("reservoir",rig.mag)
	origin=feed.transform
	if side_feed:
		anchor=Vector3.ZERO
		tilt=.08
	elif feed.has_meta("palm"):
		anchor=feed.get_meta("palm")+Vector3(0,.046,.017)
		tilt=feed.get_meta("tilt")+PI*.5
	else:
		anchor=Vector3(0,-.126,-.126) if kind!="mag_tube" else Vector3(0,-.13,-.356)
		tilt=0. if kind=="mag_tube" else PI*.5
	reset()

func reset():
	climb=0.
	drift=0.
	follow=0.
	cycle=0
	since=1.
	brace=0.
	cancel()

func cancel():
	if is_instance_valid(feed):
		feed.transform=origin
		feed.show()
	if is_instance_valid(spare):spare.hide()
	hand_target=null
	relax=0.
	progress=0.
	duration=0.

func impulse(id,ads,crouch):
	if since>.24:cycle=0
	var i=id-37
	var scale=(.68 if ads else 1.)*(.78 if crouch else 1.)
	var yaw=[-.26,.31,.19,-.14,-.42,.32,.17,-.21][cycle%8]
	var force=[1.,.72,1.32,1.12,.61][i]*scale
	climb=minf(.94,climb+.27*force)
	drift=clampf(drift*.84+yaw*force,-.65,.65)
	follow=minf(.9,follow+.43*force)
	since=0.
	cycle+=1
	return force

func decay(dt):
	since+=dt
	climb*=exp(-dt*(4.5 if since<.1 else 13.))
	drift*=exp(-dt*10.)
	follow*=exp(-dt*22.)
	brace*=exp(-dt*26.)

func rise(root,kick,ads):
	var lift=1.-.61*ads
	# Snap into the shoulder before the muzzle rises. A small delayed
	# counter-rotation settles the sight, independent of frame rate.
	var rebound=sin(PI*smoothstep(.034,.157,since))
	root.position+=Vector3(drift*.024,.012*climb,.052*follow)*lift
	root.rotation+=Vector3(.083*climb-.012*rebound,.035*drift-kick*.03,.058*drift-.04*follow)*lift

func start(c):
	cancel()
	empty=c.ammo_in_mag==0
	duration=float(c.stats().reload)*(.84 if c.weapon_id>=37 and !empty else 1.)
	step_id=0
	if !fixed_cap and !is_instance_valid(spare):
		spare=feed.duplicate(0)
		spare.name="Replacement"
		# A clone made after the last shot would inherit dark fill indicators.
		if feed.has_meta("palm"):
			for led in c.rig.leds:
				spare.get_child(led.get_index()).show()
		feed.get_parent().add_child(spare)
		spare.hide()
	return duration

func advance(c):
	progress=clampf(1.-c.reload_t/maxf(.001,duration),0.,1.)
	var timestamps=[.115,.57,.71,.827] if empty else [.265,.505,.64]
	while step_id<timestamps.size() and progress>=timestamps[step_id]:
		var i=step_id
		step_id+=1
		c.ink.audio.cue(c.w,"reload" if i<3 else "servo",c.w.camera.global_position,[1.32,1.63,.84,1.39][i],2,[-14.,-17.,-8.,-15.][i])

func pose(c,u):
	var tilt_in=smoothstep(.01,.235,u)
	var settle=smoothstep(.76 if empty else .71,1.,u)
	var roll=tilt_in*(1.-settle)
	var seat_at=.71 if empty else .64
	var tap=sin(PI*smoothstep(seat_at-.032,seat_at+.076,u))
	var charge=sin(PI*smoothstep(.745,.913,u)) if empty else 0.
	var release=sin(PI*smoothstep(.09,.28,u)) if empty else sin(PI*smoothstep(.245,.438,u))
	var pos=Vector3(.12,-.054,-.62) if side_feed else Vector3(.12,-.015,-.683)
	var angle=Vector3(.16,.70,-.37) if side_feed else Vector3(.078,.66,-.67)
	c.cannon.position=c.cannon.position.lerp(pos,roll)+Vector3(.027*release,.021*tap-.012*release,.031*charge)
	c.cannon.rotation=c.cannon.rotation.lerp(angle,roll)+Vector3(.043*tap-.053*charge,.043*release,-.065*release+.045*tap)
	var palm=c.hands.support
	var away=Vector3(-.23,-.47,.01)
	if fixed_cap:
		# A single-shot breech stays on the receiver.
		var sweep=smoothstep(0.,.37,u)*(1.-smoothstep(.66,1.,u))
		hand_target=Transform3D(Basis.from_euler(Vector3(.14,.23,-.16)*sweep),palm.lerp(Vector3(-.045,.011,-.154),sweep)+Vector3(-.067,-.103,0.)*sin(PI*sweep))
		return
	var old_out=smoothstep(.115,.36,u) if empty else smoothstep(.27,.438,u)
	var swap=smoothstep(.405,.552,u)
	var seat=smoothstep(.54,seat_at,u)
	var stash=smoothstep(seat_at,.81,u)
	var extraction=Vector3(-.13,.066,.025) if side_feed else Vector3(-.018,-.118,-.032)
	var beside=Vector3(-.057,0.,-.095) if !side_feed else Vector3(-.042,-.112,0.)
	var from_belt=Vector3(-.24,-.56,.034)
	var retain=Vector3(.046,0.,.115) if !side_feed else Vector3(.03,-.14,0.)
	var old_pos=extraction*old_out+retain*swap+from_belt*stash
	var old_rot=Vector3(.17,.052,-.14)*old_out+Vector3(.48,-.12,-.18)*stash
	var new_pos=extraction*(1.-seat)+beside*(1.-swap)
	var new_rot=Vector3(.15,.12,-.14)*(1.-seat)
	if empty:
		var fall=maxf(0.,u-.11)*duration
		old_pos=extraction*old_out+Vector3(-.29*fall,-4.9*fall*fall,.09*fall)
		old_rot=Vector3(1.84,-.83,-2.14)*fall
		new_pos+=from_belt*(1.-smoothstep(.248,.53,u))
	else:
		var acquire=smoothstep(.105,.275,u)
		new_pos=from_belt*(1.-acquire)+extraction*(old_out+1.-acquire)*(1.-seat)+beside*(1.-swap)
		new_rot.z-=.44*(1.-acquire)
	feed.transform=Transform3D(Basis.from_euler(old_rot),old_pos)*origin
	feed.visible=u<(.51 if empty else .815)
	spare.transform=Transform3D(Basis.from_euler(new_rot),new_pos)*origin
	spare.visible=u>(.248 if empty else .105)
	var grip=spare.transform*anchor
	var attach=smoothstep(.012,.245 if empty else .154,u)
	var back=smoothstep(.822 if empty else .792,1.,u)
	if !empty:
		grip=grip.lerp(feed.transform*anchor,.38*smoothstep(.18,.269,u)*(1.-swap)+smoothstep(seat_at,.718,u))
		grip=grip.lerp(away,stash)
	else:
		var assist=smoothstep(.713,.82,u)
		grip=grip.lerp(palm+Vector3(-.048,.021,.082*charge),assist)
	var pivot=palm.lerp(grip,attach*(1.-back))
	pivot.x-=.068*sin(PI*attach)+.065*sin(PI*back)
	var rot=(new_rot+Vector3(tilt,-.11,-.083))*attach*(1.-back)
	if empty:rot*=1.-smoothstep(.713,.824,u)
	hand_target=Transform3D(Basis.from_euler(rot),pivot)
	relax=.65*(sin(PI*attach)+sin(PI*back))

func strike(root,t,impact,hit_time,recover):
	var chamber=sin(PI*smoothstep(.0,.092,t))
	var drive=smoothstep(.044,hit_time,t)
	var stop=hit_time+.033
	var back=smoothstep(stop,recover,t)
	var arc=drive*(1.-back)
	var over=sin(PI*smoothstep(hit_time,.249,t))
	var reset_spring=sin(PI*smoothstep(.222,recover,t))
	var weight=1.-clampf(impact,0.,1.)
	root.position+=Vector3(.054,.014,.038)*chamber+Vector3(-.283,.144,-.207)*arc
	root.position+=Vector3(-.065*weight,-.058,.043)*over+Vector3(.016,-.021,.012)*reset_spring
	root.position+=Vector3(.017,.005,.069)*impact
	root.rotation+=Vector3(.11,-.36,-.34)*chamber+Vector3(.096,1.09,1.05)*arc
	root.rotation+=Vector3(-.181,.18*weight,.126)*over+Vector3(-.077,-.052,-.102)*reset_spring
	root.rotation+=Vector3(.055,-.112,-.09)*impact
	brace=arc
