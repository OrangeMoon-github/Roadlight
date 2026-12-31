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
	if run.phase==run.REWARD:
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
	if run.phase==run.REWARD and not run.w.paused:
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
	feed.append({"text":message,"kind":kind,"t":3.2,"life":3.2})
	while feed.size()>4:feed.pop_front()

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
		run.COMBAT:_draw_scavenge(local_p,local_peer,age,intro,scale_factor)
		run.REWARD:_draw_reward(age,scale_factor)
		run.VICTORY,run.DEFEAT:_draw_result(age,scale_factor)
	_reset_xf(scale_factor)
	_draw_scan_markers(local_peer,scale_factor)
	_draw_feed()

# ---------------------------------------------------------------------------
# In-run minimal HUD
# ---------------------------------------------------------------------------
func _draw_scavenge(local_p,local_peer:int,age:float,intro:float,scale_factor:float):
	draw_set_transform(size*.5-Vector2(0,14.*(1.-intro)*scale_factor),0.,Vector2.ONE*scale_factor)
	if UI.motion and age<.58:
		var fade=1.0-smoothstep(0.,.58,age)
		draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.012,.046,.062,.94*fade))
	var urgent=run.time_left<=30.0 and run.time_left>0.0
	var panel_border=Color(UI.ALERT,.75) if life_flash>0.0 and UI.motion else Color(UI.MINT,.30)
	draw_style_box(UI.style(UI.INK,16,panel_border),Rect2(-236,-314,472,110))
	var chapter=run.CHAPTERS[clampi(run.stage,0,run.CHAPTERS.size()-1)]
	text(0,-291,"%s   ·   余命 %s"%[chapter,_pips(run.lives)],14,UI.GOLD,440)
	var tcol=UI.ALERT if urgent else UI.PAPER
	draw_string(UI.TYPE,Vector2(-206,-261),_fmt_time(run.time_left),HORIZONTAL_ALIGNMENT_LEFT,-1,28,tcol)
	draw_string(UI.TYPE,Vector2(206-230,-261),"配额  $%d"%run.quota,HORIZONTAL_ALIGNMENT_RIGHT,230,21,UI.GOLD)
	var ep=run._exit_pos()
	var ed=Vector2(run.w.car.global_position.x-ep.x,run.w.car.global_position.z-ep.z).length()
	text(0,-234,"车内货物 %d 件  ·  撤离点 %d m  ·  撤离时统一结算"%[run._cargo_count(),int(round(ed))],13,UI.SUB,440)
	draw_rect(Rect2(-204,-224,408,5),Color("263b45"))
	var tr=clampf(float(run.time_left)/maxf(float(run.time_limit),.01),0.0,1.0)
	if tr>0.0:draw_rect(Rect2(-204,-224,408*tr,5),UI.ALERT if urgent else (UI.MINT if tr>.35 else UI.GOLD))
	var hspawn=run.hunter_spawn_time()
	if run.hunter_active:
		if UI.motion:
			var hpulse=.055+.03*(0.5+0.5*sin(age*3.2))
			draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.72,.06,.03,hpulse))
		var hblink=.62+.38*sin(age*5.2) if UI.motion else 1.0
		draw_style_box(UI.style(Color(UI.INK,.88),9,Color(UI.ALERT,hblink)),Rect2(-210,-196,420,27))
		text(0,-177,"暴君追猎者追猎中   ·   无敌   ·   持续追踪",15,Color(UI.ALERT,hblink),404)
		var br=run.tyrant_break_info()
		if float(br.get("down",0.0))>0.0:
			draw_style_box(UI.style(Color(UI.INK,.92),9,Color(UI.GOLD,.88)),Rect2(-174,-164,348,26))
			text(0,-146,"暴君失衡倒地  ·  %.1fs"%float(br.down),14,UI.GOLD,330)
		elif float(br.get("ratio",0.0))>0.002:
			var sr=clampf(float(br.ratio),0.0,1.0)
			draw_rect(Rect2(-160,-166,320,5),Color("24343b"))
			draw_rect(Rect2(-160,-166,320*sr,5),UI.GOLD)
			text(0,-143,"失衡积累 %d%%  ·  集中命中可击倒暴君"%int(round(sr*100.0)),12,UI.SUB,370)
	elif run.time_left<=hspawn+run.HUNTER_WARN_LEAD and run.time_left>0.0:
		var rem=maxi(0,int(ceil(run.time_left-hspawn)))
		var wpulse=.6+.4*(0.5+0.5*sin(age*6.0)) if UI.motion else 1.0
		var wtxt=("警告 · %s将在 %d 秒后苏醒"%[run.HUNTER_NAME,rem]) if rem>0 else ("警告 · %s正在苏醒！"%run.HUNTER_NAME)
		draw_style_box(UI.style(Color(UI.INK,.86),9,Color(UI.ALERT,wpulse*.9)),Rect2(-200,-196,400,27))
		text(0,-177,wtxt,15,Color(UI.ALERT,wpulse),386)
	elif run.extract_t>0.0:
		var pct=clampf(run.extract_t/run.EXTRACT_TIME,0.0,1.0)
		draw_style_box(UI.style(Color(UI.INK,.88),9,UI.MINT),Rect2(-186,-196,372,27))
		text(0,-177,"撤离中… %d%% · 保持在撤离区内"%int(round(pct*100.)),15,UI.MINT,360)
	elif life_flash>0.0 and UI.motion:
		text(0,-176,"余命 -1",17,Color(UI.ALERT,clampf(life_flash,0.,1.)),300)
	# ---- tyrant awakening alert banner ----
	if hunter_alert>0.0 and UI.motion:
		var elapsed=5.4-hunter_alert
		var ba=smoothstep(0.0,.22,elapsed)*(1.0-smoothstep(4.4,5.4,elapsed))
		if ba>0.003:
			var hb=.72+.28*sin(age*18.)
			draw_style_box(UI.style(Color(.10,.015,.01,.88*ba),14,Color(UI.ALERT,ba*.85)),Rect2(-258,-84,516,154))
			text(0,-48,"警        报",20,Color(UI.ALERT,ba*hb),470)
			text(0,-2,"暴 君 追 猎 者 已 苏 醒",40,Color(UI.PAPER,ba),490)
			text(0,36,"无敌 · 持续追踪 · 高伤害 · 集火打失衡可击倒",17,Color(UI.ALERT,ba),480)
			text(0,60,"不要恋战  ·  达成配额后把车开到撤离区",15,Color(UI.GOLD,ba),470)
	# ---- carried large item card ----
	var carry_id=run.carried_id(local_peer)
	if carry_id>=0 and run.loot.has(carry_id):
		var l=run.loot[carry_id]
		var def:Dictionary=run.LOOT_DEFS[l.kind]
		var col=Color(String(def.color))
		draw_style_box(UI.style(Color(UI.INK,.84),12,Color(col,.48)),Rect2(256,150,284,76))
		text_left(270,177,"携带中 · %s"%String(def.name),17,col)
		text_right(526,177,"$ %d"%int(l.value),19,UI.GOLD)
		text_left(270,202,String(def.desc),13,UI.SUB)
	# ---- weapon status (compact top-right pill) ----
	if local_p!=null and run.c!=null and run.c.cannon_active:
		var ws=run.c.hud_status()
		if ws!="":
			draw_style_box(UI.style(Color(UI.INK,.82),11,Color(UI.MINT,.22)),Rect2(298,-314,238,44))
			text(417,-289,ws,12,UI.PAPER,226)
	# ---- sticky debuff pill (above scan pill) ----
	if local_p!=null and float(local_p.get("stick_t"))>0.0:
		var st_txt="黏弹附着  ·  移动减速 %.1fs"%float(local_p.stick_t)
		draw_style_box(UI.style(Color(UI.INK,.88),10,Color(UI.GOLD,.55)),Rect2(-520,138,214,32))
		draw_string(UI.TYPE,Vector2(-506,160),st_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ffe08a"))
	# ---- scan cooldown pill bottom-left ----
	if run.phase==run.COMBAT:
		var sc_cd=float(run.scan_cds.get(local_peer,0.0)) if local_peer>0 else 0.0
		var radius=int(round(run.SCAN_RADIUS+(10.0 if "veh_scanner" in run.vehicles else 0.0)))
		var sc_txt="F  扫描 %dm  ·  就绪"%radius if sc_cd<=0.0 else "F  扫描  ·  冷却 %.1fs"%sc_cd
		var sc_on=sc_cd<=0.0
		draw_style_box(UI.style(Color(UI.INK,.82),10,Color(UI.MINT if sc_on else UI.SUB,.38)),Rect2(-520,176,214,32))
		draw_string(UI.TYPE,Vector2(-506,198),sc_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,14,UI.MINT if sc_on else UI.SUB)
	# ---- interaction / extraction prompt ----
	var prompt=""
	if local_p!=null and !local_p.downed:
		if carry_id>=0 and run.loot.has(carry_id):
			var l=run.loot[carry_id]
			if run._near_rv(local_p):
				prompt=("E   扔进车厢 · $%d"%int(l.value)) if local_p.inside else ("E   扔进房车 · $%d"%int(l.value))
			else:
				prompt="搬回房车扔进车厢   ·   Q   放下"
		else:
			var np=run.nearest_pickup(local_peer)
			if !np.is_empty():
				var l=run.loot.get(np.id)
				if l!=null:
					if String(l.size)=="small":
						prompt="E   装入背包 · %s   $%d"%[String(run.LOOT_DEFS[l.kind].name),int(l.value)]
					else:
						prompt="E   搬起 · %s   $%d"%[String(run.LOOT_DEFS[l.kind].name),int(l.value)]
			elif run.extract_t>0.0:
				prompt=""
			elif local_p.inside and Vector2(run.w.car.global_position.x-ep.x,run.w.car.global_position.z-ep.z).length()<=run.EXIT_RADIUS:
				prompt="等待全员进入撤离区"
	if prompt!="":
		var pw=clampf(160.+float(prompt.length())*12.0,270.,540.)
		draw_style_box(UI.style(Color(UI.INK,.86),10,Color(UI.MINT,.32)),Rect2(-pw*.5,182,pw,32))
		text(0,204,prompt,17,UI.PAPER,pw-12)
	# ---- early tip ----
	if age>=1.3 and age<6.5 and UI.motion and local_p!=null and !local_p.downed:
		text(0,-98,"小物件 E 装包（Tab 可丢出） · 大物件 E 搬起、靠车 E 扔进车厢 · F 扫描",14,UI.GOLD,820)
	# ---- opening banner ----
	if UI.motion and age<2.35:
		var ba=smoothstep(.04,.34,age)*(1.0-smoothstep(1.72,2.35,age))
		if ba>0.002:
			var slide=18.0*(1.0-smoothstep(0.0,.42,age))
			draw_style_box(UI.style(Color(UI.INK,.86*ba),14,Color(UI.MINT,.42*ba)),Rect2(-270,-80+slide,540,146))
			text(0,-38+slide,chapter,17,Color(UI.GOLD,ba),500)
			text(0,8+slide,"驾驶房车入场 · 搜刮物资",36,Color(UI.PAPER,ba),520)
			text(0,50+slide,"配额 $%d  ·  限时 %s  ·  倒计时结束前把车开到撤离点并结算"%[run.quota,_fmt_time(run.time_limit)],15,Color(UI.MINT,ba),520)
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

func _draw_scan_markers(local_peer:int,scale_factor:float):
	if run==null or run.w==null or run.w.camera==null:return
	if run.phase!=run.COMBAT:return
	var cam=run.w.camera
	var vp=run.w.get_viewport()
	if vp==null:return
	var vp_size=vp.get_visible_rect().size
	_reset_xf(scale_factor)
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
func _draw_briefing(age:float,scale_factor:float):
	var intro=smoothstep(0.,.4,age) if UI.motion else 1.
	draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.012,.046,.062,.80*intro))
	var rise=14.0*(1.0-intro) if UI.motion else 0.0
	text(0,-238,"R O A D L I G H T     /     N I G H T   T I D E   S A L V A G E",15,Color(UI.MINT,intro),920)
	text(0,-200,run.CHAPTERS[clampi(run.stage,0,run.CHAPTERS.size()-1)],20,Color(UI.GOLD,intro))
	text(0,-148+rise,"副 本 简 报",42,Color(UI.PAPER,intro))
	var quota=int(run.quota)
	var tlim=float(run.time_limit)
	var tiles=[
		["配额目标","$ %d"%quota,UI.GOLD],
		["限时","%s"%_fmt_time(tlim),UI.MINT],
		["全队余命","%d"%run.lives,Color("ff9b80")],
		["可回收物","%d 件"%int(run.CHAPTER_LOOT[clampi(run.stage,0,run.CHAPTER_LOOT.size()-1)]),Color("9fc4ff")]
	]
	for i in tiles.size():
		var x=(i-1.5)*206.
		var prog=smoothstep(.05*i,.30+.05*i,age) if UI.motion else 1.0
		draw_style_box(UI.style(UI.INK,13,tiles[i][2],3),Rect2(x-92,-100+18*(1.-prog),184,76))
		text(x,-74+18*(1.-prog),tiles[i][0],13,UI.SUB,170)
		text(x,-40+18*(1.-prog),tiles[i][1],25,tiles[i][2],170)
	var hs=int(round(run.hunter_spawn_time()))
	var lines=[
		"· 驾驶员从入口开车入场，队友坐在房车里；按 E 离座/上车，直接开进湖区搜刮。",
		"· E 拾取：小物件直接放入背包（背包内不计价，Tab 打开背包可丢出/使用）。",
		"· 大物件按 E 搬起（影响移速），靠近或进入房车按 E 扔进车厢；Q 放下。",
		"· 车厢货物在撤离时统一结算；颠簸碰撞会掉价，货舱已铺高摩擦地板。",
		"· 倒计时结束前，全员与房车进入绿色撤离区停留 1.5 秒完成撤离结算。",
		"· 撤离后鼠标三选一抽卡（可花 $50 刷新）：道具 / 武器配件 / 车辆配件 / 功能性家具。",
		"· 敌人有视听并会向邻近同伴报信：奔跑/枪声/引擎会引来搜寻扫描；物资没有高光，按 F 发射探测波。",
		"· 敌人近战会轻推、冲撞会把你撞倒（短暂失控后起身）；物资没有高光，按 F 发射探测波。",
		"· 最后 %d 秒暴君苏醒：利爪/冲撞/黏弹；无敌霸体但集火打满失衡会倒地数秒，可趁机撤离。"%hs
	]
	var fade=smoothstep(.16,.5,age) if UI.motion else 1.0
	for i in lines.size():
		var lc=UI.ALERT if i>=6 else UI.PAPER
		text(0,28+float(i)*20.5,lines[i],14,Color(lc,fade),900)
	var foot=smoothstep(.22,.55,age) if UI.motion else 1.0
	text(0,232,"按 1 / Enter 开始搜索     ·     P 结束远征",20,Color(UI.PAPER,foot),700)
	var extra=[]
	if run.coins>0:extra.append("余晖余额 $%d"%run.coins)
	if !run.vehicles.is_empty() or !run.furniture.is_empty():extra.append("已改装：%d 车配 / %d 家具"%[run.vehicles.size(),run.furniture.size()])
	extra.append("最后 %d 秒：暴君追猎者苏醒"%hs)
	text(0,262,"   ·   ".join(extra),15,Color(UI.GOLD,foot),800)

