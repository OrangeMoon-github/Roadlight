extends Node3D
# All dimensions in vehicle space. Collision shapes live on the same moving body.
const G=preload("res://scripts/Geo.gd")
const IVORY="f5ecdb"
const MINT="39877f"
const INK="263f49"
const GOLD="ffb646"
const ALLOY="9badac"
var car
var hits=[]
var fans={}
var meters={}
var lights={}
var owner_id=0

func solid(at,size):
	if !car:return null
	var hit=G.collider(car,at,size)
	hit.set_meta("module",owner_id)
	hits.append(hit)
	return hit

func panel(at,size,color=IVORY,finish="enamel",radius=.018):
	return G.part(self,at,size,color,finish,minf(radius,minf(size.x,minf(size.y,size.z))*.46))

func slab(at,size,color=IVORY,finish="enamel",radius=.018):
	solid(at,size)
	return panel(at,size,color,finish,radius)

func clear_parts():
	for h in hits:
		h.disabled=true
		h.queue_free()
	queue_free()

func build(rig):
	car=rig.car
	var high=rig.coach==6
	for n in rig.variants:
		n.visible=high if n.name=="CoachAlpine" else !high
	for n in rig.ceiling:n.visible=!high
	if high:alpine()
	else:solid(Vector3(0,2.93,3.81),Vector3(3.08,.17,3.86))
	rig.skin.assemble(self)
	for d in rig.parts.values():
		owner_id=d.id
		var start=get_child_count()
		var initial=hits.size()
		draw_part(d)
		var nodes=get_children().slice(start)
		var root=G.group(self)
		for child in nodes:child.reparent(root,false)
		var shapes=[]
		for h in hits.slice(initial):shapes.append([h,h.position,h.shape.size.z if abs(d.side)==2 else h.shape.size.x])
		sections[d.id]=[root,shapes]

# Build right-side bays and aft equipment in their local wall frame.
# Apply the same rigid transform to the meshes and collision volumes.
func draw_part(d):
	var basis=Basis.IDENTITY
	var origin=Vector3.ZERO
	if d.k==1 and d.side>0:
		basis=Basis(Vector3.UP,PI)
		origin.z=2.*d.pos.z
	elif abs(d.side)==2:basis=Basis(Vector3.UP,-signf(d.side)*PI*.5)
	var transform_part=Transform3D(basis,origin)
	var local=d.duplicate()
	var first=get_child_count()
	var initial=hits.size()
	if basis!=Basis.IDENTITY:
		local.pos=transform_part.affine_inverse()*d.pos
		var extent=d.box.size if d.k==1 else Vector3(d.box.size.z,d.box.size.y,d.box.size.x)
		local.box=AABB(local.pos-extent*.5,extent)
		local.side=-1 if d.k==1 else 1
	match d.k:
		1:
			if d.fold:stowed(local)
			else:annex(local,d.glazed)
		2:deck(local)
		3:heat_pump(local)
		7:solar(local)
	if basis!=Basis.IDENTITY:
		for child in get_children().slice(first):child.transform=transform_part*child.transform
		for h in hits.slice(initial):
			h.position=transform_part*h.position
			if abs(d.side)==2:h.shape.size=Vector3(h.shape.size.z,h.shape.size.y,h.shape.size.x)

func alpine():
	# A raised sleeping/cold-weather coach with a real opening in its original roof.
	for z in [2.24,5.43]:
		solid(Vector3(0,2.93,z),Vector3(3.08,.17,.72 if z<3 else .34))
	for side in [-1,1]:
		solid(Vector3(1.33*side,2.93,3.93),Vector3(.42,.17,2.66))
		slab(Vector3(1.17*side,3.24,3.93),Vector3(.12,.54,2.82))
		panel(Vector3(1.231*side,3.28,3.93),Vector3(.016,.27,2.61),INK)
		for z in [3.28,4.58]:
			panel(Vector3(1.241*side,3.28,z),Vector3(.016,.208,1.22),"4e9d9d","alloy")
			panel(Vector3(1.106*side,3.24,z),Vector3(.02,.28,1.21),"ad7246","oak")
		for z in [2.69,5.17]:
			panel(Vector3(1.208*side,3.51,z),Vector3(.098,.08,.11),GOLD)
		slab(Vector3(0,3.24,3.93+side*1.39),Vector3(2.32,.53,.14))
	slab(Vector3(0,3.545,3.93),Vector3(2.55,.145,3.03),IVORY,"enamel",.068)
	for z in [2.89,3.93,4.97]:
		panel(Vector3(0,3.448,z),Vector3(2.22,.058,.097),ALLOY,"steel")
		panel(Vector3(0,3.411,z),Vector3(1.63,.02,.049),"fff2bc")
	for x in [-.72,0,.72]:
		panel(Vector3(x,3.621,3.93),Vector3(.05,.015,2.85),ALLOY,"steel")

