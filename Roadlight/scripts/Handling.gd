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
var left_elbow=Vector3.ZERO
var right_elbow=Vector3.ZERO
var camera_turn=Vector3.ZERO
var catch_at=-1.
var impact_pose=Transform3D.IDENTITY
var hand_pose=Transform3D.IDENTITY
var interrupt=false
var power=0.
var valve
var stow=1.
var high_ready=Transform3D.IDENTITY
var exit_palm=Vector3.ZERO

func bind(rig,id,kind):
	spare=null
	valve=rig.get("valve")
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
	interrupt=false
	catch_at=-1.
	power=0.
	if is_instance_valid(valve):valve.position.z=0.
	stow=1.
	cancel()

func cancel():
	if is_instance_valid(feed):
		feed.transform=origin
		feed.show()
	if is_instance_valid(spare):spare.hide()
	hand_target=null
	relax=0.
	camera_turn=Vector3.ZERO
	left_elbow=Vector3.ZERO
	right_elbow=Vector3.ZERO
	progress=0.
	duration=0.

func impulse(id,ads,crouch):
	if since>.24:cycle=0
	var i=id-37
	var scale=(.68 if ads else 1.)*(.78 if crouch else 1.)
	var yaw=[-.26,.31,.19,-.14,-.42,.32,.17,-.21][cycle%8]
	var force=[1.,.72,1.32,1.12,.61][i]*scale
	power=force
	climb=minf(.94,climb+.27*force)
	drift=clampf(drift*.84+yaw*force,-.65,.65)
	follow=minf(.9,follow+.43*force)
	since=0.
	cycle+=1
	return force

func decay(dt):
	since+=dt
	# Split the decay at the knee, even if a long frame straddles it.
	var slow=clampf(.095-since+dt,0.,dt)
	climb*=exp(-4.5*slow-13.*(dt-slow))
	drift*=exp(-dt*10.)
	follow*=exp(-dt*22.)
	brace=0.
	camera_turn=Vector3.ZERO
	left_elbow=Vector3.ZERO
	right_elbow=Vector3.ZERO

# Independent envelopes for the first impact and the slower return.
static func beat(t,a,peak,end):
	return smoothstep(a,peak,t)*(1.-smoothstep(peak,end,t))

func rise(root,kick,ads):
	# All displacement is applied to the physical gun root (including both
	# hands). ADS retains the rearward slide but reduces sight rotation.
	var free=1.-.78*ads
	var slam=beat(since,0.,.022,.093)*power
	var muzzle=beat(since,.004,.039,.118)*power
	var rebound=beat(since,.069,.136,.229)*power
	var tail=beat(since,.138,.199,.29)*power
	var slide=clampf(.089*kick+.048*follow+.044*slam-.012*rebound,-.016,.146)
	var pitch=clampf((.122*kick+.12*climb)*smoothstep(0.,.029,since)+.097*muzzle-.035*rebound+.008*tail,-.04,.262)
	root.position+=Vector3((drift*.036+.026*slam)*free,(.046*kick+.035*muzzle-.013*rebound)*free,slide*(1.-.43*ads))
	root.rotation+=Vector3(pitch,.049*drift-kick*.031,.074*drift-.072*follow+.017*rebound)*free
	if is_instance_valid(valve):valve.position.z=.018*beat(since,0.,.033,.096)
	right_elbow=Vector3(.031,.021,.051)*kick
	left_elbow=Vector3(-.014,.012,.028)*muzzle

# Preserve the last visible pose when a weapon action is interrupted.
func lower(root):
	high_ready=root.transform
	stow=0.

func lower_step(root,dt):
	stow=minf(1.,stow+dt/.126)
	root.transform=high_ready
	var down=smoothstep(0.,1.,stow)
	root.position+=Vector3(.11,-.61,.072)*down
	root.rotation+=Vector3(-.74,.16,-.41)*down
	root.visible=stow<1.

func begin_strike(c):
	catch_at=-1.
	interrupt=c.reloading
	if interrupt:
		impact_pose=c.cannon.transform
		hand_pose=c.hands.cradle.transform
		exit_palm=c.hands.support

