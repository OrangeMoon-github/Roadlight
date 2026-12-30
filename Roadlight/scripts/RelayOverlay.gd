extends Control
const UI=preload("res://scripts/RoadUI.gd")
var run

func text(x,y,s,pt,col):
	draw_string(UI.TYPE,Vector2(x-240,y),s,HORIZONTAL_ALIGNMENT_CENTER,480,pt,col)

func _draw():
	if !run or run.c.w.paused:return
	var scale_factor=minf(size.x/1130.,size.y/650.)
	draw_set_transform(size*.5,0.,Vector2.ONE*scale_factor)
	var age=run.phase_age
	var intro=smoothstep(0.,.32,age) if UI.motion else 1.
	if run.phase==run.FIGHT:
		draw_set_transform(size*.5-Vector2(0,42.*(1.-intro)*scale_factor),0.,Vector2.ONE*scale_factor)
		var s="中继   /   0%d     %s     ·     %d 台"%[run.wave+1,run.NAMES[run.wave],run.c.alive_enemies()]
		draw_style_box(UI.style(UI.INK,16,UI.MINT),Rect2(-162,-284,324,38))
		text(0,-258,s,19,UI.PAPER)
		if is_instance_valid(run.boss) and !run.boss.dead:
			draw_rect(Rect2(-140,-240,280,6),UI.INK)
			draw_rect(Rect2(-140,-240,280*run.boss.hp/run.boss.max_hp,6),UI.ALERT if run.enraged else UI.GOLD)
		for i in run.chips.size():
			var key=run.chips[i]
			var x=(i-(run.chips.size()-1)*.5)*124.
			var travel=(1.-intro) if i==run.chips.size()-1 else 0.
			draw_set_transform(size*.5+Vector2(-x,180.)*travel*scale_factor,0.,Vector2.ONE*scale_factor)
			draw_style_box(UI.style(UI.TILE,8),Rect2(x-57,-163,114,28))
			text(x,-143,run.CHIPS[key][0],15,UI.SUB if key=="patch" else UI.MINT)
		draw_set_transform(size*.5,0.,Vector2.ONE*scale_factor)
		if run.stored>0.:text(0,91,"电容就绪   %.1f"%run.stored,17,UI.GOLD)
		if age<3.6:
			var tip=["光束转红后横向闪避","紫圈合拍时跳起或闪避","优先打断补锅匠的维修","母舰半血会紧急投送"][run.wave]
			draw_style_box(UI.style(UI.INK,8),Rect2(-165,-209,330,34))
			text(0,-186,tip,17,UI.GOLD)
		return
	draw_rect(Rect2(-size*.5/scale_factor,size/scale_factor),Color(.012,.046,.062,.73*intro))
	var won=run.phase==run.WON
	var done=won or run.phase==run.LOST
	var armory=run.phase==run.ARMORY
	var heading=("中继恢复" if won else "信号中断") if done else ("选择试验武器" if armory else "截获改装芯片")
	text(0,-183,"R O A D L I G H T     /     R E L A Y      •      0%d   —   04"%(run.wave+1),16,UI.MINT)
	text(0,-120,heading,42,UI.PAPER)
	if done:
		text(0,-10,"%d 台击毁      /      %02d 分 %02d 秒"%[run.kills,int(run.elapsed)/60,int(run.elapsed)%60],29,UI.GOLD)
		text(0,132,"K   再来一局       /       P   返回旅途",21,UI.PAPER)
		return
	for i in 3:
		var slot_offset=340*(i-1)
		var progress=smoothstep(.055*i,.31+.055*i,age) if UI.motion else 1.
		var zoom=.88+.12*progress+.045*sin(progress*PI)
		draw_set_transform(size*.5+Vector2(slot_offset,49.*(1.-progress))*scale_factor,(i-1)*.08*(1.-progress),Vector2.ONE*scale_factor*zoom)
		var color=[UI.MINT,UI.GOLD,Color("9fc4ff")][i]
		var data=run.DECK[i] if armory else run.CHIPS[run.options[i]]
		draw_style_box(UI.style(UI.INK,17,color,4),Rect2(-158,-72,316,224))
		draw_rect(Rect2(-25,-74,50,5),color)
		var center=Vector2(0,-21)
		draw_circle(center,23,UI.TILE)
		draw_arc(center,24,-1.32,4.48,48,color,2.,true)
		text(0,-13,str(i+1),23,color)
		text(0,47,data[0],26,UI.PAPER)
		text(0,87,data[1],17,color)
		text(0,117,data[2],16,UI.SUB)
	draw_set_transform(size*.5,0.,Vector2.ONE*scale_factor)
	text(0,217,"按 1 / 2 / 3 选取     ·     仅本局有效     ·     P 返回",18,UI.SUB)
