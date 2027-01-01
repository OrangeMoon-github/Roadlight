extends Control
const UI=preload("res://scripts/RoadUI.gd")
var run
var hunter_alert:=0.0
var last_hunter:=false
var life_flash:=0.0
var last_lives:=3
var feed:Array=[]
var last_event_id:=-1
var hover_card:=-1
var hover_btn:=""
var last_phase:=-1

func _ready():
	set_process(true)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(dt):
	if !run or !run.active:
		hunter_alert=0.0
		last_hunter=false
		feed.clear()
		last_event_id=-1
		life_flash=0.0
		last_lives=run.LIVES_START if run else 3
		hover_card=-1
		hover_btn=""
		last_phase=-1
		return
	var en=run.hunter_active
	if en and !last_hunter:hunter_alert=5.4
	last_hunter=en
	hunter_alert=maxf(0.0,hunter_alert-dt)
	if run.lives<last_lives:life_flash=1.1
	last_lives=run.lives
	life_flash=maxf(0.0,life_flash-dt)
	var evs=run.events if run.events!=null else []
	if last_event_id<0:
		last_event_id=0
		if evs.size()>0:last_event_id=int(evs.back()[0])
	else:
		for ev in evs:
			var eid=int(ev[0])
			if eid>last_event_id:
				last_event_id=eid
				_push_feed(String(ev[1]),String(ev[2]))
	for ent in feed:ent.t=float(ent.t)-dt
	feed=feed.filter(func(x):return float(x.t)>0.0)
	if run.w!=null and run.w.paused:
		last_phase=run.phase
		return
	if run.phase in [run.DOCK,run.ROUTE]:
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if _hot(_mouse())>=0 else Control.CURSOR_ARROW
	elif run.phase==run.REWARD:
		var scale_factor=minf(size.x/1130.,size.y/650.)
		var p=(get_local_mouse_position()-size*.5)/scale_factor
		if run.reward_picked>=0:
			hover_card=-1
			hover_btn="continue" if _continue_rect().has_point(p) else ""
		else:
			hover_card=_card_at(p)
			hover_btn="reroll" if _reroll_rect().has_point(p) else ""
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if (hover_card>=0 or hover_btn!="") else Control.CURSOR_ARROW
		if last_phase!=run.REWARD:
			hover_card=-1
			hover_btn=""
	else:
		hover_card=-1
		hover_btn=""
		mouse_default_cursor_shape=Control.CURSOR_ARROW
	last_phase=run.phase

func _gui_input(event):
	if run==null or !run.active:return
	if run.w.paused or !(event is InputEventMouse):return
	if run.phase in [run.DOCK,run.ROUTE]:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var at=(event.position-size*.5)/minf(size.x/1130.,size.y/650.)
			var i=_hot(at)
			if i>=0:run.w.issue("exp_vote" if run.phase==run.ROUTE else "exp_service",i)
			accept_event()
		return
	if run.phase==run.REWARD:
		var scale_factor=minf(size.x/1130.,size.y/650.)
		var p=(event.position-size*.5)/scale_factor
		if event is InputEventMouseMotion:
			if run.reward_picked>=0:
				hover_card=-1
				hover_btn="continue" if _continue_rect().has_point(p) else ""
			else:
				hover_card=_card_at(p)
				hover_btn="reroll" if _reroll_rect().has_point(p) else ""
			accept_event()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if run.reward_picked>=0:
				if _continue_rect().has_point(p):
					run.w.issue("exp_continue",0)
			else:
				var ci=_card_at(p)
				if ci>=0 and ci<run.offer.size():
					run.w.issue("exp_choice",ci)
				elif _reroll_rect().has_point(p):
					run.w.issue("exp_reroll",0)
			accept_event()
			return

func _push_feed(message:String,kind:String="info"):
	if kind!="alert" or message.begins_with("暴君"):return
	if !feed.is_empty() and feed.back().text==message:return
	feed.append({"text":message,"kind":kind,"t":2.3,"life":2.3})
	while feed.size()>2:feed.pop_front()

func text(x,y,s,pt,col,width=900):
	draw_string(UI.TYPE,Vector2(x-width*.5,y),s,HORIZONTAL_ALIGNMENT_CENTER,width,pt,col)

func text_left(x,y,s,pt,col):
	draw_string(UI.TYPE,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,col)

func text_right(right_x,y,s,pt,col):
	draw_string(UI.TYPE,Vector2(right_x-520,y),s,HORIZONTAL_ALIGNMENT_RIGHT,520,pt,col)

func _fmt_time(sec:float)->String:
	var s=maxi(0,int(ceil(sec)))
	return "%02d:%02d"%[s/60,s%60]

func _pips(lives:int)->String:
	var count=maxi(run.LIVES_START,lives)
	var out=""
	for i in count:out+=("●" if i<lives else "○")
	return out

func _reset_xf(scale_factor:float):
	draw_set_transform(size*.5,0.,Vector2.ONE*scale_factor)

func _draw():
	if !run or !run.active or run.w.paused:return
	if run.w.tablet!=null and run.w.tablet.opened:return
	if run.w.world_map!=null and run.w.world_map.opened:return
	var scale_factor=minf(size.x/1130.,size.y/650.)
	draw_set_transform(size*.5,0.,Vector2.ONE*scale_factor)
	var age=run.phase_age
	var intro=smoothstep(0.,.32,age) if UI.motion else 1.
	var local_p=run.c.local_player()
	var local_peer=local_p.peer if local_p!=null else 0
	if local_p!=null and local_p.downed:
		var pulse=0.28+0.055*(0.5+0.5*sin(age*4.0)) if UI.motion else 0.30
		draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.18,.015,.01,pulse))
	match run.phase:
		run.ROUTE:_draw_briefing(age,scale_factor)
		run.DOCK:_draw_dock(age,scale_factor)
		run.COMBAT:_draw_scavenge(local_p,local_peer,age,intro,scale_factor)
		run.REWARD:_draw_reward(age,scale_factor)
		run.VICTORY,run.DEFEAT:_draw_result(age,scale_factor)
	if run.phase==run.COMBAT and local_p!=null and !local_p.downed and Input.is_key_pressed(KEY_M):
		_reset_xf(scale_factor)
		_draw_chart(local_p)
		return
	_reset_xf(scale_factor)
	_draw_scan_markers(local_peer,scale_factor)
	if run.phase==run.COMBAT:_draw_feed()

