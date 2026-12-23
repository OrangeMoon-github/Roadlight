extends Control
const FONT=preload("res://assets/Roadlight.otf")
const S=preload("res://scripts/Survival.gd")
const Mint=Color("82efd3")
const Cream=Color("fff2d5")
const Navy=Color("10232f")
const Sub=Color("acc4c7")
const GRID=Vector2(54,134)
const TILE=64.
var player
const BINS=[Vector2(44,157),Vector2(468,157)]
const CELL=48.
var locker=-1
var source=0
var picked=[]
var selected=-1
var turn=0
var hover=-1
var dragging=false
var start=Vector2.ZERO
var message=""
var age=0.
var opened=false
signal command(action,cell)

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE

func toggle(value):
	opened=value
	locker=-1
	picked=[]
	selected=-1
	dragging=false
	message=""
	age=0.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if opened else Input.MOUSE_MODE_CAPTURED
	queue_redraw()

func origin():
	return (size-Vector2(894,574))*.5+Vector2(0,80.*(1.-smoothstep(0.,.18,age)))

func update(p,dt):
	player=p
	age+=dt
	if locker>=0:
		if !p.inside or !p.car.cabin.pieces[locker].placed or p.car.cabin.hit(p)!=locker:
			toggle(false)
		elif !picked.is_empty() and !inventory(source).items.has(picked):
			picked=[]
			message="物品已移动"
	if selected>=p.life.items.size():selected=-1
	if opened:hover=tile_at(get_local_mouse_position()-origin())
	queue_redraw()

func tile_at(pos):
	var tile=Vector2i(((pos-GRID)/TILE).floor())
	if !Rect2i(Vector2i.ZERO,S.BAG).has_point(tile):return -1
	return tile.x+tile.y*8

func pick(cell):
	for i in player.life.items.size():
		if player.life.bounds(player.life.items[i]).has_point(Vector2i(cell%8,cell/8)):return i
	return -1

func use_item():
	if selected<0:return
	command.emit("eat",selected)
	selected=-1
	message=""

func place(cell):
	if selected<0 or cell<0:return
	if !player.life.fits([player.life.items[selected][0],cell,turn],selected):
		message="这里放不下"
		return
	command.emit("repack",selected*80+turn*40+cell)
	selected=-1
	message=""

func handle(e):
	if locker>=0:
		handle_storage(e)
		return
	if e is InputEventKey and e.pressed and !e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_TAB,KEY_B:toggle(false)
			KEY_R:
				if selected>=0:turn=1-turn
			KEY_E:use_item()
	if !(e is InputEventMouseButton):return
	var pos=e.position-origin()
	var cell=tile_at(pos)
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		selected=-1
		dragging=false
		message=""
	if e.button_index!=MOUSE_BUTTON_LEFT:return
	if e.pressed:
		if Rect2(781,41,81,52).has_point(pos):
			toggle(false)
			return
		if Rect2(607,382,226,54).has_point(pos):
			use_item()
			return
		if cell<0:return
		if selected>=0:
			place(cell)
			return
		selected=pick(cell)
		if selected>=0:
			turn=player.life.items[selected][2]
			start=pos
			dragging=true
	elif dragging:
		dragging=false
		if start.distance_to(pos)>9:place(cell)

func box(pos,dim,color,r=6):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(r)
	draw_style_box(style,Rect2(pos,dim))

