extends Control
const UI=preload("res://scripts/RoadUI.gd")
## Local work order. Nothing reaches the equipped model or disk before Apply.
const Parts=preload("res://scripts/WeaponParts.gd")
const Model=preload("res://scripts/WeaponModel.gd")
const FONT=preload("res://assets/Roadlight.otf")
const GOLD=UI.GOLD
const IVORY=UI.PAPER
const MINT=UI.MINT
const MUTED=UI.SUB
const PRESETS=[
	["林间巡游",["barrel_pump","body_pressure","mag_tube","survey","walnut","heavy","quay"]],
	["弹跳派对",["barrel_multi","body_auto","mag_drum","reflex","spring","rubber","rust"]],
	["黏薯快递",["barrel_single","body_auto","mag_tube","reflex","bare","mash","night"]],
	["薯条暴雨",["barrel_multi","body_single","mag_drum","reflex","spring","rubber","rust","fries"]],
	["冰盐脆皮",["barrel_single","body_auto","mag_tube","iron","walnut","mash","night","brine"]],
	["汽鸣风箱",["barrel_pump","bellows","mag_tube","reflex","spring","heavy","quay","kettle"]],
	["雷邮弧弩",["arc","body_auto","mag_cell","iris","spring","plain","night","open"]],
	["潮汐打捞",["tide","body_pressure","mag_tube","reflex","walnut","heavy","quay","brine"]]
]
signal confirmed
signal canceled
var source={}
var draft={}
var category=0
var tabs=[]
var choices=[]
var metrics=[]
var title
var info
var status
var mount:Node3D
var model:Node3D
var viewport:SubViewport
var preview:SubViewportContainer
var turn=1.19
var tilt=.205
var split=false
var explode
var apply_btn

func _box(x,y,w,h,col):
	var q=Panel.new()
	add_child(q)
	q.position=Vector2(x,y)
	q.size=Vector2(w,h)
	q.mouse_filter=MOUSE_FILTER_IGNORE
	UI.skin(q,Color(col),UI.MINT if x else UI.GOLD,.38 if x else .05,13.)
	return q

func _text(t,x,y,w,h,pt,col,align=0):
	var q=Label.new()
	add_child(q)
	q.position=Vector2(x,y)
	q.size=Vector2(w,h)
	q.text=t
	q.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	q.horizontal_alignment=align
	q.mouse_filter=MOUSE_FILTER_IGNORE
	q.add_theme_font_override("font",FONT)
	q.add_theme_font_size_override("font_size",pt)
	q.add_theme_color_override("font_color",Color(col))
	return q

func _button(t,x,y,w,h,fn:Callable):
	var q=Button.new()
	add_child(q)
	q.position=Vector2(x,y)
	q.size=Vector2(w,h)
	q.text=t
	q.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	q.focus_mode=FOCUS_NONE
	q.add_theme_font_override("font",FONT)
	q.add_theme_font_size_override("font_size",16)
	q.pressed.connect(fn)
	_select(q,false)
	return q

func _select(q,yes):
	if q.has_meta("lit") and q.get_meta("lit")==yes:return
	q.set_meta("lit",yes)
	UI.button(q,yes)

func _ready():
	_box(0,0,1120,634,UI.INK)
	title=_text("",28,9,640,54,27,IVORY)
	_text("ROADLIGHT    /    FIELD  WORKS     08",724,18,366,36,15,GOLD,2)
	_box(24,75,724,334,"18353e")
	_make_preview()
	for i in Parts.SLOTS.size():
		tabs.append(_button(Parts.SLOT_NAMES[Parts.SLOTS[i]],24+91*i,424,86,40,_tab.bind(i)))
	for i in 5:
		choices.append(_button("",24+146*i,475,140,43,_choose.bind(i)))
	info=_text("",28,526,716,38,16,MUTED)
	_box(764,75,332,489,UI.INSET)
	_text("装配对比",785,90,164,32,21,IVORY)
	_text("与当前配置相比",944,91,130,30,14,MUTED,2)
	for i in 7:
		_text(["单粒伤害","弹仓容量","发射间隔","换弹时间","瞄准倍率","举枪时间","后坐强度"][i],786,136+i*35,94,32,16,MUTED)
		metrics.append([_text("",878,136+i*35,104,32,17,IVORY,2),_text("",987,136+i*35,87,32,15,MINT,2)])
	_text("快速搭配",786,392,245,30,17,GOLD)
	for i in PRESETS.size():_button(PRESETS[i][0],786+i%2*147,423+(i/2)*35,140,32,_preset.bind(i))
	status=_text("",27,577,551,37,16,MINT)
	_button("出厂配置",592,576,137,40,_factory)
	_button("取消   Esc",765,576,139,40,func():canceled.emit())
	apply_btn=_button("确认改造",917,576,179,40,func():confirmed.emit())
	_select(apply_btn,true)
	hide()
	visibility_changed.connect(func():viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED)

