extends Node
# First-person replay. Only the player's aim and input commands are scripted.
var w
var p

func _ready():
	SaveSystem.path="user://field_demo_%d.json"%OS.get_process_id()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.auto_test=true
	w.menu("solo")
	p=w.players[1]
	p.inside=false
	p.position=Vector3(4.94,.012,-1.79)
	w.car.opened=[false,false]
	w.car.opening=[0.,0.]
	w.car.refresh_controls()
	w.notice_timer=0
	w.camera.fov=63.
	w.camera.far=36.
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED
	DirAccess.make_dir_recursive_absolute("user://tug")
	aim(w.car.leaf_hits[0].to_global(Vector3(.32,-.055,0)))
	await get_tree().physics_frame
	for i in 112:
		if i==5:w.act(p,"grab",0)
		if i in [12,17,22,27,32]:w.act(p,"closer",0)
		if i in [70,75,80,85,90,95]:w.act(p,"farther",0)
		if i==104:w.act(p,"drop",0)
		var t=smoothstep(14.,58.,i)-smoothstep(58.,95.,i)
		aim(Vector3(1.55+t*1.12,1.675,-.832+t*1.51))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://tug/%03d.png"%i)
		if i%10==0:print(i," opening ",w.car.opening[0]," held ",p.held)
	get_tree().quit()

func aim(at):
	var d=(at-p.eye()).normalized()
	p.yaw=atan2(-d.x,-d.z)
	p.pitch=asin(d.y)
	p.update_pose()
	w.look=Vector2(p.yaw,p.pitch)
