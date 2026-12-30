extends "res://scripts/MapNZ.gd"
## GPU smoke test. Run with a rendering driver and --resolution 320x180.
## Readback is confined to the test. The game keeps history on the GPU.

func _process(_delta):pass

func _ready():
	if DisplayServer.get_name()=="headless":
		print("SKIP FluidFogTest needs a graphics context")
		sun.free()
		get_tree().quit()
		return
	_load_data()
	add_child(sun)
	cloud_state=CLOUD_PRESETS.fair.duplicate()
	cloud_state.wind=Vector2(10.,-4.)
	cloud_tex=cloud_texture()
	_build_fluid_fog_overlay()
	var cam=Camera3D.new()
	add_child(cam)
	cam.position=Vector3(0.,1.55,-10.)
	fluid_fog_amount=1.
	fluid_last_dt=1./30.
	var initial=0.
	var open=0.
	var recovered=0.
	var sample=Vector2i.ZERO
	for frame in 155:
		await get_tree().process_frame
		if frame==20:
			var hit=fluid_sim_origin+(Vector2(sample)+Vector2(.5,.5))*fluid_sim_size/Vector2(FLUID_SIM_W,FLUID_SIM_H)
			add_fluid_fog_burst(Vector3(hit.x,0.,hit.y),3.,5.,3.,.45)
		if frame==52:
			cam.position.x+=2.
			sample.x-=4
		_update_fluid_fog()
		await RenderingServer.frame_post_draw
		if frame in [19,36,154]:
			var image=fluid_state.get_texture().get_image()
			if frame==19:
				for y in range(92,126):
					for x in range(88,132):
						if image.get_pixel(x,y).r>initial:
							initial=image.get_pixel(x,y).r
							sample=Vector2i(x,y)
			elif frame==36:open=image.get_pixelv(sample).r
			else:recovered=image.get_pixelv(sample).r
	var ok=initial>.22 and open<initial*.36 and recovered>open+.045
	print("Fog before, displaced, refilled ",Vector3(initial,open,recovered)*fluid_sim_max_height)
	print("PASS fluid transport" if ok else "FAIL fluid transport")
	get_tree().quit(0 if ok else 1)
