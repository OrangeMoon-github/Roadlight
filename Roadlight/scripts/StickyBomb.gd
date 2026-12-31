extends Node3D
## Tyrant ranged attack: lobbed sticky bomb that bursts into a slowing amber pool.
const G=preload("res://scripts/Geo.gd")
const FX=preload("res://scripts/FieldEffects.gd")
const SOLIDS=1|2|4|32
var world
var expedition
var bomb_id:=0
var remote:=false
var stage:=0
var radius:=3.15
var start:=Vector3.ZERO
var goal:=Vector3.ZERO
var duration:=.8
var arc:=3.0
var t:=0.0
var puddle_max:=6.0
var puddle_t:=0.0
var tick_cd:=0.0
var anim:=0.0
var orb:Node3D
var puddle:Node3D
var orb_light:OmniLight3D
var puddle_light:OmniLight3D
var orb_mat:StandardMaterial3D
var core_mat:StandardMaterial3D
var puddle_mat:StandardMaterial3D
var bubbles:Array=[]
var bubble_base:Array=[]
var puddle_bubbles:Array=[]
var puddle_bubble_base:Array=[]
static var glow_mats={}

func _mix_mat(c:String,emission:float,alpha:=1.0,rough:=.22):
	var key=c+"|"+str(emission)+"|"+str(alpha)+"|"+str(rough)
	if !glow_mats.has(key):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(c)
		m.metallic=.15
		m.roughness=rough
		m.clearcoat_enabled=true
		m.clearcoat=.55
		m.clearcoat_roughness=.2
		if emission>0.0:
			m.emission_enabled=true
			m.emission=Color(c)
			m.emission_energy_multiplier=emission
		if alpha<1.0:
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a=alpha
		glow_mats[key]=m
	return glow_mats[key]

func _build_visuals():
	orb=G.group(self)
	orb_mat=_mix_mat("3c3518",0.0,1.0,.28)
	var blob=G.oval(orb,Vector3.ZERO,Vector3(.44,.38,.44),"3c3518")
	blob.material_override=orb_mat
	core_mat=_mix_mat("ffd15e",1.25,1.0,.25)
	var core=G.oval(orb,Vector3(0,.02,-.02),Vector3(.27,.23,.27),"ffd15e")
	core.material_override=core_mat
	for i in 5:
		var a=TAU*float(i)/5.0+float(i)*.4
		var b=G.oval(orb,Vector3(cos(a)*.18,sin(a*1.7)*.13,sin(a)*.18),Vector3(.12,.11,.12),"6e6124")
		b.material_override=_mix_mat("6e6124",.3,1.0,.3)
		bubbles.append(b)
		bubble_base.append(Vector3(.12,.11,.12))
	for i in 3:
		var a2=TAU*float(i)/3.0
		var drip=G.oval(orb,Vector3(cos(a2)*.23,-.18,sin(a2)*.23),Vector3(.09,.13,.09),"4b411b")
		drip.material_override=orb_mat
	orb_light=OmniLight3D.new()
	orb_light.light_color=Color("ffd06a")
	orb_light.light_energy=.7
	orb_light.omni_range=4.2
	orb_light.position=Vector3.UP*.15
	orb.add_child(orb_light)
	puddle=G.group(self)
	puddle.visible=false
	puddle_mat=_mix_mat("3d3417",.08,1.0,.3)
	var blobs=[[Vector3(0,.015,0),Vector3(1.9,.03,1.8)],[Vector3(.75,.014,.3),Vector3(1.4,.026,1.25)],
		[Vector3(-.65,.014,-.45),Vector3(1.35,.026,1.15)],[Vector3(.15,.013,-.8),Vector3(1.15,.024,.95)],
		[Vector3(-.35,.013,.78),Vector3(1.1,.024,1.05)],[Vector3(.95,.012,-.62),Vector3(.9,.022,.85)],
		[Vector3(-.95,.012,.35),Vector3(.85,.022,.8)],[Vector3(.45,.012,.95),Vector3(.8,.022,.7)]]
	for b in blobs:
		var m=G.oval(puddle,b[0],b[1],"3d3417")
		m.material_override=puddle_mat
	var ring=FX.Lob.ring(puddle,radius,"b89c50")
	ring.position.y=.05
	for i in 6:
		var a3=TAU*float(i)/6.0+.3
		var bb=G.oval(puddle,Vector3(cos(a3)*1.35,.05,sin(a3)*1.25),Vector3(.11,.075,.11),"b59b4d")
		bb.material_override=_mix_mat("b59b4d",.5,1.0,.26)
		puddle_bubbles.append(bb)
		puddle_bubble_base.append(Vector3(.11,.075,.11))
	puddle_light=OmniLight3D.new()
	puddle_light.light_color=Color("ffcf70")
	puddle_light.light_energy=.06
	puddle_light.omni_range=radius*.8
	puddle_light.position=Vector3.UP*.8
	puddle_light.light_specular=.15
	puddle_light.visible=false
	puddle.add_child(puddle_light)

func launch(w,origin:Vector3,target:Vector3,owner=null):
	world=w
	expedition=w.get("expedition") if w!=null else null
	start=origin
	goal=target
	duration=clampf(.55+start.distance_to(goal)*.032,.62,1.02)
	arc=2.5+minf(1.1,start.distance_to(goal)*.038)
	_build_visuals()
	global_position=start
	if expedition!=null and expedition.has_method("register_sticky"):
		bomb_id=expedition.register_sticky(self)

