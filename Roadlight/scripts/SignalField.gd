extends Node3D
# Temporary effects belong to CombatSystem, never to the player inventory.
const G=preload("res://scripts/Geo.gd")
const FX=preload("res://scripts/FieldEffects.gd")
const Lob=preload("res://scripts/ScrapLob.gd")
const Form=preload("res://scripts/FormMesh.gd")
var combat
var type
var age=0.
var duration=0.
var end:Vector3
var wired=false
var touched={}
var jets=[]
var captured=[]
var glow
var strength=1.
var sample=0.

func place(c,kind,at,power):
	combat=c
	type=kind
	c.w.add_child(self)
	global_position=at
	strength=power
	glow=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color("72eeff" if type=="arc" else "ffae53")
	if type=="arc":
		duration=6.
		_pin(at)
	else:
		duration=2.6
		_vortex()

func _pin(at):
	var peg=G.group(self,at-global_position)
	for row in [[.07,.118,.124,"253a48"],[.141,.1,.026,"f5b94d"],[.232,.043,.208,"395569"]]:
		G.cyl(peg,Vector3.UP*row[0],row[1],row[2],row[3])
	G.oval(peg,Vector3.UP*.36,Vector3.ONE*.16,"ffffff").material_override=glow
	jets.append(Lob.ring(peg,.32,"58ddff"))
	FX.pulse(combat.w,at,.84,"51f8ff",true)

func connect_pin(at):
	var a=global_position+Vector3.UP*.36
	var b=at+Vector3.UP*.36
	if wired or a.distance_to(b)>12. or a.distance_to(b)<.6 or !FX.visible_from(self,a,b):return false
	end=at
	wired=true
	age=0.
	duration=5.
	_pin(at)
	for y in [.0,.12]:
		Form.hose(self,[Vector3.UP*(.36+y),end-global_position+Vector3.UP*(.36+y)],.012,glow)
	FX.line(combat.w,a,b,"bbffff")
	return true

func _vortex():
	for j in 4:
		var root=G.group(self)
		jets.append(root)
		var points=[]
		for k in 30:
			var t=k/29.
			var r=.16+3.56*t*t
			var a=t*5.15+j*PI*.5
			points.append(Vector3(r*cos(a),.075+.5*pow(1.-t,3.),r*sin(a)))
		Form.hose(root,points,.014,glow)
		for k in range(10,30,4):
			var bead=G.oval(root,points[k],Vector3(.074,.046,.086),"ef9e66")
			bead.material_override=glow
	Lob.ring(self,.37,"ffe88a").position.y=.14

func _trip():
	var a=global_position+Vector3.UP*.36
	var b=end+Vector3.UP*.36
	for e in combat.enemies:
		if !is_instance_valid(e) or e.dead or touched.has(e.get_instance_id()):continue
		var at=Geometry3D.get_closest_point_to_segment(e.global_position,a,b)
		var diff=e.global_position-at
		if absf(diff.y)>1.04 or Vector2(diff.x,diff.z).length()>(1.12 if e.tactics.vehicle else .57):continue
		if !FX.visible_from(self,at,e.global_position):continue
		touched[e.get_instance_id()]=true
		FX.line(combat.w,at,e.global_position,"77eaff")
		e.take_hit(e.global_position,Vector3.UP,Vector3.UP*6.,12.,34.,.25,false)
		e.stagger=maxf(e.stagger,1.12)
		combat.impact_fx(at,18.,false)

func _catch():
	var origin=global_position+Vector3.UP*.19
	for can in combat.hazards:
		if !is_instance_valid(can) or can.spent or can.is_queued_for_deletion():continue
		var pos=can.shell.global_position
		if pos.distance_to(origin)>3.25 or !FX.visible_from(self,origin,pos):continue
		can.spent=true
		can.shell.reparent(self,true)
		captured.append(can.shell)
		can.queue_free()
		FX.line(combat.w,pos,origin,"ffbe64")
	# Returned shells burst against hostile hulls only.
	for i in range(captured.size()-1,-1,-1):
		var shell=captured[i]
		var angle=age*11.+i*2.
		shell.position=shell.position.lerp(Vector3(.53*cos(angle),.64,.53*sin(angle)),.36)
		shell.rotation.z=angle
		if !shell.has_meta("release"):shell.set_meta("release",minf(duration-.04,age+.45))
		if age<shell.get_meta("release"):continue
		var target=null
		var best=144.
		for bot in combat.enemies:
			if !is_instance_valid(bot) or bot.dead:continue
			var d=bot.global_position.distance_squared_to(shell.global_position)
			if d<best and FX.visible_from(self,shell.global_position,bot.global_position):
				target=bot
				best=d
		if target:
			var dir=shell.global_position.direction_to(target.global_position)
			FX.line(combat.w,shell.global_position,target.global_position,"ffba5c",.045,.015)
			target.take_hit(target.global_position,dir,dir*26.,24.,52.,1.,false)
			combat.impact_fx(target.global_position,30.,true)
		else:combat.impact_fx(shell.global_position,10.,true)
		captured.remove_at(i)
		shell.queue_free()

func _physics_process(dt):
	if is_queued_for_deletion() or combat.w.paused:return
	age+=dt
	if age>=duration:
		queue_free()
		return
	glow.albedo_color=Color("68dbff" if type=="arc" else "ff9a3f").lerp(Color.WHITE,.3+.28*sin(18.*age))
	if type=="arc":
		for jet in jets:
			jet.position.y=.055+.021*sin(age*5.)
			jet.scale=Vector3.ONE*(.87+.12*sin(age*6.))
		if wired:_trip()
		return
	for jet in jets:
		jet.rotation.y=age*3.8
		jet.scale=Vector3.ONE*maxf(.01,smoothstep(0.,.24,age)*smoothstep(0.,.42,duration-age))
	_catch()
	sample-=dt
	if sample>0.:return
	sample=.105
	var origin=global_position+Vector3.UP*.21
	for bot in combat.enemies:
		if !is_instance_valid(bot) or bot.dead:continue
		var d=origin-bot.global_position
		if d.length()>3.85 or !FX.visible_from(self,origin,bot.global_position):continue
		d.y=0.
		var drift=d.limit_length(1.35)*2.2+Vector3.UP.cross(d.normalized())*1.65
		var planar=Vector3(bot.linear_velocity.x,0.,bot.linear_velocity.z)
		bot.pending_impulses.append([((drift-planar)*.55).limit_length(2.55)*minf(22.,bot.mass)*strength,Vector3.ZERO])
		bot.sleeping=false