# ---------------------------------------------------------------------------
# In-run minimal HUD
# ---------------------------------------------------------------------------
func _draw_scavenge(local_p,local_peer:int,age:float,intro:float,scale_factor:float):
	draw_set_transform(size*.5-Vector2(0,14.*(1.-intro)*scale_factor),0.,Vector2.ONE*scale_factor)
	if UI.motion and age<.58:
		var fade=1.0-smoothstep(0.,.58,age)
		draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.012,.046,.062,.94*fade))
	var urgent=run.time_left<=30.0 and run.time_left>0.0
	var ep=run._exit_pos()
	var here=local_p.global_position if local_p!=null else run.w.car.global_position
	var offset=ep-here
	var d=Vector2(offset.x,offset.z).length()
	var box=Rect2(-183,-313,366,62)
	draw_style_box(UI.style(Color(UI.INK,.91),13,Color(UI.MINT,.36)),box)
	text_left(-165,-284,_fmt_time(run.time_left),23,UI.ALERT if urgent else UI.PAPER)
	text(0,-285,"货物   $%d"%run._cargo_total(),16,UI.GOLD,160)
	text_right(164,-285,"%d m"%roundi(d),16,UI.MINT)
	var cam=run.w.camera
	var rel=offset.rotated(Vector3.UP,-cam.global_rotation.y)
	var arrow=Vector2(rel.x,rel.z).normalized() if d>.05 else Vector2.UP
	var center=Vector2(87,-290)
	draw_colored_polygon(PackedVector2Array([center+arrow*9.,center-arrow*6.+arrow.orthogonal()*5.,center-arrow*6.-arrow.orthogonal()*5.]),UI.MINT)
	text_left(-164,-261,"配额  %d / %d"%[run.sales,run.quota],13,UI.SUB)
	text_right(164,-261,_pips(run.lives),13,UI.ALERT if life_flash>0 else UI.GOLD)
	var aboard=local_p!=null and local_p.inside
	var edge=run.edge_info(run.w.car.global_position if aboard else here,5. if aboard else .48)
	var hint=""
	var col=UI.MINT
	if run.extract_t>0.:
		hint="撤离  %d%%"%clampi(int(run.extract_t/run.EXTRACT_TIME*100.),0,100)
	elif edge.x<26.:
		hint=["东","南","西","北"][int(edge.y)]+"侧边界   "+("请折返" if edge.x<2. else "%d m"%ceili(edge.x))
		col=UI.ALERT if edge.x<8. else UI.GOLD
	elif !run.hunter_active and run.time_left<=run.hunter_spawn_time()+run.HUNTER_WARN_LEAD:
		hint="暴君苏醒   %d s"%maxi(0,ceili(run.time_left-run.hunter_spawn_time()))
		col=UI.ALERT
	elif run.hunter_active:
		var br=run.tyrant_break_info()
		col=UI.ALERT
		if br.get("down",0.)>0.:
			hint="暴君倒地   %.1f s"%br.down
			col=UI.GOLD
		elif hunter_alert>0.:hint="暴君已苏醒"
		elif br.get("ratio",0.)>.005:hint="暴君失衡   %d%%"%roundi(br.ratio*100.)
	if hint!="":
		draw_style_box(UI.style(Color(UI.INK,.88),9,Color(col,.72)),Rect2(-107,-243,214,30))
		text(0,-222,hint,16,col,208)
	if run.streak>=2 and run.streak_left>5.35:
		var arc=run.streak%3==0
		var alpha=smoothstep(5.35,5.7,run.streak_left)
		var flash=0. if !UI.motion else smoothstep(6.78,7.,run.streak_left)
		var ink=Color(UI.MINT if arc else UI.GOLD,alpha)
		text(0,59+flash*4.,("过载   " if arc else "")+"× %d"%run.streak,17+roundi(flash*4.),ink,160)
	if local_p!=null and local_p.crouched and !local_p.downed:
		var alert=local_p.exposure
		var ink=UI.MINT.lerp(UI.GOLD,smoothstep(.0,.66,alert)).lerp(UI.ALERT,smoothstep(.68,.94,alert))
		var origin=Vector2(0,-55)
		var blocked=local_p.headroom_blocked>0.
		draw_style_box(UI.style(Color(UI.INK,.78),12,Color(ink,.34)),Rect2(-48,-69,96,28))
		draw_arc(origin-Vector2(25,3),9.,.46,PI-.46,16,ink,1.6,true)
		draw_arc(origin-Vector2(25,-5),9.,PI+.46,TAU-.46,16,ink,1.6,true)
		draw_circle(origin-Vector2(25,-1),2.+alert*2.,ink)
		text(10,-49,"低顶" if blocked else ("暴露" if alert>.87 else "蹲伏"),14,ink,58)
		if alert>.05:draw_line(Vector2(-34,-42),Vector2(-34+68.*alert,-42),ink,2.)
	# ---- carried large item card ----
	var carry_id=run.carried_id(local_peer)
	if carry_id>=0 and run.loot.has(carry_id):
		var l=run.loot[carry_id]
		var def:Dictionary=run.LOOT_DEFS[l.kind]
		var carry_color=Color(String(def.color))
		draw_style_box(UI.style(Color(UI.INK,.84),12,Color(carry_color,.48)),Rect2(256,150,284,76))
		text_left(270,177,"%s"%String(def.name),17,carry_color)
		text_right(526,177,"$ %d"%int(l.value),19,UI.GOLD)
		text_left(270,202,String(def.desc),13,UI.SUB)
		draw_line(Vector2(270,214),Vector2(526,214),Color(UI.SUB,.35),4.)
		draw_line(Vector2(270,214),Vector2(270+2.56*l.hp,214),UI.MINT if l.hp>40 else UI.ALERT,4.)
	# ---- weapon status (compact top-right pill) ----
	if local_p!=null and run.c!=null and run.c.cannon_active:
		var ws=run.c.hud_status()
		if ws!="":
			draw_style_box(UI.style(Color(UI.INK,.82),11,Color(UI.MINT,.22)),Rect2(298,-314,238,44))
			text(417,-289,ws,12,UI.PAPER,226)
	if local_p:
		var work=run.district
		var order=work.nearest(local_p.global_position)
		var info=""
		if work.reboot>0.:info="动力恢复  %.1fs   车旁蹲伏抢修"%work.reboot
		elif run._near_rv(local_p):info="J  整备架    防护 %d%%"%work.shield
		elif order:info="%s   %dm   %d%%    +$%d"%[work.TIPS[order[0]],roundi(local_p.global_position.distance_to(order[1])),order[2],order[3]]
		elif run.c.weapon_id>=37 and run.phase_age<35.:info="L  色剂    V  枪托    M  地区委托"
		if info!="":text_right(531,-247,info,14,UI.GOLD)
	# ---- sticky debuff pill (above scan pill) ----
	if local_p!=null and float(local_p.get("stick_t"))>0.0:
		var st_txt="黏弹附着  ·  移动减速 %.1fs"%float(local_p.stick_t)
		draw_style_box(UI.style(Color(UI.INK,.88),10,Color(UI.GOLD,.55)),Rect2(-520,138,214,32))
		draw_string(UI.TYPE,Vector2(-506,160),st_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ffe08a"))
	# ---- scan cooldown pill bottom-left ----
	if run.phase==run.COMBAT and float(run.scan_cds.get(local_peer,0.))>0.:
		var sc_cd=float(run.scan_cds.get(local_peer,0.0)) if local_peer>0 else 0.0
		draw_style_box(UI.style(Color(UI.INK,.82),10,Color(UI.SUB,.38)),Rect2(-520,176,142,32))
		text_left(-506,198,"F   扫描   %.1f s"%sc_cd,14,UI.SUB)
	# ---- interaction / extraction prompt ----
	var prompt=""
	if local_p!=null and !local_p.downed:
		if carry_id>=0 and run.loot.has(carry_id):
			var l=run.loot[carry_id]
			if run._near_rv(local_p):
				prompt="左键 装车   松开 E 放下"
			else:
				prompt="松开 E 放下   右键 投掷   R 旋转   [ ] 推拉"
		else:
			var target_id=run.field_target(local_p)
			var np={"id":target_id} if target_id>=0 else run.nearest_pickup(local_peer)
			if target_id<0 and !np.is_empty() and run.loot[np.id].size=="large":
				var small=run.nearest_pickup(local_peer,true)
				if !small.is_empty():np=small
			if !np.is_empty():
				var l=run.loot.get(np.id)
				if l!=null:
					if String(l.size)=="small":
						prompt="E   装入背包 · %s   $%d"%[String(run.LOOT_DEFS[l.kind].name),int(l.value)]
					else:
						prompt=("按住 E 牵引" if target_id>=0 else "对准大件")+" · %s   $%d   耐久 %d%%"%[String(run.LOOT_DEFS[l.kind].name),int(l.value),l.hp]
			elif run.extract_t>0.0:
				prompt=""
			elif local_p.inside and Vector2(run.w.car.global_position.x-ep.x,run.w.car.global_position.z-ep.z).length()<=run.EXIT_RADIUS:
				prompt="等待全员进入撤离区"
	if prompt!="":
		var pw=clampf(160.+float(prompt.length())*12.0,270.,540.)
		draw_style_box(UI.style(Color(UI.INK,.86),10,Color(UI.MINT,.32)),Rect2(-pw*.5,182,pw,32))
		text(0,204,prompt,17,UI.PAPER,pw-12)
	# ---- downed status ----
	var messages=[]
	for p in run.w.players.values():
		if !is_instance_valid(p) or !p.downed:continue
		var t=float(run.revive.get(p.peer,0.0))
		if p==local_p:continue
		messages.append("队友倒地 · 靠近救援 %d%%"%clampi(int(round(t/run.REVIVE_TIME*100.)),0,100))
	if local_p!=null and local_p.downed:
		var h=0.5+0.5*sin(age*4.)
		text(0,4,"倒  地",44,Color(UI.ALERT.lerp(UI.PAPER,h*.4)),460)
		text(0,54,"队友靠近 1.6 秒可扶起   ·   余命 %d"%run.lives,20,UI.PAPER,640)
	for i in messages.size():
		var m=String(messages[i])
		draw_style_box(UI.style(Color(UI.INK,.88),9,UI.ALERT),Rect2(-190,78.+float(i)*31.,380,26))
		text(0,98.+float(i)*31.,m,16,UI.PAPER,370)

# Only visible pocket items catch the light. A narrow, staggered pulse
# prevents a row of pickups turning into a field of permanent markers.
func _draw_glints(cam,vp_size,scale_factor):
	for l in run.loot.values():
		if l.state!="world" or l.size!="small":continue
		var phase=fposmod(run.phase_age+l.id*1.737,3.9+float(l.id%7)*.37)
		if phase>.39:continue
		var pt=l.pos+Vector3(.042,.19,.018)
		var dist=cam.global_position.distance_to(pt)
		if dist>16. or cam.is_position_behind(pt):continue
		var screen=cam.unproject_position(pt)
		if !Rect2(Vector2.ZERO,vp_size).has_point(screen):continue
		var test=PhysicsRayQueryParameters3D.create(cam.global_position,pt,1|2|4|32|64|128)
		if !cam.get_world_3d().direct_space_state.intersect_ray(test).is_empty():continue
		var u=phase/.39
		var energy=sin(PI*u)*sin(PI*u)*(1.-smoothstep(10.,16.,dist))
		if energy<.08:continue
		var center=(screen-vp_size*.5)/scale_factor
		draw_circle(center,4.3*energy,Color(1.,.84,.52,energy*.17))
		for j in 4:
			var axis=Vector2.from_angle(PI*.5*j+.19*u)
			var side=axis.orthogonal()*.86*energy
			draw_colored_polygon(PackedVector2Array([center+side,center+axis*(7. if j%2 else 5.)*energy,center-side]),Color(1.,.94,.77,.87*energy))
		draw_circle(center,1.4*energy,Color(1.,1.,.95,energy))

func _draw_scan_markers(local_peer:int,scale_factor:float):
	if run==null or run.w==null or run.w.camera==null:return
	if run.phase!=run.COMBAT:return
	var cam=run.w.camera
	var vp=run.w.get_viewport()
	if vp==null:return
	var vp_size=vp.get_visible_rect().size
	_reset_xf(scale_factor)
	_draw_glints(cam,vp_size,scale_factor)
	var left=run.echo_until-run.phase_age
	if left>0. and run.echo_dir!=Vector2.ZERO:
		var right=cam.global_basis.x
		var east=Vector2(right.x,right.z).normalized()
		var theta=run.echo_dir.angle()-east.angle()
		var col=Color("7ee6c9")
		col.a=smoothstep(0.,.56,left)*(1.-smoothstep(2.43,2.6,left))
		for i in 2:
			draw_arc(Vector2.ZERO,53.+i*6.+sin(left*6.)*2.,theta-.24+i*.08,theta+.24-i*.08,18,col,2.5,true)
	for id in run.scan_marks.keys():
		var t=float(run.scan_marks[id])
		if t<=0.0:continue
		var l=run.loot.get(id)
		if l==null:continue
		var st=String(l.state)
		if st=="carried":continue
		var wp:Vector3=l.pos
		if st=="cargo":wp=run.w.car.to_global(l.local)
		var target=wp+Vector3.UP*.5
		if cam.is_position_behind(target):continue
		var sp=cam.unproject_position(target)
		var op=Vector2((sp.x-vp_size.x*.5)/scale_factor,(sp.y-vp_size.y*.5)/scale_factor)
		if op.x<-540 or op.x>540 or op.y<-300 or op.y>300:continue
		var def:Dictionary=run.LOOT_DEFS.get(l.kind,{})
		var col=Color(String(def.get("color","7ee6c9")))
		var al=clampf(t/1.1,0.0,1.0)
		var rr=7.0+sin(run.phase_age*4.0+float(id))*1.2
		var pts=PackedVector2Array([op+Vector2(0,-rr),op+Vector2(rr,0),op+Vector2(0,rr),op+Vector2(-rr,0),op+Vector2(0,-rr)])
		draw_colored_polygon(PackedVector2Array([pts[0],pts[1],pts[2],pts[3]]),Color(UI.INK,.72*al))
		draw_polyline(pts,Color(col,al),2.0,true)
		var dist=wp.distance_to(cam.global_position)
		var label="%s  $%d  %dm"%[String(def.get("name","")),int(l.value),int(round(dist))]
		draw_string(UI.TYPE,op+Vector2(13,-4),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(UI.PAPER,al))
		draw_string(UI.TYPE,op+Vector2(14,-3),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(UI.INK,al*.55))

# ---------------------------------------------------------------------------
# Briefing
# ---------------------------------------------------------------------------
func _mouse():
	return (get_local_mouse_position()-size*.5)/minf(size.x/1130.,size.y/650.)

func _route_card(i):
	return Rect2(-462+i*318,-149,288,302)

func _service_button(i):
	if i==0:return Rect2(-443,172,268,45)
	if i==23:return Rect2(-159,172,319,45)
	if i==30:return Rect2(176,172,267,45)
	if i>=20:return Rect2(173,-95+(i-20)*66,270,54)
	return Rect2(-444+((i-1)%2)*270,-106+int((i-1)/2)*40,258,35)

func _options():
	var opts=range(1,run.LOOT_DEFS.size()+1)
	opts.append_array([0,20,21,22,23,30])
	return opts

func _hot(pt):
	if run.phase==run.ROUTE:
		for i in 3:
			if _route_card(i).has_point(pt):return i
	elif run.phase==run.DOCK and run.is_server():
		for i in _options():
			if _service_button(i).has_point(pt):return i
	return -1

func _header(age,scale_factor,title,tag):
	var a=smoothstep(0.,.21,age) if UI.motion else 1.
	draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.012,.046,.062,.96*a))
	text(0,-266,"夜 潮    /    %02d     •     %d  /  3"%[run.cycle,run.trip],15,UI.MINT)
	text(0,-209+9*(1.-a),title,36,UI.PAPER)
	text(0,-173,tag,17,UI.GOLD)

