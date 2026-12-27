extends Node3D
## Ground staging environment for the god-view build editor.
## Pure solid-colour backdrop + radial-faded 0.25m dot matrix ground area,
## rigid-body ground components, carried hover/tilt visuals and drop planning.
const DB=preload("res://scripts/Installables.gd")
const G=preload("res://scripts/Geo.gd")
const WheelArch=preload("res://scripts/WheelArch.gd")
const FArt=preload("res://scripts/FurnitureArt.gd")
const SPACING=.25
const BG_COLOR=Color("172831")
const DOT_COLOR=Color("8ff2d8")

var world
var car
var build
var ground_y=0.
var center=Vector3.ZERO
var bg_env:Environment
var prev_env
var light:DirectionalLight3D
var hidden_nodes=[]
var hidden_envs=[]
var plane:StaticBody3D
var dots:MultiMeshInstance3D
var dots_mat:ShaderMaterial
var dot_shader:Shader
var dot_mesh:PlaneMesh
var dots_half=Vector2.ZERO
var objects=[]
var next_id=1
var carried={}
var drag={}
var time=0.
func tick(dt):
	time+=dt

func setup(world_node):
	world=world_node
	car=world.car
	build=car.rig
	name="GroundStaging"
	_measure_ground()
	_setup_environment()
	_setup_plane()
	_setup_dots()

func _measure_ground():
	ground_y=GameState.elevation(car.position.z)
	var space=world.get_world_3d().direct_space_state
	var from=car.global_position+Vector3.UP*2.5
	var q=PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*12.,1)
	var hit=space.intersect_ray(q)
	if hit and hit.position.y> -3. and hit.position.y<car.global_position.y+4.:
		ground_y=hit.position.y
	center=Vector3(car.global_position.x,ground_y,car.global_position.z)

func _setup_environment():
	prev_env=world.camera.environment if world.camera else null
	for we in world.find_children("*","WorldEnvironment",true,false):
		hidden_envs.append([we,we.environment])
		we.environment=null
	bg_env=Environment.new()
	bg_env.background_mode=Environment.BG_COLOR
	bg_env.background_color=BG_COLOR
	bg_env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	bg_env.ambient_light_color=Color("c9d9df")
	bg_env.ambient_light_energy=.72
	bg_env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	if world.camera:world.camera.environment=bg_env
	var book=world.utility.book if world.utility else null
	for node in [world.desert,world.props,world.supplies,world.cargo,book]:
		if node and is_instance_valid(node):
			hidden_nodes.append([node,node.visible])
			node.visible=false
	for l in world.find_children("*","Light3D",true,false):
		if l.is_visible_in_tree():
			hidden_nodes.append([l,l.visible])
			l.visible=false
	light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-48.,-32.,0.)
	light.light_color=Color("fff1d6")
	light.light_energy=1.35
	light.shadow_enabled=true
	light.shadow_blur=1.5
	add_child(light)

func _setup_plane():
	plane=StaticBody3D.new()
	plane.collision_layer=1
	plane.collision_mask=0
	var cs=CollisionShape3D.new()
	var box=BoxShape3D.new()
	box.size=Vector3(140.,.2,140.)
	cs.shape=box
	plane.add_child(cs)
	plane.position=Vector3(center.x,ground_y-.101,center.z)
	add_child(plane)

func _setup_dots():
	dots=MultiMeshInstance3D.new()
	dots.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dot_mesh=PlaneMesh.new()
	dot_mesh.size=Vector2(.052,.052)
	dots.multimesh=MultiMesh.new()
	dots.multimesh.mesh=dot_mesh
	dot_shader=Shader.new()
	dot_shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float reveal_radius = 9999.0;
