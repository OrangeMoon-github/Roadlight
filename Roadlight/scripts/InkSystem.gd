extends RefCounted
const Rig=preload("res://scripts/PaintRig.gd")
const FX=preload("res://scripts/FieldEffects.gd")
const MASK=1|2|4|32|64
var ammo=0
var reserve=36
var heat=0.
var vent=0.
var chain=0
var streak_left=0.
var clock=0.
var mags={}
var frame=37
var valve=0
var menu
var remote={}
var pending=-1
var pending_time=0.
var seq=0
var active_mod=0
var chill=0.
var surface=preload("res://scripts/ImpactStudio.gd").new()
var audio=preload("res://scripts/MachineMix.gd").new()

func reset():
	heat=0.
	vent=0.
	reserve=36
	ammo=0
	seq=0
	pending=-1
	chain=0
	mags.clear()
	remote.clear()
	clear()

func clear():
	if is_instance_valid(menu):menu.hide()
	surface.clear()
	audio.clear()

func status(c):
	var info=Rig.AMMO[ammo]+(" ×%d"%reserve if ammo else " ∞")
	if c.reloading:info="换弹 %.1f"%c.reload_t
	elif c.weapon_id==41:info+="   热量 %d%%"%roundi(heat*100.)
	if vent>0. and c.weapon_id==41:info="泄压 %.1f"%vent
	return "%s   %d / %d   ·   %s"%[c.stats().barrel_name,c.ammo_in_mag,c.stats().capacity,info]

func at_rack(c,p):
	if !p or p.downed or p.hauling or p.sleeping or p.driving() or p.held>=0 or p.climb!=0. or c.relay.active():return false
	var run=c.w.expedition
	if run and run.active_run() and run.phase!=run.COMBAT:return false
	if c.arena_active:return true
	if !c.w.car:return false
	if run and run.active_run():return run._near_rv(p)
	var cabin=c.w.car.cabin
	var k=cabin.hit(p)
	if k<0 or k>=cabin.pieces.size() or cabin.def_of(k).id!="launcher_bench":return false
	return cabin.pieces[k].placed and cabin.pieces[k].hp>0 and c.w.car.target(p)==""

func fit(c,p,code):
	if !at_rack(c,p) or code not in range(40):return
	var id=37+int(code/8)
	var mod=code%8
	var life=p.life
	if !life.has_kind(id) and !life.add(id):
		c.w.note(p,"背包没有连片空位")
		return
	life.valves[id-37]=mod
	var slot=life.favorites.find(id)
	if slot<0:
		slot=0
		for i in 4:
			if life.favorites.find(life.favorites[i])!=i:
				slot=i
				break
		life.favorites[slot]=id
	if p==c.local_player():
		c.switch_to(id,true)
		c.set_cannon(true)
	c.w.note(p,"%d · %s   %s"%[slot+1,life.NAMES[id],Rig.MODS[mod]])

func opened():
	return is_instance_valid(menu) and menu.visible

func show_menu(c):
	if !is_instance_valid(menu):
		menu=Label.new()
		menu.add_theme_font_override("font",preload("res://assets/Roadlight.otf"))
		menu.add_theme_font_size_override("font_size",19)
		menu.add_theme_color_override("font_color",Color("ffe9bd"))
		menu.add_theme_constant_override("line_spacing",9)
		menu.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var box=StyleBoxFlat.new()
		box.bg_color=Color("102937f5")
		box.set_corner_radius_all(14)
		box.border_color=Color("66d1bf")
		box.set_border_width_all(2)
		box.set_content_margin_all(22.)
		menu.add_theme_stylebox_override("normal",box)
		c.w.ui.add_child(menu)
		menu.set_anchors_preset(Control.PRESET_CENTER)
		menu.z_index=90
		menu.offset_left=-264.
		menu.offset_top=-135.
		menu.offset_right=264.
		menu.offset_bottom=135.
	var f=Rig.Frames[frame]
	menu.text="整备架    /    %02d    ·    05\n‹    %s    ›\n%d 发   ·   %d RPM   ·   %d × %d 格\n↑    %s    ↓\n%s\n← → 选枪    ↑ ↓ 改装    Enter 领取并收藏    J 关闭"%[frame-36,f[0],f[1],f[2],c.local_player().life.SIZES[frame].x,2,Rig.MODS[valve],Rig.DETAILS[valve]]
	if !NetworkManager.online:menu.text+="\nG  领取重力枪 · 可投掷机器人残件"
	menu.show()

