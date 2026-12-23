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
		match d.k:
			1:
				if d.fold:stowed(d)
				else:annex(d,rig.skin.bay_glass)
			2:deck(d)
			3:heat_pump(d)
			7:solar(d)
		var nodes=get_children().slice(start)
		var root=G.group(self)
		for child in nodes:child.reparent(root,false)
		var shapes=[]
		for h in hits.slice(initial):shapes.append([h,h.position,h.shape.size.x])
		sections[d.id]=[root,shapes]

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
	# Soft corners, inset glazing, shallow roof rails, integral tie-downs.
	slab(Vector3(x,.619,z),Vector3(1.34,.178,2.0),INK,"steel",.06)
	panel(Vector3(x,.709,z),Vector3(1.31,.009,1.87),"c89059","oak")
	for j in 7:panel(Vector3(x,.714,z+(j-3)*.243),Vector3(1.24,.003,.006),"7e5238","oak")
	slab(Vector3(x,2.897,z),Vector3(1.35,.16,2.04),IVORY,"enamel",.075)
	for s in [-1,1]:
		slab(Vector3(x,1.762,z+s*.951),Vector3(1.30,2.14,.096))
		panel(Vector3(x,1.36,z+s*1.004),Vector3(1.27,.185,.017),MINT)
		panel(Vector3(-2.736,1.74,z+s*.947),Vector3(.135,2.19,.113),ALLOY,"alloy",.046)
		panel(Vector3(-1.508,1.754,z+s*.48),Vector3(.177,2.10,.057),"ad744a","oak")
		panel(Vector3(-2.69,2.82,z+s*.93),Vector3(.147,.08,.122),GOLD)
		panel(Vector3(x,2.99,z+s*.827),Vector3(1.12,.031,.053),INK)
	for y in [.683,2.783]:
		panel(Vector3(-1.516,y,z),Vector3(.172,.067,1.01),ALLOY,"alloy")
	# Collision spans the glazing, but the central pane is translucent.
	solid(Vector3(-2.745,1.746,z),Vector3(.097,2.138,1.824))
	panel(Vector3(-2.745,1.153,z),Vector3(.097,.935,1.83))
	panel(Vector3(-2.745,2.607,z),Vector3(.097,.449,1.83))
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
	panel(Vector3(-2.798,1.36,z),Vector3(.021,.189,1.86),MINT)
	panel(Vector3(-2.797,1.247,z),Vector3(.018,.016,1.86),INK)
	if glazed:panel(Vector3(-2.69,1.578,z),Vector3(.128,.054,1.78),"b88352","oak")
	panel(Vector3(-2.07,1.962,z-.89),Vector3(.442,.278,.071),INK)
	var label=G.sign_text(self,Vector3(-2.07,1.966,z-.849),"","8affd8",.104)
	label.font=preload("res://assets/Roadlight.otf")
	meters[d.id]=label
	G.sign_text(self,Vector3(-2.813,1.361,z),"BAY   /   01","fff0ce",.135,-PI/2)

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
	for label in meters.values():label.text="%.1f °C"%bay_temp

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
	slab(d.pos,b.size,IVORY,"enamel",.064)
	for s in [-1,1]:
		panel(d.pos+Vector3(-.143,0,.92*s),Vector3(.068,2.27,.058),INK,"rubber")
		for t in [-1,1]:panel(d.pos+Vector3(-.174,.88*t,.92*s),Vector3(.051,.16,.095),GOLD)
	panel(d.pos+Vector3(-.148,-.398,0),Vector3(.035,.19,1.89),MINT)
	for j in 7:panel(d.pos+Vector3(-.15,.32+j*.081,0),Vector3(.019,.033,1.525),"d2b48d","oak")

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
			scale_x=lerpf(t[0]/d.box.size.x,1.,smoothstep(0.,1.,t[1]))
			if t[1]>=1.:travel.erase(id)
		var pivot=d.at
		var basis=Basis(Vector3.BACK,angle)*Basis.from_scale(Vector3(scale_x,1,1))
		mount[0].transform=Transform3D(basis,pivot-basis*pivot)
		for hit in mount[1]:
			hit[0].position=pivot+basis*(hit[1]-pivot)
			hit[0].rotation.z=angle
			hit[0].shape.size.x=hit[2]*scale_x