func _draw_briefing(age:float,scale_factor:float):
	_header(age,scale_factor,"选择目的地","周期配额   $%d / %d      ·      30 分钟"%[run.sales,run.quota])
	var local_id=run.w.multiplayer.get_unique_id()
	var hot=_hot(_mouse())
	for i in 3:
		var rect=_route_card(i)
		var picked=run.votes.get(local_id,-1)==i
		var hue=[UI.MINT,UI.GOLD,Color("ff876c")][run.risk(i)]
		var x=rect.get_center().x
		var lift=12.*(1.-smoothstep(.055*i,.32+.055*i,age)) if UI.motion else 0.
		if UI.motion and (hot==i or picked):lift-=5.
		rect.position.y+=lift
		draw_style_box(UI.style(UI.TILE if hot==i else UI.INK,18,Color(hue,1. if picked or hot==i else .42),3 if picked else 2),rect)
		text(x,-114+lift,"%02d    /    %s"%[i+1,run.profile(i).name],16,hue,260)
		# Lake beacon, grain silos and a windmill.
		var o=Vector2(x,-60+lift)
		draw_circle(o,36,Color(hue,.095))
		if i==0:
			draw_polyline(PackedVector2Array([o+Vector2(-11,19),o+Vector2(-5,-9),o+Vector2(5,-9),o+Vector2(11,19)]),hue,3.,true)
			draw_circle(o+Vector2(0,-15),5,hue)
			for side in [-1,1]:draw_line(o+Vector2(10*side,-15),o+Vector2(29*side,-19),hue,2.,true)
			draw_line(o+Vector2(-20,20),o+Vector2(20,20),hue,2.)
		elif i==1:
			for j in 3:
				var v=o+Vector2((j-1)*16.,-8 if j!=1 else -17)
				draw_rect(Rect2(v-Vector2(6,0),Vector2(12,20-(v.y-o.y))),hue,false,2.)
				draw_polyline(PackedVector2Array([v-Vector2(6,0),v-Vector2(0,6),v+Vector2(6,0)]),hue,2.,true)
		else:
			draw_line(o,o+Vector2(0,26),hue,3.)
			for k in 5:
				var u=Vector2.UP.rotated(k*TAU/5.+.3)
				draw_line(o,o+u*26.,hue,2.,true)
				draw_line(o+u*13.,o+u*26.,hue,5.,true)
		text(x,9+lift,run.CHAPTERS[i],28,UI.PAPER,264)
		text(x,45+lift,"大件 ×%.2f   ·   巡逻 %d 队"%[run.profile(i).yield_pct/100.,run.patrol_count(i)],16,hue,268)
		text(x,76+lift,"暴君苏醒于剩余 %s"%_fmt_time(run.profile(i).wake),14,UI.SUB,260)
		draw_line(Vector2(x-110,94+lift),Vector2(x+110,94+lift),Color(hue,.3))
		text(x,128+lift,("已选   " if picked else "")+"%d 票"%run.votes.values().count(i),18,hue,240)
	var hint="点击地图或按 1 / 2 / 3"
	if run.vote_time>0.:hint="%d / %d 已投票    ·    %d s"%[run.votes.size(),run.w.players.size(),ceili(run.vote_time)]
	text(0,212,hint,18,UI.PAPER)

