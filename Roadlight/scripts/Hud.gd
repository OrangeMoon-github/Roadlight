extends CanvasLayer
signal chosen(mode:String)
const Ink="102833"
const Cream="fff1ce"
const Honey="ffbc52"
const Mint="86ebce"
const Gun=preload("res://scripts/GravityGun.gd")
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
	label(front,"M 1     /     湖岸回收线      ·      UDP  24680",68,-73,478,37,15,"d1c6ac",0,0,1)
	game=layer()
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
	for j in 8:
		var a=panel(manifest,14+(j%4)*59,47+floori(j/4.0)*51,53,44,"294853")
		var l=label(a,"",0,0,53,44,15,Cream,1)
		cargo_slots.append(l)
	help=label(manifest,"",14,149,240,32,15)
	pause_layer=layer()
	var veil=ColorRect.new()
	pause_layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color=Color("07111cb7")
	var dialog=panel(pause_layer,-201,-172,402,344,Ink,.5,.5,12)
	label(dialog,"余晖公路",0,17,402,65,33,Honey,1)
	label(dialog,"联机时世界继续运行，到站自动存档",0,85,402,33,16,Cream,1)
	button(dialog,"返回公路",47,135,308,"resume",true)
	button(dialog,"回到主菜单",47,196,308,"back")
	button(dialog,"退出游戏",47,257,308,"quit")

func title_mode():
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

func update_game(p,car,grid,slot,count,cargo):
	var parked=GameState.parked
	var seats="单人" if !NetworkManager.online else ("房主" if NetworkManager.hosting else "搭档")+"  %d/2"%count
	mode.text="%s   /   %s"%[seats,"回收站" if parked else ("富矿线" if GameState.scenic else "常规线")]
	title.text="第 %02d 站    ·    已停稳"%GameState.leg if parked else "前往 %02d 站    %03d m"%[GameState.leg+1,ceili(GameState.DISTANCE+car.position.z)]
	stats.text="燃油  %02d L     /     $ %03d     /     引擎  Lv.%d"%[roundi(GameState.fuel),GameState.credits,GameState.motor]
	dot.visible=!p.driving()
	speed.visible=!parked
	meter.text="%02d  km/h"%roundi(car.speed*3.6)
	notes.text="本段油耗   %d L"%GameState.fare() if GameState.fuel>0 else "应急限速   14 km/h"
	manifest.visible=parked
	if parked:
		stop.text="A  %.1f °C       B  %.1f °C"%grid.temperature
		for i in 8:
			var el=cargo_slots[i]
			var k=grid.cells[i]
			el.text=grid.code(i) if k<0 else ["合金","热芯","马达"][k]
			var color=Color(Cream) if k<0 else Cargo.TYPES[k].color
			el.add_theme_color_override("font_color",Color(Ink) if slot==i else color)
			el.get_parent().get_theme_stylebox("panel").bg_color=Color(Honey if slot==i else "294853")
		help.text="共 $%d   ·   滚轮选格  %s"%[grid.total(),grid.code(slot)]
	detail.text=""
	if p.driving():
		if parked:
			bottom.text="E  离开驾驶位       M  换路线       空格  发车"
			detail.text="下一段  %s   ·   预计消耗 %d L"%["富矿线" if GameState.scenic else "常规线",GameState.fare()]
		else:
			bottom.text="W  加速        A / D  转向        S  刹车        Esc  菜单"
			detail.text="M  切换路线    ·    按住 W 出发" if car.position.z>-.05 else "抵达站点时自动停车"
			for patch in GameState.sand_patches():
				if car.position.z-patch.y>0 and car.position.z-patch.y<38:
					detail.text="前方积沙   ·   "+("按 A 向左绕行" if patch.x>0 else "按 D 向右绕行")
			if car.in_sand:
				detail.text="压到积沙，车速降低"
	elif p.inside:
		if parked:
			bottom.text="F  下车     E  前排驾驶     T  全卖     C  单格压油     R  升级"
			detail.text="引擎升级  $%d"%GameState.upgrade_price() if GameState.motor<4 else "引擎已满级"
			if grid.cells[slot]>=0:
				var data=Cargo.TYPES[grid.cells[slot]]
				detail.text+="     /     %s  $%d  或  %d L"%[data.title,data.value,data.liters]
		else:
			bottom.text="WASD  在车内走动        到站后可下车收集"
	else:
		if p.held>=0:
			bottom.text="E  装车     滚轮  换格     右键  投掷     Q  放下"
			detail.text="靠近侧门或后门      /      目标格  "+grid.code(slot) if !p.near_door() else "可以装车  ·  "+grid.code(slot)
		else:
			bottom.text="左键  抓货        Shift  跑步        F  从侧门或后门上车"
			var target=Gun.target(p)
			if target:
				var item=Cargo.TYPES[target.get_meta("kind")]
				detail.text="%s    /    $%d   或   %d L"%[item.title,item.value,item.liters]
			elif p.near_door():
				detail.text="F  上车交易    ·    右侧棚下可找到物资"
