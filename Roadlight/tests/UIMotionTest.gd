extends Node
const UI=preload("res://scripts/RoadUI.gd")
var active=true
var editor=null
var paused=false
var tablet
var players={}
var car=Node3D.new()
var failures=0
var p={"life":preload("res://scripts/Survival.gd").new()}

func check(ok,label):
	if !ok:failures+=1
	print("PASS " if ok else "FAIL ",label)

func tick(count):
	for i in count:await get_tree().process_frame

func click(at,down):
	var e=InputEventMouseButton.new()
	e.position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	tablet.handle(e)

func _ready():
	add_child(car)
	UI.preferences()
	var restore=UI.motion
	UI.motion=true
	tablet=preload("res://scripts/Tablet.gd").new()
	add_child(tablet)
	tablet.size=Vector2(1280,720)
	tablet.toggle(true)
	tablet.age=1.
	tablet.update(p,.1)
	var tile=tablet.item_rect(0,p.life.items[1])
	var right=tablet.origin()+tile.end-Vector2.ONE*5.
	tablet.pointer=right
	tablet.update(p,.1)
	await tick(22)
	check(tablet.stamp.visible and tablet.sheet.visible and tablet.sheet.lean.x>.75,"edge response on both item and detail")
	check(tablet.sheet.mouse_filter==Control.MOUSE_FILTER_IGNORE and tablet.item_at(right-tablet.origin())[1][0]==1,"fixed input bounds")
	tablet.pointer=tablet.origin()+tile.position+Vector2.ONE*4
	tablet.update(p,.1)
	await tick(1)
	check(tablet.sheet.lean.x>-.7,"inertia when crossing a card")
	await tick(25)
	check(tablet.sheet.lean.x<-.75 and tablet.sheet.glow>.95,"reversed tilt settles")
	click(right,true)
	click(right,false)
	tablet.update(p,.02)
	check(tablet.menu and !tablet.sheet.visible and !tablet.stamp.visible,"context menu clears hover layers")
	tablet.cancel()
	var commands=[]
	tablet.command.connect(func(action,value):commands.append([action,value]))
	var weapon=tablet.origin()+tablet.item_rect(0,p.life.items.back()).get_center()
	click(weapon,true)
	click(weapon,false)
	await tick(18)
	click(tablet.origin()+tablet.menu_pos+Vector2(43,57),true)
	check(tablet.assigning and tablet.popup.visible,"weapon opens four favorite slots")
	await tick(16)
	click(tablet.origin()+tablet.favorite_rect(2).get_center(),true)
	check(commands.size()==1 and commands[0]==["favorite",122],"mouse assignment cannot trigger discard")
	await tick(4)
	check(tablet.popup.visible and tablet.popup.modulate.a<1.,"menu exit retains the last drawing")
	await tick(10)
	check(!tablet.popup.visible,"context menu exit finishes")
	click(right,true)
	var move=InputEventMouseMotion.new()
	move.position=right+Vector2(70,0)
	tablet.handle(move)
	tablet.update(p,.02)
	check(tablet.dragging and !tablet.sheet.visible,"drag is not a click")
	tablet.toggle(false)
	await tick(2)
	tablet.toggle(true)
	tablet.update(p,.3)
	await tick(16)
	check(!tablet.closing and tablet.opened and tablet.modulate.a==1.,"reopen interrupts exit")
	tablet.toggle(false)
	await tick(15)
	check(!tablet.closing and !tablet.opened,"exit restores vitals")
	var hud=preload("res://scripts/Hud.gd").new()
	add_child(hud)
	hud.title_mode()
	var b=hud.options[0]
	var bounds=b.get_rect()
	b.mouse_entered.emit()
	await tick(12)
	check(b.get_rect()==bounds and b.get_meta("road_size",0.)>1.,"button hover keeps fixed hit region")
	b.button_down.emit()
	await tick(10)
	check(b.get_meta("road_size",0.)<0.,"button press inset")
	b.button_up.emit()
	b.mouse_exited.emit()
	hud.in_game()
	var a=hud.inspector
	a.focus=0
	a.card={"rect":Rect2(360,100,284,157),"center":Vector2(550,360),"tip":Vector2(551,292),"kind":0,"hp":78,"extra":["温度高"],"footprint":Vector2i(1,2)}
	a._sync_readout()
	await tick(15)
	check(a.readout.visible and a.readout.data.hp==78 and a.readout.lean.x>.45,"projected inspection tracks object centre")
	a.card={}
	a._sync_readout()
	await tick(12)
	check(!a.readout.visible,"unfocus fades out")
	a.card={"rect":Rect2(350,100,352,160),"center":Vector2(728,360),"tip":Vector2(761,268),
		"fixture":{"title":"野营灯","grade":"特级","tint":UI.GOLD,"rows":["照明","需要通电","状态   运行","E 关灯"]}}
	a._sync_readout()
	await tick(14)
	check(a.readout.accent==UI.GOLD and a.readout.lean.x<-.5,"quality tint and reticle direction")
	a.clear()
	hud.show_pause(true)
	await tick(18)
	hud.show_view_settings(true)
	await tick(4)
	check(hud.view_panel.scale.x<1. and hud.pause_dialog.modulate.a<1.,"settings crossfade")
	hud.show_view_settings(false)
	await tick(18)
	check(hud.pause_dialog.visible and !hud.view_panel.visible,"settings reverse mid-entry")
	hud.show_pause(false)
	await tick(4)
	check(hud.pause_layer.visible and hud.pause_layer.modulate.a<1. and hud.arena_button.mouse_filter==Control.MOUSE_FILTER_IGNORE,"outgoing pause menu no longer clickable")
	hud.show_pause(true)
	await tick(17)
	check(hud.pause_layer.modulate.a==1. and hud.arena_button.mouse_filter!=Control.MOUSE_FILTER_IGNORE,"rapid reopen recovers input")
	hud.show_weapon_panel(true)
	var bench=hud.weapon_panel
	bench.begin({},false)
	bench._split()
	await tick(6)
	check(bench.separation>0 and bench.separation<1,"exploded view interpolates")
	bench._split()
	await tick(24)
	check(is_zero_approx(bench.separation),"interrupted assembly settles")
	hud.pause_layer.hide()
	var chart=preload("res://scripts/WorldMap.gd").new()
	chart.world=self
	add_child(chart)
	chart.size=tablet.size
	chart.open()
	chart._update_cursor(chart.size*.5)
	await tick(12)
	check(chart.live_plate.visible and chart.cursor_plate.visible,"map readouts")
	chart.close()
	check(!chart.live_plate.visible and !chart.cursor_plate.visible,"map resets")
	await tick(4)
	check(!chart.opened and chart.visible and chart.modulate.a<1.,"map releases control before exit completes")
	await tick(10)
	check(!chart.visible,"map exit settles")
	UI.motion=false
	hud.show_pause(true)
	hud.show_pause(false)
	check(!hud.pause_layer.visible,"reduced motion dismisses immediately")
	var sheet=UI.new()
	add_child(sheet)
	sheet.present("still",Rect2(0,0,240,105),Vector2.ONE,{"title":"背包","tag":"测试","rows":[],"tint":UI.MINT})
	await tick(5)
	check(sheet.lean==Vector2.ZERO and sheet.glow==0. and sheet.scale==Vector2.ONE,"reduced motion")
	UI.motion=restore
	print("UI MOTION DONE failures=",failures)
	get_tree().quit(1 if failures else 0)