func _draw_dock(age,scale_factor):
	_header(age,scale_factor,"沿途服务站","周期配额   $%d / %d       余额   $%d"%[run.sales,run.quota,run.coins])
	var hot=_hot(_mouse())
	var stock={}
	for id in run._cargo_ids():
		var l=run.loot[id]
		var row=stock.get(l.kind,Vector2i.ZERO)
		stock[l.kind]=row+Vector2i(1,run.quote(l))
	text_left(-440,-129,"车厢    /    %d 件"%run._cargo_count(),17,UI.PAPER)
	text_right(79,-129,run.LOOT_DEFS.get(run.demand,{}).get("name","")+"   +35%",16,UI.GOLD)
	text_left(176,-129,"补给",17,UI.PAPER)
	var bundle=run.bundle_quote()
	var shortfall=run.quota-run.sales
	var final_trip=run.trip==run.TRIPS
	var blocked=final_trip and shortfall>0
	for i in _options():
		var rect=_service_button(i)
		var title=""
		var price=""
		var enabled=true
		var col=UI.PAPER
		if i==0:
			title="A   全部出售"
			price="+$%d"%run.stock_value()
			enabled=!stock.is_empty()
			col=UI.GOLD
		elif i==23:
			enabled=bundle.bonus>0
			title="仅售套组" if enabled else "暂无可配套物资"
			if enabled:price="$%d  含加价 $%d"%[bundle.subtotal+bundle.bonus,bundle.bonus]
			col=UI.MINT
		elif i==30:
			title="结束远征" if blocked and shortfall>run.stock_value() else ("先补足配额" if blocked else "领取奖励    →")
			col=UI.ALERT if blocked else UI.MINT
			enabled=!blocked or shortfall>run.stock_value()
		elif i>=20:
			var cost=[60,40,90][i-20]
			title=["修复轮胎","加满燃油","余命 +1"][i-20]
			var needed=[run.tires_due,GameState.fuel<59.95,run.lives<run.LIVES_START+2][i-20]
			enabled=needed and run.coins>=cost
			price="−$%d"%cost if needed else "已满"
		else:
			var key=run.LOOT_DEFS.keys()[i-1]
			var count=stock.get(key,Vector2i.ZERO)
			title=run.LOOT_DEFS[key].name
			if key==run.demand:col=UI.GOLD
			if count.x>0:
				title+=" ×%d"%count.x
				price="$%d"%count.y
			else:enabled=false
		var over=hot==i and enabled
		var tone=col if enabled else Color(UI.SUB,.45)
		draw_style_box(UI.style(UI.TILE if over else UI.INK,9,Color(tone,.95 if over else .27),2 if over else 1),rect)
		text_left(rect.position.x+13,rect.get_center().y+6,title,15,tone)
		text_right(rect.end.x-12,rect.get_center().y+6,price,15,tone)
	var hint="先缴配额，超额归队伍 · 未售随车保留" if run.is_server() else "等待房主结算"
	if bundle.bonus>0:hint="全部出售含套组加价  +$%d    "%bundle.bonus+"    ".join(bundle.names)
	if hot>0 and hot<=run.LOOT_DEFS.size():
		var key=run.LOOT_DEFS.keys()[hot-1]
		for pair in run.SETS:
			if key in pair.slice(0,2):
				hint="%s + %s   /   %s  +%d%%"%[run.LOOT_DEFS[pair[0]].name,run.LOOT_DEFS[pair[1]].name,pair[2],roundi(pair[3]*100)]
	if blocked and hot<0:hint="最后一站    ·    尚差 $%d"%shortfall
	text(0,264,hint,16,UI.ALERT if blocked else UI.SUB)

