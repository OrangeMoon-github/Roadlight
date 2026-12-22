extends CanvasLayer
signal chosen(mode:String)
const Ink="102833"
const Cream="fff1ce"
const Honey="ffbc52"
const Mint="86ebce"
var inspector=preload("res://scripts/Inspection.gd").new()
const Cargo=preload("res://scripts/CargoSystem.gd")
const Bold=preload("res://assets/Roadlight.otf")
var front
var game
var pause_layer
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
var cargo_slots=[]
var manifest
var speed
var meter
var dot
var detail
var stop
var saved_button
var host_continue
var help
var notes

func layer():
	var c=Control.new()
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return c

func style(col,r=6):
	var b=StyleBoxFlat.new()
	b.bg_color=Color(col)
	b.set_corner_radius_all(r)
	return b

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
	c.add_theme_stylebox_override("panel",style(col,r))
	return place(c,x,y,w,h,ax,ay)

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

func button(parent,words,x,y,w,action,main=false):
	var b=Button.new()
	parent.add_child(b)
	b.text=words
	b.add_theme_font_override("font",Bold)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_stylebox_override("normal",style(Honey if main else "254352ed"))
	b.add_theme_stylebox_override("hover",style("ffda83" if main else "346572"))
	b.add_theme_stylebox_override("pressed",style("db8840" if main else "187875"))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,Color(Ink if main else Cream))
	place(b,x,y,w,48)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): chosen.emit(action))
	return b

func _ready():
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
	label(front,"余晖公路",59,126,424,114,85)
	label(front,"一辆房车，沿着湖岸公路回收废料。",68,252,430,35,18,"ebdebf")
	options.append(button(front,"单人出发",68,323,318,"solo",true))
	options.append(button(front,"创建双人房间",68,382,318,"host"))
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
	status=label(front,"",68,561,630,38,17,Mint)
	wait_cancel=button(front,"取消连接",68,398,318,"back")
	label(front,"M 2.1   /     湖岸回收线      ·      UDP  24680",68,-73,478,37,15,"d1c6ac",0,0,1)
	game=layer()
	game.add_child(inspector)
	inspector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left=panel(game,26,23,296,91,"102833eb")
	mode=label(left,"",17,8,265,32,18,Honey)
	title=label(left,"",17,40,260,35,21)
	var right=panel(game,-385,23,359,59,"102833eb",1)
	stats=label(right,"",0,0,359,59,18,Cream,1)
	message=label(game,"",-374,97,748,41,21,Mint,1,.5)
	message.add_theme_color_override("font_outline_color",Color(Ink))
	message.add_theme_constant_override("outline_size",8)
	dot=label(game,"+",-22,-24,44,48,28,Cream,1,.5,.5)
	dot.add_theme_color_override("font_outline_color",Color(Ink))
	dot.add_theme_constant_override("outline_size",5)
	prompt=panel(game,-345,-88,690,59,"102833ed",.5,1)
	bottom=label(prompt,"",0,0,690,59,18,Cream,1)
	detail=label(game,"",-428,-137,856,38,19,"fff7d6",1,.5,1)
	detail.add_theme_color_override("font_outline_color",Color(Ink))
	detail.add_theme_constant_override("outline_size",7)
	speed=panel(game,26,-135,212,108,"102833eb",0,1)
	meter=label(speed,"",16,5,188,57,32,Honey)
	notes=label(speed,"",16,61,186,36,15)
	manifest=panel(game,-286,-220,260,192,"102833ea",1,1)
	stop=label(manifest,"",14,7,230,35,16,Mint)
	for j in 32:
		var bay=j/16
		var a=panel(manifest,13+(j%16)/2*29,45+bay*55+(j%2)*24,26,21,"294853")
		cargo_slots.append(label(a,"",0,0,26,21,11,Cream,1))
	help=label(manifest,"",14,149,240,32,15)
	pause_layer=layer()
	var veil=ColorRect.new()
	pause_layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color=Color("07111cb7")
	var dialog=panel(pause_layer,-201,-172,402,344,Ink,.5,.5,12)
	label(dialog,"余晖公路",0,17,402,65,33,Honey,1)
	label(dialog,"联机时世界继续运行，旅途自动存档",0,85,402,33,16,Cream,1)
	button(dialog,"返回公路",47,135,308,"resume",true)
	button(dialog,"回到主菜单",47,196,308,"back")
	button(dialog,"退出游戏",47,257,308,"quit")

