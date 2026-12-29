extends Control
const UI=preload("res://scripts/RoadUI.gd")
const G=preload("res://scripts/Geo.gd")
const DB=preload("res://scripts/Installables.gd")
const FONT=preload("res://assets/Roadlight.otf")
const INK=Color(UI.INK,.96)
const MINT=UI.MINT
const GOLD=UI.GOLD
const WHITE=UI.PAPER
var w
var held=false
var elapsed=0.
var radial=false
var service_open=false
var choice=0
var delta=Vector2.ZERO
var chosen=0
var pl
var tracer
var last=-1
var blend=0.

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	tracer=G.group(w.camera,Vector3(.265,-.232,-.52))
	tracer.rotation.y=.21
	G.part(tracer,Vector3(0,-.066,.061),Vector3(.098,.234,.12),"253949","rubber")
	G.part(tracer,Vector3.ZERO,Vector3(.145,.14,.292),"398678","enamel",.024)
	G.part(tracer,Vector3(0,.069,.034),Vector3(.112,.024,.145),"112739")
	for j in 4:G.part(tracer,Vector3((j-1.5)*.022,.083,.032),Vector3(.011,.009,.086),"96f8db")
	for s in [-1,1]:
		G.cyl(tracer,Vector3(s*.035,0,-.20),.022,.188,"d19b50").rotation.x=PI*.5
		G.part(tracer,Vector3(s*.035,0,-.298),Vector3.ONE*.032,"91fff3")
	tracer.hide()

func input_event(e):
	var me=w.players.get(multiplayer.get_unique_id())
	if !me or me.sleeping or me.driving() or me.climb:return false
	if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F and !me.cook and me.held<0:
		service_open=!service_open
		held=false
		radial=false
		return true
	if service_open:
		if e is InputEventKey and e.pressed and !e.echo:
			match e.keycode:
				KEY_ESCAPE,KEY_Q:service_open=false
				KEY_LEFT,KEY_RIGHT:choice=posmod(choice+(1 if e.keycode==KEY_RIGHT else -1),DB.furniture_count())
				KEY_E:w.issue("service",choice)
				KEY_R:w.issue("service",DB.furniture_count()+choice)
				KEY_1,KEY_2,KEY_3:w.issue("service",(e.keycode-KEY_1+2)*DB.furniture_count())
		return true
	if e is InputEventKey and !e.echo:
		if e.keycode==KEY_TAB and !me.cook:
			if e.pressed:
				held=true
				elapsed=0.
				delta=Vector2.ZERO
				chosen=maxi(0,me.life.favorites.find(w.utility.tool(me)))
			elif held:
				if radial:
					if delta.length()>9:w.issue("slot",chosen)
				else:
					if w.combat.cannon_active:w.combat.set_cannon(false)
					if me.held>=0 or me.gear>=0 or me.wire_tool:w.issue("drop",0)
					w.tablet.toggle(true)
				radial=false
				held=false
			return true
		if e.pressed and e.keycode>=KEY_1 and e.keycode<=KEY_4:
			held=false
			radial=false
			w.issue("slot",e.keycode-KEY_1)
			return true
		if me.cook and e.keycode in [KEY_TAB,KEY_B,KEY_ESCAPE]:
			if e.pressed:w.issue("drop",0)
			return true
	if held and e is InputEventMouseMotion:
		delta=(delta+e.relative).limit_length(100.)
		if delta.length()>9:chosen=posmod(roundi((delta.angle()+PI*.5)/(PI*.5)),4)
		return true
	return radial

