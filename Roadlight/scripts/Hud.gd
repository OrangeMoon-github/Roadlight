extends CanvasLayer
const UI=preload("res://scripts/RoadUI.gd")
signal chosen(mode:String)
const Ink=UI.INK
const Cream=UI.PAPER
const Honey=UI.GOLD
const Mint=UI.MINT
var inspector=preload("res://scripts/Inspection.gd").new()
const Cargo=preload("res://scripts/CargoSystem.gd")
const Bold=preload("res://assets/Roadlight.otf")
var front
var game
var pause_layer
var pause_dialog
var view_panel
var view_labels={}
var address
var status
var message
var options=[]
var wait_cancel
var title
var mode
var stats
var prompt
var bottom
var speed
var meter
var dot
var detail
var saved_button
var host_continue
var expedition_panel
var exp_options=[]
var left_panel
var stats_panel
var clock_panel
var stamina_bar
var stamina_hold:=0.0
var stamina_alpha:=0.0
var stamina_last:=100.0
var notes
var haul_label
var clock_label
var hitmarker
var hit_flash=0.0
var hit_kill=false
var damage_veil
var damage_t=0.0
var arena_button
var hip_reticle
var cannon_mode=false
var aiming_mode=false
var hip_radius=26.0
var hip_kick=0.0
var weapon_panel
var weapon_button
var hit_damage
var sleep_layer
var sleep_bg
var sleep_title
var sleep_sub
var sleep_pick_layer
var sleep_pick_now
var sleep_pick_target
var sleep_pick_dur

func layer():
	var c=Control.new()
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return c

func style(col,r=6):
	return UI.style(Color(col),r,Color(UI.MINT,.22))

func place(control,x,y,w,h,ax=0,ay=0):
	control.anchor_left=ax
	control.anchor_top=ay
	control.anchor_right=ax
	control.anchor_bottom=ay
	control.position=Vector2(x,y)+control.get_parent().size*Vector2(ax,ay)
	control.size=Vector2(w,h)
	control.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return control

func panel(parent,x,y,w,h,col,ax=0,ay=0,r=7):
	var c=Panel.new()
	parent.add_child(c)
	place(c,x,y,w,h,ax,ay)
	if Color(col).a==0.:
		c.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	elif parent==game:
		UI.skin(c,Color(Ink,.94),Mint,.0,maxf(11.,r))
	else:
		UI.skin(c,Ink,Mint,.38,r)
		if parent!=pause_layer:UI.appear(c)
	return c

func label(parent,words,x,y,w,h,fs,col=Cream,align=0,ax=0,ay=0):
	var l=Label.new()
	parent.add_child(l)
	l.text=words
	l.add_theme_font_override("font",Bold)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",Color(col))
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return place(l,x,y,w,h,ax,ay)

func button(parent,words,x,y,w,action,main=false,fs=18):
	var b=Button.new()
	parent.add_child(b)
	b.text=words
	b.add_theme_font_override("font",Bold)
	b.add_theme_font_size_override("font_size",fs)
	UI.button(b,main)
	place(b,x,y,w,48)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if action!="ui_motion":b.pressed.connect(func(): chosen.emit(action))
	return b

class HipReticle extends Control:
	var radius:=26.0
	func _draw():
		var c=size*0.5
		# large circular hip-fire reticle: soft dark edge + warm cream ring
		draw_arc(c,radius,0.0,TAU,72,Color(0.03,0.08,0.11,0.58),5.0,true)
		draw_arc(c,radius,0.0,TAU,72,Color(0.98,0.93,0.80,0.95),2.0,true)

class StaminaBar extends Control:
	## Transient bottom-centre stamina gauge; visible only while spending/recovering.
	var ratio:=1.0
	var alpha:=0.0
	var exhausted:=false
	func _draw():
		if alpha<=0.004:return
		var w:=220.0
		var h:=8.0
		var pos:=Vector2((size.x-w)*.5,(size.y-h)*.5)
		var bg:=StyleBoxFlat.new()
		bg.bg_color=Color(0.03,0.08,0.11,0.72*alpha)
		bg.set_corner_radius_all(4)
		draw_style_box(bg,Rect2(pos-Vector2(4,4),Vector2(w+8,h+8)))
		var fill=Color("ffb15c") if exhausted else Color("7ee6c9")
		var st:=StyleBoxFlat.new()
		st.bg_color=Color(fill.r,fill.g,fill.b,alpha)
		st.set_corner_radius_all(3)
		draw_style_box(st,Rect2(pos,Vector2(maxf(3.0,w*clampf(ratio,0.0,1.0)),h)))