func input(c,p,e):
	if c.w.kit.radial or c.w.kit.service_open:return false
	if opened() and e is InputEventMouseButton:return true
	if !(e is InputEventKey) or !e.pressed or e.echo:return false
	if opened():
		match e.keycode:
			KEY_LEFT,KEY_RIGHT:
				frame=37+posmod(frame-37+(1 if e.keycode==KEY_RIGHT else -1),5)
				valve=p.life.valves[frame-37]
			KEY_UP,KEY_DOWN:valve=posmod(valve+(1 if e.keycode==KEY_DOWN else -1),8)
			KEY_G:
				if !NetworkManager.online and at_rack(c,p):
					if p.life.has_kind(5) or p.life.add(5):
						c.w.utility.equip(p,5)
						c.w.note(p,"重力枪 · 左键牵引残件，右键投掷")
					else:c.w.note(p,"重力枪需要 2 × 2 空位")
				menu.hide()
				return true
			KEY_ENTER,KEY_KP_ENTER:
				c.w.issue("fit_paint",(frame-37)*8+valve)
				if !c.w.multiplayer.is_server():
					pending=frame
					pending_time=1.8
				menu.hide()
				return true
			_:
				menu.hide()
				return true
		show_menu(c)
		return true
	if e.keycode==KEY_J:
		if !at_rack(c,p):
			c.w.toast("请靠近远征房车，或对准枪械改造台")
			return true
		frame=maxi(37,c.weapon_id)
		valve=p.life.valves[frame-37]
		show_menu(c)
		return true
	if c.cannon_active and c.weapon_id>=37 and e.keycode==KEY_L:
		ammo=posmod(ammo+(-1 if e.shift_pressed else 1),7) if reserve>0 else 0
		recolor(c)
		audio.cue(c.w,"reload",p.eye(),1.5,2,-13.)
		return true
	return false

func recolor(c):
	if !c.rig.has("fluid"):return
	var color=Color(Rig.TINT[ammo])
	c.rig.fluid.material_override.albedo_color=color
	c.rig.fluid.material_override.emission=color
	c.muzzle_light.light_color=color
	c.muzzle_flash.get_child(0).material_override.emission=color

func step(c,dt):
	clock+=dt
	var p=c.local_player()
	if opened() and (!at_rack(c,p) or c.w.tablet.opened):menu.hide()
	if pending>=0 and p:
		pending_time-=dt
		if p.life.launcher_ready(pending) and p.life.valves[pending-37]==valve:
			c.switch_to(pending,true)
			c.set_cannon(true)
			pending=-1
		elif pending_time<=0.:pending=-1
	if c.weapon_id>=37 and p and p.life.valves[c.weapon_id-37]!=active_mod:c.switch_to(c.weapon_id,true)
	vent=maxf(0.,vent-dt)
	chill=maxf(0.,chill-dt)
	if chill<=0. or vent>0.:heat=maxf(0.,heat-dt*(.87 if vent>0. else .38))
	streak_left=maxf(0.,streak_left-dt)
	if streak_left<=0.:chain=0
	if c.weapon_id>=37 and c.cannon_active:
		c.rig.bolt.position.z=c.recoil*.037
		if c.rig.has("fan"):c.rig.fan.rotation.z+=dt*(2.+heat*27.)
		c.rig.spinner.rotation.z=c.drum_phase*.8
		c.rig.fluid.scale.z=.05+.95*c.ammo_in_mag/float(c.stats().capacity)
		if c.rig.has("leds"):
			var full=c.reloading and c.reload_t<c.stats().reload*.46
			for i in c.rig.leds.size():c.rig.leds[i].visible=full or (i%6)*float(c.stats().capacity)/6.<c.ammo_in_mag
		if c.weapon_id==41:c.rig.spinner.rotation.z=c.drum_phase
	surface.step(c.w,dt)
	audio.step(c,dt)

func shoot(c,p,origin,axis,ads):
	var id=c.weapon_id
	seq+=1
	if active_mod==3:c.cooldown*=1.-minf(.32,chain*.04)
	if id==41:
		heat=minf(1.,heat+.024)
		chill=.18
		if heat>=1.:
			vent=1.34
			audio.cue(c.w,"vent",origin,.87,3)
	var w=c.w
	if w.multiplayer.is_server():
		trace(c,p,origin,axis,id,ammo,ads,seq)
	else:
		w.paint_request.rpc_id(1,axis,id,ammo,ads)
	if ammo and (active_mod!=2 or seq%2==1):
		reserve=maxi(0,reserve-1)
		if !reserve:
			ammo=0
			recolor(c)
	if w.audio:w.audio.cannon_fire([1.47,1.78,.83,1.13,1.29][id-37])
	if c.ammo_in_mag<=0:c.start_reload()