func annex(d,glazed=true):
	var z=d.pos.z
	var x=d.pos.x
	# Preserve the walkable box inside a swept outer shell.
	solid(Vector3(x,.619,z),Vector3(1.30,.178,2.0))
	panel(Vector3(x,.656,z),Vector3(1.18,.096,1.84),INK,"steel")
	panel(Vector3(x,.709,z),Vector3(1.23,.009,1.84),"c89059","oak")
	for j in 7:panel(Vector3(x,.714,z+(j-3)*.243),Vector3(1.20,.003,.006),"7e5238","oak")
	solid(Vector3(x,2.897,z),Vector3(1.30,.16,2.0))
	panel(Vector3(x,2.854,z),Vector3(1.18,.074,1.84))
	for s in [-1,1]:
		solid(Vector3(x,1.762,z+s*.951),Vector3(1.30,2.14,.096))
		panel(Vector3(x,1.762,z+s*.924),Vector3(1.18,2.14,.042))
		var width=Vector2(.55,.55)
		if car:
			var actual=car.rig.parts[d.id]
			width=Vector2(car.rig.flare(actual,-s*actual.side),car.rig.flare(actual,-s*actual.side,true))
		fairing(z,s,width)
		panel(Vector3(-1.508,1.754,z+s*.48),Vector3(.177,2.10,.057),"ad744a","oak")
		panel(Vector3(-2.795,2.68,z+s*.775),Vector3(.032,.047,.126),GOLD,"alloy")
	for y in [.683,2.783]:
		panel(Vector3(-1.516,y,z),Vector3(.172,.067,1.01),ALLOY,"alloy")
	# Collision spans the glazing, but the central pane is translucent.
	solid(Vector3(-2.745,1.746,z),Vector3(.097,2.138,1.824))
	panel(Vector3(-2.745,1.153,z),Vector3(.097,.935,1.808))
	panel(Vector3(-2.745,2.607,z),Vector3(.097,.449,1.808))
	if glazed:
		for i in [-1,1]:
			panel(Vector3(-2.745,2.0,z+i*.84),Vector3(.097,.84,.15))
			panel(Vector3(-2.746,2.0,z+i*.766),Vector3(.12,.828,.048),INK)
			panel(Vector3(-2.751,2.+i*.382,z),Vector3(.121,.055,1.57),INK)
		panel(Vector3(-2.745,2.,z),Vector3(.085,.765,.038),INK)
		var glass=G.box(self,Vector3(-2.745,2.,z),Vector3(.015,.747,1.51),INK)
		if car:glass.material_override=car.glass
		glass.cast_shadow=0
	else:panel(Vector3(-2.745,2.,z),Vector3(.097,.766,1.83),IVORY,"enamel",.001)
	panel(Vector3(-2.798,1.359,z),Vector3(.021,.189,1.81),MINT)
	panel(Vector3(-2.797,1.247,z),Vector3(.018,.016,1.81),INK)
	if glazed:panel(Vector3(-2.69,1.578,z),Vector3(.128,.054,1.78),"b88352","oak")
	panel(Vector3(-2.07,1.962,z-.89),Vector3(.442,.278,.071),INK)
	var label=G.sign_text(self,Vector3(-2.07,1.966,z-.849),"","8affd8",.104)
	label.font=preload("res://assets/Roadlight.otf")
	meters[d.id]=label
	# Rolled eaves continue the roof and rocker across the outboard wall.
	for edge in [-1,1]:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var inner=Vector2(-2.665,2.977 if edge>0 else .529)
		var outer=Vector2(-2.805,2.802 if edge>0 else .704)
		for j in 12:
			var coords=[]
			for step in [j,j+1]:
				var t=step*PI/24.
				var lip_x=lerpf(inner.x,outer.x,sin(t))
				var y=lerpf(outer.y,inner.y,cos(t))
				for s in [-1,1]:coords.append(Vector3(lip_x,y,z+s*.908))
			for index in ([0,1,2,1,3,2] if edge==1 else [0,2,1,1,2,3]):
				var t=(j+(index>>1))*PI/24.
				st.set_normal(Vector3(-sin(t),edge*cos(t),0))
				st.add_vertex(coords[index])
		G.shape(self,st.commit(),Vector3.ZERO,Vector3.ONE,IVORY).material_override=G.finish(IVORY,"enamel")