func txt(pos,text,fs=16,col=Cream):
	draw_string(FONT,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func vitals():
	var life=player.life
	var pos=Vector2(26,128)
	box(pos,Vector2(296,92),Color("102833ee"))
	for j in 2:
		var line=pos+Vector2(15,12+j*34)
		var value=life.food if j else life.hp
		var tint=Color("f9bd56") if j else Color("ef786b")
		txt(line+Vector2(0,20),"体力" if j else "生命",14)
		for i in 3:
			var p=line+Vector2(43+i*58,8)
			var locked=!j and i*30>=life.cap()
			box(p,Vector2(55,12),Color("182c34" if locked else "48606a"),2)
			if locked:
				for k in 5:draw_line(p+Vector2(k*10,11),p+Vector2(k*10+8,1),Color("52656a"),2)
			else:box(p,Vector2(55*clampf((value-i*30)/30.,0.,1.),12),tint,2)
		txt(line+Vector2(221,20),"%d/%d"%[ceili(value),90 if j else int(life.cap())],14,tint)
	if life.burning>0.:
		box(pos+Vector2(0,99),Vector2(296,37),Color("993729"))
		txt(pos+Vector2(14,124),"燃烧中 · 用背包里的水灭火",16,Cream)
	elif life.climate<5 or life.climate>36 or life.food<=0.:
		box(pos+Vector2(0,99),Vector2(296,37),Navy)
		txt(pos+Vector2(14,124),"饥饿 · 需要进食" if life.food<=0 else "失温 · 生命流失" if life.climate<5 else "过热 · 体力消耗加快",16,Color("ffab77"))

func icon(kind,c,ink):
	match kind:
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

func _draw():
	if !player:return
	if !opened:
		vitals()
		return
	var life=player.life
	draw_rect(Rect2(Vector2.ZERO,size),Color("071823aa"))
	draw_set_transform(origin())
	box(Vector2(-7,-7),Vector2(908,588),Color("8e8369"),42)
	box(Vector2.ZERO,Vector2(894,574),Color("111e26"),36)
	box(Vector2(24,24),Vector2(846,526),Color("163341"),18)
	draw_circle(Vector2(447,12),4,Color("587582"))
	if locker>=0:
		draw_storage()
		return
	txt(Vector2(54,75),"随身背包",29)
	txt(Vector2(222,73),"ROADLIGHT    /    08 × 05",15,Mint)
	txt(Vector2(783,70),"关闭 ×",17)
	draw_line(Vector2(54,99),Vector2(838,99),Color("42606a"),1)
	for i in 40:
		var pt=GRID+Vector2(i%8,i/8)*TILE
		box(pt,Vector2.ONE*61,Color("294857"))
		draw_circle(pt+Vector2.ONE*30,2,Color("4c6971"))
	for i in life.items.size():
		var row=life.items[i]
		var b=life.bounds(row)
		var pt=GRID+Vector2(b.position)*TILE
		var dim=Vector2(b.size)*TILE-Vector2.ONE*3
		var col=Color(S.COLORS[row[0]])
		box(pt,dim,col.darkened(.57) if selected==i else col)
		icon(row[0],pt+dim*.5,Navy)
		if i==selected:draw_rect(Rect2(pt,dim),Cream,false,3)
	if selected>=0:
		var kind=life.items[selected][0]
		var dim=life.dimensions(kind,turn)
		if hover>=0:
			var valid=life.fits([kind,hover,turn],selected)
			var col=Mint if valid else Color("ff7967")
			var size_px=Vector2(dim)*TILE-Vector2.ONE*4
			var rect=Rect2(GRID+Vector2(hover%8,hover/8)*TILE,size_px)
			rect=rect.intersection(Rect2(GRID,Vector2(512,320)))
			draw_rect(rect,Color(col,.48))
			draw_rect(rect,col,false,3)
		txt(Vector2(608,167),S.NAMES[kind],24)
		txt(Vector2(608,204),"占格   %d × %d"%[dim.x,dim.y],17,Sub)
		txt(Vector2(608,244),("生命" if kind==3 else "体力")+"   +%d"%S.EFFECT[kind],20,Mint)
		if kind==4:txt(Vector2(608,286),"可扑灭身上的火",16,Sub)
		txt(Vector2(608,350),message,15,Color("ffa864"))
		box(Vector2(607,382),Vector2(226,54),Mint)
		txt(Vector2(664,417),"使用  [ E ]",19,Navy)
	else:
		txt(Vector2(608,167),"物资清单",22)
		txt(Vector2(608,209),"%d 件物品"%life.items.size(),18,Mint)
		txt(Vector2(608,271),"生命    %d / %d"%[ceili(life.hp),int(life.cap())])
		txt(Vector2(608,306),"体力    %d / 90"%ceili(life.food))
		txt(Vector2(608,397),"点选物品查看详情",16,Sub)
	txt(Vector2(54,506),"左键 选取或放置     R 旋转     E 使用     右键 取消     Tab 收起平板",17,Sub)

func inventory(side):
	return player.life if side==0 else player.car.cabin.lockers[locker]

func slot_at(pos):
	for side in 2:
		var pt=Vector2i(((pos-BINS[side])/CELL).floor())
		if Rect2i(Vector2i.ZERO,S.BAG).has_point(pt):return [side,pt.x+pt.y*8]
	return []

func can_put(side,cell):
	var dest=inventory(side)
	return dest.fits([picked[0],cell,turn],dest.items.find(picked) if side==source else -1)

func put(side,cell):
	if !can_put(side,cell):
		message="这里放不下"
		return
	command.emit("store",S.command(locker,source,side,picked,cell,turn))
	picked=[]
	message=""
	dragging=false

func handle_storage(e):
	if e is InputEventKey and e.pressed and !e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_TAB,KEY_B:toggle(false)
			KEY_R:turn=1-turn
			KEY_E:
				if picked.is_empty():return
				for i in 40:
					if can_put(1-source,i):
						put(1-source,i)
						return
				message="没有足够空间，试试旋转"
	if !(e is InputEventMouseButton):return
	var pos=e.position-origin()
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		picked=[]
		dragging=false
		message=""
		return
	if e.button_index!=MOUSE_BUTTON_LEFT:return
	var slot=slot_at(pos)
	if !e.pressed:
		if dragging and !slot.is_empty() and !picked.is_empty() and start.distance_to(pos)>9:
			put(slot[0],slot[1])
		dragging=false
		return
	if Rect2(764,35,95,55).has_point(pos):
		toggle(false)
		return
	if slot.is_empty():return
	if !picked.is_empty():
		put(slot[0],slot[1])
		return
	source=slot[0]
	var inv=inventory(source)
	for row in inv.items:
		if inv.bounds(row).has_point(Vector2i(slot[1]%8,slot[1]/8)):
			picked=row.duplicate()
			turn=row[2]
			start=pos
			dragging=true
			message=""
			return

func draw_storage():
	var room=player.car.cabin
	var title={0:"厨台底柜",1:"床下抽屉"}.get(locker,room.LABEL[locker])
	txt(Vector2(46,74),"车内储物",28)
	txt(Vector2(206,71),"ROADLIGHT    /    08 × 05",15,Mint)
	txt(Vector2(780,70),"关闭 ×",17)
	draw_line(Vector2(44,93),Vector2(850,93),Color("42606a"),1)
	var cursor=slot_at(get_local_mouse_position()-origin())
	for side in 2:
		var inv=inventory(side)
		var base=BINS[side]
		txt(base-Vector2(0,19),"随身背包" if !side else title+"  ·  "+room.QUALITY[room.pieces[locker].grade],20)
		txt(base+Vector2(316,-20),"%02d 件"%inv.items.size(),16,Mint)
		for i in 40:
			var pt=base+Vector2(i%8,i/8)*CELL
			box(pt,Vector2.ONE*(CELL-3),Color("294857" if !side else "285252"))
			draw_circle(pt+Vector2.ONE*22,2,Color("597678"))
		for row in inv.items:
			var rect=inv.bounds(row)
			var pt=base+Vector2(rect.position)*CELL
			var dim=Vector2(rect.size)*CELL-Vector2.ONE*3
			var color=Color(S.COLORS[row[0]])
			var active=source==side and picked==row
			box(pt,dim,color.darkened(.47) if active else color)
			icon(row[0],pt+dim*.5,Navy)
			if active:draw_rect(Rect2(pt,dim),Cream,false,2)
	if !picked.is_empty():
		var dim=player.life.dimensions(picked[0],turn)
		txt(Vector2(46,449),"%s    /    %d × %d"%[S.NAMES[picked[0]],dim.x,dim.y],20,Mint)
		if !cursor.is_empty():
			var side=cursor[0]
			var cell=cursor[1]
			var c=Mint if can_put(side,cell) else Color("ff7967")
			var rect=Rect2(BINS[side]+Vector2(cell%8,cell/8)*CELL,Vector2(dim)*CELL-Vector2.ONE*3)
			rect=rect.intersection(Rect2(BINS[side],Vector2(S.BAG)*CELL))
			draw_rect(rect,Color(c,.4))
			draw_rect(rect,c,false,3)
	else:txt(Vector2(46,449),"选择物品后，放到任一侧的空格",17,Sub)
	txt(Vector2(468,449),message,17,Color("ffb763"))
	draw_line(Vector2(44,474),Vector2(850,474),Color("42606a"),1)
	txt(Vector2(46,515),"左键 选取或拖放      R 旋转      E 快速存取      右键 取消      Tab 收起平板",17,Cream)