# The client sends aim and intent only. Host owns geometry, rate, ammunition
# limits, target selection, effects and damage. No peer supplies a hit result.
func request(c,p,axis,id,dye,ads):
	if !p or id not in Rig.Frames or dye not in range(7) or !axis.is_finite() or absf(axis.length()-1.)>.01:return
	if !p.life.launcher_ready(id) or p.hauling or p.held>=0 or p.downed or p.life.hp<=0. or p.sleeping or p.driving() or p.aim().dot(axis)<.6:return
	var w=c.w
	if !w.active or p.inside or (w.expedition.active_run() and w.expedition.phase!=w.expedition.COMBAT):return
	var state=remote.get(p.peer,{"next":0.,"seq":0,"left":36,"guns":{},"heat":0.,"last":0.})
	var f=Rig.Frames[id]
	var mod=p.life.valves[id-37]
	var gun=state.guns.get(id,[f[1],-5.])
	if clock+.032<state.next or clock<gun[1]:return
	if clock-gun[1]>f[6]:gun[0]=f[1]
	gun[1]=clock
	if id==41:
		state.heat=maxf(0.,state.heat-.38*maxf(0.,clock-state.last-.18))+.024
		state.last=clock
		if state.heat>=1.:
			gun[1]=clock+1.29
			state.heat=0.
	state.seq+=1
	state.next=maxf(clock-.025,state.next)+60./f[2]*(.68 if mod==3 else (1.22 if mod==6 else 1.))
	gun[0]-=1
	if gun[0]<=0:
		gun[1]=clock+f[6]-.05
		gun[0]=f[1]
	state.guns[id]=gun
	if dye and (mod!=2 or state.seq%2==1):
		if state.left<=0:dye=0
		else:state.left-=1
	remote[p.peer]=state
	trace(c,p,p.eye(),axis,id,dye,ads,state.seq)