func _ready():
	UI.preferences()
	front=layer()
	var fade=TextureRect.new()
	front.add_child(fade)
	var grad=GradientTexture2D.new()
	grad.gradient=Gradient.new()
	grad.gradient.offsets=PackedFloat32Array([0,.25,.59,1])
	grad.gradient.colors=PackedColorArray([Color("0a1b27ff"),Color("102633f3"),Color("10253300"),Color("10253300")])
	fade.texture=grad
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var route=panel(front,40,40,374,552,Ink,0,0,20)
	route.name="RouteMenu"
	route.get_child(0).set_surface(Color(Ink,.86),Honey,20.)
	var logo=panel(front,66,66,62,62,"00000000")
	logo.draw.connect(func():
		for j in 6:
			var v=-27+j*10
			var half=sqrt(900-v*v)
			logo.draw_line(Vector2(31-half,30+v),Vector2(31+half,30+v),Color(Honey),8)
		logo.draw_colored_polygon(PackedVector2Array([Vector2(29,26),Vector2(33,26),Vector2(53,62),Vector2(9,62)]),Color(Ink))
		logo.draw_line(Vector2(31,33),Vector2(31,40),Color(Cream),2)
		logo.draw_line(Vector2(31,47),Vector2(31,59),Color(Cream),4))
	label(front,"R O A D L I G H T",149,71,337,45,25,Honey)
	label(front,"余晖公路",64,125,352,106,78)
	label(front,"一辆房车，沿着湖岸公路回收废料。",68,229,328,35,17,Cream)
	route.draw.connect(func():
		route.draw_line(Vector2(28,244),Vector2(342,244),Color(Mint,.35))
		for j in 3:route.draw_circle(Vector2(28+j*157,244),3.5,Honey if !j else Mint))
	options.append(button(front,"单人出发",68,323,318,"solo",true))
	options.append(button(front,"创建联机房间",68,382,318,"host"))
	address=LineEdit.new()
	front.add_child(address)
	address.text="127.0.0.1"
	address.placeholder_text="房主 IP"
	address.add_theme_font_size_override("font_size",17)
	address.alignment=HORIZONTAL_ALIGNMENT_CENTER
	address.add_theme_stylebox_override("normal",style("0a1a24e0"))
	place(address,68,441,180,48)
	address.mouse_filter=Control.MOUSE_FILTER_STOP
	address.text_submitted.connect(func(_s):chosen.emit("join"))
	options.append(address)
	options.append(button(front,"直连加入",258,441,128,"join"))
	saved_button=button(front,"继续单人",68,500,153,"load")
	host_continue=button(front,"读档开房",232,500,154,"load_host")
	status=label(front,"",68,548,327,38,15,Mint)
	wait_cancel=button(front,"取消连接",68,398,318,"back")
	label(front,"湖岸回收线      /      UDP  24680",68,-73,478,37,15,"d1c6ac",0,0,1)
	expedition_panel=panel(front,-430,112,392,394,Ink,1,0,18)
	expedition_panel.name="ExpeditionCard"
	expedition_panel.get_child(0).set_surface(Color(Ink,.86),Honey,20.)
	label(expedition_panel,"N I G H T   T I D E",26,18,340,26,15,Mint)
	label(expedition_panel,"夜潮远征",26,44,340,64,42,Honey)
	label(expedition_panel,"1–4 人联机 PVE 肉鸽 · 共用一台房车",26,106,340,28,16,Cream)
	label(expedition_panel,"限时搬货 / 出口撤离 / 抽卡改装",26,146,340,26,15,"d1c6ac")
	label(expedition_panel,"小物件进背包、大物件扔进房车，撤离结算",26,174,340,26,15,"d1c6ac")
	label(expedition_panel,"F 扫描 · 听觉巡逻 · 最后时刻暴君追猎者",26,202,340,26,15,"d1c6ac")
	exp_options.append(button(expedition_panel,"单人远征",26,240,340,"expedition_solo",true,19))
	exp_options.append(button(expedition_panel,"创建远征房间",26,296,340,"expedition_host",false,19))
	label(expedition_panel,"好友从左侧「直连加入」进入同一远征",26,352,340,24,14,Mint,1)
	game=layer()
	UI.appear(game,1.)
	UI.appear(front,.99)
	game.add_child(inspector)
	inspector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	left_panel=panel(game,26,23,296,91,"102833eb")
	mode=label(left_panel,"",17,8,265,32,18,Honey)
	title=label(left_panel,"",17,40,260,35,21)
	left_panel.hide()
	stats_panel=panel(game,-385,23,359,59,"102833eb",1)
	stats=label(stats_panel,"",0,0,359,59,18,Cream,1)
	stats_panel.hide()
	clock_panel=panel(game,-186,23,150,34,"102833cc",1,0,17)
	clock_label=label(clock_panel,"09:00  白昼",0,0,150,34,14,Honey,1)
	haul_label=label(game,"",-385,86,359,28,15,Honey,2,1)
	haul_label.add_theme_color_override("font_outline_color",Color(Ink))
	haul_label.add_theme_constant_override("outline_size",5)
	haul_label.hide()
	message=label(game,"",-374,97,748,41,21,Mint,1,.5)
	message.add_theme_color_override("font_outline_color",Color(Ink))
	message.add_theme_constant_override("outline_size",8)
	UI.appear(message,.95)
	dot=label(game,"+",-22,-24,44,48,28,Cream,1,.5,.5)
	dot.add_theme_color_override("font_outline_color",Color(Ink))
	dot.add_theme_constant_override("outline_size",5)
	hitmarker=label(game,"+",-25,-25,50,50,36,Cream,1,.5,.5)
	hitmarker.add_theme_color_override("font_outline_color",Color(Ink))
	hitmarker.add_theme_constant_override("outline_size",6)
	hitmarker.rotation=PI*.25
	hitmarker.pivot_offset=Vector2(25,25)
	hitmarker.hide()
	hit_damage=label(game,"",26,-52,150,36,22,Cream,0,.5,.5)
	hit_damage.add_theme_color_override("font_outline_color",Color(Ink))
	hit_damage.add_theme_constant_override("outline_size",6)
	hit_damage.hide()
	hip_reticle=HipReticle.new()
	game.add_child(hip_reticle)
	hip_reticle.radius=hip_radius
	place(hip_reticle,-50,-50,100,100,.5,.5)
	hip_reticle.visible=false
	prompt=panel(game,-345,-88,690,59,"102833ed",.5,1)
	bottom=label(prompt,"",0,0,690,59,18,Cream,1)
	prompt.hide()
	stamina_bar=StaminaBar.new()
	game.add_child(stamina_bar)
	place(stamina_bar,-120,-74,240,20,.5,1)
	stamina_bar.hide()
	detail=label(game,"",-428,-137,856,38,19,"fff7d6",1,.5,1)
	detail.add_theme_color_override("font_outline_color",Color(Ink))
	detail.add_theme_constant_override("outline_size",7)
	damage_veil=ColorRect.new()
	game.add_child(damage_veil)
	damage_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_veil.color=Color(0.85,0.12,0.08,0.0)
	damage_veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	speed=panel(game,26,-104,196,76,"102833eb",0,1)
	meter=label(speed,"",14,5,168,46,28,Honey)
	notes=label(speed,"",16,61,186,36,15)
	notes.hide()
	# Sleep time-skip overlay (below pause layer / world map so menus stay on top)
	sleep_layer=layer()
	sleep_bg=ColorRect.new()
	sleep_layer.add_child(sleep_bg)
	sleep_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sleep_bg.color=Color(0.018,0.040,0.068,0.0)
	sleep_bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sleep_title=label(sleep_layer,"睡眠中…",-300,-94,600,78,46,Cream,1,.5,.5)
	sleep_sub=label(sleep_layer,"",-340,0,680,46,22,Honey,1,.5,.5)
	sleep_layer.hide()
	# Wake-up time picker (shown after lying on the bed; E confirms, Q wakes, A/D W/S adjust)
	sleep_pick_layer=layer()
	var sp_veil=ColorRect.new()
	sleep_pick_layer.add_child(sp_veil)
	sp_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sp_veil.color=Color(0.027,0.067,0.11,0.72)
	sp_veil.mouse_filter=Control.MOUSE_FILTER_STOP
	var sp=panel(sleep_pick_layer,-300,-196,600,392,Ink,.5,.5,14)
	label(sp,"选择睡醒时间",0,10,600,44,28,Honey,1)
	sleep_pick_now=label(sp,"",0,52,600,24,15,"d1c6ac",1)
	sleep_pick_target=label(sp,"",0,74,600,60,40,Honey,1)
	sleep_pick_dur=label(sp,"",0,132,600,26,16,Cream,1)
	button(sp,"-1时",28,166,124,"sleep_hour_dec")
	button(sp,"-15分",164,166,124,"sleep_time_dec")
	button(sp,"+15分",300,166,124,"sleep_time_inc")
	button(sp,"+1时",436,166,124,"sleep_hour_inc")
	label(sp,"A/D 或 ← → 调整 15 分钟    W/S 或 ↑ ↓ 调整 1 小时    E 开始睡觉    Q 起身",0,216,600,24,13,"d1c6ac",1)
	button(sp,"06:30 清晨",28,246,124,"sleep_at_630",false,16)
	button(sp,"08:00 白昼",164,246,124,"sleep_at_800",false,16)
	button(sp,"12:00 正午",300,246,124,"sleep_at_1200",false,16)
	button(sp,"18:00 黄昏",436,246,124,"sleep_at_1800",false,16)
	button(sp,"开始睡觉",60,320,220,"sleep_confirm",true,19)
	button(sp,"起身",320,320,220,"sleep_cancel",false,19)
	sleep_pick_layer.hide()
	pause_layer=layer()
	var veil=ColorRect.new()
	pause_layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color=Color("07111cb7")
	pause_dialog=panel(pause_layer,-201,-241,402,482,Ink,.5,.5,12)
	var dialog=pause_dialog
	label(dialog,"单人旅途按 K 进入中继试炼",0,432,402,30,14,Mint,1)
	label(dialog,"余晖公路",0,10,402,62,32,Honey,1)
	label(dialog,"联机时世界继续运行，旅途自动存档",0,66,402,28,15,Cream,1)
	button(dialog,"返回公路",47,100,308,"resume",true)
	button(dialog,"视角设置",47,155,308,"view_open")
	weapon_button=button(dialog,"改造请使用车内改造台",47,210,308,"weapon_open",false,16)
	weapon_button.disabled=true
	arena_button=button(dialog,"战斗测试场",47,265,308,"arena")
	button(dialog,"回到主菜单",47,320,308,"back")
	button(dialog,"退出游戏",47,375,308,"quit")
	# First-person view settings overlay (opened from pause dialog)
	view_panel=panel(pause_layer,-235,-266,470,532,Ink,.5,.5,12)
	label(view_panel,"视角设置",0,10,470,58,30,Honey,1)
	view_panel.hide()
	var rows=[
		["fov","视野 FOV",72],
		["sens","鼠标灵敏度",120],
		["bob","行走晃动",168],
		["shake","落地震动",216],
		["sway","工具晃动",264],
	]
	for r in rows:
		var key=str(r[0]);var yy=int(r[2])
		label(view_panel,str(r[1]),28,yy,205,48,18,Cream,0)
		button(view_panel,"-",236,yy,54,"view_%s_dec"%key)
		view_labels[key]=label(view_panel,"",294,yy,96,48,18,Honey,1)
		button(view_panel,"+",398,yy,54,"view_%s_inc"%key)
	label(view_panel,"Y轴反转",28,312,205,48,18,Cream,0)
	view_labels["invert"]=button(view_panel,"Y轴反转：关",236,312,216,"view_invert")
	label(view_panel,"界面动效",28,360,205,48,18,Cream,0)
	var anim=button(view_panel,"",236,360,216,"ui_motion")
	anim.text="标准" if UI.motion else "减少动态效果"
	anim.pressed.connect(func():
		UI.change_motion()
		anim.text="标准" if UI.motion else "减少动态效果")
	label(view_panel,"胶片颗粒",28,408,205,48,18,Cream,0)
	button(view_panel,"-",236,408,54,"view_grain_dec")
	view_labels["grain"]=label(view_panel,"",294,408,96,48,18,Honey,1)
	button(view_panel,"+",398,408,54,"view_grain_inc")
	button(view_panel,"恢复默认",28,464,190,"view_reset")
	button(view_panel,"返回",236,464,206,"view_close",true)
	weapon_panel=preload("res://scripts/LauncherBench.gd").new()
	pause_layer.add_child(weapon_panel)
	place(weapon_panel,-560,-317,1120,634,.5,.5)
	weapon_panel.confirmed.connect(func():chosen.emit("weapon_apply"))
	weapon_panel.canceled.connect(func():chosen.emit("weapon_close"))