var wheel_age=0.
var hot=[0.,0.,0.,0.]
var last_view=""
var leaving=false
func update(p,dt):
	pl=p
	if held:
		elapsed+=dt
		radial=elapsed>.21
	wheel_age=wheel_age+dt if radial else 0.
	for i in 4:hot[i]=lerpf(hot[i],1. if radial and chosen==i else 0.,1.-exp(-dt*22.))
	var view="wheel" if radial else "service" if service_open else "cook" if p.cook else ""
	if view!=last_view:
		if view!="":
			leaving=false
			UI.enter(self,.90)
		elif UI.motion and visible and !w.tablet.opened:
			# Keep the final radial/service draw list while gameplay resumes.
			if has_meta("road_intro"):get_meta("road_intro").kill()
			leaving=true
			pivot_offset=size*.5
			var t=create_tween().set_parallel()
			set_meta("road_intro",t)
			t.tween_property(self,"scale",Vector2.ONE*.86,.135).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_property(self,"modulate:a",0.,.135)
			t.chain().tween_callback(func():
				leaving=false
				scale=Vector2.ONE
				modulate.a=1.
				queue_redraw())
	last_view=view
	var u=w.utility
	var k=u.tool(p)
	w.ui.prompt.visible=!service_open and !radial and !p.cook and !w.tablet.opened
	if k!=last:
		last=k
		blend=1.
	blend=move_toward(blend,0.,dt*5.)
	tracer.visible=p.wire_tool and !w.tablet.opened
	tracer.position.y=-.232-blend*.24
	tracer.rotation.x=-blend*.63+(.08 if p.pin_a>=0 else 0.)
	w.hammer.position.y=-.22-blend*.28
	w.welder.rotation.z=blend*.35
	w.hammer.rotation.x-=blend*.78
	w.welder.rotation.x=.13-blend*.64
	w.gun.rotation.x=.117-blend*.58
	if !leaving:queue_redraw()
	if w.paused or w.tablet.opened:return
	var hud=w.ui
	if p.cook or radial or service_open:
		hud.inspector.clear()
		hud.bottom.text=""
		hud.detail.text=""
		w.gun.hide()
		return
	if p.wire_tool:
		w.flux.hide()
		hud.inspector.clear()
		var id=u.socket(p)
		hud.detail.text=("控制线" if p.signal_mode else "电力线")+"  /  "+(u.name_of(p.pin_a)+" → " if p.pin_a>=0 else "")+u.name_of(id)
		hud.bottom.text="E 连接或断开    R 切换线路    Q 取消    C 收起"
	elif p.hammer and p.plan<0:
		var b=u.cargo_target(p)
		if b and preload("res://scripts/Packing.gd").is_package(b.get_meta("kind")):hud.bottom.text="E 拆开家具箱并收纳"
	elif p.gear<0 and !p.hammer:
		if u.hood_aim(p):
			hud.detail.text="%s  ·  %d kg 载重  /  %.1f °C  /  耐久 %d%%"%["旅行引擎" if u.engine_type==1 else "重载引擎",u.rated,u.engine_temp,u.wear[u.engine_type-1]]
			hud.bottom.text="E 开关检修盖   ·   打开后用重力枪携带引擎按 E 更换"
		if p.inside and u.aim_box(p,u.BANK,Vector3(.22,.45,.41)):
			hud.detail.text="生活电源   %d / 1200 Wh   ·   发电 %d W    消耗 %d W"%[u.charge,u.production,u.demand]
			hud.bottom.text="E 调节发电机  %d / 3 档    C 接线    动力电池 + E 补充"%u.alternator
		if u.book_aim(p):hud.bottom.text="E 领取野营食谱"
		if p.driving():hud.detail.text+="   ·   载重 %d / %d kg   %.0f°C"%[u.ballast,u.rated,u.engine_temp]

func box(pos,dim,col,r=9):
	var style=UI.style(col,r,Color(MINT,.26) if dim.y>50 else Color.TRANSPARENT,6 if dim.y>50 else 0)
	draw_style_box(style,Rect2(pos,dim))

func word(pt,text,fs=16,color=WHITE):
	draw_string(FONT,pt-Vector2(220,0),text,HORIZONTAL_ALIGNMENT_CENTER,440,fs,color)

func line(a,b,c):
	var points=PackedVector2Array()
	for j in 21:
		var t=j/20.
		points.append(a.lerp(b,t)+Vector2.DOWN*sin(t*PI)*minf(48.,a.distance_to(b)*.18))
	draw_polyline(points,INK,5.,true)
	draw_polyline(points,c,2.,true)

