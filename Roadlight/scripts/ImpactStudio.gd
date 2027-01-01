extends RefCounted
## World-space fragments share a single dynamic mesh. Paint stays in the
## struck part's local space, including on tilting chassis and wheel hubs.
const FX=preload("res://scripts/FieldEffects.gd")
var shards=[]
var stamps=[]
var pool=[]
var holder
var stream
var shader
var budget=180
var density=1.
var rain=0.
var ticks=0.
var rng=RandomNumberGenerator.new()

func clear():
	for d in stamps:
		if is_instance_valid(d[0]):d[0].queue_free()
	for n in pool:
		if is_instance_valid(n):n.queue_free()
	if is_instance_valid(holder):holder.queue_free()
	holder=null
	pool.clear()
	stamps.clear()
	shards.clear()

func _mark():
	if !shader:
		shader=Shader.new()
		shader.code="""
shader_type spatial;
render_mode cull_disabled,depth_draw_opaque;
uniform vec4 ink : source_color;
uniform float seed;
uniform float dry;
uniform float fade;
void fragment(){
	vec2 p=UV*2.-1.;
	float a=atan(p.y,p.x)+seed;
	float v=length(p);
	float ridges=.54+.064*sin(5.*a)+.039*cos(9.*a+seed)+.032*sin(15.*a);
	float shoulder=pow(max(0.,cos(11.*a+sin(4.*a))),18.);
	float bead=length(vec2((fract(a*1.75+.5)-.5)*.56,v-.79-.09*sin(a*4.)));
	float edge=max(ridges+shoulder*.222-v,.046-bead);
	if(edge<fade*.57) discard;
	ALBEDO=ink.rgb*(.86+.14*smoothstep(0.,.12,edge))*(1.-.22*dry);
	ROUGHNESS=mix(.16,.74,dry);
	SPECULAR=.72-.4*dry;
	EMISSION=ink.rgb*(.23-.14*dry);
}
"""
	while pool:
		var obj=pool.pop_back()
		if is_instance_valid(obj):return obj
	var n=MeshInstance3D.new()
	n.mesh=QuadMesh.new()
	n.material_override=ShaderMaterial.new()
	n.material_override.shader=shader
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end=48.
	n.visibility_range_end_margin=5.
	return n

func paint(w,parent,pos,normal,dir,color,size):
	if budget<=0 or normal.length_squared()<.5 or w.camera.global_position.distance_squared_to(pos)>2304.:return
	if !is_instance_valid(parent):parent=w
	var node=_mark()
	if node.get_parent():node.reparent(parent,false)
	else:parent.add_child(node)
	var y=dir.slide(normal)
	if y.length()<.05:y=(Vector3.RIGHT if absf(normal.y)>.8 else Vector3.UP).slide(normal)
	y=y.normalized()
	var stretch=1.+.75*(1.-absf(normal.dot(dir)))
	var basis=Basis(y.cross(normal),y,normal)
	node.global_transform=Transform3D(basis*Basis.from_scale(Vector3(size,size*stretch,size)),pos+normal*rng.randf_range(.003,.006))
	node.material_override.set_shader_parameter("ink",color)
	node.material_override.set_shader_parameter("seed",rng.randf_range(.1,6.))
	node.material_override.set_shader_parameter("dry",0.)
	node.material_override.set_shader_parameter("fade",0.)
	node.show()
	stamps.append([node,0.])
	while stamps.size()>budget:_retire(w,0)

func _retire(w,i):
	var n=stamps[i][0]
	stamps.remove_at(i)
	if !is_instance_valid(n):return
	n.hide()
	if pool.size()<24:
		if n.get_parent()!=w:n.reparent(w,false)
		pool.append(n)
	else:n.queue_free()

func burst(at,axis,color,count,hot=true):
	for i in roundi(count*density):
		if shards.size()>=260:break
		var vel=(axis*rng.randf_range(1.,3.6)+Vector3(rng.randf_range(-2.,2.),rng.randf_range(-.9,2.),rng.randf_range(-2.,2.)))*(1.6 if hot else .72)
		var life=rng.randf_range(.16,.54) if hot else rng.randf_range(.09,.23)
		shards.append([at,vel,color.lerp(Color.WHITE,rng.randf_range(.05,.53)),life,life,hot,i<3])

func short_circuit(w,at,axis,strong=false):
	if w.camera.global_position.distance_squared_to(at)>1600.:return
	var a=axis.normalized()
	for i in (3 if strong else 1):
		var goal=at+a*.10+Vector3(rng.randf_range(-.2,.2),rng.randf_range(-.22,.2),rng.randf_range(-.2,.2))
		FX.line(w,at,goal,"3f9bff",.009,.044)
		FX.line(w,at,goal,"dbffff",.003,.044)
	burst(at,a,Color("ffa24a"),18 if strong else 6)

func step(w,dt):
	ticks+=dt
	if ticks>=.095:
		for i in range(stamps.size()-1,-1,-1):
			var d=stamps[i]
			d[1]+=ticks*(1.+8.*rain)
			if !is_instance_valid(d[0]) or d[1]>26.:
				_retire(w,i)
				continue
			if d[1]<5.:d[0].material_override.set_shader_parameter("dry",smoothstep(.3,4.,d[1]))
			if d[1]>20.:d[0].material_override.set_shader_parameter("fade",smoothstep(20.,26.,d[1]))
		ticks=0.
	if is_instance_valid(holder):stream.clear_surfaces()
	if shards.is_empty():return
	if !is_instance_valid(holder):
		holder=MeshInstance3D.new()
		stream=ImmediateMesh.new()
		holder.mesh=stream
		holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		holder.material_override=mat
		w.add_child(holder)
		holder.top_level=true
	var view=w.camera.global_basis.z
	var started=false
	var rays=12
	for i in range(shards.size()-1,-1,-1):
		var q=shards[i]
		q[3]-=dt
		if q[3]<=0.:
			shards.remove_at(i)
			continue
		q[1].y-=dt*12.
		var dest=q[0]+q[1]*dt
		if q[6] and rays>0 and dt>0.:
			rays-=1
			var h=w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q[0],dest,1|2|32))
			if h:
				dest=h.position+h.normal*.007
				q[1]=q[1].bounce(h.normal)*.43
				q[6]=false
		q[0]=dest
		var axis=q[1].normalized()
		var width=axis.cross(view).normalized()*(.009 if q[5] else .017)*sqrt(q[3]/q[4])
		var back=dest-axis*(.017+q[1].length()*(.018 if q[5] else .007))
		if !started:
			stream.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			started=true
		stream.surface_set_color(q[2]*(1.55 if q[5] else 1.))
		for pt in [dest-width,dest+width,back-width*.3,back-width*.3,dest+width,back+width*.3]:stream.surface_add_vertex(pt)
	if started:stream.surface_end()