func show_pause(on:bool):
	UI.window(pause_layer,on,.948)
	if on:
		UI.window(weapon_panel,false,1.,true)
		UI.window(view_panel,false,1.,true)
		UI.window(pause_dialog,true,.88,true)
		UI.enter(pause_dialog,.88)

func show_view_settings(on:bool):
	UI.window(view_panel,on,.91)
	UI.window(pause_dialog,!on,.91)
	if on:UI.window(weapon_panel,false)

func show_weapon_panel(on:bool):
	if weapon_panel==null:return
	UI.window(weapon_panel,on,.925)
	UI.window(view_panel,false)
	UI.window(pause_dialog,!on,.91,on and pause_dialog.modulate.a<.1)

func set_sleep_overlay(alpha:float,clock_text:String):
	if sleep_layer==null:return
	sleep_layer.visible=alpha>0.004
	var hide_hud:bool=bool(sleep_layer.visible)
	if dot!=null:dot.visible=!hide_hud
	if hip_reticle!=null and hide_hud:hip_reticle.visible=false
	if detail!=null:detail.visible=!hide_hud
	if prompt!=null:prompt.visible=!hide_hud
	if bottom!=null:bottom.visible=!hide_hud
	if !sleep_layer.visible:return
	sleep_bg.color=Color(0.018,0.040,0.068,clampf(alpha,0.0,0.86))
	sleep_sub.text=clock_text