func _card_w()->float:return 214.0
func _card_h()->float:return 292.0
func _card_rect(i:int)->Rect2:
	var w=_card_w()
	var gap=26.0
	var total=3.0*w+2.0*gap
	var x=-total*.5+float(i)*(w+gap)
	return Rect2(x,-168.0,w,_card_h())

func _card_at(p:Vector2)->int:
	if run==null:return -1
	for i in mini(3,run.offer.size()):
		if _card_rect(i).grow(6.0).has_point(p):return i
	return -1

func _wrap(s:String,width:float,pt:int)->Array:
	var out=[]
	for para in s.split("\n"):
		var line=""
		for ch in para:
			if line!="" and UI.TYPE.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>width:
				out.append(line)
				line=ch
			else:
				line+=ch
		out.append(line)
	return out

func _reroll_rect()->Rect2:return Rect2(-236,148,222,42)
func _continue_rect()->Rect2:return Rect2(14,148,222,42)

func _draw_reward(age:float,scale_factor:float):
	var veil=smoothstep(0.,.34,age) if UI.motion else 1.0
	draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.012,.046,.062,.84*veil))
	# subtle radial rays behind cards
	if UI.motion:
		var pulse=.5+.5*sin(age*1.5)
		for i in 12:
			var a=TAU*float(i)/12.0+age*.12
			var c1=Vector2(cos(a),sin(a))*.0
			draw_line(Vector2(0,-30)+Vector2(cos(a),sin(a))*110.0,Vector2(0,-30)+Vector2(cos(a),sin(a))*(250.0+25.0*pulse),Color(UI.MINT,.035+.02*pulse),1.4,true)
	text(0,-242,"余晖补给",34,UI.PAPER)
	text(0,-201,"已售  $%d      余额  $%d"%[run.last_banked,run.coins],17,UI.GOLD)
	var n=mini(3,run.offer.size())
	for i in n:
		_draw_card(i,run.offer[i],age,scale_factor)
	_reset_xf(scale_factor)
	# buttons
	var picked=run.reward_picked>=0
	var rrect=_reroll_rect()
	var can_reroll=!picked and run.coins>=run.REROLL_COST
	var rcol=(UI.GOLD if can_reroll else UI.SUB)
	if hover_btn=="reroll" and can_reroll:draw_style_box(UI.style(Color("2b4b54"),12,UI.GOLD,3),rrect)
	else:draw_style_box(UI.style(UI.INK,12,Color(rcol,.45),3),rrect)
	text(rrect.position.x+rrect.size.x*.5,rrect.position.y+27,"刷新卡池  -$%d"%run.REROLL_COST if can_reroll else ("刷新卡池  -$%d"%run.REROLL_COST if picked else "刷新  $%d"%run.REROLL_COST),16,rcol if can_reroll else Color(rcol,.5),200)
	var crect=_continue_rect()
	if picked:
		var hov=hover_btn=="continue"
		draw_style_box(UI.style(Color("2b4f48") if hov else UI.INK,12,UI.MINT,3),crect)
		text(crect.position.x+crect.size.x*.5,crect.position.y+27,"下一周期  →" if run.trip==run.TRIPS else "选择地图  →",17,UI.MINT,200)
	else:
		draw_style_box(UI.style(UI.INK,12,Color(UI.SUB,.35),3),crect)
		text(crect.position.x+crect.size.x*.5,crect.position.y+27,"先选择一张卡牌",16,Color(UI.SUB,.7),200)

