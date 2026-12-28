extends RefCounted
## Local mesh library. A single instance represents a whole tuft or shingle
## pocket. UV.x stores wind bend, UV.y controls response to the waterline.

var rng := RandomNumberGenerator.new()
var points := PackedVector3Array()
var normals := PackedVector3Array()
var tones := PackedColorArray()
var weights := PackedVector2Array()
var indices := PackedInt32Array()

func _v(p:Vector3, n:Vector3, color:Color, bend:=0.0, mineral:=0.0):
	points.append(p)
	normals.append(n)
	tones.append(color)
	weights.append(Vector2(bend,mineral))

func _join(i:int, stride:int):
	indices.append_array(PackedInt32Array([i,i+1,i+stride,i+1,i+stride+1,i+stride]))

func _direction(a:float)->Vector3:
	return Vector3(cos(a),0,sin(a))

func _stem(a:Vector3,b:Vector3,r:float,tip:float,color:Color,b0:float,b1:float,sides:=5):
	var axis=(b-a).normalized()
	var x=axis.cross(Vector3.RIGHT if absf(axis.x)<.9 else Vector3.FORWARD).normalized()
	var z=axis.cross(x)
	for j in 2:
		for k in range(sides+1):
			var ang=TAU*k/sides
			var n=x*cos(ang)+z*sin(ang)
			_v((a+n*r) if j==0 else (b+n*tip),n,color if j else color.darkened(.24),b1 if j else b0)
			if j and k:_join(points.size()-sides-3,sides+1)

func _blade(root:Vector3,dir:Vector3,h:float,reach:float,width:float,tip:Color,bow:float):
	var side=Vector3(-dir.z,0,dir.x)
	var base=Color("384426")
	for j in 5:
		var t=j*.25
		var mid=root+Vector3.UP*(h*t*(1.-bow*t*t))+dir*(reach*t*t)
		var edge=side*(width*(.66+.45*sin(3.2*t))*(1.-t*t*.97))
		var n=(Vector3.UP*(2.*reach*t)+dir*(h*(3.*bow*t*t-1.))).normalized()
		var c=base.lerp(tip,sqrt(t))
		_v(mid-edge,(n-side*.26).normalized(),c,t*t*h*.067)
		_v(mid+edge,(n+side*.26).normalized(),c.lightened(.055),t*t*h*.067)
		if j:_join(points.size()-4,2)

func _tuft(kind:String):
	var reed=kind=="raupo"
	var tall=kind=="toetoe"
	var count=18 if reed else 27
	for i in count:
		var d=_direction(i*2.39996+rng.randf_range(-.18,.18))
		var spread=rng.randf()
		var root=d*spread*(.45 if reed else .17)-Vector3.UP*.075
		var tip=Color("8caa54").lerp(Color("cec066"),rng.randf()) if reed else Color("597345").lerp(Color("a6a553"),rng.randf())
		var h=rng.randf_range(.85,1.35)*(1.25 if reed else 1. if tall else .62)
		_blade(root,d,h,spread*(.38 if reed else h*.86),.021 if reed else .036,tip,.075 if reed else .56*spread)
	if not (reed or tall):return
	for j in (4 if reed else 5):
		var d=_direction(j*2.4)
		var root=d*rng.randf_range(.04,.32)-Vector3.UP*.05
		var h=rng.randf_range(1.22,1.79)
		var end=root+Vector3.UP*h+d*rng.randf_range(.11,.38)
		_stem(root,end,.016,.009,Color("b7a45a"),0,.09)
		if reed:
			var top=end+(end-root).normalized()*.214
			_stem(end,top,.034,.028,Color("804527"),.09,.109,7)
			_stem(top,top+Vector3.UP*.105,.011,.003,Color("bd8649"),.109,.117)
		else:
			var last=end
			for k in 5:
				var next=last+d*(.043+k*.018)+Vector3.UP*(.107-k*.021)
				_stem(last,next,.029 if k==0 else .046,.003 if k==4 else .046,Color("ffdda0"),.09+k*.013,.103+k*.013)
				last=next

func _stone(center:Vector3,scale:Vector3,color:Color,steps:int):
	var rings=[Vector2(-.86,.45),Vector2(-.13,1.),Vector2(.5,.87),Vector2(.87,.59),Vector2(.96,0)]
	var skew=rng.randf_range(-.24,.24)
	var radius=[]
	for k in steps:radius.append(rng.randf_range(.83,1.16))
	for j in rings.size():
		var ring=rings[j]
		for k in range(steps+1):
			var d=_direction(TAU*k/steps)
			var p=d*ring.y*float(radius[k%steps])
			p.y=ring.x+p.x*skew
			p.x+=ring.x*.12
			var n=((d*ring.y+Vector3.UP*ring.x)/scale).normalized()
			_v(center+p*scale,n,color.darkened(.35*(1.-j*.25)),0.,1.)
			if j and k:_join(points.size()-steps-3,steps+1)

func _wood():
	var a=Vector3(-1.6,.023,-.22)
	var b=Vector3(.26,.148,.13)
	var c=Vector3(1.53,.14,.18)
	_stem(a,b,.018,.134,Color("a38566"),0,0,8)
	_stem(b,c,.135,.061,Color("bfa181"),0,0,8)
	_stem(b,Vector3(.43,.43,-.68),.081,.018,Color("aa8b6d"),0,0)
	_stem(c,Vector3(1.94,.37,.62),.068,.009,Color("97775e"),0,0)
	_stem(c,Vector3(1.91,.19,.053),.061,.005,Color("cfba92"),0,0)

func make(kind:String,seed_value:int)->ArrayMesh:
	rng.seed=seed_value
	match kind:
		"slate":
			_stone(Vector3.ZERO,Vector3(1,.62,.77),Color("888681"),10)
		"shingle":
			for i in 14:
				var x=rng.randf_range(.055,.27)
				var p=_direction(2.4*i)*rng.randf_range(0.,1.22)
				_stone(p,Vector3(x,x*.48,x*.71),Color("555860").lerp(Color("b49a80"),rng.randf()),6)
		"driftwood":_wood()
		_ :_tuft(kind)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=tones
	arrays[Mesh.ARRAY_TEX_UV]=weights
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
