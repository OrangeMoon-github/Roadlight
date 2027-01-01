extends MeshInstance3D
# Depth-tested ribbons terminate at the actual grip on the moving body.
const Gun=preload("res://scripts/GravityGun.gd")
var clock=0.
var tint=Color("68ffde")
var camera
var lens=MeshInstance3D.new()
var refract=ShaderMaterial.new()
var ink=StandardMaterial3D.new()

func _ready():
	lens.mesh=QuadMesh.new()
	lens.cast_shadow=SHADOW_CASTING_SETTING_OFF
	refract.shader=preload("res://shaders/field_lens.gdshader")
	refract.render_priority=2
	lens.material_override=refract
	add_child(lens)
	lens.hide()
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

# Short wisps peel off each fingertip and dissolve before reaching the grip.
# Fine orbiting arcs carry the other half of the effect at the contact point.
func strands(hand,point):
	if !hand.visible:return
	var axis=(point-hand.palm.global_position).normalized()
	var side=axis.cross(camera.global_basis.y).normalized()
	var up=axis.cross(side)
	for i in 5:
		var tip=hand.tips[i].global_position
		var run=minf(tip.distance_to(point)*.69,.35+.07*sin(clock*3.+i))
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,ink)
		for j in 17:
			var t=j/16.
			var phase=clock*3.+i*1.74+t*3.
			var bend=(side*sin(phase)+up*cos(phase))*.024*sin(PI*t)
			var pos=tip.lerp(point,t*run/maxf(.001,tip.distance_to(point)))+bend
			var color=Color(tint,(.5+.32*sin(11.*t-clock*8.+i))*(1.-t))
			var tangent=(point-tip).normalized()
			var cross_axis=tangent.cross(camera.global_position-pos).normalized()
			segment(pos,cross_axis*.00195*(1.-t*.7),color)
		mesh.surface_end()
	var d=camera.global_position.distance_to(point)
	for i in 3:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,ink)
		for j in 19:
			var t=j/18.
			var a=TAU*i/3.+clock*1.63+t*1.35
			var normal=side*cos(a)+up*sin(a)
			segment(point+normal*d*(.028+.002*sin(3.*clock+i)),normal*d*.0014*sin(t*PI),Color(tint,.8))
		mesh.surface_end()

func warp(point,radius,amount):
	var distance=point.distance_to(camera.global_position)
	if distance<.12 or camera.is_position_behind(point):return
	var pivot=point+point.direction_to(camera.global_position)*minf(radius*.25,distance*.19)
	lens.global_transform=Transform3D(camera.global_basis.scaled(Vector3.ONE*radius*2.),pivot)
	refract.set_shader_parameter("force",amount)
	refract.set_shader_parameter("phase",clock)
	refract.set_shader_parameter("field_color",tint)
	lens.show()

func update(world,p,dt):
	lens.hide()
	clock+=dt
	mesh.clear_surfaces()
	hide()
	if !world.gun.visible or world.paused:return
	camera=world.camera
	var ui=world.ui
	var id=p.held
	var held=id>=0
	var point
	var body
	var run=world.expedition
	var load_id=-1
	if run and run.active_run():
		load_id=run.carried_id(p.peer) if p.hauling else run.field_target(p)
	if load_id>=0 and run.loot.has(load_id):
		var item=run.loot[load_id]
		var dim=run.SIZES[item.kind]
		var center=item.pos+Vector3.UP*dim.y*.5
		var pin=center+center.direction_to(camera.global_position)*dim.length()*.44
		var weight=run.LOOT_DEFS[item.kind].weight
		tint=Color("65f9dc")
		world.gun.pose(dt,p.hauling,true,clampf(weight*.42,.46,1.))
		show()
		if p.hauling:
			strands(world.gun,pin)
			warp(pin,dim.length()*.61,.78+.17*sin(clock*4.))
		else:ring(pin,.045,.003)
		return
	if held:
		body=Gun.resolve(p,world.cargo.goods)
		if !body:return
		point=body.to_global(p.pin)
	else:
		var hit={} if p.car.target(p)!="" or world.grid.pointed_load(p)>=0 else Gun.pick(p)
		world.gun.pose(dt,false,!hit.is_empty(),0.)
		if world.gun.launch<1.:
			var progress=world.gun.launch
			var center=world.gun.palm.to_global(Vector3(.019,.082,0.))
			var dir=-camera.global_basis.z
			tint=Color("93ffdf",.79*(1.-progress))
			show()
			var at=center+dir*(.08+progress*.87)+camera.global_basis.x*.27*progress
			ring(at,.034+.185*progress,.0024*(1.-progress))
			warp(at,.07+.28*progress,1.-progress)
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
		world.gun.pose(dt,true,true,clampf(.51+(12. if door else body.mass)*.009+float(blocked)*.24,.5,1.))
		strands(world.gun,tip)
		warp(tip,clampf(dist*.18,.16,.58),.79+.12*sin(4.*clock))
		ring(tip,dist*.012,dist*.001)
	if id<Gun.DOOR:
		if world.direct_field and held:ui.bottom.text="松开 E 放下    左键 固定    右键 投掷    R 旋转"
		return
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
		if world.direct_field:ui.bottom.text="移动视角拉门    [ ] 推拉    松开 E 放手" if door else "松开 E 放下    右键 投掷    R 旋转    [ ] 推拉"
	else:
		ui.detail.text=label
		ui.bottom.text="左键 抓住门板    ·    靠近把手更省力" if door else "左键 牵引    /    E 放入背包" if body.has_meta("supply") and dist<3. else "左键 牵引物件"
