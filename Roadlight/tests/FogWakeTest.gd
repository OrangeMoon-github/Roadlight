extends Node3D
## Compare two synchronized weather fields, one with real movement input
## from the parent and one without. RGBH readback is only used in tests.
class Field extends "res://scripts/MapNZ.gd":
	func _ready():pass
	func _process(_dt):pass

class Walker extends Node3D:
	var inside=false

var players={}
var car:Node3D

func make_field(host:Node):
	var field=Field.new()
	host.add_child(field)
	field._load_data()
	field.add_child(field.sun)
	field.cloud_state=field.CLOUD_PRESETS.fair.duplicate()
	field.cloud_tex=field.cloud_texture()
	field._build_fluid_fog_overlay()
	field.fluid_fog_amount=1.
	field.fluid_last_dt=1./30.
	return field

func check_banks(a:Image, ref:Image, centre:Vector2i, radius:int, along_z:bool)->bool:
	var left=0.
	var right=0.
	var middle=0.
	var loss=0.
	var gain=0.
	for j in range(-3,4):
		for i in range(-radius,radius+1):
			var pos=centre+(Vector2i(i,j) if along_z else Vector2i(j,i))
			var diff=a.get_pixelv(pos).r-ref.get_pixelv(pos).r
			if i<0:left+=diff
			elif i>0:right+=diff
			else:middle+=diff
			loss-=minf(diff,0.)
			gain+=maxf(diff,0.)
	print("left, centre, right, transferred fraction ",Vector4(left,middle,right,gain/maxf(loss,.001)))
	return middle<-.1 and left>.02 and right>.02 and gain>loss*.65 and gain<loss*1.35

func _ready():
	if DisplayServer.get_name()=="headless":
		print("SKIP FogWakeTest needs a graphics context")
		get_tree().quit()
		return
	var cam=Camera3D.new()
	add_child(cam)
	cam.position=Vector3(0.,1.55,-10.)
	var empty=Node3D.new()
	add_child(empty)
	var calm=make_field(empty)
	var active=make_field(self)
	var actor=Walker.new()
	add_child(actor)
	players[1]=actor
	car=Node3D.new()
	add_child(car)
	var walk=Vector2i.ZERO
	var drive=Vector2i.ZERO
	var ok=true
	for frame in 51:
		await get_tree().process_frame
		if frame>=10:
			actor.position=Vector3((walk.x-111.5)*.5,0.,(walk.y-111.5)*.5-10.+(frame-30)*.12)
			car.position=Vector3((drive.x-111.5)*.5+(frame-35)*.32,0.,(drive.y-111.5)*.5-10.)
		for field in [calm,active]:
			field._update_fluid_fog()
			field.fluid_fog_overlay.visible=false
		await RenderingServer.frame_post_draw
		if frame==9:
			var image=calm.fluid_state.get_texture().get_image()
			# Use two separate dense banks, well away from the initial positions.
			for low in [70,132]:
				var peak=0.
				var spot=Vector2i.ZERO
				for x in range(low,low+22):
					for y in range(84,136):
						var h=image.get_pixel(x,y).r
						if h>peak:
							peak=h
							spot=Vector2i(x,y)
				if low==70:walk=spot
				else:drive=spot
	var a=active.fluid_state.get_texture().get_image()
	var ref=calm.fluid_state.get_texture().get_image()
	ok=check_banks(a,ref,walk,9,true)
	ok=check_banks(a,ref,drive,14,false) and ok
	ok=ok and active.fluid_drift.length()<.43 and active.fluid_drift.length()>.28
	print("PASS wind and side banks" if ok else "FAIL wind and side banks")
	get_tree().quit(0 if ok else 1)