func _draw_card(i:int,card:Dictionary,age:float,scale_factor:float):
	var rect=_card_rect(i)
	var w=rect.size.x
	var h=rect.size.y
	var reveal=clampf((age-0.08-float(i)*0.11)/0.40,0.0,1.0) if UI.motion else 1.0
	var ev=smoothstep(0.0,1.0,reveal)
	var selected=run.reward_picked==i
	var hovered=(hover_card==i and run.reward_picked<0)
	var lift=0.0
	if UI.motion:
		lift=-20.0*(1.0-ev)
		if hovered:lift-=10.0
		if selected:lift-=12.0
	var sx=lerp(.08,1.0,ev) if UI.motion else 1.0
	var pop=1.0+(.035 if hovered else 0.0)+(.04 if selected else 0.0)
	var center=rect.get_center()+Vector2(0,lift)
	draw_set_transform(size*.5+center*scale_factor,0.0,Vector2(scale_factor*sx*pop,scale_factor*pop))
	var bg=StyleBoxFlat.new()
	var col=Color(String(card.get("color","7ee6c9")))
	var gold=bool(card.get("rare",false))
	if reveal<0.5 and UI.motion:
		# card back
		bg.bg_color=Color("122a33")
		bg.set_corner_radius_all(14)
		bg.set_border_width_all(2)
		bg.border_color=Color(UI.GOLD,.55)
		draw_style_box(bg,Rect2(-w*.5,-h*.5,w,h))
		for k in 4:
			draw_rect(Rect2(-w*.5+18+k*3,-h*.5+18,w-36-6*k,h-36),Color(UI.GOLD,.10),false,1.0)
		draw_circle(Vector2(0,-32),34,Color(UI.INK,.9))
		draw_arc(Vector2(0,-32),34,0,TAU,40,Color(UI.GOLD,.8),2.0,true)
		text(0,34,"R O A D L I G H T",13,UI.GOLD,200)
		text(0,56,"NIGHT TIDE",11,UI.MINT,200)
		draw_set_transform(size*.5,0.,Vector2.ONE*scale_factor)
		return
	# glow behind hovered / selected / rare card
	if hovered or selected or gold:
		var glow_a=.20 if gold else .10
		if hovered:glow_a+=.12
		if selected:glow_a+=.16
		for g in 3:
			var gr=Rect2(-w*.5-4-float(g)*4,-h*.5-4-float(g)*4,w+8+float(g)*8,h+8+float(g)*8)
			draw_style_box(UI.style(Color(col,glow_a/(1.0+float(g)*.8)),18,Color(col,0),0),gr)
	bg.bg_color=Color("102630") if not selected else Color("173b3e")
	bg.set_corner_radius_all(14)
	bg.set_border_width_all(3 if (hovered or selected) else 2)
	bg.border_color=UI.GOLD if (selected or gold) else col
	draw_style_box(bg,Rect2(-w*.5,-h*.5,w,h))
	draw_style_box(UI.style(col,14,col,0),Rect2(-w*.5+12,-h*.5+12,w-24,5))
	# category chip
	var cat_label=String(card.get("cat_label","道具"))
	var chip_w=82.0 if cat_label.length()<=2 else 104.0
	draw_style_box(UI.style(Color(col,.16),8,col,.5),Rect2(-w*.5+14,-h*.5+26,chip_w,24))
	text_left(-w*.5+24,-h*.5+43,cat_label,12,col)
	var rare_txt="稀有" if gold else "普通"
	text_right(w*.5-16,-h*.5+43,rare_txt,12,UI.GOLD if gold else UI.SUB)
	# icon medallion
	var ic=Vector2(0,-62)
	draw_circle(ic,38,Color("0b1c24"))
	draw_arc(ic,38,0,TAU,44,Color(col,.75),2.0,true)
	draw_arc(ic,44,0,TAU,44,Color(col,.18),1.2,true)
	_draw_card_icon(ic,card,col)
	# name & description
	var nm=String(card.get("name",""))
	text(0,-8,nm,20,UI.PAPER,w-28)
	var desc_lines=_wrap(String(card.get("desc","")),w-30,12)
	for li in mini(desc_lines.size(),5):
		text(0,18+li*17,desc_lines[li],12,Color(col,.92) if li==0 else UI.SUB,w-26)
	# footer / state
	if selected:
		draw_style_box(UI.style(Color(UI.MINT,.16),8,UI.MINT,.6),Rect2(-w*.5+18,h*.5-46,w-36,28))
		text(0,h*.5-26,"已选取 · 已生效",14,UI.MINT,w-36)
	elif hovered:
		draw_style_box(UI.style(Color(UI.GOLD,.16),8,UI.GOLD,.5),Rect2(-w*.5+18,h*.5-46,w-36,28))
		text(0,h*.5-26,"点击选取",14,UI.GOLD,w-36)
	else:
		text(0,h*.5-26,"点击选取",13,Color(UI.SUB,.85),w-36)
	draw_set_transform(size*.5,0.,Vector2.ONE*scale_factor)

