extends Node
## Offline, original foliage atlas. Columns are species. Rows hold dense
## shade leaves, open branch fans and single terminal twigs (or rowan fruit).
const CELL=384
var rng=RandomNumberGenerator.new()
var brush=Node2D.new()

func _ready():
	var vp=SubViewport.new()
	vp.size=Vector2i(4,3)*CELL*2
	vp.transparent_bg=true
	add_child(vp)
	vp.add_child(brush)
	brush.scale=Vector2.ONE*2.
	brush.draw.connect(paint)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var atlas=vp.get_texture().get_image()
	atlas.resize(4*CELL,3*CELL,Image.INTERPOLATE_BILINEAR)
	atlas.fix_alpha_edges()
	get_tree().quit(atlas.save_png("res://assets/textures/vegetation/orchard_sprays.png"))

func stroke(p:Vector2,q:Vector2,w:float,ink:Color):
	var side=(q-p).normalized().orthogonal()*w
	brush.draw_colored_polygon(PackedVector2Array([p-side,p+side,q+side*.35,q-side*.35]),ink)

func leaf(p:Vector2,d:Vector2,kind:int,wash:float):
	var wing=d.orthogonal()*[.264,.342,.363,.186][kind]*rng.randf_range(.73,1.07)
	var bend=wing*rng.randf_range(-.53,.53)
	var key=clampf(wash+rng.randf_range(-.16,.14),0.,1.)
	var shadow=Color(["477e62","3b785c","33755e","407a63"][kind])
	var sun=Color(["bdce65","a9ca6b","b6cd51","b6c854"][kind])
	var tone=shadow.lerp(sun,key)
	var mid=p+d*.48+bend
	for side in [-1.,1.]:
		var ink=tone.lerp(sun,.14) if side>0 else tone.darkened(.076)
		var pts=PackedVector2Array([p])
		var cols=PackedColorArray([tone.darkened(.23)])
		for j in range(1,8):
			var t=j*.125
			var belly=pow(sin(PI*t),.6 if kind==1 else .82)
			if kind==2:belly*=1.52-1.15*t
			if kind==0:belly*=1.32-.63*t
			var pos=p+d*t+(wing*side*belly*rng.randf_range(.90,1.08)+bend*sin(t*PI))
			pts.append(pos)
			cols.append(ink.lerp(sun,.24*t))
		pts.append(p+d)
		cols.append(tone.lerp(Color("f6ed92"),.13+key*.12))
		pts.append(mid)
		cols.append(ink)
		brush.draw_polygon(pts,cols)
	if key>.52:
		stroke(p+d*.12+bend*.4,mid,d.length()*.022,tone.lerp(sun,.48))
	if key>.72 and rng.randf()<.53:
		stroke(mid+wing*.51,mid+d*.31+wing*.22-bend*.38,d.length()*.046,tone.lerp(Color("ffefa0"),.6))

func twig(root:Vector2,tip:Vector2,kind:int,rows:int,size:float,wash:float):
	var d=tip-root
	var bow=d.orthogonal()*rng.randf_range(-.16,.16)
	var last=root
	var angle=rng.randf_range(.73,1.23)
	for k in rows:
		var t=(k+1.)/rows
		var point=root+d*t+bow*sin(t*PI)
		var tangent=(point-last).normalized()
		stroke(last,point,size*(.036-.019*t),Color("62824b"))
		for sign_ in [-1.,1.]:
			var ray=tangent.rotated(sign_*(angle+.16-.3*t+rng.randf_range(-.2,.2)))
			var v=last.lerp(point,rng.randf_range(.22,.94))
			var length=size*rng.randf_range(.78,1.13)*(1.1-.26*t)
			leaf(v,ray*length,kind,wash+.24*t)
		last=point
	leaf(tip,d.normalized()*size*.72,kind,wash+.35)

func fan(kind:int,row:int):
	var root=Vector2(192,336)
	if row==2:
		if kind==3:
			for i in 12:
				var p=Vector2(196,167)+Vector2.RIGHT.rotated(i*2.4)*sqrt(i)*38.
				stroke(root,p,3.,Color("778443"))
				brush.draw_circle(p,35.,Color("a64632"))
				brush.draw_circle(p+Vector2(3,-6),29.,Color("eb6131"))
				brush.draw_circle(p+Vector2(10,-15),7.,Color("ffc461"))
		else:
			twig(root,Vector2(211,88),kind,5,83.,.43)
		return
	var count=16 if row==0 else 8
	for i in count:
		var angle=i*2.39996+kind*.87
		var offset=Vector2(cos(angle),sin(angle))*sqrt((i+.5)/count)
		var v=Vector2(192,183)+offset*Vector2(128,120)
		var dir=(offset+Vector2(0,-.42)).normalized()
		var start=v-dir*rng.randf_range(72,132)
		if row==1:start=start.lerp(root,.48)
		var shade=.17+.3*(1.-v.y/CELL)+.13*sin(i*4.6)
		if row==1:shade+=.15
		stroke(root.lerp(start,.27),start,1.5,Color("61834b"))
		twig(start,v,kind,5 if row==0 else 4,49. if kind!=3 else 54.,shade)
	if row==0:
		for i in 8:
			var a=2.4*i
			var v=Vector2(192,200)+Vector2(cos(a),sin(a))*85.
			twig(v+Vector2(0,69),v,kind,3,45.,.38+.21*cos(a))

func paint():
	rng.seed=65179
	for row in 3:
		for kind in 4:
			brush.draw_set_transform(Vector2(kind,row)*CELL)
			fan(kind,row)
