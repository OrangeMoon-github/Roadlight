extends Control
# Screen-space labels, projected from the actual cargo bounds each frame.
# Loose IDs are nonnegative. Mounted IDs encode their anchor as -1 - index.
const G=preload("res://scripts/Geo.gd")
const Cargo=preload("res://scripts/CargoSystem.gd")
const FONT=preload("res://assets/Roadlight.otf")
const CREAM=Color("fff6dc")
const SUB=Color("b4ccd1")
const INK=Color("0b202b")
const LOSS=Color("ff855a")
const LIFE=1.6
var cabin_focus=-1
var focus=null
var card={}
var control_tip={}
var hits={}
var bars=[]
var panel=card_style()

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE

static func card_style():
	var style=StyleBoxFlat.new()
	style.bg_color=Color("0a222ef5")
	style.set_corner_radius_all(9)
	style.border_color=Color("89bdc24d")
	style.set_border_width_all(1)
	style.shadow_size=5
	style.shadow_color=Color("08172048")
	style.shadow_offset=Vector2(0,3)
	return style

func clear():
	cabin_focus=-1
	focus=null
	control_tip={}
	card={}
	bars.clear()
	hits.clear()
	queue_redraw()

func damage(id,k,at,previous,current):
	if current>=previous:return
	var start=previous
	if hits.has(id) and hits[id].kind==k:
		start=maxf(start,trail(hits[id]))
	hits[id]={"kind":k,"at":at,"from":start,"hp":current,"loss":previous-current,"age":0.}

func trail(hit):
	return lerpf(float(hit.from),float(hit.hp),smoothstep(.14,.69,hit.age))

func resolve(id,cargo,grid):
	if id<0:return grid.installed.get(-1-id)
	return cargo.goods.get(id)

func kind_of(id,body,grid):
	return grid.loads[-1-id].kind if id<0 else body.get_meta("kind")

func unobstructed(camera,point,body):
	var q=PhysicsRayQueryParameters3D.create(camera.global_position,point,G.INTERACT_MASK)
	var hit=camera.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider==body

func target(camera,p,cargo,grid,key):
	if p.held in cargo.goods:
		var held=cargo.goods[p.held]
		if unobstructed(camera,held.global_position,held):return p.held
		return null
	if key!="" or p.driving():return null
	var i=grid.pointed_load(p)
	if i>=0:
		return -1-i
	var origin=camera.global_position
	var q=PhysicsRayQueryParameters3D.create(origin,origin-camera.global_basis.z*8.5,G.INTERACT_MASK)
	var hit=camera.get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.has_meta("cid"):
		var id=hit.collider.get_meta("cid")
		if cargo.goods.get(id)==hit.collider:return id
	return null

# Project all corners so a tumbling box never spins its text or covers it.
func anchor(camera,at,body,k):
	if camera.is_position_behind(at):return null
	var pos=camera.unproject_position(at)
	if !Rect2(Vector2.ZERO,size).has_point(pos):return null
	var dim=Cargo.dimensions(k)
	var bounds=AABB(-dim*.5,dim)
	var basis=body.global_basis if body else Basis.IDENTITY
	for i in 8:
		var corner=at+basis*bounds.get_endpoint(i)
		if !camera.is_position_behind(corner):
			pos.y=minf(pos.y,camera.unproject_position(corner).y)
	return pos

func control_label(camera,car,control):
	if control.is_empty() or control.key=="leave":return {}
	var key=control.key
	var point=car.to_global(control.p)
	if camera.is_position_behind(point):return {}
	var text=car.LABELS[key]
	var lit=false
	if key=="seat":
		text+="   /   "+("有人" if car.driver else "空闲")
	elif key=="lamp" or key in ["side","rear"]:
		lit=car.headlights if key=="lamp" else car.opened[0 if key=="side" else 1]
		text+="   /   "+("已开启" if lit else "已关闭")
	elif key in ["interior","fan"]:
		var d=car.cabin.pieces[2 if key=="interior" else 3]
		lit=d.on
		text+="   /   "+("未安装" if !d.placed else "已开启" if lit else "缺油" if key=="fan" and GameState.fuel<=0 else "已关闭")
	elif key=="horn":
		lit=car.horn_time>0.
	if key in car.get_parent().utility.KEYS and control.p.z< -2.:text=car.LABELS[key]+"  →  "+car.get_parent().utility.targets(key)
	var pt=camera.unproject_position(point)
	pt.y-=clampf(control.r*size.y*.65/camera.global_position.distance_to(point),20.,124.)
	var width=FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+45.
	var rect=Rect2(clampf(pt.x-width*.5,8.,size.x-width-8.),maxf(10.,pt.y-56.),width,36.)
	# Leave the dash speed readout clear, even while the driver looks down.
	if control.key in car.cockpit.KEYS and control.p.z< -2.:
		var meter_pos=camera.unproject_position(car.km.global_position)
		var right=camera.unproject_position(car.km.global_position+car.global_basis.x*.74)
		var gap=absf(right.x-meter_pos.x)+12.
		if absf(pt.x-meter_pos.x)<gap+width*.5:
			rect.position.x=clampf(meter_pos.x-gap-width if pt.x<meter_pos.x else meter_pos.x+gap,8.,size.x-width-8.)
	return {"text":text,"lit":lit,"rect":rect,"tip":pt}