# Cross sections blend a wide fillet at the body into a narrow rounded lip.
# A fitted end retains the lip, but loses the flare under the attachment.
func sweep_point(u,v,side,z,width):
	var t=sin(u*PI*.5)
	var roll=1.-sqrt(maxf(0.,1.-pow(clampf((absf(v)-.857)/.143,0.,1.),2.)))
	var x=1.49+(1.315-.14*roll)*t
	var root=(1.-sqrt(maxf(0.,t)))*(.88+.12*cos(u*PI))
	var tip=smoothstep(.86,1.,u)
	var run=lerpf(width.y,width.x,smoothstep(-.50,-.18,v))
	var span=1.+run*root*(1.-.14*roll)-.10*tip
	return Vector3(-x,1.753+v*1.224,z+side*span)

func fairing(z,side,width):
	var marks=[-.78,-.69,-.50,-.42,-.407,-.397,-.244,-.18,0.,.5,.69,.78]
	for step in 13:
		var edge=.857+.143*cos(step*PI/24.)
		marks.append(-edge)
		marks.append(edge)
	marks.sort()
	var parts=[SurfaceTool.new(),SurfaceTool.new(),SurfaceTool.new()]
	for st in parts:st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in marks.size()-1:
		var st=parts[1 if marks[j]==-.397 else 2 if marks[j]==-.42 else 0]
		for i in 20:
			var points=[]
			var normals=[]
			for corner in 4:
				var u=(i+corner%2)*.05
				var v=marks[j+(corner>>1)]
				var point=sweep_point(u,v,side,z,width)
				var dx=sweep_point(u+.001,v,side,z,width)-sweep_point(u-.001,v,side,z,width)
				var dy=sweep_point(u,v+.001,side,z,width)-sweep_point(u,v-.001,side,z,width)
				points.append(point)
				normals.append(dy.cross(dx).normalized()*side)
			for index in ([0,1,2,1,3,2] if side>0 else [0,2,1,1,2,3]):
				st.set_normal(normals[index])
				st.add_vertex(points[index])
	for j in 3:
		var surface=G.shape(self,parts[j].commit(),Vector3.ZERO,Vector3.ONE,IVORY)
		surface.material_override=G.finish([IVORY,MINT,INK][j],"enamel")
		surface.name="SweptEnd"
	# Outboard arc and end collision follow the same variable projection.
	if car:
		for j in 6:
			for band in [Vector3(-.55,1.025,.83),Vector3(0.,2.10,1.32)]:
				var mid=sweep_point(asin((j+.5)/6.)*2./PI,band.x,side,z,width)
				var depth=absf(mid.z-z)-.986
				if depth>.01:solid(Vector3(mid.x,band.y,z+side*(.986+.5*depth)),Vector3(.221,band.z,depth))
	# Top and bottom caps close the gap to the roof and sill.
	for edge in [-1,1]:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 20:
			var a=sweep_point(j*.05,edge,side,z,width)
			var b=sweep_point((j+1)*.05,edge,side,z,width)
			var c=Vector3(a.x,a.y,z)
			var d=Vector3(b.x,b.y,z)
			for point in ([a,b,c,b,d,c] if edge==side else [a,c,b,b,c,d]):
				st.set_normal(Vector3.UP*edge)
				st.add_vertex(point)
		G.shape(self,st.commit(),Vector3.ZERO,Vector3.ONE,IVORY).material_override=G.finish(IVORY,"enamel" if edge>0 else "steel")

func deck(d):
	var b=d.box
	var at=b.get_center()
	var size=b.size
	slab(at,size,INK,"steel",.043)
	if d.fold:
		panel(at+Vector3.RIGHT*d.side*.078,Vector3(.036,.165,size.z-.06),IVORY)
		for i in [-1,1]:panel(at+Vector3(d.side*.104,.0,i*(size.z*.5-.103)),Vector3(.036,.162,.068),GOLD)
		return
	var strips=ceili(size.z/.14)
	for j in strips:
		var z=(j+.5)*size.z/strips-size.z*.5
		panel(at+Vector3(0,size.y*.5,z),Vector3(size.x-.068,.022,size.z/strips-.008),"ce905b" if j%2 else "d8a26a","oak")
	for i in [-1,1]:
		panel(at+Vector3(i*(size.x*.5-.018),.026,0),Vector3(.042,.109,size.z-.03),ALLOY,"steel")
		for j in [-1,1]:
			panel(at+Vector3(i*(size.x*.5-.016),.052,j*(size.z*.5-.119)),Vector3(.061,.078,.187),GOLD)
		if d.side:
			var arm=panel(at+Vector3(-.195*d.side,-.169,i*(size.z*.5-.226)),Vector3(size.x*.65,.071,.07),MINT,"steel")
			arm.rotation.z=.31*d.side