func _draw():
	if !pl or !is_instance_valid(pl) or !w.active or w.paused or w.tablet.opened:return
	var u=w.utility
	var c=size*.5
	var room=w.car.cabin
	if service_open:
		var d=room.pieces[choice]
		box(c-Vector2(283,191),Vector2(566,382),INK,18)
		word(c+Vector2(0,-148),"房车工坊    /    $%d"%GameState.credits,22,GOLD)
		word(c+Vector2(0,-111),"%s维修证书   ·   零件 %d   ·   小锤 %d%%   ·   焊枪 %d%%"%[room.QUALITY[pl.life.certificate],pl.life.parts,pl.life.condition(6),pl.life.condition(7)],16)
		word(c+Vector2(0,-54),"‹     "+room.LABEL[choice]+"     ›",22,MINT)
		var status="出售中" if d.sold else "已安装" if d.placed else "已打包" if room.Packing.boxed(room,choice) else "已收纳"
		word(c+Vector2(0,-22),"%s    ·    %s    ·    耐久 %d / %d"%[status,room.QUALITY[d.grade],d.hp,DB.furniture_def(choice).hp])
		word(c+Vector2(0,18),"← → 选家具    E "+("购入 $30" if d.sold else "出售已收纳家具 $20")+"    R 城市维修 $15")
		word(c+Vector2(0,61),"测试补给     1 领取下级证书    2 补充零件    3 补领工具",15,GOLD)
		word(c+Vector2(0,108),"城市维修仅在终点开放" if room.at_depot() else "停靠起点或回收站后可办理",15,MINT)
		word(c+Vector2(0,153),"F 关闭工坊",15)
		return
	if pl.work:
		var job=pl.work
		var center=Vector2(c.x,size.y-157.)
		box(center-Vector2(190,35),Vector2(380,71),INK)
		var tool=7 if job[0]==2 else 6
		word(center-Vector2(0,8),"%s  %s    %d%%    ·    工具 %d%%"%[room.work.LABEL[job[0]],room.LABEL[job[1]],int(job[2]*100),pl.life.condition(tool)],16)
		box(center+Vector2(-163,9),Vector2(326,7),Color("385256"),3)
		box(center+Vector2(-163,9),Vector2(maxf(1.,326*job[2]),7),GOLD if job[0]==2 else MINT,3)
		return
	if radial:
		draw_rect(Rect2(Vector2.ZERO,size),Color("05142480"))
		var ring_scale=1.-.22*(1.-smoothstep(0.,.17,wheel_age)) if UI.motion else 1.
		draw_set_transform(c*(1.-ring_scale),0.,Vector2.ONE*ring_scale)
		draw_circle(c,166,INK)
		draw_arc(c,164,0,TAU,96,Color("49696b"),2.,true)
		for i in 32:
			var tick=Vector2.UP.rotated(i*TAU/32.)
			draw_line(c+tick*156.,c+tick*160.,GOLD if i%8==0 else Color("49696b"),1.5,true)
		for i in 4:
			var v=Vector2.UP.rotated(i*PI/2.)
			var color=MINT if chosen==i else Color("305259")
			draw_arc(c,151,v.angle()-.746,v.angle()+.746,48,color,6.,true)
			var k=pl.life.favorites[i]
			var pt=c+v*(103.+(8.*hot[i] if UI.motion else 0.))
			if chosen==i:
				draw_circle(pt,42.,Color("285054"))
				draw_arc(pt,41.,0.,TAU,48,MINT,1.4,true)
			if pl.life.has_kind(k) and u.tool(pl)==k:draw_circle(c+v*146.,4.,GOLD)
			word(pt-Vector2(0,8),str(i+1),15,GOLD)
			word(pt+Vector2(0,16),pl.life.NAMES[k] if pl.life.has_kind(k) else "未携带",17,WHITE if chosen!=i else MINT)
		draw_circle(c,51,Color("24474c"))
		word(c+Vector2(0,5),"收藏",18)
		draw_circle(c+delta.limit_length(45.),4.,GOLD)
	elif pl.cook:
		var data=pl.cook
		var list=u.ingredients(pl)
		box(c+Vector2(-226,48),Vector2(452,184),INK,16)
		word(c+Vector2(0,81),"岛台厨房    /    "+("掌握火候" if data[0]==2 else "自由组合"),21,GOLD)
		if data[0]==2:
			word(c+Vector2(0,117),"在绿色区按 E     %d / 3"%data[4])
			box(c+Vector2(-180,143),Vector2(360,12),Color("43616a"))
			box(c+Vector2(-44,143),Vector2(88,12),MINT)
			box(c+Vector2(-3+360.*(absf(data[3]-1.)-.5),137),Vector2(6,24),GOLD)
		elif list.size()>=2 and data[1]<list.size():
			var first=pl.life.NAMES[list[data[2]][0]] if data[2] in range(list.size()) else "第一份"
			word(c+Vector2(0,125),first+"    +    ‹  "+pl.life.NAMES[list[data[1]][0]]+"  ›",20,MINT)
			word(c+Vector2(0,158),"R 使用已获食谱 · 燕麦浓汤" if pl.life.known else "未知料理   /   ？",15)
		else:word(c+Vector2(0,129),"需要两份新鲜原料")
		word(c+Vector2(0,206),"← → 选择   ·   E 确认   ·   Q 取消",15)
	elif pl.wire_tool:
		var points={}
		var color=GOLD if pl.signal_mode else MINT
		var devices=[0,1]
		devices.append_array(range(2,DB.furniture_count()))
		devices.append_array([40,41,42,43])
		if pl.signal_mode:
			devices.append_array(range(100,108))
		for id in devices:
			if !u.installed(id):continue
			if !pl.signal_mode and (id==13 or (id>=40 and id<10000)):continue
			var loc=w.car.to_global(u.at(id))
			if w.camera.is_position_behind(loc):continue
			var pt=w.camera.unproject_position(loc)
			if Rect2(Vector2.ZERO,size).grow(32.).has_point(pt):points[id]=pt
		for i in (8 if pl.signal_mode else 1):
			var src=100+i if pl.signal_mode else 0
			if !points.has(src):continue
			for id in (u.bindings[i] if pl.signal_mode else u.cables):
				if points.has(id):line(points[src],points[id],color)
		if points.has(pl.pin_a):line(points[pl.pin_a],c,WHITE)
		for id in points:
			var pos=points[id]
			draw_circle(pos,8.,INK)
			draw_circle(pos,4.,color)
			if id<100 or id>=200:
				box(pos+Vector2(-47,-35),Vector2(94,24),INK)
				word(pos-Vector2(0,17),u.name_of(id),13,color)