func furniture_card(camera,cabin,k,p):
	var d=cabin.pieces[k]
	var box=cabin.bounds(k,d.pos)
	# Use the visible face for very close objects and ceiling fittings.
	var origin=cabin.to_local(camera.global_position)
	var ray=cabin.global_basis.inverse()*(-camera.global_basis.z)
	var point=box.intersects_segment(origin,origin+ray*3.5)
	if point==null:point=box.get_center()
	var pin=camera.unproject_position(cabin.to_global(point))
	var top=box.get_center()+Vector3.UP*box.size.y*.5
	var world_top=cabin.to_global(top)
	if !camera.is_position_behind(world_top):
		var label_anchor=camera.unproject_position(world_top)
		if label_anchor.y>154. and label_anchor.y<pin.y:
			pin=label_anchor
	var info=cabin.inspect_piece(k)
	if p.hammer:info.rows.append("长按左键 拆卸")
	elif p.gear==cabin.car.rig.WELD:info.rows.append("长按左键 维修" if d.hp<cabin.def_of(k).hp else "无需维修")
	else:
		var verb=cabin.interaction(p,k) if d.hp else ""
		var extra="左键 床下储物    " if cabin.def_of(k).get("interact","")=="sleep" and cabin.def_of(k).has("locker") else ""
		info.rows.append(("E "+verb+"    " if verb else "")+extra+"H 拆装    V 维修")
	var dim=Vector2(328.,59.+info.rows.size()*23.)
	var pos=pin-Vector2(dim.x*.5,dim.y+18.)
	if pos.y<68.:
		pos=Vector2(pin.x+58. if pin.x<size.x*.5 else pin.x-dim.x-58.,pin.y-dim.y*.5)
	pos=pos.clamp(Vector2(12,65),size-dim-Vector2(12,85))
	if pos.x<320. and pos.y<235. and size.x>700.:pos.x=326.
	return {"fixture":info,"rect":Rect2(pos,dim),"tip":pin}

func tire_card(camera,unit):
	var top=unit.hub.global_position+Vector3.UP*.52+unit.hub.global_basis.x*signf(unit.mount.x)*.162
	var pin=camera.unproject_position(top)
	var pos=Vector2(clampf(pin.x-142.,14.,size.x-298.),pin.y-163.)
	if pos.y<76. or (pos.x<330. and pos.y<276.):
		pin=camera.unproject_position(unit.hub.global_position)
		pos=Vector2(pin.x-344. if pin.x>size.x*.56 else pin.x+60.,maxf(80.,pin.y-148.))
		pos.x=clampf(pos.x,14.,size.x-298.)
	return {"tire":unit.inspect(),"rect":Rect2(pos,Vector2(284,135)),"tip":pin}

