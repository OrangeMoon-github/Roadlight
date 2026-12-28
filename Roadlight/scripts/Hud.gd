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
var notes
var haul_label
var clock_label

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
	label(front,"M 7.0   /     湖岸回收线      ·      UDP  24680",68,-73,478,37,15,"d1c6ac",0,0,1)
	game=layer()
	game.add_child(inspector)
	inspector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left=panel(game,26,23,296,91,"102833eb")
	mode=label(left,"",17,8,265,32,18,Honey)
	title=label(left,"",17,40,260,35,21)
	var right=panel(game,-385,23,359,59,"102833eb",1)
	stats=label(right,"",0,0,359,59,18,Cream,1)
	var clock_panel=panel(game,-538,23,145,34,"102833cc",1,0,17)
	clock_label=label(clock_panel,"09:00  白昼",0,0,145,34,14,Honey,1)
	haul_label=label(game,"",-385,86,359,28,15,Honey,2,1)
	haul_label.add_theme_color_override("font_outline_color",Color(Ink))
	haul_label.add_theme_constant_override("outline_size",5)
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
	pause_layer=layer()
	var veil=ColorRect.new()
	pause_layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color=Color("07111cb7")
	pause_dialog=panel(pause_layer,-201,-205,402,410,Ink,.5,.5,12)
	var dialog=pause_dialog
	label(dialog,"余晖公路",0,17,402,65,33,Honey,1)
	label(dialog,"联机时世界继续运行，旅途自动存档",0,85,402,33,16,Cream,1)
	button(dialog,"返回公路",47,130,308,"resume",true)
	button(dialog,"视角设置",47,188,308,"view_open")
	button(dialog,"回到主菜单",47,246,308,"back")
	button(dialog,"退出游戏",47,304,308,"quit")
	# First-person view settings overlay (opened from pause dialog)
	view_panel=panel(pause_layer,-235,-252,470,504,Ink,.5,.5,12)
	label(view_panel,"视角设置",0,16,470,58,30,Honey,1)
	view_panel.hide()
	var rows=[
		["fov","视野 FOV",85],
		["sens","鼠标灵敏度",137],
		["bob","行走晃动",189],
		["shake","落地震动",241],
		["sway","工具晃动",293],
	]
	for r in rows:
		var key=str(r[0]);var yy=int(r[2])
		label(view_panel,str(r[1]),28,yy,205,48,18,Cream,0)
		button(view_panel,"-",236,yy,54,"view_%s_dec"%key)
		view_labels[key]=label(view_panel,"",294,yy,96,48,18,Honey,1)
		button(view_panel,"+",398,yy,54,"view_%s_inc"%key)
	label(view_panel,"Y轴反转",28,345,205,48,18,Cream,0)
	view_labels["invert"]=button(view_panel,"Y轴反转：关",236,345,216,"view_invert")
	button(view_panel,"恢复默认",28,410,190,"view_reset")
	button(view_panel,"返回",236,410,206,"view_close",true)

func show_view_settings(on:bool):
	view_panel.visible=on
	pause_dialog.visible=!on

func refresh_view_settings(fov:float,sens:float,invert:bool,bob:float,shake:float,sway:float):
	view_labels["fov"].text="%d°"%roundi(fov)
	view_labels["sens"].text="%d%%"%roundi(sens/0.0023*100.0)
	view_labels["bob"].text="%d%%"%roundi(bob*100.0)
	view_labels["shake"].text="%d%%"%roundi(shake*100.0)
	view_labels["sway"].text="%d%%"%roundi(sway*100.0)
	view_labels["invert"].text="开" if invert else "关"

func title_mode():
	inspector.clear()
	game.hide()
	pause_layer.hide()
	show_view_settings(false)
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
	show_view_settings(false)
	game.show()

func waiting():
	status.text="正在连接房主…"
	for o in options:
		o.hide()
	wait_cancel.show()
	saved_button.hide()
	host_continue.hide()

func update_game(p,car,grid,count,cargo,camera,dt):
	var seats="单人" if !NetworkManager.online else ("房主" if multiplayer.is_server() else "搭档")+"  %d/2"%count
	var station=GameState.nearest_station(car.position)
	var sdist=GameState.station_distance(car.position)
	var zone=sdist<GameState.SERVICE_RADIUS
	var shop=GameState.parked and zone
	var map_db=preload("res://scripts/MapDB.gd")
	var town=GameState.town_def(station)
	mode.text="%s   /   %s"%[seats,"回收站" if zone else ("富矿线" if GameState.scenic else map_db.short_title(GameState.current_map))]
	if zone:
		title.text="%s    ·    %s"%[town.name,"停稳" if shop else "减速停车"]
	else:
		title.text="最近 %s   %s"%[town.name,("%d m"%roundi(sdist)) if sdist<1000. else ("%.1f km"%(sdist/1000.))]
	stats.text="燃油  %02d L     /     $ %03d     /     引擎  Lv.%d"%[roundi(GameState.fuel),GameState.credits,GameState.motor]
	if car.rig:
		var report=car.rig.weight_report()
		haul_label.text="载重 %d%%  ·  已用 %d/%d kg  ·  货物余量 %d kg"%[
			roundi(report.used_ratio*100.),roundi(report.total),roundi(report.rated),roundi(report.cargo_room)]
		haul_label.add_theme_color_override("font_color",Color("ff8663") if report.used_ratio>1. else Honey)
		haul_label.visible=true
	else:haul_label.visible=false
	dot.show()
	var mp=GameState.map_node
	if mp!=null and clock_label!=null:
		if mp.has_method("get_clock_text"):clock_label.text=mp.get_clock_text()
	speed.visible=p.driving()
	meter.text="%02d  km/h"%roundi(absf(car.speed)*3.6)
	notes.text=("倒车" if car.speed<-.1 else "前进")+"   /   "+("灯亮" if car.headlights else "灯灭")+"   /   "+("门开" if true in car.opened else "门关")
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
		bottom.text="E 固定    滚轮 旋转    Shift + 滚轮 推拉    右键 投掷    Q 放下"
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
		bottom.text="W 加速    S 刹车或倒车    A D 转向    E 离座    M 地图"
		if key=="":
			detail.text="M 打开世界地图   ·   停稳后 N 换路线"
			if car.in_sand:detail.text="砂石路段 · 减速"
			if zone:detail.text="S 刹车停稳后离座 · 可直接驶过回收站"
	elif p.inside:
		bottom.text="T 出售  $%d    车外油箱盖压油    U 升级中控    G 车辆改造    M 地图"%grid.total() if shop else "E 互动    H 小锤    C 接线    G 车辆改造    M 地图    Tab 背包 / 长按轮盘"
	else:
		bottom.text="左键 牵引    E 互动    G 车辆改造    V 焊枪    空格 跳跃    M 地图"
		if key=="":detail.text="房车  %d m    ·    从侧门或后门走上车"%roundi(p.position.distance_to(car.position))
	if inspector.card.has("tire"):
		detail.text=""
		bottom.text="车轮检查    /    移动准星查看其他轮胎"
	elif inspector.focus!=null:
		if inspector.focus<0:detail.text="左键 取下"+"    车外压油"
		elif cargo.goods[inspector.focus].get_meta("holder"):detail.text="搭档正在搬运"
		else:detail.text=""