func title_mode():
	inspector.clear()
	game.hide()
	pause_layer.hide()
	front.show()
	wait_cancel.hide()
	for o in options:
		o.show()
	saved_button.visible=!SaveSystem.read_station().is_empty()
	host_continue.visible=saved_button.visible
	status.text=""

func in_game():
	front.hide()
	pause_layer.hide()
	game.show()

func waiting():
	status.text="正在连接房主…"
	for o in options:
		o.hide()
	wait_cancel.show()
	saved_button.hide()
	host_continue.hide()

func update_game(p,car,grid,slot,count,cargo,camera,dt):
	var seats="单人" if !NetworkManager.online else ("房主" if multiplayer.is_server() else "搭档")+"  %d/2"%count
	var station=GameState.nearest(car.position.z)
	var zone=GameState.yard_distance(car.position.z)<14.
	var shop=GameState.parked and zone
	mode.text="%s   /   %s"%[seats,"回收站" if zone else ("富矿线" if GameState.scenic else "湖岸公路")]
	var next=clampi(ceili(-car.position.z/GameState.DISTANCE),1,GameState.STOPS)
	title.text="第 %02d 站    ·    %s"%[station,"停稳" if shop else "减速停车"] if zone else "距 %02d 站   %03d m"%[next,roundi(absf(next*GameState.DISTANCE+car.position.z))]
	stats.text="燃油  %02d L     /     $ %03d     /     引擎  Lv.%d"%[roundi(GameState.fuel),GameState.credits,GameState.motor]
	dot.show()
	speed.visible=p.driving()
	meter.text="%02d  km/h"%roundi(absf(car.speed)*3.6)
	notes.text=("倒车" if car.speed<-.1 else "前进")+"   /   "+("灯亮" if car.headlights else "灯灭")+"   /   "+("门开" if true in car.opened else "门关")
	manifest.visible=p.held>=0 or (p.inside and !p.driving())
	if manifest.visible:
		stop.text="A  %.1f °C       B  %.1f °C"%grid.temperature
		for i in 32:
			var el=cargo_slots[i]
			var id=grid.cells[i]
			var d=grid.loads.get(id)
			el.text=str(d.hp) if id==i else ""
			var color=Cargo.TYPES[d.kind].color.to_html(false) if d else "294853"
			el.add_theme_color_override("font_color",Color(Ink))
			var box=el.get_parent().get_theme_stylebox("panel")
			box.bg_color=Color(color)
			box.set_border_width_all(2 if i==slot else 0)
			box.border_color=Color("fff5de")
		help.text="耐久    /    %s     ·     共 $%d"%[grid.code(slot),grid.total()]
	detail.text=""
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
		bottom.text="瞄准点阵   E 固定    滚轮 旋转    右键 投掷    Q 放下"
		return
	if key!="":
		var verb="操作"
		if key=="seat":verb="入座"
		if key=="leave":verb="离座"
		if key=="lamp":verb="关闭" if car.headlights else "打开"
		if key=="horn":verb="鸣响"
		if key in ["side","rear"]:verb="关闭" if car.opened[0 if key=="side" else 1] else "打开"
		detail.text="E  /  左键      "+verb
	if p.driving():
		bottom.text="W 加速    S 刹车或倒车    A D 转向    看向前方按 E 离座"
		if key=="":
			detail.text="低头操作仪表台按钮   ·   停稳后 M 换路线"
			if car.in_sand:detail.text="积沙减速"
			if zone:detail.text="S 刹车停稳后离座 · 可直接驶过回收站"
			if car.position.z<GameState.END_Z+9:detail.text="测试路终点 · 按 S 倒车"
	elif p.inside:
		bottom.text="T 出售    C 压油    R 升级    滚轮 选格" if shop else "走过打开的车门上下车    ·    对准驾驶座按 E"
		if key=="":detail.text="瞄准按钮或门框拉杆按 E   ·   空格 跳跃"
	else:
		bottom.text="左键 抓货    Shift 奔跑    空格 跳跃    E 操作拉杆"
		if key=="":detail.text="房车  %d m    ·    从侧门或后门走上车"%roundi(p.position.distance_to(car.position))
	if inspector.focus!=null:
		if inspector.focus<0:detail.text="左键 取下    ·    "+grid.code(-1-inspector.focus)
		elif cargo.goods[inspector.focus].get_meta("holder"):detail.text="搭档正在搬运"
		else:detail.text=""
