extends Control
## Roadlight's shared surface. The drawing moves, the parent's hit area never does.
const TYPE=preload("res://assets/Roadlight.otf")
const COAT=preload("res://shaders/road_ui.gdshader")
const INK=Color("0b202b")
const DEEP=Color("081922")
const PAPER=Color("fff3d9")
const SUB=Color("afc9cc")
const MINT=Color("83ebce")
const GOLD=Color("ffc264")
const ALERT=Color("ff856b")
const TILE=Color("1b3945")
const INSET=Color("112c37")
const PREFS="user://road_ui.cfg"
static var motion=true
static var loaded=false
var face=ShaderMaterial.new()
var letters=ShaderMaterial.new()
var copy_layer=Control.new()
var data={}
var card_id=""
var tracking=true
var cursor=Vector2.ZERO
var target=Vector2.ZERO
var lean=Vector2.ZERO
var velocity=Vector2.ZERO
var glow=0.
var strength=1.
var light=0.
var accent=MINT
var dim=Vector2.ZERO
var fading=false
var press=0.
var entrance:Tween
var host:Control

static func preferences():
	if loaded:return
	loaded=true
	var cfg=ConfigFile.new()
	if cfg.load(PREFS)==OK:motion=bool(cfg.get_value("display","motion",true))

static func change_motion():
	motion=!motion
	var cfg=ConfigFile.new()
	cfg.set_value("display","motion",motion)
	cfg.save(PREFS)

static func style(fill:Color,r:=9,edge:=Color.TRANSPARENT,depth:=0):
	var b=StyleBoxFlat.new()
	b.bg_color=fill
	b.set_corner_radius_all(r)
	if edge.a>0.:
		b.border_color=edge
		b.set_border_width_all(1)
	if depth:
		b.shadow_size=depth
		b.shadow_color=Color(DEEP,.4)
		b.shadow_offset=Vector2(0,3)
	return b

static func enter(node:Control,zoom:=.974):
	if node.has_meta("road_intro"):node.get_meta("road_intro").kill()
	node.pivot_offset=node.size*.5
	node.scale=Vector2.ONE
	node.modulate.a=1.
	if !motion or !node.is_visible_in_tree():return
	var tw=node.create_tween().set_parallel()
	node.set_meta("road_intro",tw)
	node.scale=Vector2.ONE*zoom
	node.modulate.a=0.
	tw.tween_property(node,"modulate:a",1.,.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node,"scale",Vector2.ONE,.27).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# Closing releases input immediately, while the outgoing controls stay drawn.
# Each window owns a reversible tween, even while the simulation is paused.
static func _lock_input(node:Control,lock:bool):
	var key="exit_filter_"+str(node.get_instance_id())
	for child in node.find_children("*","Control",true,false):
		if lock and child.mouse_filter!=Control.MOUSE_FILTER_IGNORE:
			child.set_meta(key,child.mouse_filter)
			child.mouse_filter=Control.MOUSE_FILTER_IGNORE
			if child.has_focus():child.release_focus()
		elif !lock and child.has_meta(key):
			child.mouse_filter=child.get_meta(key)
			child.remove_meta(key)

