extends Control
const UI=preload("res://scripts/RoadUI.gd")
var sheet=UI.new()
var stamp=UI.new()
var closing=false
var outro:Tween
var hover_age=0.
var popup=Control.new()
const FONT=preload("res://assets/Roadlight.otf")
const S=preload("res://scripts/Survival.gd")
const Mint=UI.MINT
const Cream=UI.PAPER
const Navy=UI.INK
const Sub=UI.SUB
const GRID=Vector2(54,134)
const TILE=64.
var player
const BINS=[Vector2(44,157),Vector2(468,157)]
const CELL=48.
var locker=-1
const MENU_SIZE=Vector2(190,173)
const TYPES=["食品","食品","食品","医疗","饮品"]
const ICON_DIR="res://assets/ui/items/"
var icon_cache={}
func item_icon(kind):
	if icon_cache.has(kind):return icon_cache[kind]
	var path="%s%02d.png" % [ICON_DIR,kind]
	var tex=read_icon(path,kind)
	if tex!=null:icon_cache[kind]=tex
	return tex

# Loose patches can be opened before Godot has built its local .ctex cache.
# Exported games use the imported resource, where the source PNG may be absent.
static func read_icon(path:String,kind:int) -> Texture2D:
	if kind==5:return preload("res://scripts/FieldHand.gd").icon()
	if kind in range(37,42):return preload("res://scripts/PaintRig.gd").icon(kind)
	if FileAccess.file_exists(path) and kind==S.LAUNCHER:
		var image=Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK:
			return ImageTexture.create_from_image(image)
	if ResourceLoader.exists(path):
		var imported=load(path) as Texture2D
		if imported and imported.get_width()>0:return imported
	if kind!=S.LAUNCHER:return null
	# Self-contained artwork for installs missing the entire items subfolder.
	var backup=Image.new()
	var svg="""<svg width="480" height="320" xmlns="http://www.w3.org/2000/svg">
	<rect width="480" height="320" rx="20" fill="#17363d"/>
	<path d="M18 249H462M18 71H462" stroke="#356064" stroke-width="3"/>
	<g stroke="#101f30" stroke-width="7" stroke-linejoin="round">
	<path fill="#b26b40" d="M267 166L329 162 360 237 303 242Z M334 124L438 96 442 183 340 163Z"/>
	<rect x="56" y="106" width="250" height="69" rx="21" fill="#65c6c1"/>
	<ellipse cx="154" cy="142" rx="34" ry="24" fill="#efa951"/>
	<rect x="195" y="89" width="150" height="103" rx="19" fill="#177980"/>
	<rect x="45" y="95" width="42" height="93" rx="9" fill="#ffc168"/>
	<rect x="242" y="104" width="75" height="69" rx="27" fill="#ffe4b3"/>
	<path d="M278 141l18-19M220 94V186M419 103V181M309 208L337 203" stroke="#844c36"/>
	</g><path d="M94 120H177M236 99H302" stroke="#f8fff2" stroke-width="7"/>
	<path d="M94 164H181M242 183H322" stroke="#224455" stroke-width="8"/></svg>"""
	if backup.load_svg_from_string(svg)==OK:return ImageTexture.create_from_image(backup)
	return null

func type_name(kind):
	if kind in range(31,37):return "道具 · 小物件" if kind>=35 else "小物件"
	if kind<5:return TYPES[kind]
	if kind in S.GUNS:return "装备 · 武器"
	if kind<9:return "装备"
	if kind==9:return "食谱"
	if kind<14:return "料理"
	return "酒饮"
const THRESHOLD=6.
var panel=preload("res://scripts/Inspection.gd").card_style()
var source=0
var picked=[]
var turn=0
var dragging=false
var assigning=false
var menu=false
var menu_pos=Vector2.ZERO
var start=Vector2.ZERO
var pointer=Vector2.ZERO
var anchor=Vector2i.ZERO
var hover=[]
var message=""
var message_time=0.
var age=0.
var opened=false
signal command(action,cell)

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(stamp)
	stamp.strength=.9
	add_child(sheet)
	add_child(popup)
	popup.size=MENU_SIZE
	popup.hide()
	popup.mouse_filter=MOUSE_FILTER_IGNORE
	popup.draw.connect(draw_menu)