uniform vec2 reveal_center = vec2(0.0);
varying vec4 v_col;
varying vec3 v_world;
void vertex() {
	v_col = COLOR;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 q = UV - vec2(0.5);
	if (length(q) > 0.5) discard;
	float d = distance(v_world.xz, reveal_center);
	if (d > reveal_radius) discard;
	float edge = smoothstep(reveal_radius - 0.7, reveal_radius, d);
	vec3 col = mix(v_col.rgb, vec3(1.0), edge * 0.65);
	float a = mix(v_col.a, 1.0, edge * 0.75);
	// bright popping halo just behind the reveal frontier
	float halo = smoothstep(reveal_radius - 1.8, reveal_radius - 0.5, d) * (1.0 - edge);
	col = mix(col, vec3(0.75, 1.0, 0.92), halo * 0.5);
	a = clamp(a + halo * 0.35, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = a;
}"""
	dots_mat=ShaderMaterial.new()
	dots_mat.shader=dot_shader
	dots_mat.set_shader_parameter("reveal_radius",9999.0)
	dots.material_override=dots_mat
	add_child(dots)
	update_dots(4.,4.)

func set_reveal(radius:float):
	if dots_mat:
		dots_mat.set_shader_parameter("reveal_radius",radius)

func update_dots(hx,hz=-999999.0):
	if hx is Vector2:
		hz=hx.y;hx=hx.x
	elif hz<=-999998.0:
		hz=hx
	hx=ceilf(float(hx)/SPACING)*SPACING
	hz=ceilf(float(hz)/SPACING)*SPACING
	hz=ceilf(hz/SPACING)*SPACING
	if absf(float(hx)-dots_half.x)<.001 and absf(float(hz)-dots_half.y)<.001:return
	dots_half=Vector2(hx,hz)
	var nx=int(round(2.*hx/SPACING))+1
	var nz=int(round(2.*hz/SPACING))+1
	var total=nx*nz
	var mm=MultiMesh.new()
	mm.mesh=dot_mesh
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.instance_count=total
	var maxr=maxf(hx,hz)
	var idx=0
	for ix in nx:
		var dx=-hx+ix*SPACING
		for iz in nz:
			var dz=-hz+iz*SPACING
			mm.set_instance_transform(idx,Transform3D(Basis.IDENTITY,Vector3(dx,0.,dz)))
			mm.set_instance_color(idx,dot_color(dx,dz,maxr))
			idx+=1
	dots.multimesh=mm
	dots.position=Vector3(center.x,ground_y+.006,center.z)
	if dots_mat:dots_mat.set_shader_parameter("reveal_center",Vector2(center.x,center.z))

func dot_color(dx:float,dz:float,maxr:float) -> Color:
	var nd=clampf(Vector2(dx,dz).length()/maxr,0.,1.)
	var alpha=lerpf(.88,.06,pow(nd,.82))
	return Color(DOT_COLOR.r,DOT_COLOR.g,DOT_COLOR.b,alpha)

func vehicle_world_aabb() -> AABB:
	var has=false
	var box=AABB()
	if build.has_main():
		box=build.car_cabin_group_aabb();has=true
	elif car.cab_installed:
		var cd=DB.BASE_COMPONENTS.cab_standard
		box=cd.box;has=true
	elif car.chassis_installed:
		var ch=DB.BASE_COMPONENTS.chassis_standard
		box=AABB(ch.origin-ch.size*.5,ch.size);has=true
	if car.chassis_installed:
		var ch2=DB.BASE_COMPONENTS.chassis_standard
		var cb=AABB(ch2.origin-ch2.size*.5,ch2.size)
		if !has:box=cb;has=true
		else:box=box.merge(cb)
	if !has:return AABB(center,Vector3.ZERO)
	# Transform local box corners to world AABB
	var lo=Vector3(INF,INF,INF);var hi=Vector3(-INF,-INF,-INF)
	for i in 8:
		var s=Vector3(box.end.x if i&1 else box.position.x,box.end.y if i&2 else box.position.y,box.end.z if i&4 else box.position.z)
		var w=car.to_global(s)
		lo=lo.min(w);hi=hi.max(w)
	return AABB(lo,hi-lo)

func _rot_extents_2d(size:Vector3,yaw:float) -> Vector2:
	var c=absf(cos(yaw));var s=absf(sin(yaw))
	return Vector2(c*size.x*.5+s*size.z*.5,s*size.x*.5+c*size.z*.5)

func compute_dot_half(for_size:Vector3=Vector3.ZERO,yaw:=0.) -> Vector2:
	var va=vehicle_world_aabb()
	var vhx=maxf(absf(va.position.x-center.x),absf(va.end.x-center.x))
	var vhz=maxf(absf(va.position.z-center.z),absf(va.end.z-center.z))
	var ex=_rot_extents_2d(for_size,yaw) if for_size!=Vector3.ZERO else Vector2.ZERO
	return Vector2(maxf(4.,vhx+2.5+ex.x*2.),maxf(4.,vhz+2.5+ex.y*2.))

func ray_from_world(o:Vector3,d:Vector3) -> Dictionary:
	return {"o":o,"d":d}

func ray_ground(o:Vector3,d:Vector3) -> Variant:
	if absf(d.y)<.00001:return null
	var t=(ground_y-o.y)/d.y
	if t<0.:return null
	return o+d*t

func ground_plan_ok(pos:Vector3,size:Vector3,yaw:float) -> Dictionary:
	var ex=_rot_extents_2d(size,yaw)
	var dx=pos.x-center.x;var dz=pos.z-center.z
	if absf(dx)+ex.x>dots_half.x+.001 or absf(dz)+ex.y>dots_half.y+.001:
		return {"ok":false,"reason":"超出版图点阵范围"}
	var va=vehicle_world_aabb()
	if va.size!=Vector3.ZERO:
		var cur=AABB(Vector3(pos.x-ex.x,ground_y,pos.z-ex.y),Vector3(ex.x*2.,.1,ex.y*2.))
		var vflat=AABB(Vector3(va.position.x,ground_y,va.position.z),Vector3(va.size.x,.1,va.size.z))
		if cur.grow(-.03).intersects(vflat):return {"ok":false,"reason":"与车辆重叠"}
	return {"ok":true,"pos":Vector3(pos.x,ground_y+size.y*.5,pos.z)}

# ---------------------------------------------------------------------------
# Ground rigid objects and carried pieces
# ---------------------------------------------------------------------------
func spec_for(kind:String,data:Dictionary) -> Dictionary:
	match kind:
		"furniture":
			var fk=int(data.get("k",-1))
			if fk>=0 and fk<DB.furniture_count():
				var fd=DB.furniture_def(fk)
				return {"size":car.cabin.SIZE[fk],"mass":maxf(2.,float(fd.get("kg",10.)))}
			return {"size":Vector3(.6,.6,.6),"mass":8.}
		"extension":
			var d=DB.extension(str(data.get("def","")))
			var sz=Vector3(1.,1.,.2)
			if d.get("type","")=="opening":
				var w=float(data.get("w",d.get("size",Vector2(.9,1.8)).x))
				var h=float(data.get("h",d.get("size",Vector2(.9,1.8)).y))
				sz=Vector3(maxf(.2,w),maxf(.2,h),.12)
			elif d.get("type","")=="attachment":
				sz=d.size
			return {"size":sz,"mass":maxf(2.,float(d.get("kg",10.)))}
		"cabin":
			if data.has("_visual_size"):return {"size":data._visual_size,"mass":float(data.get("_mass",100.))}
			var md=DB.extension(str(data.get("main","cabin_standard")))
			var box:AABB=md.get("box",AABB(Vector3(-1.5,.7,-1.1),Vector3(3.,2.2,6.)))
			return {"size":box.size,"mass":maxf(20.,float(data.get("_mass",md.get("kg",100.))))}
		"structure":
			var sd=DB.extension(str(data.get("def","struct_wall")))
			var sz2:Vector3=data.get("size",sd.default_size)
			var area=sz2.x*sz2.z
			if sd.get("axis","")=="x":area=sz2.y*sz2.z
			elif sd.get("axis","")=="z":area=sz2.x*sz2.y
			return {"size":sz2,"mass":maxf(2.,float(sd.get("kg_m2",12.))*area)}
		"wheel":
			return {"size":Vector3(1.04,1.04,.33),"mass":24.}
		"cab":
			var cd=DB.BASE_COMPONENTS.cab_standard
			return {"size":cd.box.size,"mass":float(cd.kg)}
		"chassis":
			var ch=DB.BASE_COMPONENTS.chassis_standard
			return {"size":ch.size,"mass":float(ch.kg)}
		"fuel_tank":
			var td=DB.BASE_COMPONENTS.fuel_tank
			return {"size":td.size,"mass":float(td.kg)}
	return {"size":Vector3(1.,1.,1.),"mass":10.}

func spawn_object(kind:String,data:Dictionary,pos:Vector3,yaw:=0.,prebuilt_visual=null) -> Dictionary:
	var sp=spec_for(kind,data)
	var size:Vector3=sp.size
	var mass:float=sp.mass
	var body=RigidBody3D.new()
	body.mass=clampf(mass,4.,600.)
	body.collision_layer=1
	body.collision_mask=1
	body.linear_damp=2.4
	body.angular_damp=3.5
	body.gravity_scale=1.
	var cs=CollisionShape3D.new()
	if kind=="wheel":
		var cyl=CylinderShape3D.new()
		cyl.radius=.52;cyl.height=.33
		cs.shape=cyl
		cs.rotation.z=PI*.5
	else:
		var box=BoxShape3D.new()
		box.size=size
		cs.shape=box
	body.add_child(cs)
	var vis:Node3D=prebuilt_visual if prebuilt_visual else make_visual(kind,data,size)
	body.add_child(vis)
	var id=next_id;next_id+=1
	body.set_meta("ground_id",id)
	add_child(body)
	body.position=pos
	body.rotation.y=yaw
	var obj={"id":id,"kind":kind,"data":data,"body":body,"visual":vis,"size":size,"mass":mass,"rot":yaw}
	objects.append(obj)
	return obj

func remove_object(obj:Dictionary):
	objects.erase(obj)
	if drag.get("obj",null)==obj:drag={}
	var b=obj.get("body",null)
	if b and is_instance_valid(b):b.queue_free()

func pick_object(o:Vector3,d:Vector3) -> Dictionary:
	var space=world.get_world_3d().direct_space_state
	var q=PhysicsRayQueryParameters3D.create(o,o+d*60.,1)
	var hit=space.intersect_ray(q)
	if hit and hit.collider and hit.collider.has_meta("ground_id"):
		var gid=int(hit.collider.get_meta("ground_id"))
		for obj in objects:
			if obj.id==gid:return obj
	return {}

# ---------------------------------------------------------------------------
# Visual builders
# ---------------------------------------------------------------------------
func _part_box(root:Node3D,pos:Vector3,size:Vector3,color:String,mode:="enamel",radius:=.02):
	return G.part(root,pos,size,color,mode,radius)

func make_visual(kind:String,data:Dictionary,size:Vector3) -> Node3D:
	var root=Node3D.new()
	match kind:
		"furniture":
			var fk=int(data.get("k",-1))
			if fk>=0 and fk<DB.furniture_count():
				FArt.build(fk,root,DB.furniture_def(fk),Vector3.ZERO)
		"extension":
			var d=DB.extension(str(data.get("def","")))
			var body_col=str(d.get("color",build.style().get("body","f3ead6")))
			var trim=build.style().get("trim","33817d")
			if d.get("type","")=="opening":
				if d.get("opening","")=="window" or d.get("opening","")=="hatch":
					G.box(root,Vector3.ZERO,Vector3(size.x,size.y,.025),d.get("color","428e9f"))
				else:
					_part_box(root,Vector3.ZERO,Vector3(size.x-.04,size.y-.04,.06),body_col)
					_part_box(root,Vector3(0,0,.036),Vector3(size.x*.6,size.y*.68,.014),trim)
				# frame
				_part_box(root,Vector3(0,size.y*.5,.0),Vector3(size.x+.1,.07,.1),build.style().get("frame","274450"))
				_part_box(root,Vector3(0,-size.y*.5,.0),Vector3(size.x+.1,.07,.1),build.style().get("frame","274450"))
				_part_box(root,Vector3(-size.x*.5,0,0),Vector3(.07,size.y,.1),build.style().get("frame","274450"))
				_part_box(root,Vector3(size.x*.5,0,0),Vector3(.07,size.y,.1),build.style().get("frame","274450"))
			else:
				_part_box(root,Vector3.ZERO,size-Vector3.ONE*.02,body_col)
				_part_box(root,Vector3(0,size.y*.5-.08,0),Vector3(size.x+.03,.06,size.z+.03),trim)
				_part_box(root,Vector3(0,size.y*.5-.55,size.z*.5+.004),Vector3(size.x*.5,.34,.014),build.style().get("glass","428e9f"))
		"structure":
			var sd=DB.extension(str(data.get("def","struct_wall")))
			var col=str(build.style().get("floor","b78052")) if sd.get("piece","")=="floor" else str(build.style().get("body","f3ead6"))
			var mode="oak" if sd.get("piece","")=="floor" else "enamel"
			_part_box(root,Vector3.ZERO,size-Vector3.ONE*.01,col,mode,.015)
		"cab":
			root.add_child(_capture_subtree(car.cab_nodes,DB.BASE_COMPONENTS.cab_standard.box.get_center()))
		"wheel":
			var tire=G.cyl(root,Vector3.ZERO,.52,.33,"262d3a",1.,28)
			tire.rotation.z=PI*.5
			G.cyl(root,Vector3.ZERO,.27,.35,"9aa7a4",1.,24).rotation.z=PI*.5
		"fuel_tank":
			var td=DB.BASE_COMPONENTS.fuel_tank
			var tsz:Vector3=td.size
			_part_box(root,Vector3.ZERO,tsz,"cf8c3c","enamel",.055)
			_part_box(root,Vector3(0,tsz.y*.5+.015,0),Vector3(tsz.x*.62,.05,tsz.z*.78),"d7a33f","alloy",.018)
			for z in [-.32,.32]:
				_part_box(root,Vector3(0,0,z*tsz.z),Vector3(tsz.x+.035,.045,tsz.z*.075),"27343c","rubber",.01)
			G.cyl(root,Vector3(-tsz.x*.28,tsz.y*.5+.04,tsz.z*.28),.065,.09,"27343c",1.,14)
		"chassis":
			var ch=DB.BASE_COMPONENTS.chassis_standard
			var c=ch.origin
			var content=Node3D.new()
			content.position=-c
			root.add_child(content)
			_part_box(content,Vector3(0,.55,1.25),Vector3(2.24,.16,8.6),"1f343d","steel",.03)
			for sx in [-1,1]:
				_part_box(content,Vector3(sx*.78,.66,-2.1),Vector3(.18,.25,3.6),"2a4a55","steel",.03)
				_part_box(content,Vector3(sx*.78,.66,4.0),Vector3(.18,.25,3.3),"2a4a55","steel",.03)
				_part_box(content,Vector3(sx*.9,.74,1.25),Vector3(.12,.08,8.3),"ffb64f","alloy",.015)
				# semicircular rear wheel arches matching the vehicle-mounted guards
				var arch=WheelArch.build(sx)
				var arch_body=MeshInstance3D.new()
				arch_body.mesh=arch.body
				arch_body.material_override=G.finish("f3ead6","enamel")
				content.add_child(arch_body)
				var arch_trim=MeshInstance3D.new()
				arch_trim.mesh=arch.trim
				arch_trim.material_override=G.finish("33817d","enamel")
				content.add_child(arch_trim)
		"cabin":
			if data.has("_visual") and data._visual and is_instance_valid(data._visual):
				root.add_child(data._visual)
			else:
				var md=DB.extension(str(data.get("main","cabin_standard")))
				if md.is_empty():md=DB.extension("cabin_standard")
				var box:AABB=md.box
				var content=Node3D.new()
				content.position=-box.get_center()
				root.add_child(content)
				var st=md.get("style",DB.PALETTE_DEFAULT)
				_part_box(content,box.get_center(),box.size-Vector3(.08,.06,.08),st.body,"enamel",.06)
				_part_box(content,Vector3(box.get_center().x,box.end.y-.05,box.get_center().z),Vector3(box.size.x-.25,.05,box.size.z-.25),st.floor,"oak",.02)
		_:
			_part_box(root,Vector3.ZERO,size,"888888")
	if kind=="wheel":
		root.queue_free()
		return Node3D.new()
	return root

func _capture_subtree(nodes:Array,center_local:Vector3) -> Node3D:
	var content=Node3D.new()
	content.position=-center_local
	var car_inv=car.global_transform.affine_inverse()
	for n in nodes:
		if !is_instance_valid(n) or !(n is MeshInstance3D):continue
		if !n.is_visible_in_tree():continue
		var m=MeshInstance3D.new()
		m.mesh=n.mesh
		m.material_override=n.material_override
		m.cast_shadow=n.cast_shadow
		m.transform=car_inv*n.global_transform
		content.add_child(m)
	return content

func capture_cabin_visual() -> Dictionary:
	var aabb=build.car_cabin_group_aabb()
	var content=Node3D.new()
	var car_inv=car.global_transform.affine_inverse()
	for root_node in [build.art,car.cabin]:
		if !is_instance_valid(root_node):continue
		for n in root_node.find_children("*","MeshInstance3D",true,false):
			if !n.is_visible_in_tree():continue
			# skip grid preview planes / non-world helpers
			var m=MeshInstance3D.new()
			m.mesh=n.mesh
			m.material_override=n.material_override
			m.cast_shadow=n.cast_shadow
			m.transform=car_inv*n.global_transform
			content.add_child(m)
	var center=aabb.get_center()
	content.position=-center
	var root=Node3D.new()
	root.add_child(content)
	return {"visual":root,"size":aabb.size,"mass":maxf(20.,build.dry_mass)}

func capture_art_visual(node_name:String, center_world:Vector3) -> Node3D:
	if !build or !build.art:return null
	var node=build.art.find_child(node_name,true,false)
	if node==null:return null
	var inv=car.global_transform.affine_inverse()
	var pivot=car.to_local(center_world)
	var content=Node3D.new()
	content.position=-pivot
	var nodes=[]
	if node is MeshInstance3D:nodes.append(node)
	nodes.append_array(node.find_children("*","MeshInstance3D",true,false))
	for n in nodes:
		if !is_instance_valid(n) or !n.is_visible_in_tree():continue
		var m=MeshInstance3D.new()
		m.mesh=n.mesh
		m.material_override=n.material_override
		m.cast_shadow=n.cast_shadow
		m.transform=inv*n.global_transform
		content.add_child(m)
	if content.get_child_count()==0:return null
	var root=Node3D.new()
	root.add_child(content)
	return root

func capture_wheel_visual(slot:String) -> Node3D:
	var unit=car.wheels.get(slot,null)
	if !unit or !unit.wheel:return Node3D.new()
	var pivot=car.to_local(unit.wheel.global_position)
	var inv=car.global_transform.affine_inverse()
	var content=Node3D.new()
	content.position=-pivot
	for n in unit.wheel.find_children("*","MeshInstance3D",true,false):
		if !n.is_visible_in_tree():continue
		var m=MeshInstance3D.new()
		m.mesh=n.mesh
		m.material_override=n.material_override
		m.transform=inv*n.global_transform
		content.add_child(m)
	var root=Node3D.new()
	root.add_child(content)
	return root

# ---------------------------------------------------------------------------
# Drag / float / tilt visuals
# ---------------------------------------------------------------------------
func begin_object_drag(obj:Dictionary):
	drag={"obj":obj,"vel":Vector3.ZERO,"last":obj.body.global_position}
	var b:RigidBody3D=obj.body
	b.freeze=true
	b.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
	b.gravity_scale=0.
	b.linear_velocity=Vector3.ZERO
	b.angular_velocity=Vector3.ZERO

func _drag_tilt(vel:Vector3,size:Vector3)->Basis:
	# Inertia sway: the held item lags BEHIND the drag direction (top leans opposite to velocity).
	# Small items keep a small cap; large items are limited so their corners stay clear of the ground.
	var max_t=0.10
	var k=0.030
	var pitch=clampf(-vel.z*k,-max_t,max_t)
	var roll=clampf(vel.x*k,-max_t,max_t)
	return Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)

func _min_corner_y(b:Basis,half:Vector3)->float:
	var lo=1e9
	for i in 8:
		var s=Vector3(half.x if i&1 else -half.x,half.y if i&2 else -half.y,half.z if i&4 else -half.z)
		lo=minf(lo,(b*s).y)
	return lo

func _tilt_extra_drop(tilt:Basis,base:Basis,size:Vector3)->float:
	# Extra vertical clearance so no corner dips below the upright baseline while swaying.
	var half=size*.5
	return maxf(0.0,_min_corner_y(base,half)-_min_corner_y(tilt*base,half))

func update_object_drag(target_center:Vector3,dt:float):
	if drag.is_empty():return
	var obj:Dictionary=drag.obj
	var b:RigidBody3D=obj.body
	var cur=b.global_position
	var newp=cur.lerp(target_center,1.-exp(-dt*24.))
	var v=(newp-cur)/maxf(dt,.001)
	drag.vel=drag.vel.lerp(v,1.-exp(-dt*10.))
	b.global_position=newp
	b.rotation.y=obj.rot
	var base=Basis(Vector3.UP,obj.rot)
	var tilt=_drag_tilt(drag.vel,obj.size)
	var extra=_tilt_extra_drop(tilt,base,obj.size)
	var lift=0.02+extra+0.012*sin(time*5.)
	var local_basis=base.inverse()*(tilt*base)
	obj.visual.transform=Transform3D(local_basis,Vector3(0.,lift,0.))

func end_object_drag(target_center:Vector3):
	if drag.is_empty():return
	var obj:Dictionary=drag.obj
	var b:RigidBody3D=obj.body
	b.freeze=false
	b.gravity_scale=1.
	b.global_position=target_center
	b.rotation=Vector3(0.,obj.rot,0.)
	obj.visual.transform=Transform3D.IDENTITY
	b.linear_velocity=Vector3.ZERO
	b.angular_velocity=Vector3.ZERO
	b.sleeping=false
	drag={}

func begin_carried(kind:String,data:Dictionary,visual:Node3D,pos:Vector3,yaw:=0.,prebuilt_size=Vector3.ZERO,prebuilt_mass=0.,world_basis=null,rotate_axis:=Vector3.UP) -> void:
	var size=prebuilt_size if prebuilt_size!=Vector3.ZERO else spec_for(kind,data).size
	var mass=prebuilt_mass if prebuilt_mass>0. else spec_for(kind,data).mass
	if visual.get_parent():visual.reparent(self)
	else:add_child(visual)
	visual.global_position=pos
	carried={"kind":kind,"data":data,"visual":visual,"size":size,"mass":mass,"rot":yaw,"vel":Vector3.ZERO,"last":pos,"last_valid_ground":Vector3.ZERO,"has_ground":false}
	if world_basis is Basis:
		visual.global_basis=world_basis
		carried["carry_basis0"]=world_basis
		carried["carry_axis"]=rotate_axis.normalized() if rotate_axis.length()>0.001 else Vector3.UP
		carried["carry_rot0"]=yaw
		carried["hold_basis"]=world_basis
	else:
		visual.global_basis=Basis(Vector3.UP,yaw)
	drag={"mode":"carried"}

func clear_carried(keep_visual:=false):
	if carried.is_empty():return
	var v=carried.visual
	if v and is_instance_valid(v) and !keep_visual:
		if v.get_parent():v.get_parent().remove_child(v)
		v.queue_free()
	carried={}
	if drag.get("mode","")=="carried":drag={}

func update_carried(target:Vector3,dt:float):
	if carried.is_empty():return
	var v:Node3D=carried.visual
	var cur=v.global_position
	var newp=cur.lerp(target,1.-exp(-dt*22.))
	var vel=(newp-cur)/maxf(dt,.001)
	carried.vel=carried.vel.lerp(vel,1.-exp(-dt*10.))
	var base:Basis
	if carried.has("hold_basis"):
		base=carried["hold_basis"]
	elif carried.has("carry_basis0"):
		base=Basis(carried["carry_axis"],float(carried.rot)-float(carried.get("carry_rot0",0.0)))*carried["carry_basis0"]
	else:
		base=Basis(Vector3.UP,float(carried.rot))
	var tilt=_drag_tilt(carried.vel,carried.size)
	var extra=_tilt_extra_drop(tilt,base,carried.size)
	var lift=0.115+extra+0.012*sin(time*5.)
	v.global_position=newp+Vector3(0.,lift,0.)
	v.global_basis=tilt*base

func apply_tilt(visual:Node3D,vel:Vector3,yaw:float,dt:float,size:=Vector3.ONE):
	var base=Basis(Vector3.UP,yaw)
	var tilt=_drag_tilt(vel,size)
	var extra=_tilt_extra_drop(tilt,base,size)
	visual.transform=Transform3D(base.inverse()*(tilt*base),Vector3(0.,0.02+extra,0.))

# ---------------------------------------------------------------------------
# Drop planning / attaching / warehouse return
# ---------------------------------------------------------------------------
func local_ray(o:Vector3,d:Vector3) -> Dictionary:
	return {"o":car.to_local(o),"d":car.global_basis.inverse()*d}

func wheel_socket_under_ray(o:Vector3,d:Vector3) -> String:
	var best=""
	var best_dist=.85
	for key in car.SLOTS:
		if car.wheel_installed.get(key,false):continue
		var unit=car.wheels[key]
		var socket_world=car.to_global(unit.mount+Vector3.UP*0.52)
		var to=socket_world-o
		var t=to.dot(d)
		if t<0.:continue
		var dist=(to-d*t).length()
		if dist<best_dist:
			best_dist=dist;best=key
	return best

func _ray_aabb(o:Vector3,d:Vector3,box:AABB) -> bool:
	var tmin=-INF;var tmax=INF
	for i in 3:
		if absf(d[i])<.00001:
			if o[i]<box.position[i] or o[i]>box.end[i]:return false
		else:
			var t1=(box.position[i]-o[i])/d[i];var t2=(box.end[i]-o[i])/d[i]
			if t1>t2:
				var tmp=t1;t1=t2;t2=tmp
			tmin=maxf(tmin,t1);tmax=minf(tmax,t2)
			if tmin>tmax:return false
	return tmax>=0.

func plan_drop(kind:String,data:Dictionary,size:Vector3,yaw:float,o:Vector3,d:Vector3,snap:bool) -> Dictionary:
	var lr=local_ray(o,d)
	var gp=ray_ground(o,d)
	var va=vehicle_world_aabb()
	var over_vehicle=va.size!=Vector3.ZERO and _ray_aabb(o,d,va.grow(.35))
	if kind=="furniture":
		var fk=int(data.get("k",-1))
		if fk<0 or fk>=DB.furniture_count():
			return {"type":"ground","ok":false,"reason":"未知家具"}
		if build.has_main() and car.cabin:
			var hit=car.cabin._ray_surface(lr.o,lr.d,60.,fk)
			if !hit.is_empty():
				if hit.get("blocked",false):
					return {"type":"car","ok":false,"reason":str(hit.get("reason","该表面不能安装")),"k":fk}
				var val=car.cabin._validate_at(fk,hit.surface,hit.uv,yaw,true)
				if val.get("ok",false):
					return {"type":"car","ok":true,"reason":"","host":hit.surface.key,"surface":hit.surface,
						"uv":val.uv,"pos":val.pos,"basis":val.basis,"angle":val.angle,"k":fk,"val":val}
				return {"type":"car","ok":false,"reason":str(val.get("reason","无法安装")),"k":fk,
					"surface":hit.surface,"uv":val.get("uv",hit.uv),"pos":val.get("pos",Vector3.ZERO),
					"basis":val.get("basis",Basis.IDENTITY),"val":val}
	if kind=="extension":
		if build.has_main():
			var hit=build.pick_surface(lr.o,lr.d,40.)
			if !hit.is_empty() and hit.surface.host_kind!="attachment":
				var uv:Vector2=hit.uv
				if snap:uv=build.snap_face_uv({"half_u":hit.surface.half_u,"half_v":hit.surface.half_v},uv,.25)
				var target_sz=Vector2.ZERO
				if data.has("w") and data.has("h"):
					target_sz=Vector2(float(data.w),float(data.h))
				var plan=build.plan_extension(str(data.def),hit.surface.host,hit.surface.face,uv,"",true,target_sz)
				if plan.get("ok",false):
					return {"type":"car","ok":true,"reason":"","host":hit.surface.host,"face":hit.surface.face,"uv":Vector2(plan.u,plan.v),"plan":plan}
				if plan.get("reason","")!="请先安装主车厢":
					return {"type":"car","ok":false,"reason":plan.get("reason","无法安装")}
	elif kind=="cabin":
		if over_vehicle:
			if !car.chassis_installed:return {"type":"car","ok":false,"reason":"请先安装车底盘"}
			return {"type":"car","ok":true,"reason":"","mount":"chassis"}
	elif kind=="structure":
		if build.has_main() and over_vehicle:
			var sd=DB.extension(str(data.def))
			var ib=build.inner_box()
			var target_y=ib.position.y+size.y*.5
			if sd.get("piece","")=="roof":target_y=ib.end.y-size.y*.5
			if absf(lr.d.y)>.00001:
				var t=(target_y-lr.o.y)/lr.d.y
				if t>0.:
					var p=lr.o+lr.d*t
					var c=build._clamp_structure(str(data.def),p,size)
					var box=AABB(c.pos-c.size*.5,c.size)
					var conflict=build._structure_conflict(box,"")
					if conflict=="":return {"type":"car","ok":true,"reason":"","pos":c.pos,"size":c.size}
					return {"type":"car","ok":false,"reason":conflict}
			return {"type":"car","ok":false,"reason":"请瞄向车厢空间"}
	elif kind=="wheel":
		var slot=wheel_socket_under_ray(o,d)
		if slot!="":return {"type":"car","ok":true,"reason":"","slot":slot}
		if over_vehicle and car.chassis_installed:
			return {"type":"car","ok":false,"reason":"没有空闲轮位"}
	elif kind=="cab":
		var cd=DB.BASE_COMPONENTS.cab_standard
		if car.chassis_installed and _ray_aabb(lr.o,lr.d,cd.box.grow(.7)):
			if car.cab_installed:return {"type":"car","ok":false,"reason":"车头位置已有组件"}
			return {"type":"car","ok":true,"reason":"","mount":"cab"}
	elif kind=="fuel_tank":
		if over_vehicle:
			if car.fuel_tank_installed:return {"type":"car","ok":false,"reason":"油箱已经安装"}
			if !car.chassis_installed:return {"type":"car","ok":false,"reason":"请先安装车底盘"}
			var lim=car.fuel_tank_limits() if car.has_method("fuel_tank_limits") else Vector2(-.3,3.12)
			var lpos=Vector3(.55,.50,1.55)
			var ty=.50
			if absf(lr.d.y)>.0001:
				var tt=(ty-lr.o.y)/lr.d.y
				if tt>0.:
					var pnt=lr.o+lr.d*tt
					lpos=Vector3(clampf(pnt.x,-1.0,1.0),.50,clampf(pnt.z,lim.x,lim.y))
			return {"type":"car","ok":true,"reason":"","mount":"fuel_tank","local_pos":lpos}
	elif kind=="chassis":
		if !car.chassis_installed:
			var ch=DB.BASE_COMPONENTS.chassis_standard
			if !has_any_on_vehicle() and _ray_aabb(lr.o,lr.d,AABB(ch.origin-ch.size*.5-Vector3(1.,0.,.5),ch.size+Vector3(2.,2.,1.))):
				return {"type":"car","ok":true,"reason":"","mount":"chassis"}
		elif over_vehicle:
			return {"type":"car","ok":false,"reason":"车辆已有车底盘"}
	if gp==null:return {"type":"ground","ok":false,"reason":"超出地面点阵范围"}
	var check=ground_plan_ok(gp,size,yaw)
	if !check.get("ok",false):return {"type":"ground","ok":false,"reason":check.get("reason","无法放置")}
	return {"type":"ground","ok":true,"reason":"","pos":check.pos}

func has_any_on_vehicle() -> bool:
	if car.cab_installed or car.fuel_tank_installed:return true
	for key in car.SLOTS:
		if car.wheel_installed.get(key,false):return true
	if build.has_main() or !build.structures.is_empty() or !build.extensions.is_empty():return true
	if car.cabin and car.cabin.any_placed():return true
	return false

func commit_drop_car(plan:Dictionary,kind:String,data:Dictionary) -> Dictionary:
	match kind:
		"furniture":
			if car.cabin and plan.has("surface"):
				var fres=car.cabin.editor_install(data,plan.surface,plan.uv,float(plan.get("angle",0.)))
				if fres.get("ok",false):return {"ok":true,"k":int(fres.get("k",-1))}
				return fres
			return {"ok":false,"reason":"无法安装家具"}
		"extension":
			var r=build.restore_extension(data,str(plan.host),str(plan.face),plan.uv)
			return r
		"cabin":
			build.restore_cabin_snapshot(data)
			return {"ok":true}
		"structure":
			var r2=build.add_structure(str(data.def),plan.pos,plan.size)
			return r2
		"wheel":
			var slot=str(plan.slot)
			var tire=data.get("tire",null)
			if tire==null:return {"ok":false,"reason":"缺少轮胎数据"}
			if car.install_wheel(slot,tire):
				return {"ok":true,"slot":slot}
			return {"ok":false,"reason":"无法安装轮胎"}
		"cab":
			car.set_cab_installed(true)
			return {"ok":true}
		"chassis":
			car.set_chassis_installed(true)
			return {"ok":true}
		"fuel_tank":
			if plan.has("local_pos"):
				car.fuel_tank_pos=Vector3(plan.local_pos.x,.50,plan.local_pos.z)
			car.set_fuel_tank_installed(true)
			car.refresh_base_fit()
			return {"ok":true}
	return {"ok":false,"reason":"无法安装"}

func return_to_warehouse(kind:String,data:Dictionary) -> Dictionary:
	match kind:
		"furniture":
			var fk=int(data.get("k",-1))
			if car.cabin:return car.cabin.editor_store(fk)
			return {"ok":false,"reason":"无法回收家具"}
		"extension":
			build.return_def(str(data.def),int(data.get("hp",100)))
			return {"ok":true}
		"cabin":
			build.dispose_cabin_snapshot(data)
			return {"ok":true}
		"structure":
			return {"ok":true} # blueprints are unlimited
		"wheel":
			if data.get("tire",null)!=null:car.add_wheel_stock(data.tire)
			return {"ok":true}
		"cab","chassis","fuel_tank":
			return {"ok":false,"reason":"必须件不能收入仓库"}
	return {"ok":false,"reason":"无法回收"}

func remove_object_visual(obj:Dictionary):
	var v=obj.get("visual",null)
	if v and is_instance_valid(v):
		if v.get_parent():v.get_parent().remove_child(v)
		v.queue_free()

func return_object(obj:Dictionary) -> Dictionary:
	var res=return_to_warehouse(str(obj.kind),obj.data)
	if !res.get("ok",false):return res
	if drag.get("obj",null)==obj:drag={}
	var b=obj.body
	if b and is_instance_valid(b):b.queue_free()
	objects.erase(obj)
	return res

func return_carried() -> Dictionary:
	if carried.is_empty():return {"ok":false}
	var res=return_to_warehouse(str(carried.kind),carried.data)
	if !res.get("ok",false):return res
	clear_carried(false)
	return res

func drop_carried_to_ground(pos:Vector3,yaw:float) -> Dictionary:
	if carried.is_empty():return {}
	var kind=str(carried.kind)
	var data=carried.data
	var vis:Node3D=carried.visual
	if vis and is_instance_valid(vis):
		if vis.get_parent():vis.get_parent().remove_child(vis)
		vis.transform=Transform3D.IDENTITY
	var obj=spawn_object(kind,data,pos,yaw,vis)
	carried={}
	drag={}
	return obj

func drop_carried_to_ground_with_plan(plan:Dictionary) -> Dictionary:
	if carried.is_empty():return {}
	return drop_carried_to_ground(plan.pos,float(carried.rot))

func drop_object_to_ground(obj:Dictionary,pos:Vector3) -> void:
	end_object_drag(pos)

func return_all_to_warehouse(force:=false,editor=null):
	# Return all ground objects and carried pieces. Required cab/chassis are
	# restored onto the vehicle instead of being warehoused.
	for obj in objects.duplicate():
		var kind=str(obj.kind)
		if kind in ["cab","chassis","fuel_tank"]:
			if kind=="cab":car.set_cab_installed(true)
			elif kind=="chassis":car.set_chassis_installed(true)
			else:car.set_fuel_tank_installed(true)
			remove_object(obj)
		else:
			return_object(obj)
	if !carried.is_empty():
		var kind2=str(carried.kind)
		if kind2=="cab":
			car.set_cab_installed(true);clear_carried(false)
		elif kind2=="chassis":
			car.set_chassis_installed(true);clear_carried(false)
		elif kind2=="fuel_tank":
			car.set_fuel_tank_installed(true);clear_carried(false)
		else:
			return_carried()
	if drag.get("obj",null)!=null:
		drag={}

func has_ground_required_missing() -> bool:
	if !car.chassis_installed or !car.cab_installed or !car.fuel_tank_installed:return true
	if !carried.is_empty() and str(carried.kind) in ["cab","chassis","fuel_tank"]:return true
	for obj in objects:
		if str(obj.kind) in ["cab","chassis","fuel_tank"]:return true
	return false

func shutdown():
	restore_world()

func restore_world():
	if world and world.camera:world.camera.environment=prev_env
	for row in hidden_nodes:
		if is_instance_valid(row[0]):row[0].visible=row[1]
	hidden_nodes.clear()
	for row in hidden_envs:
		if is_instance_valid(row[0]):row[0].environment=row[1]
	hidden_envs.clear()
	if light and is_instance_valid(light):light.queue_free();light=null
	if plane and is_instance_valid(plane):plane.queue_free();plane=null
	if dots and is_instance_valid(dots):dots.queue_free();dots=null