# ---------------------------------------------------------------------------
# Gacha draw: three cards, flip/slide animation, mouse hover & selection
# ---------------------------------------------------------------------------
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
	text(0,-296,"R O A D L I G H T     /     N I G H T   T I D E   S A L V A G E",14,UI.MINT,920)
	text(0,-264,run.CHAPTERS[clampi(run.stage,0,run.CHAPTERS.size()-1)]+"  ·  撤离结算",17,UI.GOLD)
	text(0,-222,"余 晖 抽 卡",38,UI.PAPER)
	text(0,-194,"本次结算 $%d / 配额 $%d   ·   超额 +$%d   ·   当前余额 $%d"%[run.last_settled,run.quota,run.last_bonus,run.coins],16,UI.GOLD,900)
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
	text(rrect.position.x+rrect.size.x*.5,rrect.position.y+27,"刷新卡池  -$%d"%run.REROLL_COST if can_reroll else ("刷新卡池  -$%d"%run.REROLL_COST if picked else "余额不足 · 刷新 $%d"%run.REROLL_COST),16,rcol if can_reroll else Color(rcol,.5),200)
	var crect=_continue_rect()
	if picked:
		var hov=hover_btn=="continue"
		draw_style_box(UI.style(Color("2b4f48") if hov else UI.INK,12,UI.MINT,3),crect)
		text(crect.position.x+crect.size.x*.5,crect.position.y+27,"继续下一副本  →" if run.stage<run.STAGE_COUNT-1 else "完成远征  →",17,UI.MINT,200)
	else:
		draw_style_box(UI.style(UI.INK,12,Color(UI.SUB,.35),3),crect)
		text(crect.position.x+crect.size.x*.5,crect.position.y+27,"先选择一张卡牌",16,Color(UI.SUB,.7),200)
	var foot="移动鼠标查看 · 左键点击卡牌选取"
	if picked:foot="已获得 · 左键点击继续按钮或按 Enter"
	text(0,224,foot,16,UI.PAPER,700)
	if run.stage<run.STAGE_COUNT-1:
		var ns=run.stage+1
		text(0,252,"下一站：%s  ·  配额 $%d  ·  限时 %s"%[run.CHAPTERS[ns],int(run.CHAPTER_QUOTAS[ns]),_fmt_time(float(run.CHAPTER_TIMES[ns]))],14,UI.MINT,760)
	else:
		text(0,252,"最终副本 · 继续即进入黎明返航结算",14,UI.MINT,760)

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
	text(0,-122+rise,("三处副本全部撤离 · 夜潮远征完成" if win else run.defeat_reason),19,Color(UI.GOLD if win else UI.ALERT,rv),820)
	text(0,-58+rise,"累计结算  $%d      /      击毁  %d 台"%[run.total_banked,run.kills],26,Color(UI.GOLD,rv),780)
	text(0,-14+rise,"剩余余命  %d      /      用时  %s      /      种子  %06d"%[run.lives,_fmt_time(run.elapsed_total),run.seed_id],20,Color(UI.PAPER,rv),820)
	var owned=[]
	for id in run.vehicles:owned.append(String(id))
	for id in run.furniture:owned.append(String(id))
	if !owned.is_empty():
		text(0,38+rise,"本轮获得改装与家具：%d 件"%owned.size(),18,Color(UI.MINT,rv),800)
	text(0,80+rise,"最后结算  $%d  /  配额  $%d"%[run.last_settled,run.quota],16,Color(UI.GOLD,rv),700)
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