func set_arena_mode(on:bool):
	weapon_button.disabled=!on
	weapon_button.text="试验场临时改造" if on else "请在枪械改造台改造"
	if arena_button!=null:arena_button.text="返回房车" if on else "战斗测试场"

func set_cannon_mode(on:bool):
	cannon_mode=on
	if !on:aiming_mode=false
	if dot!=null:dot.add_theme_color_override("font_color",Color(Honey) if on else Color(Cream))
	if hip_reticle!=null and !on:hip_reticle.hide()

func set_aim_mode(on:bool):
	aiming_mode=on
	if hip_reticle!=null and on:hip_reticle.hide()

func set_hip_reticle_radius(r:float):
	hip_radius=r
	if hip_reticle!=null:
		hip_reticle.radius=r
		hip_reticle.queue_redraw()

func cannon_fire_pulse():
	hip_kick=1.0

func player_hit():
	damage_t=.34
	if damage_veil!=null:damage_veil.color=Color(.88,.13,.08,.20)

func combat_hit(kill:bool,headshot:bool,damage:float=0.0,zone:String="body"):
	hit_flash=.30
	hit_kill=kill
	if hitmarker==null:return
	var col:Color=Color("ff7a55") if kill else (Honey if headshot else Cream)
	hitmarker.add_theme_color_override("font_color",col)
	hitmarker.visible=true
	hitmarker.scale=Vector2(1.25,1.25) if kill else Vector2.ONE
	hitmarker.modulate.a=1.0
	if hit_damage!=null:
		hit_damage.text=("%d"%roundi(damage))+("  击倒" if kill else ("  熄火" if zone=="jet" else "  硬直" if headshot else ""))
		hit_damage.add_theme_color_override("font_color",col)
		hit_damage.visible=true
		hit_damage.modulate.a=1.0