func _draw_card_icon(c:Vector2,card:Dictionary,col:Color):
	var cat=String(card.get("cat","item"))
	var id=String(card.get("id",""))
	match cat:
		"item":
			draw_circle(c+Vector2(0,2),14,Color(col,.18))
			if id=="item_spray":
				draw_rect(Rect2(c-Vector2(7,12),Vector2(14,24)),col)
				draw_rect(Rect2(c-Vector2(5,-16),Vector2(10,6)),UI.PAPER)
				draw_rect(Rect2(c-Vector2(3,-20),Vector2(6,4)),Color("d9483e"))
			elif id=="item_flare":
				draw_line(c+Vector2(-6,13),c+Vector2(6,-15),col,7)
				draw_circle(c+Vector2(7,-17),4,UI.PAPER)
			elif id=="item_chip":
				draw_rect(Rect2(c-Vector2(12,12),Vector2(24,24)),Color("1d4d4a"))
				draw_rect(Rect2(c-Vector2(6,6),Vector2(12,12)),col)
				for k in 3:draw_circle(c+Vector2(-10+k*10,14),2,UI.PAPER)
			elif id=="item_lens":
				draw_circle(c,12,col)
				draw_arc(c,15,0,TAU,26,UI.GOLD,2.0,true)
				draw_circle(c+Vector2(-4,-4),3.5,UI.PAPER)
			elif id=="item_coil":
				for k in 3:draw_arc(c,13-k*3,0,TAU,28,col,3.0,true)
			else:
				draw_circle(c+Vector2(-5,2),10,col)
				draw_circle(c+Vector2(6,-4),6,UI.PAPER)
		"weapon":
			draw_line(c+Vector2(-17,6),c+Vector2(14,6),UI.PAPER,7)
			draw_rect(Rect2(c+Vector2(4,-2),Vector2(12,8)),col)
			draw_rect(Rect2(c+Vector2(-6,6),Vector2(7,10)),UI.GOLD)
			draw_arc(c+Vector2(4,-9),6,0,TAU,20,col,2.4,true)
		"vehicle":
			draw_rect(Rect2(c-Vector2(16,4),Vector2(32,12)),UI.PAPER)
			draw_rect(Rect2(c-Vector2(10,12),Vector2(16,9)),col)
			draw_circle(c+Vector2(-9,10),5,UI.INK)
			draw_circle(c+Vector2(9,10),5,UI.INK)
			draw_circle(c+Vector2(-9,10),2,UI.GOLD)
			draw_circle(c+Vector2(9,10),2,UI.GOLD)
			if id=="veh_scanner":
				draw_arc(c+Vector2(0,-12),8,PI*1.05,PI*1.95,16,col,2.4,true)
				draw_circle(c+Vector2(0,-12),3,UI.GOLD)
		"furniture":
			if id=="fur_cot":
				draw_rect(Rect2(c-Vector2(16,3),Vector2(32,9)),col)
				draw_rect(Rect2(c-Vector2(16,7),Vector2(9,11)),UI.PAPER)
			elif id=="fur_cook" or id=="fur_stove":
				draw_rect(Rect2(c-Vector2(15,2),Vector2(30,13)),col)
				draw_arc(c+Vector2(-7,-4),4,0,TAU,14,UI.GOLD,2.2,true)
				draw_arc(c+Vector2(7,-4),4,0,TAU,14,UI.GOLD,2.2,true)
			elif id=="fur_radio":
				draw_rect(Rect2(c-Vector2(14,-2),Vector2(28,12)),col)
				draw_line(c+Vector2(9,-2),c+Vector2(15,-17),UI.PAPER,2)
				draw_circle(c+Vector2(-5,4),3,UI.GOLD)
			elif id=="fur_cooler":
				draw_rect(Rect2(c-Vector2(15,2),Vector2(30,17)),col)
				draw_rect(Rect2(c-Vector2(16,-4),Vector2(32,5)),UI.PAPER)
			else:
				draw_rect(Rect2(c-Vector2(13,12),Vector2(26,24)),UI.PAPER)
				draw_rect(Rect2(c-Vector2(9,5),Vector2(18,5)),col)
				draw_rect(Rect2(c-Vector2(2,-4),Vector2(4,18)),col)
		_:
			draw_circle(c,12,col)

# ---------------------------------------------------------------------------
# Victory / Defeat
# ---------------------------------------------------------------------------
func _draw_result(age:float,scale_factor:float):
	var win=run.phase==run.VICTORY
	var veil=smoothstep(0.,.45,age) if UI.motion else 1.
	draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.012,.046,.062,.82*veil))
	var rv=smoothstep(.10,.68,age) if UI.motion else 1.0
	var rise=10.0*(1.0-rv) if UI.motion else 0.0
	text(0,-220,"R O A D L I G H T     /     N I G H T   T I D E   S A L V A G E",15,Color(UI.MINT,rv),920)
	text(0,-168+rise,"黎 明 返 航" if win else "远 征 失 败",44,Color(UI.PAPER if win else UI.ALERT,rv))
	text(0,-122+rise,("配额达成" if win else run.defeat_reason),19,Color(UI.GOLD if win else UI.ALERT,rv),820)
	text(0,-58+rise,"累计结算  $%d      /      击毁  %d 台"%[run.total_banked,run.kills],26,Color(UI.GOLD,rv),780)
	text(0,-14+rise,"第 %d 周期    ·    %s"%[run.cycle,_fmt_time(run.elapsed_total)],20,Color(UI.PAPER,rv),820)
	var owned=[]
	for id in run.vehicles:owned.append(String(id))
	for id in run.furniture:owned.append(String(id))
	if !owned.is_empty():
		text(0,38+rise,"本轮获得改装与家具：%d 件"%owned.size(),18,Color(UI.MINT,rv),800)
	text(0,80+rise,"周期配额  $%d / %d"%[run.sales,run.quota],16,Color(UI.GOLD,rv),700)
	text(0,142+rise,"Enter / R   再来一局（新种子）       /       P   返回公路",21,Color(UI.PAPER,rv),900)
	if !run.is_server():
		text(0,178+rise,"等待房主重新开始车队远征",15,Color(UI.SUB,rv))