func setup_remote(exp,w):
	remote=true
	expedition=exp
	world=w
	_build_visuals()
	puddle.visible=false
	orb.visible=true

func apply_remote(pos:Vector3,st:int,rad:float):
	global_position=pos
	radius=maxf(1.0,rad)
	if st==1 and stage!=1:
		stage=1
		orb.visible=false
		puddle.visible=true
		puddle_light.visible=true
		var root=get_parent()
		if root!=null:FX.pulse(root,pos+Vector3.UP*.08,radius,"e8c45a")
	elif st==0 and stage!=0:
		stage=0
		orb.visible=true
		puddle.visible=false

func _physics_process(dt):
	if remote:
		_animate(dt)
		return
	if world==null:return
	if world.paused and !NetworkManager.online:return
	if stage==0:
		t+=dt
		var u=clampf(t/maxf(duration,.01),0.0,1.0)
		var pos=start.lerp(goal,u)+Vector3.UP*(4.0*arc*u*(1.0-u))
		for p in world.players.values():
			if !is_instance_valid(p) or p.inside or p.sleeping or p.downed or p.life.hp<=0.0:continue
			if pos.distance_to(p.global_position+Vector3.UP*.9)<=1.0:
				_land_at(Vector3(p.global_position.x,maxf(goal.y,p.global_position.y),p.global_position.z),true)
				return
		global_position=pos
		orb.rotation.x+=dt*2.8
		orb.rotation.z+=dt*2.1
		_animate(dt)
		if u>=1.0:_land_at(goal,false)
	elif stage==1:
		puddle_t-=dt
		tick_cd-=dt
		if tick_cd<=0.0:
			tick_cd=.28
			for p in world.players.values():
				if !is_instance_valid(p) or p.downed or p.inside or p.sleeping:continue
				var delta=p.global_position-global_position
				if Vector2(delta.x,delta.z).length()<=radius and absf(delta.y)<1.8:
					if p.get("stick_t")!=null:p.stick_t=maxf(float(p.stick_t),1.35)
		_animate(dt)
		if puddle_t<=0.0:_finish()

func _land_at(at:Vector3,direct:bool):
	stage=1
	global_position=at
	orb.visible=false
	puddle.visible=true
	puddle_light.visible=true
	puddle_t=puddle_max
	tick_cd=0.0
	FX.pulse(world,at+Vector3.UP*.08,radius,"e8c45a")
	var hit_any=false
	var space=world.get_world_3d().direct_space_state
	for p in world.players.values():
		if !is_instance_valid(p) or p.downed or p.inside or p.sleeping or p.life.hp<=0.0:continue
		var delta=p.global_position+Vector3.UP*.3-at
		var d=delta.length()
		if !direct and d>radius:continue
		if !direct and space!=null:
			var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.12,p.global_position+Vector3.UP*.85,SOLIDS)
			if space.intersect_ray(ray):continue
		var amount=lerpf(24.,10.,clampf(d/radius,0.,1.))
		if direct:amount*=1.25
		p.life.hurt(amount)
		var dir=Vector3(delta.x,0.0,delta.z)
		if dir.length()<.01:dir=Vector3.FORWARD
		var stick_dur=4.6
		if expedition!=null and expedition.get("furniture")!=null and "fur_cooler" in expedition.furniture:stick_dur*=.6
		if p.has_method("hit_feedback"):p.hit_feedback(dir,2.8,0.0,stick_dur)
		if world.combat!=null:world.combat.enemy_attacked(null,p,amount)
		hit_any=true
	if hit_any and expedition!=null and expedition.has_method("_say"):
		expedition._say("暴君黏弹爆开 · 被黏住会减速","alert")

func _animate(dt:float):
	anim+=dt
	if stage==0 and orb!=null and orb.visible:
		if orb_light!=null:orb_light.light_energy=.8+.22*sin(anim*10.0)
		if core_mat!=null:core_mat.emission_energy_multiplier=1.35+.35*sin(anim*8.0)
		for i in bubbles.size():
			var b=bubbles[i]
			if b!=null:
				var base=bubble_base[i] if i<bubble_base.size() else Vector3(.12,.11,.12)
				b.scale=base*(1.0+.12*sin(anim*9.0+float(i)*1.3))
	elif stage==1 and puddle!=null and puddle.visible:
		var pulse=.55+.45*sin(anim*3.2)
		if puddle_light!=null:puddle_light.light_energy=.05+.03*pulse
		for i in puddle_bubbles.size():
			var bb=puddle_bubbles[i]
			if bb!=null:
				var base=puddle_bubble_base[i] if i<puddle_bubble_base.size() else Vector3(.11,.075,.11)
				bb.scale=base*(1.0+.18*sin(anim*7.0+float(i)*1.1))
		puddle.scale=Vector3(1.0+.012*sin(anim*3.0),1.0,1.0+.012*cos(anim*2.6))

func _finish():
	if !remote and expedition!=null and bomb_id>0 and expedition.has_method("unregister_sticky"):
		expedition.unregister_sticky(bomb_id)
	bomb_id=0
	queue_free()

func _exit_tree():
	if !remote and bomb_id>0 and expedition!=null and expedition.has_method("unregister_sticky"):
		expedition.unregister_sticky(bomb_id)