func hide_sleep_hud():
	if hitmarker!=null:hitmarker.hide()
	if hit_damage!=null:hit_damage.hide()
	if hip_reticle!=null:hip_reticle.hide()
	if dot!=null:dot.hide()
	if detail!=null:detail.hide()
	if prompt!=null:prompt.hide()
	if bottom!=null:bottom.hide()

func show_sleep_time(on:bool):
	if sleep_pick_layer==null:return
	UI.window(sleep_pick_layer,on,.92)
	if on:
		hide_sleep_hud()
	elif (sleep_layer==null or !sleep_layer.visible) and (pause_layer==null or !pause_layer.visible):
		if dot!=null:dot.show()
		if detail!=null:detail.show()
		if prompt!=null:prompt.show()
		if bottom!=null:bottom.show()

func refresh_sleep_time(now_hour:float,target_hour:float,delta_hours:float):
	if sleep_pick_now==null:return
	var next_day:bool=int(floor(now_hour+delta_hours))>=24
	sleep_pick_now.text="现在  %s  %s"%[_hhmm(now_hour),_phase(now_hour)]
	sleep_pick_target.text="%s%s  %s"%["次日 " if next_day else "",_hhmm(target_hour),_phase(target_hour)]
	var h=int(floor(delta_hours))
	var m=int(round((delta_hours-float(h))*60.0))
	if m>=60:h+=1;m=0
	var dur="%d 小时"%h
	if m>0:dur+=" %d 分"%m
	sleep_pick_dur.text="睡眠时长  %s   ·   醒来后自动起床"%dur