# ---------------------------------------------------------------------------
# Event feed
# ---------------------------------------------------------------------------
func _draw_feed():
	if feed.is_empty():return
	var base_y:=-252.0
	for i in feed.size():
		var ent=feed[i]
		var age=float(ent.life)-float(ent.t)
		var a_in=smoothstep(0.0,.16,age) if UI.motion else 1.0
		var a_out=1.0 if !UI.motion else smoothstep(0.0,.45,float(ent.t))
		var al=clampf(a_in*a_out,0.0,1.0)
		if al<=0.004:continue
		var slide=(-10.0*(1.0-a_in)) if UI.motion else 0.0
		var x=-520.0+slide
		var y=base_y+float(i)*33.0
		var accent=UI.GOLD
		match String(ent.kind):
			"mint":accent=UI.MINT
			"alert":accent=UI.ALERT
			"gold":accent=UI.GOLD
			_:accent=UI.SUB
		draw_style_box(UI.style(Color(UI.INK,.86*al),9,Color(accent,.45*al)),Rect2(x,y,268,28))
		draw_rect(Rect2(x+6,y+6,3,16),Color(accent,al))
		draw_string(UI.TYPE,Vector2(x+15,y+19),String(ent.text),HORIZONTAL_ALIGNMENT_LEFT,244,13,Color(UI.PAPER,al))

# North is -Z. Cache terrain only, never enemy positions or unscanned loot.
var charts={}
func _chart():
	var stage=run.stage
	if charts.has(stage):return charts[stage]
	var terrain=run.w.desert
	var half=run.HALF[stage]
	var origin=run.CENTERS[stage]-half
	var dims=Vector2i((half*.32).round())
	var step=half*2./Vector2(dims)
	var img=Image.create(dims.x,dims.y,false,Image.FORMAT_RGB8)
	var land=Color("203f40")
	var water=Color("0a283f")
	var blocks=Color("48605b")
	for y in dims.y:
		for x in dims.x:
			var pt=origin+(Vector2(x,y)+Vector2(.5,.5))*step
			var tone=water if terrain.is_water_any(pt.x,pt.y) else land
			if stage==0 and terrain.is_paved_ground(pt.x,pt.y):tone=blocks
			img.set_pixel(x,y,tone)
	var road=Color("87968a")
	for rec in terrain.road_points:
		var cell=Vector2i(((Vector2(rec[0].x,rec[0].z)-origin)/step).floor())
		if Rect2i(Vector2i.ZERO,dims).has_point(cell):img.set_pixelv(cell,road)
	charts[stage]=ImageTexture.create_from_image(img)
	return charts[stage]

func _draw_chart(p):
	var mid=run.CENTERS[run.stage]
	var half=run.HALF[run.stage]
	var zoom=minf(324./half.x,208./half.y)
	var rect=Rect2(-half*zoom,half*2.*zoom)
	var place=func(v):return (Vector2(v.x,v.z)-mid)*zoom
	draw_style_box(UI.style(Color(UI.INK,.97),15,Color(UI.MINT,.5)),rect.grow_individual(18,46,18,42))
	draw_texture_rect(_chart(),rect,false)
	for i in range(1,8):
		var t=i/8.
		draw_line(rect.position+Vector2(rect.size.x*t,0),rect.end-Vector2(rect.size.x*(1.-t),0),Color(UI.PAPER,.09))
		draw_line(rect.position+Vector2(0,rect.size.y*t),rect.end-Vector2(0,rect.size.y*(1.-t)),Color(UI.PAPER,.09))
	draw_rect(rect,Color(UI.GOLD,.85),false,2.)
	text_left(rect.position.x,rect.position.y-16,run.CHAPTERS[run.stage],19,UI.PAPER)
	text_right(rect.end.x,rect.position.y-16,"↑ 北",15,UI.SUB)
	var gate=place.call(run._exit_pos())
	draw_arc(gate,10.,0.,TAU,32,UI.MINT,3.,true)
	text(gate.x,gate.y-16,"撤离",14,UI.MINT,64)
	for row in run.district.packets:
		var dot=place.call(row[1])
		var col=UI.MINT if row[0] in [2,3] else UI.GOLD
		draw_arc(dot,7.,0.,TAU,16,col,2.,true)
		text(dot.x,dot.y+19,run.district.TITLES[row[0]],12,col,100)
	var rv=place.call(run.w.car.global_position)
	draw_rect(Rect2(rv-Vector2(9,9),Vector2(18,18)),UI.GOLD,false,3.)
	for other in run.w.players.values():
		if other==p or !is_instance_valid(other):continue
		draw_circle(place.call(other.global_position),4.,UI.ALERT if other.downed else Color("78c9ff"))
	var here=place.call(p.global_position)
	var dir=Vector2.UP.rotated(-run.w.camera.global_rotation.y)
	draw_colored_polygon(PackedVector2Array([here+dir*10.,here-dir*6.+dir.orthogonal()*6.,here-dir*6.-dir.orthogonal()*6.]),UI.PAPER)
	text_left(rect.position.x,rect.end.y+28,"□ 房车",15,UI.GOLD)
	text(0,rect.end.y+28,"● 队友",15,Color("78c9ff"),110)
	text_right(rect.end.x,rect.end.y+28,"▲ 自己",15,UI.PAPER)
