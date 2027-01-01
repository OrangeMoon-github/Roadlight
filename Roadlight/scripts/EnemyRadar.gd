extends MeshInstance3D

# A sweep samples one bearing and origin. The rendered front and the
# sensor use the same clock. Radio packets contain positions, never targets.
const MASK=1|2|4|32
const HALF_ANGLE=PI*.3
const REPORT_TIME=.58
var scout=false
var sweep_angle=HALF_ANGLE
var reach=14.
var radio=12.
var alert_cd=0.0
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

static var optic:Shader
var eyes=[]
var emitter=0
var clock=0.
var focus=0.
var refresh=0.
var last_yaw=0.
var last_origin=Vector3.ZERO
const SLOPES=[-.74,-.41,-.23,-.13,-.065,0.,.065,.15,.30]

func eye(parent,center,width,depth,tint):
	if !optic:
		optic=Shader.new()
		optic.code="""
shader_type spatial;
render_mode unshaded;
uniform vec4 tint : source_color;
uniform float focus;
uniform float blink;
uniform float power=1.;
varying vec2 xy;
void vertex(){xy=VERTEX.xy*2.;}
void fragment(){
	float r=length(xy);
	float pupil=mix(.47,.225,focus);
	float iris=smoothstep(pupil-.035,pupil+.035,r)*(1.-smoothstep(.67,.87,r));
	float rim=1.-smoothstep(.008,.064,abs(r-.88));
	float shutter=1.-smoothstep(.0,.085,abs(xy.y)-1.+blink);
	float shine=1.-smoothstep(.045,.17,length(xy-vec2(-.23,.33)));
	vec3 light=mix(tint.rgb,vec3(1.,.032,.014),focus);
	float grooves=.92+.08*cos(atan(xy.y,xy.x)*24.+focus*3.);
	ALBEDO=vec3(.011,.023,.04)+shutter*(.07+power)*(shine+light*(iris*grooves*(1.2+focus)+.52*rim));
}
"""
	var mat=ShaderMaterial.new()
	mat.shader=optic
	mat.set_shader_parameter("tint",Color(tint))
	var lens=source._orb(parent,center,Vector3(width,width,depth),tint)
	lens.material_override=mat
	eyes.append([lens,center,width,mat])

func origin():
	if !source.tyrant_eyes.is_empty():return source.tyrant_eyes[0].global_position
	if eyes.is_empty():return source.global_position
	return eyes[emitter][0].to_global(Vector3.FORWARD*.5)

func animate_eyes(dt):
	clock+=dt
	var tracking=logic._valid(logic.target)
	var powered=!source.dead and source.frost<=0. and source.blind<=0.
	var desired=1. if tracking else (.82 if moving else (.5 if pause_left<.23 else 0.))
	focus=lerpf(focus,desired,1.-exp(-dt*15.))
	var phase=clock+source.hover_phase*.12
	var glance=Vector2(sin(phase*2.)*.58+.38*tanh(7.*sin(phase*3.7)),cos(phase*2.9)*.38)
	if moving:glance=Vector2(sin((age/sweep_time-.5)*PI)*.78,-.26)
	var blink=0. if moving or tracking or pause_left<.23 else 1.-smoothstep(.016,.097,absf(fmod(phase,3.27)-1.73))
	for row in eyes:
		var lens=row[0]
		var aim=glance
		if tracking:
			var v=(lens.get_parent().to_local(logic.target.global_position+Vector3.UP*1.14)-row[1]).normalized()
			aim=Vector2(v.x,v.y).limit_length(.68)*1.4
		if !powered:aim=Vector2.ZERO
		var dest=row[1]+Vector3(aim.x,aim.y,.17*aim.length_squared())*row[2]*.146
		lens.position=lens.position.lerp(dest,1.-exp(-dt*19.))
		lens.rotation=Vector3(aim.y,-aim.x,0.)*.16
		row[3].set_shader_parameter("focus",focus)
		row[3].set_shader_parameter("blink",blink if powered else 1.)
		row[3].set_shader_parameter("power",1. if powered else 0.)

func setup(tactics):
	logic=tactics
	source=logic.e
	scout=logic.kind=="scout"
	if scout:
		reach=20.
		radio=34.
		period=1.76
		sweep_time=1.04
	elif logic.kind=="tyrant":
		reach=43.
		period=1.8
		sweep_time=1.23
		sweep_angle=PI*.47
	elif logic.kind=="crawler":reach=18.
	elif logic.kind=="prism":reach=21.
	signal_ring=preload("res://scripts/ScrapLob.gd").ring(source,.52,"ff6579" if !scout else "ff7add")
	signal_ring.position.y=.72
	signal_ring.hide()
	name="Pulse"
	top_level=false
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible=false
	mesh=ArrayMesh.new()
	if !shader:
		shader=Shader.new()
		shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float front;