func _hhmm(h:float)->String:
	return "%02d:%02d"%[int(floor(fposmod(h,24.0)))%24,int(floor(fposmod(h,1.0)*60.0))]

func _phase(h:float)->String:
	h=fposmod(h,24.0)
	if h>=5.0 and h<7.5:return "清晨"
	if h>=7.5 and h<17.5:return "白昼"
	if h>=17.5 and h<20.0:return "黄昏"
	return "夜晚"

func refresh_view_settings(fov:float,sens:float,invert:bool,bob:float,shake:float,sway:float,grain:float=0.5):
	view_labels["fov"].text="%d°"%roundi(fov)
	view_labels["sens"].text="%d%%"%roundi(sens/0.0023*100.0)
	view_labels["bob"].text="%d%%"%roundi(bob*100.0)
	view_labels["shake"].text="%d%%"%roundi(shake*100.0)
	view_labels["sway"].text="%d%%"%roundi(sway*100.0)
	view_labels["invert"].text="开" if invert else "关"
	if view_labels.has("grain"):view_labels["grain"].text="%d%%"%roundi(grain*100.0)

func title_mode():
	inspector.clear()
	game.hide()
	UI.window(pause_layer,false,1.,true)
	set_sleep_overlay(0.0,"")
	if sleep_pick_layer!=null:UI.window(sleep_pick_layer,false,1.,true)
	if hitmarker!=null:hitmarker.hide()
	if hit_damage!=null:hit_damage.hide()
	show_view_settings(false)
	if weapon_panel!=null:UI.window(weapon_panel,false,1.,true)
	if hip_reticle!=null:hip_reticle.hide()
	UI.window(front,true,.96,true)
	UI.enter(front,.96)
	wait_cancel.hide()
	for o in options:
		o.show()
	saved_button.visible=!SaveSystem.read_station().is_empty()
	host_continue.visible=saved_button.visible
	front.get_node("RouteMenu").size.y=552. if saved_button.visible else 498.
	status.position.y=548. if saved_button.visible else 492.
	status.text=""
	if expedition_panel!=null:
		expedition_panel.visible=true
		for o in exp_options:o.show()