func cancel():
	picked=[]
	if menu:UI.window(popup,false,.88)
	menu=false
	assigning=false
	dragging=false

func toggle(value):
	var exit_now=opened and !value and UI.motion and is_visible_in_tree()
	if outro:outro.kill()
	closing=exit_now
	if exit_now:
		# Retain the last draw list until the tablet is out of view. Input
		# ownership goes back to the game immediately, even during this fade.
		pivot_offset=size*.5
		outro=create_tween()
		outro.tween_property(self,"modulate:a",0.,.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		outro.parallel().tween_property(self,"scale",Vector2(.92,.88),.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		outro.tween_callback(_closed)
	else:
		_closed()
	opened=value
	if opened and UI.motion:
		pivot_offset=size*.5
		scale=Vector2(.91,.865)
		modulate.a=0.
		outro=create_tween().set_parallel()
		outro.tween_property(self,"scale",Vector2.ONE,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		outro.tween_property(self,"modulate:a",1.,.14)
	cancel()
	if !closing:
		locker=-1
		hover=[]
		message=""
		age=0.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if opened else Input.MOUSE_MODE_CAPTURED
	pointer=get_local_mouse_position()
	if !closing:queue_redraw()

func _closed():
	closing=false
	locker=-1
	hover=[]
	sheet.dismiss(true)
	stamp.dismiss(true)
	scale=Vector2.ONE
	modulate.a=1.
	queue_redraw()

func origin():
	return (size-Vector2(894,574))*.5+Vector2(0,(56.*(1.-smoothstep(0.,.22,age)) if UI.motion else 0.))

func feedback(text):
	message=text
	message_time=2.3

func update(p,dt):
	player=p
	if closing:return
	age+=dt
	message_time-=dt
	if message_time<=0.:message=""
	if locker>=0 and (!p.inside or !p.car.cabin.pieces[locker].placed or p.car.cabin.hit(p)!=locker):
		toggle(false)
	if !picked.is_empty() and !inventory(source).items.has(picked):
		cancel()
		feedback("物品已移动")
	if closing:return
	if opened:
		var last=hover
		hover=item_at(pointer-origin()) if picked.is_empty() else []
		hover_age=(hover_age+dt) if last==hover else 0.
		if menu:
			popup.position=origin()+menu_pos
			popup.queue_redraw()
		if hover.is_empty():
			sheet.dismiss(menu or dragging)
			stamp.dismiss(true)
		else:draw_card(hover[0],hover[1])
	queue_redraw()

func inventory(side):
	return player.life if side==0 else player.car.cabin.lockers[locker]

func bases():
	return BINS if locker>=0 else [GRID]

func tile_size():
	return CELL if locker>=0 else TILE

func slot_at(pos):
	for side in bases().size():
		var tile=Vector2i(((pos-bases()[side])/tile_size()).floor())
		if Rect2i(Vector2i.ZERO,S.BAG).has_point(tile):return [side,tile]
	return []

func item_at(pos):
	var slot=slot_at(pos)
	if slot.is_empty():return []
	var inv=inventory(slot[0])
	for row in inv.items:
		if inv.bounds(row).has_point(slot[1]):return [slot[0],row]
	return []

func item_rect(side,row):
	var b=inventory(side).bounds(row)
	return Rect2(bases()[side]+Vector2(b.position)*tile_size(),Vector2(b.size)*tile_size()-Vector2.ONE*4)

func destination(pos):
	var slot=slot_at(pos)
	if slot.is_empty():return []
	var tile=slot[1]-anchor
	var dim=player.life.dimensions(picked[0],turn)
	var cell=tile.x+tile.y*8
	var inv=inventory(slot[0])
	var valid=Rect2i(Vector2i.ZERO,S.BAG).encloses(Rect2i(tile,dim))
	valid=valid and inv.fits([picked[0],cell,turn],inv.items.find(picked) if source==slot[0] else -1)
	return [slot[0],cell,valid,bases()[slot[0]]+Vector2(tile)*tile_size()]

func drop_at(pos):
	var dest=destination(pos)
	if !dest.is_empty() and dest[2]:
		command.emit("store" if locker>=0 else "repack",S.command(maxi(0,locker),source,dest[0],picked,dest[1],turn))
	elif !dest.is_empty():feedback("这里放不下，物品已归位")
	cancel()

func favorite_rect(i):
	return Rect2(menu_pos+Vector2(9+87*(i%2),44+59*(i/2)),Vector2(84,55))

func menu_row(pos):
	var point=pos-menu_pos-Vector2(8,43)
	if !Rect2(0,0,MENU_SIZE.x-16,120).has_point(point):return -1
	return int(point.y/40.)

func handle(e):
	if e is InputEventKey and e.pressed and !e.echo:
		if menu and assigning and e.keycode>=KEY_1 and e.keycode<=KEY_4:
			command.emit("favorite",picked[0]*4+e.keycode-KEY_1)
			cancel()
			return
		match e.keycode:
			KEY_ESCAPE:
				if picked.is_empty():toggle(false)
				else:cancel()
			KEY_TAB,KEY_B:toggle(false)
			KEY_R:
				if dragging:
					turn=1-turn
					anchor=Vector2i(anchor.y,anchor.x)
		return
	if !(e is InputEventMouse):return
	pointer=get_global_transform_with_canvas().affine_inverse()*e.position
	var pos=pointer-origin()
	if e is InputEventMouseMotion:
		if !menu and !picked.is_empty() and start.distance_to(pointer)>=THRESHOLD:dragging=true
		return
	if !(e is InputEventMouseButton):return
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		cancel()
		return
	if e.button_index!=MOUSE_BUTTON_LEFT:return
	if e.pressed:
		if Rect2(768,35,96,56).has_point(pos):
			toggle(false)
			return
		if menu:
			if assigning:
				for i in 4:
					if favorite_rect(i).has_point(pos):
						command.emit("favorite",picked[0]*4+i)
						break
				cancel()
				return
			var option=menu_row(pos)
			if option==0 and source and picked[0] in S.EQUIPMENT:
				feedback("先将装备拖回背包，然后分配收藏键")
				cancel()
				return
			if option==0 and !source and picked[0] in S.EQUIPMENT:
				assigning=true
				UI.enter(popup,.93)
				return
			if option in [0,1]:
				command.emit("consume" if option==0 else "discard",S.command(maxi(locker,0),source,0,picked,0,0))
			cancel()
			return
		var item=item_at(pos)
		if item.is_empty():return
		message=""
		source=item[0]
		picked=item[1].duplicate()
		turn=picked[2]
		anchor=slot_at(pos)[1]-inventory(source).bounds(picked).position
		start=pointer
	elif !menu and !picked.is_empty():
		if dragging or pointer.distance_to(start)>=THRESHOLD:
			drop_at(pos)
		else:
			menu=true
			menu_pos=(pos+Vector2(12,6)).clamp(Vector2(33,46),Vector2(858,532)-MENU_SIZE)
			popup.position=origin()+menu_pos
			UI.window(popup,true,.86)
			popup.queue_redraw()
func box(pos,dim,color,r=6):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(r)
	draw_style_box(style,Rect2(pos,dim))

func txt(pos,text,fs=16,col=Cream):
	draw_string(FONT,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func vitals():
	# Minimal closed-tablet HUD: only health remains top-left (stamina is a transient
	# bottom-centre gauge drawn by Hud, no persistent food/体力 stat).
	var life=player.life
	var pos=Vector2(26,23)
	draw_style_box(UI.style(Color(UI.INK,.92),11,Color(UI.MINT,.18),5),Rect2(pos,Vector2(232,46)))
	var tint=Color("ef786b")
	txt(pos+Vector2(14,28),"生命",14)
	for i in 3:
		var p=pos+Vector2(52+i*44,17)
		var locked=i*30>=life.cap()
		box(p,Vector2(40,12),Color("182c34" if locked else "48606a"),2)
		if locked:
			for k in 4:draw_line(p+Vector2(k*10,11),p+Vector2(k*10+8,1),Color("52656a"),2)
		else:box(p,Vector2(40*clampf((life.hp-i*30)/30.,0.,1.),12),tint,2)
	txt(pos+Vector2(180,28),"%d"%ceili(life.hp),14,tint)
	if life.burning>0.:
		box(pos+Vector2(0,52),Vector2(232,34),Color("993729"))
		txt(pos+Vector2(12,75),"燃烧中 · 用水扑灭",15,Cream)
	elif life.climate<5 or life.climate>36:
		box(pos+Vector2(0,52),Vector2(232,34),Navy)
		txt(pos+Vector2(12,75),"失温 · 生命流失" if life.climate<5 else "过热 · 持续掉血",15,Color("ffab77"))


func icon(kind,c,ink):
	match kind:
		5,6,7,8:
			var pivot=c+Vector2(0,4)
			draw_line(pivot+Vector2(-9,12),pivot+Vector2(2,-8),ink,6)
			draw_line(c+Vector2(-10,-8),c+Vector2(11,-8),ink,10)
			if kind!=6:
				draw_circle(c+Vector2(9,-8),4,Cream)
				draw_line(c+Vector2(11,-8),c+Vector2(17,-8),ink,4)
			txt(c+Vector2(-2,17),["G","H","V","C"][kind-5],13,ink)
		9:txt(c+Vector2(-14,6),"食谱",14,ink)
		10,11,12,13:
			draw_arc(c,14,0,PI,18,ink,6)
			for i in 3:draw_line(c+Vector2(i*8-8,-3),c+Vector2(i*8-5,-13),ink,2)
		0:
			box(c-Vector2(12,18),Vector2(24,36),ink,3)
			for i in 3:draw_line(c+Vector2(-7,-6+i*6),c+Vector2(7,-6+i*6),Cream,2)
		1:
			box(c-Vector2(17,18),Vector2(34,36),ink)
			draw_circle(c,8,Cream)
			for y in [-14,14]:draw_line(c+Vector2(-16,y),c+Vector2(16,y),Cream,2)
		2:
			box(c-Vector2(25,15),Vector2(50,30),ink)
			box(c-Vector2(21,11),Vector2(19,22),Cream,3)
			for j in 3:draw_circle(c+Vector2(9,j*7-7),3,Cream)
		3:
			draw_rect(Rect2(c-Vector2(6,18),Vector2(12,36)),ink)
			draw_rect(Rect2(c-Vector2(18,6),Vector2(36,12)),ink)
		4:
			box(c-Vector2(10,13),Vector2(20,30),ink)
			box(c-Vector2(5,21),Vector2(10,10),ink,2)
			draw_circle(c,5,Cream)
		31:
			draw_circle(c+Vector2(-5,3),11,ink)
			draw_circle(c+Vector2(7,-4),8,ink)
			draw_circle(c+Vector2(-5,3),4,Cream)
			draw_circle(c+Vector2(7,-4),3,Cream)
		32:
			draw_arc(c,15,0,TAU,24,ink,6)
			draw_arc(c,8,0,TAU,18,ink,3)
			draw_line(c+Vector2(-15,0),c+Vector2(-22,0),ink,4)
			draw_line(c+Vector2(15,0),c+Vector2(22,0),ink,4)
		33:
			draw_circle(c,15,ink)
			draw_arc(c,17,0,TAU,24,Cream,2)
			draw_circle(c+Vector2(-5,-5),4,Cream)
		34:
			box(c-Vector2(13,13),Vector2(26,26),ink,3)
			for i in 3:
				draw_line(c+Vector2(-8,-7+i*7),c+Vector2(8,-7+i*7),Cream,2)
				draw_circle(c+Vector2(-9,-7+i*7),2,Cream)
		35:
			box(c-Vector2(11,7),Vector2(22,28),ink,4)
			box(c-Vector2(6,-15),Vector2(14,9),ink,2)
			draw_rect(Rect2(c-Vector2(5,4),Vector2(10,10)),Cream)
			draw_rect(Rect2(c-Vector2(2,1),Vector2(4,16)),ink)
			draw_rect(Rect2(c-Vector2(7,7),Vector2(14,4)),ink)
		36:
			draw_line(c-Vector2(7,17),c+Vector2(7,-17),ink,9)
			draw_circle(c+Vector2(8,-21),5,Cream)
			draw_line(c-Vector2(9,8),c+Vector2(9,-3),Cream,2)


func draw_item(row,rect,highlight=false,faded=false):
	var kind=row[0]
	var tex=item_icon(kind)
	if highlight:
		rect=rect.grow(1.5+2.5*(smoothstep(0.,.12,hover_age) if UI.motion else 1.))
		box(rect.position-Vector2(3,3),rect.size+Vector2(6,8),Color("07182099"),9)
	if tex:
		var mod=Color(1,1,1,1)
		if faded:mod=Color(.36,.40,.44,.78)
		if row[2]%2:
			draw_set_transform(origin()+rect.get_center(),PI*.5,Vector2.ONE)
			draw_texture_rect(tex,Rect2(-rect.size.y*.5,-rect.size.x*.5,rect.size.y,rect.size.x),false,mod)
			draw_set_transform(origin())
		else:
			draw_texture_rect(tex,rect,false,mod)
	else:
		var col=Color(S.COLORS[kind])
		if faded:col=col.darkened(.66)
		box(rect.position,rect.size,col.lightened(.11) if highlight else col)
		icon(kind,rect.get_center(),Navy)
	if highlight:
		var edge=StyleBoxFlat.new()
		edge.draw_center=false
		edge.set_corner_radius_all(7)
		edge.set_border_width_all(3)
		edge.border_color=Mint
		draw_style_box(edge,rect)

func draw_card(side,row):
	var rect=item_rect(side,row)
	var pin=Vector2(rect.get_center().x,rect.position.y-8)
	var kind=row[0]
	var dim=player.life.dimensions(kind,row[2])
	var meta_line=("随身背包" if side==0 else "车内储物")+"    /    占格  %d × %d"%[dim.x,dim.y]
	var lines=[]
	if kind in range(31,37):
		var val=int(S.SMALL_VALUE.get(kind,0))
		lines=[meta_line,"小物件 · 估值 $%d"%val,String(S.SMALL_DESC.get(kind,""))]
	else:
		var effect=("生命" if kind==3 else "饱食")+"  +%d"%S.EFFECT[kind]
		if S.drink(kind):
			var heal=S.DRINK_HEAL[kind]
			effect="饱食 +%d"%S.EFFECT[kind]
			if heal>0:effect+="  生命 +%d"%heal
			effect+="  暖身 %d 秒"%int(S.DRINK_BUFF[kind])
		elif S.edible(kind):
			var meta=inventory(side).stats(row)
			effect=S.QUALITY[meta[0]]+" · "+("已腐败" if meta[1]<=0 else "新鲜 %d%%  饱食 +%d"%[ceili(meta[1]),roundi(S.EFFECT[kind]*(1.+meta[0]*.18))])
		if kind in S.EQUIPMENT:
			var slot=player.life.favorites.find(kind)
			effect="已收藏 · 快捷键 %d"%(slot+1) if slot>=0 else "点击分配快捷键"
		if kind in [6,7]:effect="耐久 %d%%   "%int(inventory(side).stats(row)[1])+effect
		if kind==9:effect="阅读获得燕麦浓汤配方"
		if kind==4:effect+="    /    可扑灭身上的火"
		lines=[meta_line,effect]
		if kind in S.GUNS:
			lines=[meta_line,"先拖回背包再收藏" if side else effect,"在枪械改造台更换部件" if kind==S.LAUNCHER else "J 房车整备   ·   L 切换色剂"]
		if locker<0 and kind in [6,7]:
			lines=[meta_line,"耐久   %d%%"%int(inventory(side).stats(row)[1]),effect.split("   ",true,1)[1]]
		if lines.size()==2 and FONT.get_string_size(effect,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>211.:
			var split_at=effect.find(" ",int(effect.length()*.4))
			if split_at>0:lines=[meta_line,effect.left(split_at),effect.substr(split_at+1).strip_edges()]
	var model={"title":S.NAMES[kind],"tag":type_name(kind),"tint":UI.GOLD if kind in S.EQUIPMENT else Mint,"rows":lines}
	var bounds=Rect2(origin()+Vector2(583,129),Vector2(257,261))
	if locker<0:
		model.icon=item_icon(kind)
	else:
		# Keep the source and destination cells clear while dragging.
		bounds=Rect2(origin()+Vector2(clampf(pin.x-154.,18.,568.),rect.position.y-145.),Vector2(308,135))
	var aim=2.*(pointer-origin()-rect.get_center())/rect.size
	var key="bag%d_%s"%[side,row[1]]
	sheet.present(key,bounds,aim,model)
	var icon_tex=item_icon(kind)
	if icon_tex:
		var hit=Rect2(origin()+rect.position,rect.size).grow(3.5)
		stamp.present(key,hit,aim,{"tile":icon_tex,"turn":row[2],"tint":model.tint})
	else:stamp.dismiss(true)

func menu_text(pos,text,fs,col):
	popup.draw_string(FONT,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func draw_menu():
	if !menu or picked.is_empty():return
	popup.draw_set_transform(-menu_pos)
	popup.draw_style_box(panel,Rect2(menu_pos,MENU_SIZE))
	menu_text(menu_pos+Vector2(19,29),S.NAMES[picked[0]],17 if S.NAMES[picked[0]].length()<=8 else 14,Mint)
	popup.draw_line(menu_pos+Vector2(14,38),menu_pos+Vector2(175,38),Color("466674"),1)
	if assigning:
		for i in 4:
			var rect=favorite_rect(i)
			var slot=player.life.favorites[i]
			var hot=rect.has_point(pointer-origin())
			popup.draw_style_box(UI.style(Color("3a6668") if hot else UI.TILE,7),rect)
			menu_text(rect.position+Vector2(8,19),str(i+1)+("  已选" if picked[0]==slot else ""),14,UI.GOLD)
			menu_text(rect.position+Vector2(8,42),S.NAMES[slot] if player.life.has_kind(slot) else "未携带",13,Cream)
		return
	var focus=menu_row(pointer-origin())
	for i in 3:
		var at=menu_pos+Vector2(8,43+i*40)
		if focus==i:popup.draw_style_box(UI.style(Color("304e59"),7),Rect2(at,Vector2(174,39)))
		menu_text(at+Vector2(12,26),("拖回背包后收藏" if source else "收藏 · 分配快捷键") if i==0 and picked[0] in S.EQUIPMENT else ["使用","扔掉","取消"][i],17,Color("ffa282") if i==1 else Cream)
		if i==0:
			var kind=picked[0]
			if S.drink(kind):menu_text(at+Vector2(76,25),"饱食 +%d"%S.EFFECT[kind],14,Sub)
			elif kind<5:menu_text(at+Vector2(86,25),("生命" if kind==3 else "饱食")+" +%d"%S.EFFECT[kind],14,Sub)

func draw_drag():
	var pos=pointer-origin()
	var dim=Vector2(player.life.dimensions(picked[0],turn))*tile_size()-Vector2.ONE*4
	var dest=destination(pos)
	var target=pos-(Vector2(anchor)+Vector2.ONE*.5)*tile_size()
	var valid=!dest.is_empty() and dest[2]
	if !dest.is_empty():target=dest[3]
	var tint=Mint if valid else Color("ff8068")
	var rect=Rect2(target,dim)
	box(target-Vector2.ONE*4,dim+Vector2.ONE*8,tint,9)
	draw_item(picked,rect)
	if !valid:draw_rect(rect,Color(tint,.43))

func _draw():
	if !player:return
	if !opened and !closing:
		vitals()
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color(UI.DEEP,.72*smoothstep(0.,.16,age) if UI.motion else .72))
	draw_set_transform(origin())
	draw_style_box(UI.style(Color("937759"),42,Color(UI.GOLD,.6),14),Rect2(-6,-6,906,586))
	box(Vector2.ZERO,Vector2(894,574),UI.DEEP,36)
	draw_style_box(UI.style(UI.INK,18,Color(Mint,.22)),Rect2(24,24,846,526))
	for j in 7:
		draw_line(Vector2(426+j*7,12),Vector2(428+j*7,12),Color("52707a"),3)
	draw_circle(Vector2(401,12),4,Color("587582"))
	txt(Vector2(46,74),"车内储物" if locker>=0 else "随身背包",28)
	txt(Vector2(202,71),"ROADLIGHT    /    08 × 05",15,UI.GOLD)
	var used=0
	for row in player.life.items:used+=player.life.bounds(row).get_area()
	txt(Vector2(598,71),"已用  %02d / 40"%used,16,Mint)
	if Rect2(768,35,96,56).has_point(pointer-origin()):box(Vector2(765,44),Vector2(83,39),UI.TILE,10)
	txt(Vector2(780,70),"关闭 ×",17)
	draw_line(Vector2(44,93),Vector2(850,93),Color("42606a"),1)
	for side in bases().size():
		var inv=inventory(side)
		var base=bases()[side]
		if locker>=0:
			var room=player.car.cabin
			var title={0:"厨台底柜",1:"床下抽屉"}.get(locker,room.LABEL[locker])
			txt(base-Vector2(0,19),"随身背包" if !side else title+"  ·  "+room.QUALITY[room.pieces[locker].grade],20)
			txt(base+Vector2(316,-20),"%02d 件"%inv.items.size(),16,Mint)
		for i in 40:
			var pt=base+Vector2(i%8,i/8)*tile_size()
			box(pt,Vector2.ONE*(tile_size()-4),UI.TILE if !side else Color("1b4046"))
		for row in inv.items:
			var active=source==side and row==picked
			var focused=(hover==[side,row] and picked.is_empty()) or (active and menu)
			if !focused:draw_item(row,item_rect(side,row),false,active and dragging)
	# Draw the highlighted tile last so adjacent items never cover the rim.
	if !hover.is_empty() and picked.is_empty() and !stamp.visible:
		draw_item(hover[1],item_rect(hover[0],hover[1]),true)
	elif menu:
		draw_item(picked,item_rect(source,picked),true)
	if locker<0 and hover.is_empty() and !sheet.visible:
		var life=player.life
		txt(Vector2(610,165),"物资清单",21)
		txt(Vector2(610,205),"%d 件物品"%life.items.size(),18,Mint)
		for i in 1:
			var value=life.hp
			var at=Vector2(610,266+i*67)
			txt(at,"生命     %d / %d"%[ceili(value),int(life.cap())],16,Cream)
			box(at+Vector2(0,12),Vector2(192,6),Navy,3)
			box(at+Vector2(0,12),Vector2(value/90.*192,6),Color("ef786b"),3)
		txt(Vector2(610,394),"节能饱腹  %d 秒"%ceili(life.buff) if life.buff>0 else "烹饪熟练度   %d"%life.ability,15,Mint)
		txt(Vector2(610,423),"留出 3 × 2 格补发发射器" if life.launcher_pending else "点装备收藏 · 长按 Tab 轮盘",15,Sub)
	if !message.is_empty():
		var at=Vector2(44,412) if locker>=0 else Vector2(44,436)
		box(at,Vector2(803 if locker>=0 else 515,38),Navy)
		txt(at+Vector2(13,26),message,16,Color("ffd39d"))
	draw_line(Vector2(44,480),Vector2(850,480),Color("42606a"),1)
	txt(Vector2(46,516),"按住左键 拖放      拖动时 R 旋转      单击 操作菜单      右键 取消      Tab 收起",16,Cream)
	if dragging:draw_drag()
	elif locker<0 and !hover.is_empty():
		txt(Vector2(594,421),"单击操作   /   按住拖动",15,Sub)