func contact(age,hit_time):
	# Late host acknowledgements must never rewind an already recovering arm.
	if catch_at<0. and age<hit_time+.083:
		catch_at=maxf(age,hit_time)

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
	var timestamps=[.115,.548,.71,.841] if empty else [.285,.463,.64]
	while step_id<timestamps.size() and progress>=timestamps[step_id]:
		var i=step_id
		step_id+=1
		c.ink.audio.cue(c.w,"reload" if i<3 else "servo",c.w.camera.global_position,[1.32,1.63,.84,1.39][i],2,[-14.,-17.,-8.,-15.][i])

func pose(c,u):
	var root=c.cannon
	var palm=c.hands.support
	var seat_at=.71 if empty else .64
	var roll=beat(u,0.,.26,1.)
	# The receiver is still travelling as the support hand comes off the grip.
	var open=smoothstep(0.,.266,u)*(1.-smoothstep(.728 if empty else .674,1.,u))
	var lift=beat(u,.014,.174,.333)
	var strip=beat(u,.106,.17,.297) if empty else beat(u,.284,.396,.543)
	var index=beat(u,.334,.54,seat_at+.03)
	var tap=beat(u,seat_at-.053,seat_at+.009,seat_at+.069)
	var bounce=beat(u,seat_at+.012,seat_at+.062,seat_at+.14)
	var charge=beat(u,.747,.806,.852) if empty else 0.
	var latch=beat(u,.821,.849,.906) if empty else 0.
	var settle=beat(u,.878,.948,1.)
	var check=beat(u,0.,.058,.148)
	var pos=Vector3(.134,-.068,-.647) if side_feed else Vector3(.126,-.042,-.716)
	var angle=Vector3(.153,.62,-.32) if side_feed else Vector3(.083,.581,-.552)
	root.position=root.position.lerp(pos,open)
	root.position+=Vector3(.025*check+.029*strip-.022*index,.027*lift-.031*strip+.021*tap-.009*bounce+.011*settle,.038*charge-.018*latch+.02*check-.013*index)
	root.rotation=root.rotation.lerp(angle,open)
	root.rotation+=Vector3(-.057*check+.067*lift-.061*strip+.071*tap-.032*bounce-.078*charge+.043*latch+.028*settle,.074*roll+.038*strip-.049*index,.075*check-.093*lift-.113*strip+.059*tap-.035*bounce-.035*settle)
	camera_turn=Vector3(.006*tap-.003*bounce+.003*latch,-.004*strip,.007*open-.004*tap)
	right_elbow=Vector3(.047*open,.032*lift+.016*tap,.027*strip)
	left_elbow=Vector3(-.052*index,-.043*strip,.036*open)
	if fixed_cap:
		var sweep=smoothstep(0.,.37,u)*(1.-smoothstep(.66,1.,u))
		hand_target=Transform3D(Basis.from_euler(Vector3(.14,.23,-.16)*sweep),palm.lerp(Vector3(-.045,.011,-.154),sweep)+Vector3(-.067,-.103,0.)*sin(PI*sweep))
		return

	# Off-screen travel is in camera space. Both magazines share the same
	# extraction and seating motion while clamped together in the left hand.
	var inv=root.transform.basis.inverse()
	var belt=inv*Vector3(-.139,-.552,.032)
	var axis=Vector3(-.144,.033,.016) if side_feed else Vector3(-.012,-.137,-.026)
	var apart=Vector3(-.031,-.116,0.) if side_feed else Vector3(-.019,-.018,-.101)
	var take=smoothstep(.129,.287,u) if !empty else smoothstep(.257,.552,u)
	var pull=smoothstep(.29,.44,u) if !empty else smoothstep(.112,.245,u)
	var trade=smoothstep(.403,.556,u)
	var guide=smoothstep(.53,seat_at-.033,u)
	var seat=.72*guide+.28*smoothstep(seat_at-.047,seat_at,u)
	var store=smoothstep(.666,.832,u)
	var wrist=Vector3(.126,.063,-.114)
	var path=axis*pull*(1.-seat)
	var turn=wrist*pull*(1.-guide)
	var closing=Vector3(-.063,-.014,-.034)*sin(PI*trade)
	var old_pos=path-apart*trade+closing+belt*store
	var old_rot=turn+Vector3(.24,-.14,-.28)*store
	var new_pos=path+apart*(1.-trade)+closing+belt*(1.-take)
	var new_rot=turn+Vector3(.12,.085,-.245)*(1.-take)
	if empty:
		var fall=maxf(0.,u-.112)*duration
		old_pos=axis*pull+inv*Vector3(-.39*fall,-5.6*fall*fall-.53*fall,.07*fall)
		old_rot=Vector3(2.1,-1.08,-2.56)*fall
		new_pos=axis*(1.-seat)+belt*(1.-take)+Vector3(-.07,0.,0.)*sin(PI*take)
		old_pos+=Vector3(-.027,0.,0.)*pull
	else:
		new_pos+=Vector3(-.077,-.029,.009)*sin(PI*take)
	feed.transform=Transform3D(Basis.from_euler(old_rot),old_pos)*origin
	feed.visible=u<(.54 if empty else .84)
	spare.transform=Transform3D(Basis.from_euler(new_rot),new_pos)*origin
	spare.visible=u>(.129 if !empty else .257)

	var down=smoothstep(.008,.153 if !empty else .245,u)
	var back=smoothstep(.81,.987,u) if !empty else smoothstep(.72,.81,u)
	var grip=spare.transform*anchor
	if !empty:
		var clamp_old=.42*smoothstep(.195,.28,u)+.58*smoothstep(.64,.722,u)
		grip=grip.lerp(feed.transform*anchor,clamp_old)
	var reach=down*(1.-back)
	var pivot=palm.lerp(grip,reach)
	pivot+=Vector3(-.101,-.025,.012)*sin(PI*down)+Vector3(-.106,-.03,.02)*sin(PI*back)
	pivot+=Vector3(-.028*charge,.017*latch,.105*charge)
	var twist=Vector3(tilt,-.11,-.083)
	var rot=(new_rot+twist)*reach+Vector3(.095*charge,.26*charge,-.23*charge)
	hand_target=Transform3D(Basis.from_euler(rot),pivot)
	relax=.78*sin(PI*down)+.64*sin(PI*back)+.18*beat(u,.542,seat_at,.707)