func trace(c,p,origin,axis,id,dye,ads,serial):
	var w=c.w
	var space=w.get_world_3d().direct_space_state
	var f=Rig.Frames[id]
	var mod=p.life.valves[id-37]
	var count=7 if id==39 else (3 if mod==4 else 1)
	var spread=f[4]*(.82 if p.crouched else 1.)*((.16 if mod==7 else (.27 if id==40 else .53)) if ads else 1.)
	var side=axis.cross(Vector3.UP).normalized()
	var up=side.cross(axis)
	var marks=[]
	var total=0.
	var crit=false
	var kills=0
	var rng=RandomNumberGenerator.new()
	rng.seed=serial*9239+id
	for i in count:
		var theta=serial*1.2+i*2.39996
		var r=spread*(sqrt(i/6.) if count==7 else rng.randf_range(0.,.85))
		var dir=(axis+side*(cos(theta)*r+((i-1)*.065 if count==3 else 0.))+up*sin(theta)*r).normalized()
		var ray=PhysicsRayQueryParameters3D.create(origin,origin+dir*105.,MASK)
		var hit=space.intersect_ray(ray)
		var proxy=PhysicsRayQueryParameters3D.create(origin,hit.get("position",ray.to),1<<22)
		proxy.collide_with_areas=true
		proxy.collide_with_bodies=false
		var limb=space.intersect_ray(proxy)
		var part=null
		if limb and limb.collider.has_meta("hull"):
			var owner=limb.collider.get_meta("hull")
			var target=limb.collider.get_meta("part")
			if is_instance_valid(owner) and !owner.dead and is_instance_valid(target) and target.is_visible_in_tree():
				part=target
				hit=limb
				hit.collider=owner
		# Player collision is disabled in the walking controller. Use a separate
		# capsule test for cosmetic friendly paint, bounded by the first wall.
		for ally in w.players.values():
			if ally==p or !is_instance_valid(ally):continue
			var center=ally.eye()-Vector3.UP*.37
			var along=(center-origin).dot(dir)
			if along<0. or along>origin.distance_to(hit.get("position",ray.to)):continue
			var offset=(origin+dir*along-center)
			if offset.length_squared()>.064:continue
			var n=(offset-dir*sqrt(.064-offset.length_squared())).normalized()
			hit={"position":center+n*.25,"normal":n,"collider":ally}
			part=null
		if hit.is_empty():continue
		var b=hit.collider
		var pos=hit.position
		var n=hit.normal
		var bot=b.has_method("take_hit") and b.get("tactics")!=null
		var anchor=b
		var size=.28 if count==1 else .17
		var key=0
		if bot:
			if b.dead:continue
			key=int(b.get_meta("exp_id",0))
			anchor=part if part else b.visual
			var local=b.visual.to_local(pos)
			var weak=local.y>.29 or b.tactics.radar.origin().distance_squared_to(pos)<.024
			var dmg=f[3]*(.49 if count==3 else 1.)*(1.34 if mod==6 else 1.)
			if weak:
				dmg*=2.1 if id==40 else 1.58
				crit=true
			if w.expedition.active_run():dmg*=clampf(w.expedition.damage_mult,.5,2.5)
			if w.expedition.active_run():
				var flags=w.expedition.district.perks
				if flags&1:dmg*=1.13
				if weak and flags&16:dmg*=1.24
				if flags&8 and serial%5==0 and i==0:FX.chain(c,b,dmg)
			if b.frost>0. and dye!=4:
				b.shatter()
				dmg+=24.
			if b.acid>0.:dmg*=1.25
			if mod==5 and b.last_ink>=0 and b.last_ink!=dye:dmg*=1.6
			b.last_ink=dye
			if !b.invincible:
				match dye:
					2:b.gum_up(pos)
					3:b.scorch=3.
					4:
						if b.frost<=0.:b.chill()
					5:b.acid=5.
					6:b.beacon=8.
				if part and part.has_meta("drive"):b.hull.cut_drive(part.get_meta("drive"))
			b.set_meta("exp_attacker",p.peer)
			b.take_hit(pos,dir,dir*f[5]*(1.8 if mod==6 else 1.),85.,dmg,.045,weak)
			if dye==1 and i==0:FX.chain(c,b,dmg*1.4)
			if b.dead:kills+=1
			total+=dmg
			size*=.61
			c.relay.on_hit(b,dmg,weak)
			w.expedition.on_hit(b,dmg,weak,p.peer)
		elif b is RigidBody3D and !b.freeze:b.apply_impulse(dir*f[5],pos-b.global_position)
		elif b is CharacterBody3D:
			key=-b.peer
			anchor=b.courier.body
			size=.143
		elif b==w.car or w.car.is_ancestor_of(b):key=-2147483648
		var tint=Color(Rig.TINT[dye])
		surface.paint(w,anchor,pos,n,dir,tint,size)
		surface.burst(pos,n,tint,8 if count==1 else 3,false)
		if bot:surface.burst(pos,n,Color("ffc57d"),4)
		marks.append([pos,n,key,size])
	if w.expedition.active_run():w.expedition.on_noise(origin,30. if id==38 else 46.,"gun")
	if NetworkManager.online:w.paint_result.rpc(p.peer,id,dye,axis,marks,total,crit,kills)
	if p.peer==1:feedback(c,total,crit,kills,id,mod)
	elif kills:reward(c,p.peer,kills,id,mod)
	if marks:audio.cue(w,"impact",marks[0][0],1.35 if total else .78,1,-11.)

func reward(c,peer,kills,id,mod):
	if peer==1:
		reserve=mini(60,reserve+3*kills)
		if mod==1 and id==c.weapon_id:c.ammo_in_mag=mini(c.stats().capacity,c.ammo_in_mag+ceili(c.stats().capacity*.25)*kills)
	elif remote.has(peer):remote[peer].left=mini(60,remote[peer].left+3*kills)

func feedback(c,total,crit,kills,id,mod):
	if !total:return
	chain+=1
	streak_left=.55
	c.w.ui.combat_hit(kills>0,crit,total,"head" if crit else "body")
	c.w.audio.cannon_hit(kills>0,1.34 if crit else 1.)
	if kills:reward(c,1,kills,id,mod)

func receive(c,peer,id,dye,axis,marks,total,crit,kills):
	var w=c.w
	var p=w.players.get(peer)
	if !p:return
	if p==c.local_player():feedback(c,total,crit,kills,id,p.life.valves[id-37])
	else:audio.cue(w,"launch",p.eye(),1.25)
	for m in marks:
		var anchor=w
		if m[2]>0:
			var e=w.expedition.ghosts.get(m[2])
			if is_instance_valid(e):anchor=e.visual
		elif m[2]==-2147483648:anchor=w.car
		elif m[2]<0 and w.players.has(-m[2]):anchor=w.players[-m[2]].courier.body
		var color=Color(Rig.TINT[dye])
		surface.paint(w,anchor,m[0],m[1],axis,color,m[3])
		surface.burst(m[0],m[1],color,5,false)
