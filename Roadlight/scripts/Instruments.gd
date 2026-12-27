extends Control
# A shared instrument texture. Each dial has its own recessed, round mesh.
const FONT=preload("res://assets/Roadlight.otf")
const WHITE=Color("fff4df")
const MINT=Color("80edcb")
const AMBER=Color("ffba67")
const NEEDLE=Color("ff8860")
const PAPER=Color("adbdb8")
const SIZE=Vector2i(1536,512)
const SPEED=Rect2(0,0,352,352)
const TEMP=Rect2(352,0,352,352)
const DRIVE=Rect2(704,0,480,352)
const FUEL=Rect2(1184,0,352,352)
const STRIP=Rect2(0,368,848,132)
var last=[]

func refresh(car):
	var room=car.cabin
	var state=[roundi(car.speed*3.6),roundi(GameState.fuel),car.headlights,
		car.opened[0],car.opened[1],roundi(room.zone.degrees*10.),
		room.pieces[2].on,room.pieces[3].on,room.pieces[2].placed,room.pieces[3].placed,
		roundi(car.fuel_capacity())]
	if state==last:return
	last=state
	queue_redraw()
	get_parent().render_target_update_mode=SubViewport.UPDATE_ONCE

func label_at(center,content,fs,c):
	var w=FONT.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	draw_string(FONT,center-Vector2(w*.5,0),content,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)

func dial(pos,fraction,marks,readout,unit,low,high):
	var start=2.33
	var span=4.762
	draw_circle(pos,176,Color("121719"))
	draw_circle(pos,162,Color("25292a"))
	draw_arc(pos,153,start,start+span,96,Color("5d6664"),3,true)
	draw_arc(pos,153,start,start+span*.15,16,low,7,true)
	draw_arc(pos,153,start+span*.85,start+span,16,high,7,true)
	var count=(marks.size()-1)*5
	for i in count+1:
		var v=Vector2.from_angle(start+span*i/count)
		draw_line(pos+v*145,pos+v*(121 if i%5==0 else 135),WHITE,5 if i%5==0 else 2.4,true)
		if i%5==0:label_at(pos+v*95+Vector2(0,9),marks[i/5],26,WHITE)
	var hand=Vector2.from_angle(start+clampf(fraction,0.,1.)*span)
	var normal=hand.orthogonal()
	draw_colored_polygon(PackedVector2Array([pos+hand*134,pos-hand*27+normal*9,pos-hand*27-normal*9]),NEEDLE)
	draw_circle(pos,19,Color("eacb9b"))
	draw_circle(pos,13,Color("242728"))
	draw_circle(pos,6,WHITE)
	label_at(pos+Vector2(0,85),readout,48,WHITE)
	label_at(pos+Vector2(0,125),unit,22,MINT)

func van(at):
	draw_set_transform(at)
	draw_colored_polygon(PackedVector2Array([Vector2(-97,15),Vector2(-97,-39),Vector2(-91,-44),Vector2(34,-44),Vector2(47,-39),Vector2(74,-6),Vector2(94,0),Vector2(97,22),Vector2(-97,22)]),WHITE)
	for x in [-84,-41,3]:
		draw_rect(Rect2(x,-32,32,23),Color("162729"))
	draw_colored_polygon(PackedVector2Array([Vector2(42,-31),Vector2(62,-8),Vector2(42,-8)]),Color("162729"))
	draw_line(Vector2(-95,3),Vector2(92,3),Color("3b977e"),7)
	for x in [-60,59]:
		draw_circle(Vector2(x,23),20,Color("182126"))
		draw_circle(Vector2(x,23),12,WHITE)
	if last[2]:
		draw_colored_polygon(PackedVector2Array([Vector2(100,1),Vector2(142,-10),Vector2(142,21),Vector2(100,11)]),AMBER)
	if last[3]:draw_rect(Rect2(-1,-37,39,59),AMBER,false,7)
	if last[4]:draw_line(Vector2(-106,-36),Vector2(-106,18),AMBER,8)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if last.is_empty():return
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("10191d"))
	var speed=last[0]
	var fuel=last[1]
	var temp=last[5]*.1
	dial(SPEED.get_center(),absf(speed)/100.,["0","20","40","60","80","100"],"%02d"%abs(speed),"km/h",MINT,NEEDLE)
	dial(TEMP.get_center(),(temp+20.)/80.,["-20","0","20","40","60"],"%d°"%roundi(temp),"CABIN",Color("79baf4"),NEEDLE)
	var cap=float(last[10]) if last.size()>10 else 100.
	dial(FUEL.get_center(),fuel/maxf(cap,1.),["E","¼","½","¾","F"],"%d L"%fuel,"FUEL",NEEDLE,MINT)
	var center=DRIVE.get_center()
	label_at(center-Vector2(0,83),"REVERSE" if speed<0 else "DRIVE" if speed>0 else "PARK",68,WHITE)
	van(center+Vector2(0,2))
	for i in 3:
		var on=last[2+i]
		var x=center.x-145+145*i
		draw_line(Vector2(x-52,264),Vector2(x+52,264),AMBER if on else Color("30615a"),8)
		label_at(Vector2(x,311),["车灯","侧门","后门"][i],31,AMBER if on else PAPER)
	draw_rect(STRIP,Color("1c2021"))
	for i in 2:
		var x=128+i*590
		var status="--" if !last[8+i] else "ON" if last[6+i] else "OFF"
		label_at(Vector2(x,451),["LIGHT   ","FAN   "][i]+status,36,MINT if last[6+i] else PAPER)
		draw_line(Vector2(267+315*i,396),Vector2(267+315*i,476),Color("5d6765"),3)
	label_at(Vector2(424,456),"%.1f °C"%temp,54,WHITE)
