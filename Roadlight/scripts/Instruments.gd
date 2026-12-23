extends Control
const FONT=preload("res://assets/Roadlight.otf")
const WHITE=Color("fff3d7")
const MINT=Color("71f3d1")
const AMBER=Color("ffb651")
var last=[]
func refresh(car):
	var state=[roundi(car.speed*3.6),roundi(GameState.fuel),car.headlights,true in car.opened,GameState.motor]
	if state==last:return
	last=state
	queue_redraw()
	get_parent().render_target_update_mode=SubViewport.UPDATE_ONCE

func label_at(center,content,fs,c):
	var w=FONT.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	draw_string(FONT,center-Vector2(w*.5,0),content,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)

func dial(pos,ratio,col):
	draw_arc(pos,102,2.42,7.0,72,Color("233e46"),12,true)
	draw_arc(pos,102,2.42,2.42+4.58*ratio,72,col,12,true)
	for i in 21:
		var dir=Vector2.from_angle(2.42+i*.229)
		draw_line(pos+dir*93,pos+dir*(79 if i%5==0 else 86),WHITE,3 if i%5==0 else 1.5,true)

func _draw():
	if last.is_empty():return
	draw_rect(Rect2(0,0,832,256),Color("08191f"))
	var speed=last[0]
	var fuel=last[1]
	var lit=MINT if fuel>20 else Color("ff734f")
	dial(Vector2(152,129),clampf(absf(speed)/100.,0.,1.),MINT)
	label_at(Vector2(152,153),"%02d"%abs(speed),85,WHITE)
	label_at(Vector2(152,204),"KM/H",27,MINT)
	dial(Vector2(680,129),fuel/100.,lit)
	label_at(Vector2(680,151),"%d L"%fuel,63,WHITE)
	label_at(Vector2(680,204),"FUEL",27,lit)
	label_at(Vector2(416,45),"R O A D L I G H T",22,AMBER)
	draw_line(Vector2(305,63),Vector2(527,63),Color("527277"),2)
	label_at(Vector2(416,141),"R" if speed<0 else "D" if speed>0 else "P",74,WHITE)
	label_at(Vector2(416,188),"ENGINE   %02d"%last[4],24,MINT)
	for i in 2:
		var x=354+i*128
		var state=last[2+i]
		draw_rect(Rect2(x-54,202,108,40),AMBER if state else Color("17363d"))
		label_at(Vector2(x,231),["LIGHT","DOOR"][i],23,Color("10212d") if state else WHITE)
