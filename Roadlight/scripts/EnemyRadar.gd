extends MeshInstance3D

# A sweep samples one bearing and origin. The rendered front and the
# sensor use the same clock. Radio packets contain positions, never targets.
const MASK=1|2|4|32
const HALF_ANGLE=PI*.3
const REPORT_TIME=.58
var scout=false
var reach=14.
var radio=10.
var period=2.45
var age=0.
var pause_left=0.
var bearing=0.
var start:Vector3
var reporting=0.
var link_cd=0.
var received=0.
var broadcast_count=0
var sweep_time=1.18
var moving=false
var source
var logic
var signal_ring
static var shader:Shader

func setup(tactics):
	logic=tactics
	source=logic.e
	scout=logic.kind=="scout"
	if scout:
		reach=20.
		radio=34.
		period=1.76
		sweep_time=1.04
	elif logic.kind=="crawler":reach=18.
	elif logic.kind=="prism":reach=21.
	signal_ring=preload("res://scripts/ScrapLob.gd").ring(source,.52,"ff6579" if !scout else "ff7add")
	signal_ring.position.y=.72
	signal_ring.hide()
	name="Pulse"
	top_level=true
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible=false
	mesh=ImmediateMesh.new()
	if !shader:
		shader=Shader.new()
		shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float front;
uniform float limit;
uniform float fade;
uniform vec2 field_offset;
uniform float half_extent=0.;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
void fragment(){
	vec2 field=abs(p+field_offset);
	if(half_extent>0.0 && max(field.x,field.y)>half_extent){discard;}
	float r=length(p);
	float gap=front-r;
	float line=1.-smoothstep(.025,.105,abs(gap));
	float tail=smoothstep(-.04,.04,gap)*exp(-max(0.,gap)*1.45);
	float echo=.23*(1.-smoothstep(.03,.075,abs(gap-.55)));
	float mask=smoothstep(.29,.7,r)*(1.-smoothstep(limit-.2,limit,r));
	ALBEDO=vec3(1.65,.018,.032);
	ALPHA=fade*mask*(.008+.73*line+.29*tail+echo);
}"""
	var material=ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter("limit",reach)
	material_override=material
	pause_left=.16+fmod(source.hover_phase,.65)

func _begin():
	start=source.global_position
	bearing=source.visual_yaw
	age=0.
	moving=true
	var space=get_world_3d().direct_space_state
	var ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*3.,MASK))
	global_position=ground.get("position",source.spawn_pos)+Vector3.UP*.045
	var combat=source.world.combat
	if combat.arena_active:
		var offset=global_position-combat.arena.center
		material_override.set_shader_parameter("field_offset",Vector2(offset.x,offset.z))
		material_override.set_shader_parameter("half_extent",combat.arena.HALF)
	var segments=64 if scout else 28
	var arc=PI if scout else HALF_ANGLE
	var prev=Vector3.ZERO
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments+1:
		var dir=Vector3.FORWARD.rotated(Vector3.UP,bearing+lerpf(-arc,arc,float(i)/segments))
		var edge=start+dir*reach
		var wall=space.intersect_ray(PhysicsRayQueryParameters3D.create(start,edge,MASK))
		var point=wall.get("position",edge)-start
		if i:
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_add_vertex(prev)
			mesh.surface_add_vertex(point)
		prev=point
	mesh.surface_end()
	show()

func accepts(p,origin,yaw):
	if !logic._valid(p):return false
	var off=p.global_position-origin
	if absf(off.y+.85)>3.6:return false
	off.y=0.
	if off.length()>reach:return false
	if !scout and off.length()>.05 and off.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,yaw))<cos(HALF_ANGLE):return false
	return logic.clear_path(p.global_position+Vector3.UP*.85)

func receive(at,live=false):
	if source.dead or source.is_queued_for_deletion() or logic._valid(logic.target):return
	logic.last_seen=at
	logic.memory=4.5
	received=.36 if live else 1.15
	# Investigate the reported bearing and scan it, without instant acquisition.
	if !moving:pause_left=minf(pause_left,.36)

func _broadcast():
	broadcast_count+=1
	var spot=logic.last_seen
	for ally in source.world.combat.enemies:
		if !is_instance_valid(ally) or ally==source or ally.dead:continue
		if ally.global_position.distance_squared_to(source.global_position)<=radio*radio:
			ally.tactics.radar.receive(spot,scout)
	link_cd=.12

func contact(p):
	logic.target=p
	logic.memory=4.5
	logic.last_seen=p.global_position
	reporting=REPORT_TIME
	received=0.
	_broadcast()
	stop_wave()

func stop_wave():
	moving=false
	hide()

func disable():
	stop_wave()
	reporting=0.
	signal_ring.hide()
	logic.target=null
	pause_left=.32

func observe(dt):
	reporting=maxf(reporting-dt,0.)
	link_cd-=dt
	signal_ring.visible=reporting>.025 or (scout and logic._valid(logic.target))
	if signal_ring.visible:
		var phase=1.-reporting/REPORT_TIME if reporting>0. else fmod(source.hover_phase,PI)/PI
		signal_ring.scale=Vector3.ONE*(.55+phase*1.88)
		signal_ring.position.y=.6+phase*.56
		signal_ring.transparency=phase*.88
	received=maxf(received-dt,0.)
	logic.memory=maxf(logic.memory-dt,0.)
	if logic._valid(logic.target) and accepts(logic.target,source.global_position,source.visual_yaw):
		logic.memory=4.5
		logic.last_seen=logic.target.global_position
		if scout and link_cd<=0.:_broadcast()
		return
	logic.target=null
	if !moving:
		pause_left-=dt
		if pause_left>0.:return
		_begin()
	var old=age/sweep_time*reach
	age+=dt
	var front=age/sweep_time*reach
	material_override.set_shader_parameter("front",front)
	material_override.set_shader_parameter("fade",clampf((sweep_time-age)*9.,.18,1.))
	var best=null
	var score=INF
	for p in source.world.players.values():
		if !logic._valid(p):continue
		var d=Vector2(p.global_position.x-start.x,p.global_position.z-start.z).length()
		if d<old-.38 or d>front+.08:continue
		if !accepts(p,start,bearing):continue
		# Only compare contacts caught in this sweep, never hidden players.
		var cost=d+logic.pressure(p)*3.
		if cost<score:
			score=cost
			best=p
	if best:
		contact(best)
		return
	if age>=sweep_time:
		stop_wave()
		pause_left=period-sweep_time if logic.memory<=0. else .36

func status():
	if reporting>0.:return "通报"
	if scout and logic._valid(logic.target):return "实时定位"
	if received>0.:return "收到坐标"
	if logic.memory>0. and !logic._valid(logic.target):return "搜寻"
	if moving:return "扫描"
	return ""