static func window(node:Control,on:bool,zoom:=.90,instant:=false):
	var reversing=node.get_meta("exiting",false)
	if !instant and on==node.visible and !reversing:return
	if reversing and !on and !instant:return
	for key in ["road_intro","window_tween"]:
		if node.has_meta(key):
			node.get_meta(key).kill()
			node.remove_meta(key)
	if reversing:_lock_input(node,false)
	node.set_meta("exiting",false)
	var reset=func():
		node.modulate.a=1.
		node.scale=Vector2.ONE
	if instant or !motion or !node.is_inside_tree() or (!on and !node.is_visible_in_tree()):
		node.visible=on
		reset.call()
		return
	node.pivot_offset=node.size*Vector2(.5,.54)
	var t=node.create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	node.set_meta("window_tween",t)
	if on:
		node.show()
		if !reversing:
			node.modulate.a=0.
			node.scale=Vector2(zoom,zoom*.96)
		t.tween_property(node,"modulate:a",1.,.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(node,"scale",Vector2.ONE,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		node.set_meta("exiting",true)
		_lock_input(node,true)
		t.tween_property(node,"scale",Vector2(zoom,zoom*.965),.145).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(node,"modulate:a",0.,.125).set_delay(.02).set_trans(Tween.TRANS_SINE)
		t.chain().tween_callback(func():
			node.hide()
			_lock_input(node,false)
			node.set_meta("exiting",false)
			reset.call())

static func appear(node:Control,zoom:=.974):
	node.visibility_changed.connect(func():
		if node.is_visible_in_tree():enter(node,zoom))

static func button(b:Button,hot:=false):
	var fill=GOLD if hot else TILE
	var txt=INK if hot else PAPER
	b.add_theme_font_override("font",TYPE)
	b.add_theme_stylebox_override("normal",style(fill,9,Color(PAPER,.32) if hot else Color(MINT,.14)))
	b.add_theme_stylebox_override("hover",style(Color("ffda8c") if hot else Color("295464"),9,Color(PAPER,.6) if hot else Color(MINT,.68),4))
	b.add_theme_stylebox_override("pressed",style(Color("eb9c47") if hot else Color("296460"),9,Color(MINT,.55)))
	b.add_theme_stylebox_override("disabled",style(INSET,9))
	b.add_theme_color_override("font_disabled_color",Color("92aeb3"))
	var ring=style(Color.TRANSPARENT,9,Color(PAPER,.8))
	ring.draw_center=false
	b.add_theme_stylebox_override("focus",ring)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(state,txt)
	if b.has_meta("road_button"):return
	b.set_meta("road_button",true)
	# Animate the style margins rather than scaling the clickable rect.
	var over=func(value):
		if !motion or b.disabled:
			for state in ["normal","hover","pressed"]:b.get_theme_stylebox(state).set_expand_margin_all(0.)
			return
		if b.has_meta("road_roll"):b.get_meta("road_roll").kill()
		var tw=b.create_tween()
		b.set_meta("road_roll",tw)
		tw.tween_method(func(x):
			b.set_meta("road_size",x)
			for state in ["normal","hover","pressed"]:
				b.get_theme_stylebox(state).set_expand_margin_all(x),float(b.get_meta("road_size",0.)),float(value),.115).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	b.mouse_entered.connect(over.bind(1.7))
	b.mouse_exited.connect(over.bind(0.))
	b.button_down.connect(over.bind(-1.5))
	b.button_up.connect(func():over.call(1. if b.is_hovered() else 0.))

static func skin(node:Control,col:=INK,tint:=MINT,weight:=.32,r:=14.):
	var sheet=new()
	sheet.host=node
	sheet.strength=weight
	if node is Panel:node.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	node.add_child(sheet)
	node.move_child(sheet,0)
	sheet.set_surface(col,tint,r)
	sheet.fit(node.size)
	node.resized.connect(func():sheet.fit(node.size))
	return sheet

func _ready():
	preferences()
	mouse_filter=MOUSE_FILTER_IGNORE
	face.shader=COAT
	letters.shader=COAT
	letters.set_shader_parameter("lettering",true)
	material=face
	add_child(copy_layer)
	copy_layer.mouse_filter=MOUSE_FILTER_IGNORE
	copy_layer.material=letters
	copy_layer.draw.connect(_paint)
	if !host:hide()

func set_surface(col:Color,tint:Color,r:=14.):
	accent=tint
	face.set_shader_parameter("ink",col)
	face.set_shader_parameter("accent",accent)
	face.set_shader_parameter("curve",r)

func fit(bounds:Vector2):
	if dim==bounds:return
	dim=bounds
	size=dim
	pivot_offset=dim*.5
	for layer in [face,letters]:layer.set_shader_parameter("extent",dim)
	queue_redraw()

func _draw():
	if dim.x>0 and dim.y>0:draw_rect(Rect2(Vector2.ZERO,dim).grow(18.),Color.WHITE)

func _process(dt):
	if !is_visible_in_tree() or dim.x<1. or dim.y<1.:return
	if tracking and strength==0. and glow==0. and lean==Vector2.ZERO:return
	if tracking:
		var mouse=get_local_mouse_position()
		var d=mouse.clamp(Vector2.ZERO,dim).distance_to(mouse)
		light=(1.-smoothstep(0.,78.,d)) if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED else 0.
		target=(2.*mouse/dim-Vector2.ONE).clamp(-Vector2.ONE,Vector2.ONE)*light
	var want=target*strength if motion else Vector2.ZERO
	var light_goal=light if motion else 0.
	var down=tracking and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var pressure=light*strength if down and motion else 0.
	if lean.distance_squared_to(want)<.0000001 and velocity.length_squared()<.00001 and cursor.distance_squared_to(target)<.0000001 and absf(glow-light_goal)<.0001 and absf(press-pressure)<.0001:return
	# Analytic critically damped spring. A separate, faster contact drives the ink.
	var t=minf(dt,.08)
	var e=lean-want
	var v=velocity+e*24.
	var decay=exp(-24.*t)
	lean=want+(e+v*t)*decay
	velocity=(velocity-24.*v*t)*decay
	cursor=cursor.lerp(target,1.-exp(-t*32.))
	glow=lerpf(glow,light_goal,1.-exp(-t*17.))
	press=lerpf(press,pressure,1.-exp(-t*25.))
	for layer in [face,letters]:
		layer.set_shader_parameter("lean",lean)
		layer.set_shader_parameter("press",press)
	face.set_shader_parameter("contact",cursor)
	face.set_shader_parameter("energy",glow)

func present(key:String,rect:Rect2,aim:Vector2,content:Dictionary):
	tracking=false
	var changed=key!=card_id or fading or !visible
	var dirty=changed or data!=content or rect.size!=dim
	data=content
	card_id=key
	fading=false
	position=rect.position.round()
	fit(rect.size)
	target=aim.clamp(-Vector2.ONE,Vector2.ONE)
	light=1.
	if changed or accent!=data.tint:set_surface(INK,data.tint,13.)
	if changed:
		if entrance:entrance.kill()
		show()
		enter(self,.925)
	if dirty:copy_layer.queue_redraw()

func under_pointer(key:String,rect:Rect2,content:Dictionary,mouse:Vector2):
	var distance=mouse.clamp(rect.position,rect.end).distance_to(mouse)
	var weight=1.-smoothstep(0.,92.,distance)
	present(key,rect,((mouse-rect.get_center())*2./rect.size).clamp(-Vector2.ONE,Vector2.ONE)*weight,content)
	light=weight

func dismiss(immediate:=false):
	if !visible:return
	if immediate or !motion:
		if entrance:entrance.kill()
		hide()
		return
	if fading:return
	fading=true
	if has_meta("road_intro"):get_meta("road_intro").kill()
	light=0.
	target=Vector2.ZERO
	entrance=create_tween()
	entrance.tween_property(self,"modulate:a",0.,.115)
	entrance.parallel().tween_property(self,"scale",Vector2.ONE*.96,.115)
	entrance.tween_callback(hide)

func text(at:Vector2,s:String,fs:int,color:Color,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT):
	while fs>12 and TYPE.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:fs-=1
	copy_layer.draw_string(TYPE,at,s,align,width,fs,color)

func _paint():
	if data.is_empty():return
	if data.has("tile"):
		var r=Rect2(Vector2.ZERO,dim)
		var border=style(Color.TRANSPARENT,9,accent)
		border.draw_center=false
		border.set_border_width_all(3)
		copy_layer.draw_style_box(border,r)
		var turn=int(data.turn)%2
		var d=Vector2(dim.y,dim.x) if turn else dim
		copy_layer.draw_set_transform(r.get_center(),PI*.5*turn)
		copy_layer.draw_texture_rect(data.tile,Rect2(-d*.5,d).grow(-4.),false)
		copy_layer.draw_set_transform(Vector2.ZERO)
		return
	var w=dim.x
	var tag=str(data.get("tag",""))
	var bw=TYPE.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+20
	var pad=18.
	var gap=w-pad*2.
	copy_layer.draw_style_box(style(accent,2),Rect2(0,16,4,23))
	text(Vector2(pad,34),data.title,21,PAPER,gap-bw-6)
	copy_layer.draw_style_box(style(Color(accent,.13),6,Color(accent,.31)),Rect2(w-pad-bw,14,bw,25))
	text(Vector2(w-pad-bw,32),tag,14,accent,bw,HORIZONTAL_ALIGNMENT_CENTER)
	copy_layer.draw_line(Vector2(pad,49),Vector2(w-pad,49),Color(accent,.28))
	var lift=0.
	if data.has("icon"):
		lift=112.
		var art=data.icon
		copy_layer.draw_style_box(style(Color(DEEP,.58),9,Color(accent,.14)),Rect2(pad,61,gap,98))
		if art:
			var scale_factor=82./maxf(art.get_width(),art.get_height())
			var extent=art.get_size()*scale_factor
			copy_layer.draw_texture_rect(art,Rect2(Vector2(w*.5,110)-extent*.5,extent),false)
		else:
			text(Vector2(pad,118),data.tag,18,accent,gap,HORIZONTAL_ALIGNMENT_CENTER)
		for i in 3:
			copy_layer.draw_line(Vector2(w-33,77+i*6),Vector2(w-25,77+i*6),Color(accent,.6),2)
	var rows=data.rows
	for i in rows.size():
		var line=rows[i]
		var y=71.+i*23.+lift
		var last=i==rows.size()-1
		if last and data.get("action",false):
			copy_layer.draw_style_box(style(Color(accent,.12),6),Rect2(pad-5,y-18,gap+10,26))
		text(Vector2(pad,y),str(line),15,accent if last and data.get("action",false) else SUB if i==0 else PAPER,gap)
	if data.has("hp"):
		var y=dim.y-30
		var hp=data.hp
		var tint=MINT if hp>55 else GOLD if hp>25 else ALERT
		text(Vector2(pad,y),data.get("caption","耐久"),14,SUB,gap*.55)
		text(Vector2(w-pad-gap*.45,y),"%d / 100"%hp,15,tint,gap*.45,HORIZONTAL_ALIGNMENT_RIGHT)
		for row in [[100,Color("35505b")],[data.get("trail",hp),ALERT],[data.get("shown",hp),tint]]:
			if row[0]>0:copy_layer.draw_style_box(style(row[1],3),Rect2(pad,y+10,gap*row[0]*.01,6))