func _make_preview():
	preview=SubViewportContainer.new()
	add_child(preview)
	preview.position=Vector2(25,76)
	preview.size=Vector2(722,332)
	preview.stretch=true
	preview.mouse_default_cursor_shape=CURSOR_DRAG
	preview.gui_input.connect(_drag)
	viewport=SubViewport.new()
	viewport.own_world_3d=true
	viewport.transparent_bg=true
	viewport.msaa_3d=Viewport.MSAA_4X
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	preview.add_child(viewport)
	mount=Node3D.new()
	viewport.add_child(mount)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.77
	camera.position=Vector3(0,0,2)
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("b4d4e6")
	camera.environment.ambient_light_energy=.81
	viewport.add_child(camera)
	camera.current=true
	for pair in [[Vector3(-.8,.9,1.1),"ffe3b6",1.95],[Vector3(.6,.7,-1.),"a1f6ff",2.55],[Vector3(.7,-.3,.6),"9dbbd9",.74]]:
		var lamp=DirectionalLight3D.new()
		viewport.add_child(lamp)
		lamp.rotation=Basis.looking_at(-pair[0],Vector3.UP).get_euler()
		lamp.light_energy=pair[2]
		lamp.light_color=Color(pair[1])
	_text("拖动旋转    ·    点击下方更换配件",46,364,412,33,14,MUTED)
	explode=_button("分解查看",613,356,113,36,_split)
	_button("复位",46,92,70,31,_reset_angle)

func _reset_angle():
	turn=1.19
	tilt=.205
	_pose()

func _pose():
	mount.basis=Basis(Vector3.RIGHT,tilt)*Basis(Vector3.UP,turn)
	mount.scale=Vector3.ONE*(.90 if draft.get("head","open")!="open" else 1.)*(1.-.18*separation)/(1.+.85*absf(sin(tilt)*cos(turn)))

func _drag(e):
	if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		turn+=e.relative.x*.012
		tilt=clampf(tilt+e.relative.y*.011,-1.15,1.15)
		_pose()

func begin(current:Dictionary,arena:bool):
	source=Parts.normalize(current)
	draft=source.duplicate()
	category=0
	split=false
	title.text="土豆发射器    /    "+("试验场改造台" if arena else "枪械改造台")
	_reset_angle()
	_refresh()
	show()

var split_tween:Tween
var separation=0.
func _split():
	split=!split
	explode.text="合拢" if split else "分解查看"
	var goal=1. if split else 0.
	if split_tween:split_tween.kill()
	if UI.motion:
		split_tween=create_tween()
		split_tween.tween_method(_spread,separation,goal,.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	else:_spread(goal)

func _tab(i):
	category=i
	_refresh(false)

func _choose(i):
	var slot=Parts.SLOTS[category]
	draft[slot]=Parts.PARTS[slot][i].id
	_refresh()

func _factory():
	draft=Parts.DEFAULTS.duplicate()
	_refresh()

func _preset(i):
	draft=Parts.DEFAULTS.duplicate()
	for j in PRESETS[i][1].size():draft[Parts.SLOTS[j]]=PRESETS[i][1][j]
	if i>=6:category=0
	elif i>=3:category=Parts.SLOTS.find("head")
	_refresh()

func _values(st):
	return [st.damage,st.capacity,st.fire_delay,st.reload,1./st.zoom,st.ads_time,st.kick]

func _refresh(rebuild=true):
	var slot=Parts.SLOTS[category]
	var old=_values(Parts.assemble(source))
	var st=Parts.assemble(draft)
	var vals=_values(st)
	for i in tabs.size():_select(tabs[i],category==i)
	for i in choices.size():
		var btn=choices[i]
		btn.visible=i<Parts.PARTS[slot].size()
		if !btn.visible:continue
		var item=Parts.PARTS[slot][i]
		btn.text=item.name
		btn.tooltip_text=item.desc
		_select(btn,item.id==draft[slot])
	for i in vals.size():
		var diff=vals[i]-old[i]
		var previous=metrics[i][0].text
		metrics[i][0].text=(["%.1f","%d","%.2f s","%.2f s","%.2f ×","%.2f s","%.2f ×"][i])%vals[i]
		if previous!=metrics[i][0].text:UI.enter(metrics[i][0],.9)
		var change=metrics[i][1]
		change.text="—" if absf(diff)<.005 else ("%+.2f"%diff)
		change.add_theme_color_override("font_color",Color(MUTED if absf(diff)<.005 else MINT if (diff>0)==(i in [0,1,4]) else "ff987d"))
	var desc=Parts.part(slot,draft[slot]).desc
	if info.text!=desc:UI.enter(info,1.)
	info.text=desc
	status.text=st.mode+"    /    "+st.payload.name+"  ·  "+st.head.name+"    /    "+("已装配" if draft==source else "预览中")
	explode.text="合拢" if split else "分解查看"
	if !rebuild:return
	if split_tween:split_tween.kill()
	if is_instance_valid(model):model.free()
	model=Node3D.new()
	mount.add_child(model)
	model.position=Vector3(0,0,(.18 if draft.stock!="bare" else .24)+(.09 if draft.head!="open" else 0.))
	var rig=Model.build(model,draft.barrel,draft.body,draft.mag,draft)
	rig.needle.rotation.z=-1.9
	for i in rig.rounds.size():rig.rounds[i].visible=i<st.capacity
	_pose()
	_spread(1. if split else 0.)

func _spread(value:float):
	separation=value
	model.get_node("Sight").position.y=.123*value
	model.get_node("Barrel").position.z=-.115*value
	model.get_node("ProcessingHead").position.z=-.218*value
	model.get_node("Magazine").position.y=-.144*value
	model.get_node("Stock").position.z=.113*value
	mount.scale=Vector3.ONE*(.90 if draft.get("head","open")!="open" else 1.)*(1.-.18*value)/(1.+.85*absf(sin(tilt)*cos(turn)))
