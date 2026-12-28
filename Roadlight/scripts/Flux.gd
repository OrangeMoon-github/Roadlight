extends MeshInstance3D
# Depth-tested ribbons terminate at the actual grip on the moving body.
const Gun=preload("res://scripts/GravityGun.gd")
var clock=0.
var tint=Color("68ffde")
var camera
var ink=StandardMaterial3D.new()

func _ready():
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	mesh=ImmediateMesh.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.vertex_color_use_as_albedo=true
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	ink.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	ink.render_priority=4
	extra_cull_margin=1.
	hide()

func segment(point,side,color):
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(point-side)
	mesh.surface_add_vertex(point+side)

func ring(center,r,w):
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,ink)
	for j in 49:
		var a=j*TAU/48
		var radius=camera.global_basis*Vector3(cos(a),sin(a),0)
		segment(center+radius*r,radius*w,tint)
	mesh.surface_end()

func beam(start,end):
	var axis=(end-start).normalized()
	var x=axis.cross(camera.global_basis.y).normalized()
	var y=x.cross(axis)
	for strand in 3:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,ink)
		for j in 37:
			var t=j/36.
			var phase=t*TAU*1.55-clock*6.+strand*PI
			var bend=sin(t*PI)
			var pos=start.lerp(end,t)-Vector3.UP*.045*bend
			var color=Color("c1fff5")
			var w=.005
			if strand:
				pos+=(x*cos(phase)+y*sin(phase))*.042*bend
				color=Color(tint,.82)
				w=.007
			var side=axis.cross(camera.global_position-pos).normalized()
			segment(pos,side*w*(1.+t*1.4),color)
		mesh.surface_end()

func update(world,p,dt):
	clock+=dt
	mesh.clear_surfaces()
	hide()
	if world.tablet.opened or world.paused or p.hammer or p.driving() or p.sleeping:return
	camera=world.camera
	var ui=world.ui
	var id=p.held
	var held=id>=0
	var point
	var body
	if held:
		body=Gun.resolve(p,world.cargo.goods)
		if !body:return
		point=body.to_global(p.pin)
	else:
		if p.car.target(p)!="" or world.grid.pointed_load(p)>=0:return
		var hit=Gun.pick(p)
		if !hit:return
		body=hit.body
		point=hit.point
		id=hit.id
	var door=id in [256,257]
	var blocked=door and p.car.hinges[id-256].blocked
	tint=Color("ffb14d") if blocked else Color("21edbb")
	var dist=point.distance_to(camera.global_position)
	var tip=point.direction_to(camera.global_position)*.044+point
	show()
	ring(tip,dist*.021,dist*.0019)
	if held:
		beam(world.gun.to_global(Vector3(0,.02,-.34)),tip)
		ring(tip,dist*.012,dist*.001)
	if id<Gun.DOOR:return
	ui.inspector.control_tip={}
	ui.inspector.card={}
	ui.inspector.readout.dismiss(true)
	var label
	if door:
		var hinge=p.car.hinges[id-256]
		label=("侧门" if id==256 else "尾门")+"    /    %d°"%roundi(rad_to_deg(hinge.arc*p.car.opening[id-256]))
		if blocked:label+="    ·    有物体挡住"
	else:
		label=body.get_meta("title")+"    /    %.1f kg"%body.mass
	if held:
		ui.detail.text=label+"    ·    牵引距离 %.1f m"%p.reach
		ui.bottom.text="移动视角拉门    滚轮 推拉    左键 / Q 松开" if door else "滚轮 推拉    R 旋转    左键 / Q 松开    右键 投掷"
	else:
		ui.detail.text=label
		ui.bottom.text="左键 抓住门板    ·    靠近把手更省力" if door else "左键 牵引    /    E 放入背包" if body.has_meta("supply") and dist<3. else "左键 牵引物件"
