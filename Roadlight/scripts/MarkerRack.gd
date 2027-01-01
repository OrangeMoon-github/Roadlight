extends Control
## The turntable builds the same mesh as the equipped marker, on an isolated
## viewport that stops drawing as soon as the rack closes.
const UI=preload("res://scripts/RoadUI.gd")
const Rig=preload("res://scripts/PaintRig.gd")
const Items=preload("res://scripts/Inventory.gd")
const SCREEN=Rect2(22,77,548,244)
var stage=SubViewport.new()
var pivot=Node3D.new()
var lens=Camera3D.new()
var sample
var frame=37
var valve=0
var selected=0.
var yaw=0.
var age=0.
var glove_icon
var installed=-1

func _ready():
	hide()
	z_index=90
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left=-400
	offset_right=400
	offset_top=-246
	offset_bottom=246
	glove_icon=preload("res://scripts/FieldHand.gd").icon()
	stage.size=Vector2i(SCREEN.size*1.5)
	stage.own_world_3d=true
	stage.transparent_bg=true
	stage.msaa_3d=Viewport.MSAA_2X
	stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(stage)
	stage.add_child(pivot)
	stage.add_child(lens)
	lens.position.z=2.
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("cee5fc")
	env.ambient_light_energy=1.15
	lens.environment=env
	for i in 2:
		var key=DirectionalLight3D.new()
		stage.add_child(key)
		key.rotation_degrees=Vector3(-32,32 if i==0 else -141,0)
		key.light_color=Color("ffe7d2" if i==0 else "93deff")
		key.light_energy=1.85
	visibility_changed.connect(_toggle)
	set_process(false)

func _toggle():
	set_process(visible)
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if !visible and is_instance_valid(sample):
		sample.queue_free()
		sample=null

func choose(id,mod,ammo,equipped):
	if !visible or frame!=id:
		age=0.
		yaw=0.
	frame=id
	valve=mod
	installed=equipped
	if !visible or !UI.motion:selected=mod
	if is_instance_valid(sample):sample.free()
	sample=Node3D.new()
	pivot.add_child(sample)
	Rig.build(sample,id,mod,ammo)
	var bounds=AABB()
	for m in sample.find_children("*","MeshInstance3D",true,false):
		if m.is_visible_in_tree() and m.mesh:
			var box=(sample.global_transform.affine_inverse()*m.global_transform)*m.get_aabb()
			bounds=bounds.merge(box)
	sample.position=-bounds.get_center()
	lens.size=maxf(bounds.size.y*1.32,bounds.size.z*.53)
	UI.window(self,true)
	_process(0.)

func dismiss():
	UI.window(self,false)

func _process(dt):
	age+=dt
	selected=lerpf(selected,float(valve),1.-exp(-dt*24.))
	yaw+=dt*2.5*(int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q)))
	pivot.rotation=Vector3(.14,-1.36+yaw+(.36*exp(-age*9.) if UI.motion else 0.),.018)
	queue_redraw()

func label(x,y,words,fs,col):
	draw_string(UI.TYPE,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func _draw():
	var f=Rig.Frames[frame]
	draw_style_box(UI.style(UI.INK,19,Color("417272"),14),Rect2(Vector2.ZERO,size))
	for i in 3:
		var v=Vector2(28+i*9,23)
		draw_line(v,v+Vector2(-7,25),UI.MINT if i!=2 else UI.GOLD,5.,true)
	label(62,45,"整备架",24,UI.PAPER)
	label(176,44,"‹   "+f[0]+"   ›",23,UI.MINT)
	label(480,43,"0%d  /  05"%(frame-36),16,UI.SUB)
	draw_style_box(UI.style(Color("becdc5"),11),SCREEN)
	for i in 17:
		var x=40.+i*32.
		draw_line(Vector2(x,78),Vector2(x,320),Color("698e8a32"))
	for i in 7:
		var y=103.+i*32.
		draw_line(Vector2(23,y),Vector2(569,y),Color("698e8a32"))
	draw_texture_rect(stage.get_texture(),SCREEN,false)
	label(36,103,"RL   /   %02d"%(frame-36),13,UI.INK)
	label(475,309,"Q  E  旋转",14,UI.INK)
	var dim=Items.SIZES[frame]
	var rpm=roundi(f[2]/(1.22 if valve==6 else 1.))
	var values=["%d 发"%f[1],"%d RPM"%rpm,"%.2f s"%f[6],"%d × %d"%[dim.x,dim.y]]
	for j in 4:
		label(31+j*140,349,["弹匣","射速","换弹","背包"][j],15,UI.SUB)
		label(31+j*140,379,values[j],20,UI.PAPER)
	label(602,44,"改装件",21,UI.PAPER)
	draw_style_box(UI.style(UI.INSET,10),Rect2(590,66,188,323))
	draw_style_box(UI.style(UI.MINT,6),Rect2(596,72+selected*39,176,37))
	for i in 8:
		var y=97+i*39
		var col=UI.INK if absf(selected-i)<.55 else UI.PAPER
		label(606,y,"0%d"%i,13,col)
		label(640,y,Rig.MODS[i],17,col)
		if i==installed:draw_circle(Vector2(754,y-6),4.,col)
	draw_line(Vector2(22,402),Vector2(778,402),Color("33515a"))
	label(25,432,Rig.MODS[valve]+"   ·   "+Rig.DETAILS[valve],17,UI.GOLD)
	draw_texture_rect(glove_icon,Rect2(583,409,32,32),false)
	label(623,432,"G  装备牵引手套",17,UI.MINT)
	label(25,470,"← →   选枪       ↑ ↓   改装       Enter   领取并收藏",16,UI.SUB)
	label(712,470,"J   关闭",16,UI.SUB)
