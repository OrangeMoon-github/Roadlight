extends Node
## Offline atlas for the bent sprays in VegetationArt. Each cell is a small
## branch, not one enlarged leaf. Paint the two planes of each blade separately.
const CELL=512
var rng=RandomNumberGenerator.new()
var brush=Node2D.new()

func _ready():
	var vp=SubViewport.new()
	vp.size=Vector2i(2,3)*CELL*2
	vp.transparent_bg=true
	add_child(vp)
	vp.add_child(brush)
	brush.scale=Vector2.ONE*2.
	brush.draw.connect(paint)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var atlas=vp.get_texture().get_image()
	atlas.resize(2*CELL,3*CELL,Image.INTERPOLATE_BILINEAR)
	var result=atlas.save_png("res://assets/textures/vegetation/orchard_sprays.png")
	get_tree().quit(result)

func stroke(root:Vector2,end:Vector2,w:float,ink:Color):
	var side=(end-root).normalized().orthogonal()*w
	brush.draw_colored_polygon(PackedVector2Array([root-side,root+side,end+side*.19,end-side*.19]),ink)

func blade(p:Vector2,tip:Vector2,kind:int,tone:float):
	var axis=tip-p
	var wing=axis.orthogonal()*[.347,.412,.424,.245,.28,.278][kind]*rng.randf_range(.82,1.13)
	var bend=rng.randf_range(-.34,.34)
	var cold=Color(["417356","396e58","397356","416e4d","315742","639341"][kind])
	var warm=Color(["b5cc54","a2c965","c1d45e","bed158","78a856","e0da65"][kind])
	var color=cold.lerp(warm,clampf(tone+rng.randf_range(-.13,.12),.04,.95))
	for sign_ in [-1.,1.]:
		var points=PackedVector2Array([p])
		var colors=PackedColorArray([color.darkened(.23)])
		var base=color.lightened(.058) if sign_>0. else color.darkened(.115)
		for j in range(1,12):
			var t=j/12.
			var k=pow(sin(t*PI),.64 if kind==1 else .8)
			if kind==2:k*=1.55-1.14*t
			if kind==0:k*=1.27-.62*t
			k*=rng.randf_range(.94,1.05)
			if j%2 and kind in [0,2,3]:k*=.90
			points.append(p+axis*t+wing*(sign_*k+bend*sin(PI*t)))
			colors.append(base.lerp(warm,.22*t))
		points.append(tip)
		colors.append(base.lerp(warm,.35))
		points.append(p+axis*.5+wing*bend*.75)
		colors.append(base)
		brush.draw_polygon(points,colors)
	var mid=p+axis*.5+wing*bend*.75
	stroke(p,mid,axis.length()*.018,color.lightened(.14))
	stroke(mid,tip,axis.length()*.012,color.lightened(.14))
	for j in 2:
		var start=p.lerp(mid,.53+.37*j)
		stroke(start,start+axis*.17+wing*.74,axis.length()*.012,color.lightened(.18))
		stroke(start,start+axis*.14-wing*.69,axis.length()*.013,color.darkened(.16))
	if rng.randf()<.3:stroke(mid+wing*.51,mid+wing*.29+axis*.32,axis.length()*.034,color.lerp(Color("fff5a8"),.42))

func spray(kind:int):
	var root=Vector2(256,494)
	var tip=Vector2(255+rng.randf_range(-30,30),89)
	stroke(root,tip,5.,Color("685438"))
	var rows=5 if kind in [0,2,5] else 6
	for j in rows:
		var f=float(j)/rows
		for side in [-1.,1.]:
			var p=root.lerp(tip,.095+.85*f+rng.randf_range(-.04,.04))
			var reach=(120.+sin(PI*f)*87.)*(1.-.25*f)
			var d=Vector2(side*reach,-rng.randf_range(73.,122.))
			var split=p+d*.40
			stroke(p,split,2.9,Color("667138"))
			var tone=.17+.51*f
			blade(p+d*.17,p+d*.49+Vector2(-side*22,-71),kind,tone)
			blade(split,p+d+Vector2(side*11,29),kind,tone+.07)
			if kind!=5:blade(p+d*.35,p+d*.78-Vector2(0,47),kind,tone+.12)
	blade(tip+Vector2(0,61),tip-Vector2(0,67),kind,.81)

# Small overlapping strokes, with gaps at the edges. Keep all ink inside
# the cell so lower mips never borrow from a neighbouring species.
func bough(kind:int):
	var root=Vector2(256,452)
	for j in 17:
		var angle=2.4*j+kind*.77
		var hub=Vector2(252,258)+Vector2(cos(angle),sin(angle))*sqrt(j/16.)*146.
		var slope=(hub-Vector2(256,329)).normalized()
		stroke(root,hub,3.4,Color("415539"))
		for k in 12:
			var ray=slope.rotated(rng.randf_range(-2.15,2.15))
			var p=hub+ray*rng.randf_range(0.,35.)
			var tip=p+ray*rng.randf_range(36.,68.)-Vector2(0,9)
			if tip.x<30 or tip.y<30 or tip.x>482 or tip.y>482:continue
			blade(p,tip,kind,.13+.54*(1.-tip.y/512.)+sin(angle*5.)*.085)
	for j in 18:
		var a=j*2.4
		var p=Vector2(256,238)+Vector2(cos(a),sin(a))*rng.randf_range(91,189)
		var d=Vector2.RIGHT.rotated(a-.64)
		blade(p,p+d*43.,kind,.82)

func paint():
	rng.seed=72904
	for i in 6:
		brush.draw_set_transform(Vector2(i%2,i/2)*CELL)
		if i<4:
			bough(i)
			continue
		if i==5:
			spray(i)
			continue
		for side in [-1.,1.]:
			blade(Vector2(256,470),Vector2(256+side*204,270),4,.45)
		for j in 14:
			var center=Vector2(256,211)+Vector2.RIGHT.rotated(j*2.4)*sqrt(float(j))*40.
			stroke(Vector2(256,490),center,5.,Color("746036"))
			brush.draw_circle(center,49.,Color("973026"))
			brush.draw_circle(center+Vector2(5,-6),42.,Color("eb582d"))
			brush.draw_circle(center+Vector2(14,-20),11.,Color("ffb853"))