uniform float fade;
uniform float limit;
varying vec2 coord;
varying float dist;
varying float curtain;
void vertex(){
	float extent=length(VERTEX.xz);
	coord=UV;
	curtain=UV2.x;
	dist=extent;
	if(curtain>.5){
		dist=min(front,extent);
		VERTEX*=dist/max(.0001,extent);
	}
}
void fragment(){
	float gap=front-dist;
	float line=1.-smoothstep(.018,.108,abs(gap));
	float edge=1.-smoothstep(.0,.065,abs(coord.y-.5));
	float trail=smoothstep(-.05,.04,gap)*exp(-max(0.,gap)*1.63);
	float mask=smoothstep(.0,.18,dist)*(1.-smoothstep(limit-.38,limit,dist));
	float gain;
	if(curtain>.5){
		float bars=pow(max(0.,cos(coord.x*6.283185)),14.);
		gain=line*(.058+.06*bars+.24*edge+.14*pow(abs(coord.y*2.-1.),12.));
	}else{
		float spoke=pow(max(0.,cos(coord.x*6.283185)),18.);
		float beam=exp(-.59*dist);
		gain=(.014+.05*spoke+beam*(.067+.14*spoke))*step(0.,gap)+.16*line+.06*trail;
	}
	ALBEDO=vec3(1.58,.021,.032);
	ALPHA=fade*mask*gain;
}"""
	var material=ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter("limit",reach)
	material_override=material
	pause_left=.16+fmod(source.hover_phase,.65)

func _begin():
	emitter=(emitter+1)%maxi(1,eyes.size())
	age=0.
	moving=true
	refresh=0.
	show()

# Truncate each angular sample at the first solid. The front is interpolated
# by the GPU between samples, while actual contacts get their own exact ray.
func _geometry():
	var space=get_world_3d().direct_space_state
	var segments=48 if scout else 24
	var arc=PI if scout else sweep_angle
	var vertices=PackedVector3Array()
	var uv=PackedVector2Array()
	var kind=PackedVector2Array()
	var indices=PackedInt32Array()
	var rows=SLOPES.size()
	var q=PhysicsRayQueryParameters3D.create(start,start,MASK)
	var combat=source.world.combat
	var blocked=!space.intersect_ray(PhysicsRayQueryParameters3D.create(source.global_position,start,MASK)).is_empty()
	for i in segments+1:
		var dir=Vector3.FORWARD.rotated(Vector3.UP,bearing+lerpf(-arc,arc,float(i)/segments))
		var radius=reach
		if combat.arena_active:
			var off=start-combat.arena.center
			for axis in [0,2]:
				if absf(dir[axis])>.0001:
					radius=minf(radius,(combat.arena.HALF-signf(dir[axis])*off[axis])/absf(dir[axis]))
		for j in rows:
			var ray=dir+Vector3.UP*SLOPES[j]
			var cap=minf(radius,3.6/maxf(.001,absf(SLOPES[j])))
			q.to=start+ray*maxf(.001,cap)
			var at=space.intersect_ray(q).get("position",q.to)-start
			vertices.append(at if !blocked else Vector3.ZERO)
			uv.append(Vector2(i*.5, .1*j if j<=5 else .5+(j-5)/6.))
			kind.append(Vector2.ONE)
			var n=vertices.size()-1
			if i and j:indices.append_array([n-rows-1,n-rows,n,n-rows-1,n,n-1])
	# Top, middle and bottom fans, plus both cut faces on directional scans.
	for j in [0,5,rows-1,-1,-2]:
		if j<0 and scout:break
		var base=vertices.size()
		vertices.append(Vector3.ZERO)
		uv.append(Vector2.ZERO)
		kind.append(Vector2.ZERO)
		for i in (segments+1 if j>=0 else rows):
			var id=i*rows+j if j>=0 else (0 if j==-1 else segments*rows)+i
			vertices.append(vertices[id])
			uv.append(uv[id])
			kind.append(Vector2.ZERO)
			if i:indices.append_array([base,base+i,base+i+1])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=kind
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	last_origin=start
	last_yaw=bearing
	refresh=.115

func accepts(p,at,yaw):
	if !logic._valid(p):return false
	var off=p.global_position-at
	var d=Vector2(off.x,off.z).length()
	var low=maxf(-3.6,SLOPES[0]*d)
	var high=minf(3.6,SLOPES[-1]*d)
	if off.y+.12>high or off.y+(1.18 if p.crouched else 1.68)<low:return false
	var y=clampf(off.y+(.68 if p.crouched else .85),low,high)
	off.y=0.
	if off.length()>reach:return false
	if !scout and off.length()>.05 and off.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,yaw))<cos(sweep_angle):return false
	var space=get_world_3d().direct_space_state
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(source.global_position,at,MASK)):return false
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+off+Vector3.UP*y,MASK)).is_empty()

func receive(at,live=false):
	if source.dead or source.is_queued_for_deletion() or logic._valid(logic.target):return
	logic.last_seen=at
	logic.memory=4.5
	received=.36 if live else 1.15
	# Investigate the reported bearing and scan it, without instant acquisition.
	if !moving:pause_left=minf(pause_left,.36)

func _broadcast():
	broadcast_count+=1
	share(logic.last_seen,scout)
	link_cd=.12

# Tell nearby allies about a sighting, sound or alarm.
func share(at:Vector3,live=false):
	if source and !source.antenna_ok:return
	if source==null or source.world==null or source.world.combat==null:return
	for ally in source.world.combat.enemies:
		if !is_instance_valid(ally) or ally==source or ally.dead:continue
		if ally.tactics==null or ally.tactics.relentless:continue
		if ally.global_position.distance_squared_to(source.global_position)<=radio*radio:
			ally.tactics.radar.receive(at,live)

# Hearing: a noise wakes an enemy into search mode (radar sweep only while searching),
# and the enemy relays the bearing to adjacent allies.
func hear(at:Vector3,live=true):
	if source==null or source.dead or source.is_queued_for_deletion():return
	if logic._valid(logic.target):return
	if alert_cd>0.0:return
	alert_cd=.85
	receive(at,live)
	share(at,live)

func contact(p):
	p.exposure=1.
	logic.target=p
	logic.memory=4.5
	logic.last_seen=p.global_position
	reporting=0. if logic.kind=="tyrant" else REPORT_TIME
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
	if source.blind>0.:
		disable()
		return
	reporting=maxf(reporting-dt,0.)
	link_cd-=dt
	alert_cd=maxf(alert_cd-dt,0.)
	signal_ring.visible=reporting>.025 or (scout and logic._valid(logic.target))
	if signal_ring.visible:
		var phase=1.-reporting/REPORT_TIME if reporting>0. else fmod(source.hover_phase,PI)/PI
		signal_ring.scale=Vector3.ONE*(.55+phase*1.88)
		signal_ring.position.y=.6+phase*.56
		signal_ring.transparency=phase*.88
	received=maxf(received-dt,0.)
	logic.memory=maxf(logic.memory-dt,0.)
	# A live target is tracked directly (no search scan cone while chasing).
	if logic._valid(logic.target):
		logic.memory=4.5
		logic.last_seen=logic.target.global_position
		if scout and link_cd<=0.:
			_broadcast()
			link_cd=.2
		if moving:stop_wave()
		hide()
		return
	logic.target=null
	# Idle patrol never projects a scan cone. Sweeps only run while searching
	# after hearing a noise, receiving an ally report or losing a target.
	if logic.memory<=0.0:
		if moving:stop_wave()
		hide()
		return
	if !moving:
		pause_left-=dt
		if pause_left>0.:return
		_begin()
	_render_sweep(dt)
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


# Remote ghosts project the authoritative wave without running contact logic.
func remote_wave(seconds:float):
	if seconds<0.:
		if moving:stop_wave()
		return
	if !moving:_begin()
	age=seconds
	_render_sweep(.05)
	material_override.set_shader_parameter("front",age/sweep_time*reach)
	material_override.set_shader_parameter("fade",clampf((sweep_time-age)*9.,.18,1.))

func _render_sweep(dt):
	start=origin()
	bearing=source.visual_yaw
	global_position=start
	global_rotation=Vector3(0.,angle_difference(last_yaw,bearing),0.)
	refresh-=dt
	if refresh<=0. or last_origin.distance_squared_to(start)>.0625 or absf(global_rotation.y)>.085:
		global_rotation=Vector3.ZERO
		_geometry()
