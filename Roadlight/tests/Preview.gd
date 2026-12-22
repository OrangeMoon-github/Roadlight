extends Node
var w
func snap(title):
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://"+title+".png")
	print("Captured ",title)
func _ready():
	SaveSystem.path="user://preview_save.json"
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	await snap("Title")
	w.auto_test=true
	w.menu("solo")
	w.car.position.z=-34
	w.car.speed=14
	w.players[1].axes=Vector2.UP
	await snap("Drive")
	w.players[1].axes=Vector2.ZERO
	w.car.speed=0
	GameState.fuel=50
	w.car.position.z=-180
	GameState.parked=true
	GameState.leg=1
	w.prepare_yard()
	var p=w.players[1]
	w.act(p,"use",0)
	w.act(p,"door",0)
	w.look=Vector2(-PI/2,-.084)
	await snap("Yard")
	p.position=Vector3(5,0,-175)
	w.look=Vector2(.81,-.14)
	await snap("Truck")
	p.inside=true
	p.offset=Vector3(0,.72,-.65)
	w.grid.put(1,0)
	w.grid.put(4,1)
	w.grid.tick(5)
	w.look=Vector2(PI,-.46)
	await snap("Bay")
	get_tree().quit()