func update_view(camera,p,cargo,grid,control,dt):
	var occupied=[]
	cargo.muted_markers.clear()
	bars.clear()
	card={}
	cabin_focus=-1
	var can_inspect=p.held<0 and !p.sleeping and p.climb==0. and p.plan<0
	if can_inspect and (control.is_empty() or p.hammer):
		cabin_focus=p.car.cabin.hit(p)
	control_tip=control_label(camera,p.car,control) if can_inspect and !p.hammer else {}
	if !control_tip.is_empty():occupied.append(control_tip.rect)
	focus=null
	var unit=p.car.wheel_target(camera) if !p.inside and can_inspect and control.is_empty() else null
	if unit:
		card=tire_card(camera,unit)
		occupied.append(card.rect.grow(10))
	elif cabin_focus>=0 and cabin_focus<p.car.cabin.pieces.size():
		card=furniture_card(camera,p.car.cabin,cabin_focus,p)
		occupied.append(card.rect.grow(10))
	elif cabin_focus<0 and !p.hammer and !p.sleeping and p.climb==0.:
		focus=target(camera,p,cargo,grid,control.get("key",""))
	if focus!=null:
		var body=resolve(focus,cargo,grid)
		var k=kind_of(focus,body,grid)
		var pt=anchor(camera,body.global_position,body,k)
		if pt!=null:
			var d=Cargo.TYPES[k]
			var hp=grid.loads[-1-focus].hp if focus<0 else body.hp
			var turn=grid.loads[-1-focus].turn if focus<0 else p.turn if p.held==focus else 0
			var footprint=grid.size_of(k,turn)
			var extra=Array(d.traits)
			if Cargo.Packing.is_package(k):
				var part=p.car.cabin.pieces[Cargo.Packing.piece_id(k)]
				extra.push_front("家具耐久  %d / %d"%[part.hp,p.car.cabin.def_of(Cargo.Packing.piece_id(k)).hp])
			else:extra.push_front(preload("res://scripts/Furnishing.gd").temperature_label(d.temperature))
			var h=110+extra.size()*21
			var center=clampf(pt.x,142.,size.x-142.)
			var rect=Rect2(center-128.,maxf(68.,pt.y-h-23.),256.,h)
			if rect.end.y>pt.y-4.:
				rect.position.x=clampf(pt.x+82.,12.,size.x-268.)
			# Keep the label clear of navigation, health and heat warnings.
			if rect.position.x<336. and rect.position.y<275.:
				rect.position.x=336.
			if p.held==focus and grid.area.visible:
				rect.position.y=minf(rect.position.y,88.)
			card={"rect":rect,"tip":pt,"kind":k,"hp":hp,"extra":extra,"footprint":footprint}
			occupied.append(rect.grow(10))
			cargo.muted_markers[focus]=true
	for id in hits.keys():
		var hit=hits[id]
		hit.age+=dt
		var body=resolve(id,cargo,grid) if hit.hp>0 else null
		if hit.age>=LIFE or (hit.hp>0 and (!body or kind_of(id,body,grid)!=hit.kind)):
			hits.erase(id)
			continue
		if id==focus and !card.is_empty():continue
		if body:hit.at=body.global_position
		if camera.global_position.distance_squared_to(hit.at)>24.*24.:continue
		var pt=anchor(camera,hit.at,body,hit.kind)
		if pt==null or !unobstructed(camera,hit.at,body):continue
		var box=bar_rect(pt,occupied)
		if box==null:continue
		occupied.append(box.grow(3.))
		bars.append({"rect":box,"hit":hit})
		cargo.muted_markers[id]=true
	queue_redraw()

# Prefer the position directly above the item. Nudge a small bar around
# a nearby label, avoiding large displacements that could imply another load.
func bar_rect(pt,occupied):
	for dy in [0,35,70]:
		for dx in [0,-24,24,-48,48,-72,72]:
			var box=Rect2(clampf(pt.x-74.+dx,8.,size.x-156.),maxf(8.,pt.y-41.-dy),148.,29.)
			var available=true
			for used in occupied:
				if box.intersects(used):
					available=false
					break
			if available:return box
	return null