func in_game():
	UI.window(front,false,.97)
	UI.window(pause_layer,false,1.,true)
	set_sleep_overlay(0.0,"")
	if sleep_pick_layer!=null:UI.window(sleep_pick_layer,false,1.,true)
	if hitmarker!=null:hitmarker.hide()
	if hit_damage!=null:hit_damage.hide()
	show_view_settings(false)
	if weapon_panel!=null:UI.window(weapon_panel,false,1.,true)
	if hip_reticle!=null:hip_reticle.hide()
	game.show()
	if expedition_panel!=null:
		expedition_panel.visible=false
		for o in exp_options:o.hide()

func waiting():
	status.text="正在连接房主…"
	for o in options:
		o.hide()
	wait_cancel.show()
	saved_button.hide()
	host_continue.hide()
	if expedition_panel!=null:
		expedition_panel.visible=false
		for o in exp_options:o.hide()

func update_game(p,car,grid,count,cargo,camera,dt):
	var station=GameState.nearest_station(car.position)
	var sdist=GameState.station_distance(car.position)
	var zone=sdist<GameState.SERVICE_RADIUS
	var shop=GameState.parked and zone
	left_panel.hide()
	stats_panel.hide()
	haul_label.hide()
	var hud_hidden:bool=(sleep_layer!=null and sleep_layer.visible) or (sleep_pick_layer!=null and sleep_pick_layer.visible)
	var center_ok:bool=!hud_hidden
	if hud_hidden:
		dot.hide()
		if hip_reticle!=null:hip_reticle.hide()
	elif cannon_mode:
		# hip-fire: only a large circular reticle; aiming down sights: hide HUD reticle, use iron sights
		dot.hide()
		if hip_reticle!=null:
			hip_reticle.visible=!aiming_mode
			if hip_reticle.visible:
				hip_kick=maxf(0.0,hip_kick-dt*5.5)
				hip_reticle.radius=hip_radius+hip_kick*4.5
				hip_reticle.queue_redraw()
	else:
		dot.show()
		if hip_reticle!=null:hip_reticle.hide()
	if damage_veil!=null:
		if damage_t>0.0:
			damage_t=maxf(0.0,damage_t-dt)
			var dk=clampf(damage_t/.34,0.0,1.0)
			damage_veil.color=Color(.88,.13,.08,.20*dk*(dk*.4+.6))
		elif damage_veil.color.a>0.0:damage_veil.color=Color(.88,.13,.08,0.0)
	if hitmarker!=null:
		if hit_flash>0.0:
			hit_flash=maxf(0.0,hit_flash-dt)
			hitmarker.visible=hit_flash>0.0 and center_ok
			if hitmarker.visible:
				var k=clampf(hit_flash/.30,0.0,1.0)
				hitmarker.modulate.a=k
				var scl=1.0+(1.0-k)*.45+(0.25 if hit_kill else 0.0)
				hitmarker.scale=Vector2(scl,scl)
				if hit_damage!=null:
					hit_damage.visible=true
					hit_damage.modulate.a=k
					hit_damage.position.y=-52.0-(1.0-k)*18.0
			else:
				if hit_damage!=null:hit_damage.hide()
		else:
			hitmarker.hide()
			if hit_damage!=null:hit_damage.hide()
	var mp=GameState.map_node
	if mp!=null and clock_label!=null:
		if mp.has_method("get_clock_text"):clock_label.text=mp.get_clock_text()
	speed.visible=p.driving()
	meter.text="%02d  km/h"%roundi(absf(car.speed)*3.6)
	notes.hide()
	detail.text=""
	bottom.text=""
	var control=car.aimed_control(p)
	var key=control.get("key","")
	inspector.update_view(camera,p,cargo,grid,control,dt)
	message.position.y=17. if !inspector.card.is_empty() or !inspector.bars.is_empty() else 97.
	if p.held in cargo.goods:
		var b=cargo.goods[p.held]
		var k=b.get_meta("kind")
		var dims=grid.size_of(k,p.turn)
		var i=grid.aim(p,k,p.turn)
		detail.text="占用 %d×%d 格    /    %d°"%[dims.x,dims.y,p.turn*90]
		if inspector.card.is_empty():detail.text+="    /    %s   耐久 %d%%"%[Cargo.TYPES[k].title,b.hp]
		if i>=0:detail.text+="    ·    "+("可固定 "+grid.code(i) if grid.fits(i,k,p.turn) else "位置冲突")
		bottom.text="E 固定    滚轮 旋转    Shift + 滚轮 推拉    右键 投掷    Q 放下"
		prompt.visible=bottom.text!="" and !hud_hidden
		detail.visible=detail.text!=""
		return
	if key!="":
		var verb="操作"
		if key=="seat":verb="入座"
		if key=="leave":verb="离座"
		if key=="lamp":verb="关闭" if car.headlights else "打开"
		if key in ["interior","fan"]:
			var d=car.cabin.pieces[2 if key=="interior" else 3]
			verb="未安装" if !d.placed else "关闭" if d.on else "打开"
		if key=="horn":verb="鸣响"
		if key in ["side","rear"]:verb="关闭" if car.opened[0 if key=="side" else 1] else "打开"
		detail.text="E  /  左键      "+verb
	if p.driving():
		if key=="" and car.in_sand:detail.text="砂石路段 · 减速"
	elif p.inside:
		pass
	if inspector.card.has("tire"):
		detail.text=""
		bottom.text=""
	elif inspector.focus!=null:
		if inspector.focus<0:detail.text="左键 取下"+"    车外压油"
		elif cargo.goods[inspector.focus].get_meta("holder"):detail.text="搭档正在搬运"
		else:detail.text=""
	# transient stamina gauge at bottom centre while consuming/recovering
	var st=float(p.get("stamina")) if p.get("stamina")!=null else 100.0
	var stmax=float(p.get("stamina_max")) if p.get("stamina_max")!=null else 100.0
	var exhausted=bool(p.get("stamina_exhausted")) if p.get("stamina_exhausted")!=null else false
	if p.downed or hud_hidden:
		stamina_hold=0.0
		stamina_alpha=0.0
	else:
		if absf(st-stamina_last)>.01:stamina_hold=1.0
		stamina_last=st
		if st<stmax-.05 or exhausted:stamina_hold=maxf(stamina_hold,.38)
		else:stamina_hold=maxf(0.0,stamina_hold-dt)
		var target=1.0 if stamina_hold>0.0 else 0.0
		stamina_alpha=move_toward(stamina_alpha,target,dt*3.4)
		if stamina_bar!=null:
			stamina_bar.visible=stamina_alpha>.01
			stamina_bar.ratio=st/maxf(stmax,1.0)
			stamina_bar.alpha=stamina_alpha
			stamina_bar.exhausted=exhausted
			stamina_bar.queue_redraw()
	if hud_hidden:
		if prompt!=null:prompt.hide()
		if detail!=null:detail.hide()
		if stamina_bar!=null and not p.downed:stamina_bar.visible=false


func sync_minimal_hud(expedition_active:bool,force_hide:bool=false)->void:
	# Runs after all contextual HUD writers each frame. Keeps the screen clean:
	# contextual prompt/detail only when there is something to say; clock hidden
	# during expeditions (the run HUD owns its timer/chapter bar).
	if clock_panel!=null:clock_panel.visible=!expedition_active
	if inspector!=null:inspector.visible=!expedition_active and !force_hide
	if expedition_active or force_hide:
		if prompt!=null:prompt.visible=false
		if detail!=null:detail.visible=false
		if message!=null:message.visible=false
		return
	var sleeping=(sleep_layer!=null and sleep_layer.visible) or (sleep_pick_layer!=null and sleep_pick_layer.visible)
	if sleeping:
		if prompt!=null:prompt.hide()
		if detail!=null:detail.hide()
		return
	var has_bottom=bottom!=null and bottom.text.strip_edges()!=""
	var has_detail=detail!=null and detail.text.strip_edges()!=""
	if prompt!=null:prompt.visible=has_bottom
	if detail!=null:detail.visible=has_detail