# Shared timing for first-person and remote silhouettes. Separate the
# backswing, hip rotation and drive so the stock leads the elbows.
static func drive(t,hit_time,recover):
	var wind=beat(t,0.,.052,.099)
	var x=clampf((t-.044)/(hit_time-.044),0.,1.)
	var snap=x*x*(1.74-.74*x)
	return snap*(1.-smoothstep(hit_time+.063,recover,t))-.147*wind

func strike(root,t,_impact,hit_time,recover):
	var contact_time=catch_at
	var hit=contact_time>=0. and t>=contact_time
	var time=t
	if hit:
		# Hold the weapon for 43 ms, then repay that time through the return.
		# Physics, camera look, fire locks and the network clock never pause.
		var hold=minf(.043,t-contact_time)
		time-=hold*(1.-smoothstep(contact_time+.043,recover,t))
	var wind=beat(time,0.,.052,.102)
	var arc=drive(time,hit_time,recover)
	var sweep=beat(time,hit_time,hit_time+.081,recover-.026)
	var catch=beat(t,contact_time,contact_time+.018,contact_time+.087) if hit else 0.
	var spring=beat(time,.209,.304,recover)
	var follow_through=sweep*(1.-smoothstep(contact_time,contact_time+.052,t)) if hit else sweep
	root.position+=Vector3(.026,-.009,.039)*wind+Vector3(-.253,.141,-.147)*arc
	root.position+=Vector3(-.134,-.085,-.069)*follow_through+Vector3(.006,-.004,.014)*catch
	root.position+=Vector3(.021,-.046,.016)*spring+Vector3(.032,-.046,.058)*sweep
	root.rotation+=Vector3(.108,-.167,-.158)*wind+Vector3(.109,1.036,.742)*arc
	root.rotation+=Vector3(-.187,.303,.282)*follow_through+Vector3(-.015,.009,-.017)*catch
	root.rotation+=Vector3(-.115,-.097,.045)*sweep+Vector3(-.089,-.071,-.067)*spring
	brace=maxf(0.,arc)+.21*catch
	camera_turn=Vector3(.012*wind-.011*sweep,.038*arc+.017*follow_through,-.013*wind+.034*arc-.015*spring)
	left_elbow=Vector3(-.086,.09,-.104)*brace
	right_elbow=Vector3(-.079,.094,-.111)*brace+Vector3(.015,-.019,.042)*catch
	if interrupt:
		var join=smoothstep(0.,.081,t)
		root.transform=impact_pose.interpolate_with(root.transform,join)
		hand_target=hand_pose.interpolate_with(Transform3D(Basis.IDENTITY,exit_palm),join) if join<1. else null