func words(pos,content,pixels,color,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(FONT,pos.round(),content,align,width,pixels,color)

func meter(pos,width,hp,hit,opacity=1.):
	var shown=float(hp)
	var after=shown
	if hit:
		shown=lerpf(float(hit.from),float(hit.hp),smoothstep(0.,.19,hit.age))
		after=trail(hit)
	var c=Color("65e6c4") if hp>55 else Color("ffc653") if hp>25 else Color("ff7353")
	draw_rect(Rect2(pos,Vector2(width,7)),Color(Color("354e5a"),opacity))
	draw_rect(Rect2(pos,Vector2(width*after*.01,7)),Color(LOSS,opacity))
	draw_rect(Rect2(pos,Vector2(width*shown*.01,7)),Color(c,opacity))
	for i in range(1,10):
		draw_rect(Rect2(pos+Vector2(roundf(width*.1*i),0),Vector2(2,7)),Color(INK,opacity))

func _draw():
	for item in bars:
		var hit=item.hit
		var alpha=1.-smoothstep(1.08,LIFE,hit.age)
		var pos=item.rect.position.round()
		draw_rect(Rect2(pos,item.rect.size),Color(INK,.93*alpha))
		meter(pos+Vector2(9,11),91,hit.hp,hit,alpha)
		words(pos+Vector2(104,20),"-%d"%hit.loss,15,Color(LOSS,alpha),37,HORIZONTAL_ALIGNMENT_RIGHT)
	if !control_tip.is_empty():
		var rect=control_tip.rect
		var pin=control_tip.tip
		var tint=Color("ffbd63") if control_tip.lit else Color("83e9d3")
		draw_line(Vector2(clampf(pin.x,rect.position.x+12.,rect.end.x-12.),rect.end.y),pin,tint,1.5,true)
		draw_circle(pin,3.,tint)
		draw_style_box(panel,rect)
		draw_circle(rect.position+Vector2(16,18),4,tint)
		words(rect.position+Vector2(29,24),control_tip.text,16,CREAM)
	if card.is_empty():return
	var pos=card.rect.position.round()
	var c=Color("82efd3") if card.has("fixture") or card.has("tire") else Cargo.TYPES[card.kind].color.lightened(.17)
	if card.has("fixture"):c=card.fixture.tint
	var pin=card.tip.round()-Vector2(0,4)
	if pin.y>card.rect.end.y or card.has("fixture") or card.has("tire"):
		var edge=pin.clamp(pos,card.rect.end)
		draw_line(edge,pin,c,1.75,true)
		draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-5),pin+Vector2(5,0),pin+Vector2(0,5),pin-Vector2(5,0)]),c)
	draw_style_box(panel,Rect2(pos,card.rect.size))
	draw_rect(Rect2(pos+Vector2(0,14),Vector2(4,24)),c)
	if card.has("tire"):
		var t=card.tire
		words(pos+Vector2(16,31),t.title,21,CREAM)
		words(pos+Vector2(184,30),"品质  "+t.grade,15,c,84,HORIZONTAL_ALIGNMENT_RIGHT)
		words(pos+Vector2(16,56),"车辆部件    /    "+t.position+"    /    "+t.state,15,SUB)
		words(pos+Vector2(16,80),"悬挂  %s   %d cm"%[t.stroke,t.cm],16,c)
		words(pos+Vector2(16,107),"耐久",15,CREAM)
		words(pos+Vector2(164,107),"%d / 100"%t.hp,15,CREAM,104,HORIZONTAL_ALIGNMENT_RIGHT)
		meter(pos+Vector2(16,116),252,t.hp,null)
		return
	if card.has("fixture"):
		var f=card.fixture
		words(pos+Vector2(16,31),f.title,21,CREAM)
		words(pos+Vector2(218,30),"品质  "+f.grade,15,c,92,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_line(pos+Vector2(16,42),pos+Vector2(310,42),Color(c,.45))
		for i in f.rows.size():
			words(pos+Vector2(16,64+i*23),f.rows[i],15,c if i==f.rows.size()-1 else SUB if !i else CREAM,300)
		return
	var d=Cargo.TYPES[card.kind]
	var hit=hits.get(focus)
	words(pos+Vector2(16,31),d.title,21,CREAM)
	words(pos+Vector2(142,29),d.category,15,c,98,HORIZONTAL_ALIGNMENT_RIGHT)
	if card.kind>=3:
		words(pos+Vector2(16,54),"占格 %d×%d   ·   保留货物"%[card.footprint.x,card.footprint.y],14,SUB)
	else:words(pos+Vector2(16,54),"占格 %d×%d    /    压油 %d L"%[card.footprint.x,card.footprint.y,d.liters],14,SUB)
	words(pos+Vector2(166,54),"$ %d"%d.value,16,Color("ffca67"),74,HORIZONTAL_ALIGNMENT_RIGHT)
	var y=54
	for line in card.extra:
		y+=21
		words(pos+Vector2(16,y),line,14,c,225)
	words(pos+Vector2(16,y+25),"包装保护" if Cargo.Packing.is_package(card.kind) else "耐久",15,CREAM)
	if hit and hit.age<1.1:words(pos+Vector2(60,y+25),"-%d"%hit.loss,15,LOSS)
	words(pos+Vector2(150,y+25),"%d / 100"%card.hp,15,CREAM,90,HORIZONTAL_ALIGNMENT_RIGHT)
	meter(pos+Vector2(16,y+34),224,card.hp,hit)
