extends Node3D
## Move the hull and its rig as one unit. Retain a stable deck proxy for physics.
var visuals:Array[MeshInstance3D]=[]
var anchors:Array[Vector3]=[]
var cleats:Array[Vector3]=[]
var lines:Array[MeshInstance3D]=[]
var phase:float
var time:=0.0

func configure(ties):
	for pair in ties:
		anchors.append(Vector3(pair[0],pair[1],pair[2]))
		cleats.append(Vector3(pair[3],pair[4],pair[5]))


func _ready():
	call_deferred("_gather")

func _gather():
	phase=position.x*.709
	for i in anchors.size():lines.append(get_node("line"+str(i)))
	for part in get_children():
		if part is MeshInstance3D and part not in lines:
			visuals.append(part)
			part.extra_cull_margin=.35

func _process(delta):
	time+=delta
	var heave=.039*sin(time*1.59+phase)+.014*sin(time*2.17)
	var roll=.023*sin(time*1.07+phase)
	var pitch=.009*cos(time*1.59+phase)
	var pose=Transform3D(Basis.from_euler(Vector3(roll,0.,pitch)),Vector3(0.,heave,0.))
	for part in visuals:part.transform=pose

	# Affine offset along the chord keeps the dock end fixed and retains rope sag.
	for i in lines.size():
		var a=anchors[i]
		var chord=cleats[i]-a
		var weight=chord/chord.length_squared()
		var delta_end=pose*cleats[i]-cleats[i]
		var axes=Basis(Vector3.RIGHT+delta_end*weight.x,Vector3.UP+delta_end*weight.y,Vector3.BACK+delta_end*weight.z)
		lines[i].transform=Transform3D(axes,a-axes*a)
