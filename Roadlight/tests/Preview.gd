extends Node
var w
func snap(title):
	if w.active:
		var p=w.players[1]
		p.pitch=w.look.y
		p.yaw=w.look.x
		p.update_pose()
	for i in 3:await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://"+title+".png")
	print("Captured ",title)

func _ready():
	SaveSystem.path="user://preview_save.json"
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	await snap("Title")
	w.menu("solo")
	w.auto_test=true
	w.notice_timer=0
	var p=w.players[1]
	await snap("Seat")
	p.seat()
	w.look=Vector2(-.422,-.662)
	w.car.operate("lamp")
	await snap("Panel")
	w.car.position=Vector3(0,GameState.elevation(-33.),-33.)
	w.car.rotation.x=.18
	w.look=Vector2(0,.12)
	await snap("Hill")
	w.car.position=Vector3(0,0,-510)
	w.car.rotation=Vector3.ZERO
	w.look=Vector2(0,-.06)
	await snap("Night")
	p.seat()
	w.car.position=Vector3(0,0,-180)
	w.car.rotation=Vector3.ZERO
	p.inside=false
	p.position=Vector3(.08,.02,-175.6)
	w.grid.put(4,2,0,72)
	w.grid.put(19,0,0,89)
	w.grid.put(0,1,0,97)
	w.cargo.create(50,1,Vector3(.3,1.32,-177.68))
	p.held=50
	p.turn=1
	var b=w.cargo.goods[50]
	b.gravity_scale=0
	b.set_meta("holder",1)
	w.last_station=1
	w.look=Vector2(-.24,-.345)
	p.pitch=w.look.y
	p.yaw=w.look.x
	w.notice_timer=0
	await snap("Load")
	w.cargo.remove(50)
	p.held=-1
	p.position=Vector3(6.4,0,-185.2)
	w.look=Vector2(2.205,-.06)
	await snap("Rig")
	get_tree().quit()
