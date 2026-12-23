extends Node3D
# Record one real 60 Hz physics step per frame. Replay at 24 fps to inspect travel.
const FONT=preload("res://assets/Roadlight.otf")
var car
var camera
var overlay

func _ready():
	var world=preload("res://scenes/Main.tscn").instantiate()
	add_child(world)
	world.set_physics_process(false)
	world.set_process(false)
	world.ui.front.hide()
	world.ui.game.hide()
	world.gun.hide()
	world.desert.meadow.hide()
	world.desert.meadow.set_process(false)
	world.desert.meadow.env.glow_enabled=false
	world.desert.meadow.env.ssao_enabled=false
	world.desert.meadow.env.ssil_enabled=false
	var key=DirectionalLight3D.new()
	add_child(key)
	key.look_at(Vector3(-.72,-1,-.37))
	key.light_energy=1.57
	key.light_color=Color("ffe4bd")
	key.shadow_enabled=true
	key.directional_shadow_max_distance=10.
	car=world.car
	car.opened=[false,false]
	car.opening=[0.,0.]
	car.driver=1
	car.position.z=-5.22
	car.speed=4.76
	car.refresh_controls()
	camera=world.camera
	camera.fov=35
	camera.far=10.
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED
	overlay=Control.new()
	add_child(overlay)
	overlay.draw.connect(readout)
	DirAccess.make_dir_recursive_absolute("user://ramp")
	await get_tree().physics_frame
	for i in 102:
		car.drive(1./60.,Vector2(0,-.28))
		camera.position=Vector3(4.29,.84,car.position.z-2.50)
		camera.look_at(Vector3(1.4,.703,car.position.z-2.06))
		overlay.queue_redraw()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://ramp/%03d.png"%i)
		if i%15==0:print(i," RF travel ",car.wheels.RF.travel)
	get_tree().quit()

func readout():
	var base=Vector2(36,42)
	var box=StyleBoxFlat.new()
	box.bg_color=Color("112732ed")
	box.set_corner_radius_all(16)
	overlay.draw_style_box(box,Rect2(base,Vector2(264,156)))
	overlay.draw_string(FONT,base+Vector2(21,37),"ROADLIGHT    /    0.4×",0,-1,21,Color("f9c479"))
	for i in 2:
		var unit=car.wheels[["RF","LF"][i]]
		var pt=base+Vector2(21,78+i*48)
		var color=Color("8aefd0") if !i else Color("d4e0df")
		overlay.draw_string(FONT,pt,unit.STATIONS[unit.slot],0,-1,20,color)
		overlay.draw_string(FONT,pt+Vector2(89,0),"%s  %4.1f cm"%[unit.inspect().stroke,absf(unit.travel)*100],0,-1,19,color)
		var zero=pt+Vector2(110,12)
		overlay.draw_line(zero-Vector2(110,0),zero+Vector2(110,0),Color("405a60"),5)
		overlay.draw_line(zero-Vector2(0,5),zero+Vector2(0,5),Color.WHITE,2)
		overlay.draw_line(zero,zero+Vector2(clampf(unit.travel*1100,-109,109),0),color,6)