func heat_pump(d):
	var b=d.box
	var at=b.get_center()
	var s=b.size
	slab(at,s,INK,"steel",.048)
	var base=G.group(self,at)
	base.rotation.z=-d.side*PI*.5
	if d.turn:base.rotation.y=PI*.5
	G.part(base,Vector3.UP*.101,Vector3(.50,.074,.685),IVORY,"enamel",.031)
	var center=Vector3(0,.149,-.105)
	G.cyl(base,center,.193,.033,MINT,1.,40)
	G.cyl(base,center+Vector3.UP*.016,.165,.022,INK,1.,40)
	var fan=G.group(base,center+Vector3.UP*.029)
	fans[d.id]=fan
	for j in 6:
		var spoke=G.group(fan)
		spoke.rotation.y=j*PI/3
		G.part(spoke,Vector3(.084,0,0),Vector3(.116,.012,.04),ALLOY,"steel",.005).rotation.y=.51
	G.cyl(fan,Vector3.ZERO,.042,.025,GOLD)
	for j in 4:G.part(base,Vector3(0,.14,.135+j*.044),Vector3(.368,.026,.024),INK)
	lights[d.id]=G.part(base,Vector3(0,.153,.317),Vector3(.222,.021,.02),GOLD)

func animate(dt,parts,bay_temp,hp):
	flex(dt,parts,hp)
	for id in fans:
		var active=parts[id].on and hp[id]>0
		lights[id].material_override=G.paint("60ffb8" if active else "d78938")
		if active:fans[id].rotation.y+=dt*8.
	for id in meters:meters[id].text="%.1f °C"%parts[id].zone.degrees

func solar(d):
	solid(d.pos,d.box.size)
	var n=G.group(self,d.pos)
	n.rotation.z=-d.side*PI*.5
	var size=d.box.size
	if d.side:size=Vector3(size.y,size.x,size.z)
	preload("res://scripts/Fixtures.gd").solar(n,size)

var sections={}
var travel={}
var time=0.
func stowed(d):
	var b=d.box
	slab(d.pos,b.size,IVORY,"enamel",.132)
	panel(d.pos+Vector3(-.146,-.396,0),Vector3(.016,.19,1.75),MINT,"enamel",.007)
	panel(d.pos+Vector3(-.146,-.508,0),Vector3(.014,.017,1.75),INK)
	for s in [-1,1]:
		panel(d.pos+Vector3(-.127,1.05,.772*s),Vector3(.049,.048,.132),GOLD,"alloy",.021)
		panel(d.pos+Vector3(-.138,-.992,.734*s),Vector3(.034,.044,.18),ALLOY,"alloy",.015)

func phase(d,previous_width):
	if !sections.has(d.id) or !d.side:return
	travel[d.id]=[previous_width,0.]

func flex(dt,parts,hp):
	time+=dt
	for id in sections:
		if !parts.has(id):continue
		var d=parts[id]
		var mount=sections[id]
		var loose=maxf(0.,1.-hp[id]/38.)
		var angle=loose*(.048+.014*sin(time*8.+id))*-d.side
		var scale_x=1.
		if travel.has(id):
			var t=travel[id]
			t[1]=minf(1.,t[1]+dt*1.15)
			scale_x=lerpf(t[0]/d.box.size[2 if abs(d.side)==2 else 0],1.,smoothstep(0.,1.,t[1]))
			if t[1]>=1.:travel.erase(id)
		var pivot=d.at
		var axis=2 if abs(d.side)==2 else 0
		var stretch=Vector3.ONE
		stretch[axis]=scale_x
		var basis=Basis(Vector3.RIGHT if axis==2 else Vector3.BACK,angle)*Basis.from_scale(stretch)
		mount[0].transform=Transform3D(basis,pivot-basis*pivot)
		for hit in mount[1]:
			hit[0].position=pivot+basis*(hit[1]-pivot)
			hit[0].rotation=Vector3(angle,0,0) if axis==2 else Vector3(0,0,angle)
			hit[0].shape.size[axis]=hit[2]*scale_x
