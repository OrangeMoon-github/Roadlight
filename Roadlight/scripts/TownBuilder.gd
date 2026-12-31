extends RefCounted
const Glass=preload("res://scripts/Glass.gd")
## Builds the three detailed v2 towns (Lakeside / Tussock Creek / Southfield)
## from the approved town-plan sheets: ground plate, streets, buildings,
## RV base bays, camps, fields, props and collision.
const G=preload("res://scripts/Geo.gd")
const Quay=preload("res://scripts/Quay.gd")
const TownArch=preload("res://scripts/TownArch.gd")
const TownLife=preload("res://scripts/TownLife.gd")
const PB=preload("res://scripts/PaintedBuilding.gd")

const TOWN_GROUND={"lakeside":"78866b","tussock":"b5a171","southfield":"7f9b69"}

static func lp(t:Dictionary,lx:float,ly:float,yoff:float=0.0)->Vector3:
	# Lakeside's main street aligns with world x=0 (the RV starts on it);
	# other towns use their baked main street anchor.
	var ax=0.0 if str(t.id)=="lakeside" else float(t.main_x)
	return Vector3(ax+(lx-150.0),float(t.y)+yoff,float(t.main_z)-(ly-125.0))

static func _mat(col:Color,rough:float=0.9)->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=col;m.roughness=rough;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

static func _street(parent:Node3D,t:Dictionary,pts:Array,width:float,color:String,yoff:float=0.045):
	# ground surfaces (streets, verges, plaza) are baked into the town ground overlay
	# sampled by the terrain shader -> a single terrain surface, no coplanar strips.
	pass

static func _town_ribbon(map:Node3D,t:Dictionary,pts_plan:Array,width:float,lift:float,kind:String,nm:String)->void:
	# Hand-painted town street overlay ribbon following a plan-coordinate polyline (painted road shader).
	if pts_plan.size()<2:return
	var mat:ShaderMaterial=map._road_material(kind)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows=[];var dist=0.0
	for i in pts_plan.size():
		var p=lp(t,float(pts_plan[i][0]),float(pts_plan[i][1]))
		var pp=lp(t,float(pts_plan[maxi(i-1,0)][0]),float(pts_plan[maxi(i-1,0)][1]))
		var np=lp(t,float(pts_plan[mini(i+1,pts_plan.size()-1)][0]),float(pts_plan[mini(i+1,pts_plan.size()-1)][1]))
		var tan=Vector3(np.x-pp.x,0,np.z-pp.z)
		if tan.length()<.001:tan=Vector3(0,0,-1)
		tan=tan.normalized()
		var side=Vector3(-tan.z,0,tan.x)
		if i>0:dist+=Vector2(p.x-pp.x,p.z-pp.z).length()
		var y=float(t.y)+lift
		rows.append({"l":Vector3(p.x+side.x*width*.5,y,p.z+side.z*width*.5),"c":Vector3(p.x,y,p.z),"r":Vector3(p.x-side.x*width*.5,y,p.z-side.z*width*.5),"d":dist})
	for i in rows.size()-1:
		var a=rows[i];var b=rows[i+1]
		var u0=float(a["d"]);var u1=float(b["d"])
		for strip in [[a["l"],b["l"],a["c"],b["c"],0.0,0.5],[a["c"],b["c"],a["r"],b["r"],0.5,1.0]]:
			var al:Vector3=strip[0];var bl:Vector3=strip[1];var ac:Vector3=strip[2];var bc:Vector3=strip[3]
			var ua:float=strip[4];var ub:float=strip[5]
			for tri in [[al,bl,ac,Vector2(ua,u0),Vector2(ua,u1),Vector2(ub,u0)],[ac,bl,bc,Vector2(ub,u0),Vector2(ua,u1),Vector2(ub,u1)]]:
				for k in 3:
					st.set_normal(Vector3.UP);st.set_uv(tri[3+k]);st.add_vertex(tri[k])
	var mi:=MeshInstance3D.new();mi.name=nm;mi.mesh=st.commit();mi.material_override=mat;mi.cast_shadow=0;map.add_child(mi)

static func _plate(map:Node3D,t:Dictionary):
	var g=G.group(map,Vector3(float(t.x),0,float(t.z)))
	# collision pad only; all visual ground (streets/plaza/fields/yards/verges) is
	# composited into the high-resolution town ground texture drawn by the terrain shader.
	var body=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0;g.add_child(body)
	var cs=CollisionShape3D.new();var bs=BoxShape3D.new();bs.size=Vector3(360,.26,300);cs.shape=bs;body.add_child(cs)
	cs.position=Vector3(0,float(t.y)-.13,0)
	# town gateway sign at south entrance
	var gw=G.group(g,Vector3((0.0 if t.id=="lakeside" else float(t.main_x))-float(t.x)+6.0,float(t.y),float(t.main_z)+124.0-float(t.z)))
	var gm=PB.metal("3f5456",0.55,0.78);var gb=PB.metal("b58a52",0.55,0.8)
	for sx in [0.0,5.4]:
		TownArch._mcyl(gw,Vector3(sx,1.85,0),0.12,3.7,gm,Vector3.ZERO,12)
		TownArch._mcyl(gw,Vector3(sx,0.18,0),0.24,0.36,gm,Vector3.ZERO,12)
		TownArch._ball(gw,Vector3(sx,3.80,0),0.18,gb)
	TownArch._tube(gw,Vector3(0.0,3.55,0),Vector3(5.4,3.55,0),0.08,gm,10)
	TownArch._mats(gw,Vector3(2.7,3.05,0),Vector3(6.0,1.35,0.14),PB.plaster("efeee3",0.35))
	TownArch._mats(gw,Vector3(2.7,3.05,.09),Vector3(5.78,1.14,0.04),PB.plaster("2a5b4b",0.35))
	TownArch._frame_rounded(gw,Vector3(2.7,3.05,0.10),Vector3(1,0,0),Vector3.UP,3.08,0.75,0.18,0.075,gb)
	var title=str(t.name)+"  ·  "+str(t.en)
	var l=G.sign_text(gw,Vector3(2.7,3.10,.14),title,"f8f3e4",.36)
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.outline_size=6;l.outline_modulate=Color("18241f");l.visibility_range_end=350.
	var badge="回收站 0%d"%(int(t.station)+1)
	var b=G.sign_text(gw,Vector3(2.7,2.35,.10),badge,"ecd6aa",.24)
	b.billboard=BaseMaterial3D.BILLBOARD_ENABLED;b.outline_size=5;b.outline_modulate=Color("18241f");b.visibility_range_end=250.

static func _building(parent:Node3D,t:Dictionary,b:Dictionary):
	# All buildings now go through the tavern-standard hand-painted builder.
	var spec=b.duplicate()
	if !spec.has("kind"):
		if int(spec.get("bays",0))>0:spec["kind"]="garage"
		elif spec.has("awning_col"):spec["kind"]="shop"
		else:spec["kind"]="house"
	var model=TownArch.build_plan(parent,t,spec)
	var key="salvage_"+str(t.id)
	if !parent.has_meta(key):parent.set_meta(key,[])
	parent.get_meta(key).append({"frame":model.global_transform,"kind":spec.kind,
		"width":spec.x1-spec.x0,"depth":spec.y1-spec.y0,"front":1. if spec.x0<150. else -1.})
	return model

static func _ruin_church(parent:Node3D,t:Dictionary):
	var c=lp(t,238,237);var g=G.group(parent,Vector3(c.x,float(t.y),c.z))
	var col="a59b88"
	G.box(g,Vector3(-5,1.8,0),Vector3(.7,3.6,9.0),col)
	G.box(g,Vector3(5,1.2,0),Vector3(.7,2.4,9.0),col)
	G.box(g,Vector3(0,1.5,-4.6),Vector3(10,3.0,.7),col)
	G.box(g,Vector3(0,.7,4.6),Vector3(4.0,1.4,.7),col)
	G.box(g,Vector3(4.5,.5,4.6),Vector3(1.2,1.0,.7),col)
	# broken steeple/tower corner & beams
	G.box(g,Vector3(-5,4.2,3.5),Vector3(2.0,1.6,2.0),col)
	G.box(g,Vector3(2.2,.35,1.8),Vector3(5.4,.24,.28),"6b5038").rotation.y=.5
	for wb in [G.wall(g,Vector3(-5,1.8,0),Vector3(.7,3.6,9.0)),G.wall(g,Vector3(5,1.2,0),Vector3(.7,2.4,9.0)),G.wall(g,Vector3(0,1.5,-4.6),Vector3(10,3.0,.7)),G.wall(g,Vector3(0,.7,4.6),Vector3(4.0,1.4,.7))]:wb.collision_layer=32
	var sg=G.sign_text(g,Vector3(0,5.2,0),"老教堂遗址 · OLD CHURCH","f4ead4",.34)
	sg.billboard=BaseMaterial3D.BILLBOARD_ENABLED;sg.outline_size=5;sg.outline_modulate=Color("1b2620");sg.visibility_range_end=260.

static func _silo(parent:Node3D,pos:Vector3,h:float,r:float):
	G.cyl(parent,pos+Vector3(0,h*.5,0),r,h,"cdbfa5")
	G.oval(parent,pos+Vector3(0,h,r*0.0),Vector3(r*1.08,r*.42,r*1.08),"d8cdb6")
	G.cyl(parent,pos+Vector3(0,h*.36,0),r*1.02,.22,"8d7c68")
	G.cyl(parent,pos+Vector3(0,h*.7,0),r*1.02,.22,"8d7c68")
	var sw=G.wall(parent,pos+Vector3(0,h*.5,0),Vector3(r*1.7,h,r*1.7));sw.collision_layer=32

static func _fuel_pump(parent:Node3D,t:Dictionary,lx:float,ly:float):
	var c=lp(t,lx,ly);var g=G.group(parent,Vector3(c.x,float(t.y),c.z))
	var gm=PB.metal("3f5456",0.55,0.78);var gb=PB.metal("b58a52",0.55,0.8);var wm=PB.plaster("efe6d2",0.35)
	# rounded concrete island with metal edging
	TownArch._mats(g,Vector3(0,0.11,0),Vector3(3.2,0.22,2.4),PB.stone("9d978a",0.5))
	# four metal posts + rolled canopy with ball corners
	for sx in [-1.55,1.55]:
		for sz in [-1.05,1.05]:
			TownArch._mcyl(g,Vector3(sx,1.35,sz),0.075,2.7,gm,Vector3.ZERO,10)
			TownArch._ball(g,Vector3(sx,2.77,sz),0.11,gb)
	TownArch._mats(g,Vector3(0,2.72,0),Vector3(4.1,0.22,2.65),PB.roof("3f7b76",0.16))
	TownArch._tube(g,Vector3(-2.2,2.70,1.36),Vector3(2.2,2.70,1.36),0.11,gm)
	TownArch._tube(g,Vector3(-2.2,2.70,-1.36),Vector3(2.2,2.70,-1.36),0.11,gm)
	TownArch._tube(g,Vector3(2.2,2.70,-1.36),Vector3(2.2,2.70,1.36),0.11,gm)
	TownArch._tube(g,Vector3(-2.2,2.70,-1.36),Vector3(-2.2,2.70,1.36),0.11,gm)
	for sx in [-2.2,2.2]:
		for sz in [-1.36,1.36]:TownArch._ball(g,Vector3(sx,2.70,sz),0.15,gb)
	# rounded pumps with hoses
	for sx in [-0.78,0.78]:
		TownArch._mcyl(g,Vector3(sx,0.95,0),0.34,1.65,wm,Vector3.ZERO,14)
		TownArch._mcyl(g,Vector3(sx,1.82,0),0.37,0.16,gm,Vector3.ZERO,14)
		TownArch._ball(g,Vector3(sx,1.98,0),0.22,wm)
		TownArch._box(g,Vector3(sx,1.42,0.31),Vector3(0.40,0.32,0.05),"243139")
		TownArch._tube(g,Vector3(sx+0.36,1.30,0.15),Vector3(sx+0.52,0.55,0.15),0.045,gm,8)
		TownArch._tube(g,Vector3(sx+0.52,0.55,0.15),Vector3(sx+0.36,0.45,0.15),0.045,gm,8)
		TownArch._ball(g,Vector3(sx+0.36,0.43,0.15),0.08,gb)
	# sign board with rounded metal frame facing south (+Z)
	TownArch._mats(g,Vector3(0,3.25,0.35),Vector3(3.2,0.86,0.10),PB.plaster("f4ead4",0.3))
	TownArch._frame_rounded(g,Vector3(0,3.25,0.42),Vector3(1,0,0),Vector3.UP,1.62,0.45,0.16,0.065,gb)
	var l:Label3D=G.sign_text(g,Vector3(0,3.25,0.47),"柴油 / 水  ·  DIESEL & WATER","2a4d4a",0.24,0.0)
	l.outline_size=3;l.outline_modulate=Color("e9dfc9");l.visibility_range_end=160.

static func _rv_pads(parent:Node3D,t:Dictionary,origin:Vector2,cols:int,rows:int,num_start:int=1):
	for r in rows:
		for c in cols:
			var lx=origin.x+c*24.5;var ly=origin.y+r*16.0
			var p=lp(t,lx,ly)
			var n=num_start+r*cols+c
			var l=G.sign_text(parent,p+Vector3(0,1.0,-3.1),str(n),"f6ecd5",.5)
			l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.outline_size=6;l.outline_modulate=Color("1b2620");l.visibility_range_end=100.

static func _tent(parent:Node3D,pos:Vector3,col:String="d7ae6e"):
	var g=G.group(parent,pos+Vector3(0,.85,0))
	var t=G.cyl(g,Vector3.ZERO,.95,1.7,col,.05,4)
	t.rotation.y=PI/4
	G.box(g,Vector3(0,-.8,0),Vector3(.3,.14,.3),"383d31")
	G.box(g,Vector3(0,-.2,0),Vector3(.07,1.2,.07),"5a4a3a")

static func _camp(parent:Node3D,t:Dictionary,origin:Vector2,rv_cols:int,rv_rows:int,tents:Array):
	_rv_pads(parent,t,origin,rv_cols,rv_rows,1)
	for i in tents.size():
		var p=lp(t,tents[i].x,tents[i].y)
		_tent(parent,p,"d7ae6e" if i%2==0 else "7fa08a")
	# fire pit + table
	var cp=lp(t,origin.x+rv_cols*24.5*.5,origin.y+rv_rows*16.0+9.0)
	G.cyl(parent,cp+Vector3(0,.12,0),1.1,.08,"7b786e")
	for k in 5:
		var a=k*TAU/5
		G.cyl(parent,cp+Vector3(cos(a)*.8,.22,sin(a)*.8),.18,.26,"6f6b5f")
	G.box(parent,cp+Vector3(0,.4,0),Vector3(.8,.12,.12),"513a2e")
	G.box(parent,cp+Vector3(2.8,.55,1.2),Vector3(2.0,.12,.75),"9a7b52")
	G.box(parent,cp+Vector3(2.8,.3,1.2),Vector3(2.0,.1,.35),"7f6444")
	# camp RV/waste sign
	var l=G.sign_text(parent,cp+Vector3(0,2.0,0),"房车营地 · CAMP","f7e6c4",.42)
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.outline_size=5;l.outline_modulate=Color("17231e");l.visibility_range_end=180.

static func _yard_stuff(parent:Node3D,t:Dictionary,lx:float,ly:float,seed_:int):
	var rng=RandomNumberGenerator.new();rng.seed=seed_
	var c=lp(t,lx,ly);var g=G.group(parent,Vector3(c.x,float(t.y),c.z))
	# shipping containers / recycling bins / crates / tyres / barrels
	G.box(g,Vector3(-7,1.35,0),Vector3(5.8,2.6,2.5),"3f7663");G.box(g,Vector3(-7,2.7,0),Vector3(5.9,.12,2.6),"bfbeab")
	G.box(g,Vector3(-1.0,1.35,2.8),Vector3(5.8,2.6,2.5),"9a5b45");G.box(g,Vector3(-1.0,2.7,2.8),Vector3(5.9,.12,2.6),"bfbeab")
	for wb in [G.wall(g,Vector3(-7,1.35,0),Vector3(5.8,2.6,2.5)),G.wall(g,Vector3(-1.0,1.35,2.8),Vector3(5.8,2.6,2.5))]:wb.collision_layer=32
	for i in 3:
		G.box(g,Vector3(4.5,.55,-2.0+i*1.5),Vector3(1.3,1.0,1.2),"b87a45" if i%2 else "6f8a7c")
		G.cyl(g,Vector3(7.0,.5,-1.8+i*1.3),.34,.95,"377a72")
	for i in 4:
		G.cyl(g,Vector3(6.5,.25,3.8+i*.75),.45,.16,"2e3338")
	for i in 5:
		G.box(g,Vector3(-10.5,.9+i*.45,1.5),Vector3(1.3,.25,2.7),"8d6a49" if i%2 else "c98d52")

static func _street_lamp(parent:Node3D,t:Dictionary,lx:float,ly:float):
	var p=lp(t,lx,ly)
	TownLife.lamp_post(parent,p,0.0 if lx<150.0 else PI)

static func _tree3(parent:Node3D,pos:Vector3,s:float=1.0):
	G.cyl(parent,pos+Vector3(0,1.2*s,0),.2*s,2.4*s,"5a4636")
	G.oval(parent,pos+Vector3(0,3.25*s,0),Vector3(2.3*s,2.2*s,2.3*s),"477544")
	G.oval(parent,pos+Vector3(.9*s,2.8*s,.3*s),Vector3(1.5*s,1.5*s,1.5*s),"54864d")

static func build(map:Node3D):
	for t in map.towns:
		var id=str(t.id)
		_plate(map,t)
		if id=="lakeside":
			_build_lakeside(map,t)
		elif id=="tussock":
			_build_tussock(map,t)
		else:
			_build_southfield(map,t)

# ---------------- LAKESIDE ----------------
static func _strip_taproom_tap_sign(quay:Node3D)->void:
	# The taproom shell mesh baked from tools/quay/district.py carries a freestanding vertical
	# "TAP" blade sign at local x≈7.65, y≈5, z≈6.7 that reads as a floating sign next to the
	# tavern. Remove only those shell triangles; keep the front marquee beam/bulbs, neon signs,
	# room and the tavern GLB's own main sign.
	if quay==null:return
	var site=quay.get_node_or_null("taproom")
	if site==null:return
	for ch in site.get_children():
		if !(ch is MeshInstance3D):continue
		var mi:MeshInstance3D=ch
		var nm=str(mi.name)
		if nm!="shell" and nm!="shell_far":continue
		if mi.mesh==null:continue
		var src=mi.mesh
		var out=ArrayMesh.new()
		for si in src.get_surface_count():
			var arr=src.surface_get_arrays(si)
			var verts: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var idx=arr[Mesh.ARRAY_INDEX]
			if verts==null or idx==null or idx.size()<3:
				var oi0=out.get_surface_count();out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);out.surface_set_material(oi0,src.surface_get_material(si))
				continue
			var kept:=PackedInt32Array()
			var removed:=0
			for t in range(0,idx.size(),3):
				var c:Vector3=(verts[idx[t]]+verts[idx[t+1]]+verts[idx[t+2]])/3.0
				if c.x>6.1 and c.x<9.3 and c.y>2.2 and c.y<7.9 and c.z>5.5 and c.z<7.5:
					removed+=1
					continue
				kept.append(idx[t]);kept.append(idx[t+1]);kept.append(idx[t+2])
			if removed>0:
				if kept.is_empty():continue
				arr[Mesh.ARRAY_INDEX]=kept
			var oi=out.get_surface_count()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			out.surface_set_material(oi,src.surface_get_material(si))
		mi.mesh=out

static func _build_lakeside(map:Node3D,t:Dictionary):
	var quay=Quay.build(map)
	_strip_taproom_tap_sign(quay)
	var inn=quay.get_node("LakesideInnModel")
	_add_walk_ramp(inn,Vector3(9.10,.01,1.78),Vector3(3.40,3.36,1.78),1.42,Vector3.BACK)
	_build_lakeside_tavern(map,t)
	_fuel_pump(map,t,159,206.5)
	_yard_stuff(map,t,207,200,11)
	_camp(map,t,Vector2(244,64),2,2,[Vector2(251,116),Vector2(267,120),Vector2(281,112)])
	_ruin_church(map,t)
	# Street trees frame the cross-streets, keeping the RV approaches clear.
	for side in [-1,1]:
		for z in [-89,-75,-59,-44,-33,-11,6,16,33,44]:
			TownLife.tree(map,Vector3(side*6.12,.06,z),.86+.18*sin(z),absi(z)%2,true)
		for z in [-51,-35,-8,11,40]:
			TownLife.planter(map,Vector3(side*6.23,.06,z),PI*.5,1.84,"256462")
		for z in [-41,-16,35]:
			TownLife.bench(map,Vector3(side*6.25,.06,z),side*PI*.5)
		for z in range(-87,47,9):
			if (side<0 and z<-44) or abs(z+22)<6 or abs(z-22)<6 or abs(z+66)<6:continue
			var verge_x=side*(40.0+sin(z)*1.5)
			if map.is_lido_paved(verge_x,z):continue
			TownLife.tree(map,Vector3(verge_x,0,z),1.56+.46*cos(z),absi(z)%2)
	for tp in [[42,220],[34,196],[120,232],[278,232],[300,176],[306,138],[270,236],[44,52],[84,40],[116,44],[128,232],[270,44],[300,108]]:
		var p=lp(t,tp[0],tp[1])
		if map.is_paved_ground(p.x,p.z):continue
		p.y=map.height_at(p.x,p.z)
		TownLife.tree(map,p,1.3+.25*sin(tp[0]*1.3+tp[1]))
	# lake jetty at actual Lake Waka shore (west of town)
	_build_waka_jetty(map)

static func _add_model_mesh_collision(model:Node3D,skip:Array=[])->void:
	# Real physics from the visual meshes (no invisible box air walls).
	for mi in model.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		if String(mi.name) in skip:continue
		var shape=mi.mesh.create_trimesh_shape()
		if shape==null:continue
		var body=StaticBody3D.new();body.name="MeshCol_"+String(mi.name)
		body.collision_layer=32;body.collision_mask=0
		mi.add_child(body)
		var cs=CollisionShape3D.new();cs.shape=shape;body.add_child(cs)

static func _add_component_box_collision(inst:Node3D,shrink:=0.90)->void:
	# Simple capsule-friendly box collider from the component's visual bounds instead of a detailed trimesh:
	# avoids snagging on chair/table legs, rims and tiny shells while still blocking the furniture body.
	var bounds:=AABB();var first:=true
	var xf:=inst.global_transform.affine_inverse()
	for mi in inst.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		var ab: AABB=(xf*mi.global_transform)*mi.get_aabb()
		if first:bounds=ab;first=false
		else:bounds=bounds.merge(ab)
	if first:return
	var sz:=bounds.size
	if sz.x<0.10 or sz.z<0.10:return
	var center:=bounds.position+sz*0.5
	sz.x=maxf(sz.x*shrink,0.12);sz.z=maxf(sz.z*shrink,0.12)
	var body:=StaticBody3D.new();body.name="BoxCol";body.collision_layer=32;body.collision_mask=0
	inst.add_child(body)
	var cs:=CollisionShape3D.new();var bs:=BoxShape3D.new();bs.size=sz;cs.shape=bs;cs.position=center;body.add_child(cs)

static func _add_walk_ramp(map:Node3D,pa:Vector3,pb:Vector3,width:float,width_axis:Vector3)->StaticBody3D:
	# Invisible walkable ramp aligned with a staircase (so the capsule can climb smoothly).
	var dir=pb-pa;var L=dir.length();var xax=dir/L
	var zax=width_axis.normalized()
	var yax=zax.cross(xax).normalized()
	if yax.y<0.0:
		zax=-zax;yax=zax.cross(xax).normalized()
	var b=Basis(xax,yax,zax)
	var body=StaticBody3D.new();body.name="StairRamp";body.collision_layer=32;body.collision_mask=0;map.add_child(body)
	var cs=CollisionShape3D.new();var sh=BoxShape3D.new();sh.size=Vector3(L,0.12,width);cs.shape=sh;body.add_child(cs)
	body.transform=Transform3D(b,(pa+pb)*0.5-yax*0.06)
	return body

static var _brick_mat:ShaderMaterial
static func _brick_material()->ShaderMaterial:
	if _brick_mat==null:
		_brick_mat=ShaderMaterial.new()
		_brick_mat.shader=preload("res://shaders/brick.gdshader")
		_brick_mat.set_shader_parameter("albedo_tex",load("res://assets/models/lakeside/tavern/textures/brick_albedo.png"))
		_brick_mat.set_shader_parameter("normal_tex",load("res://assets/models/lakeside/tavern/textures/brick_normal.png"))
		_brick_mat.set_shader_parameter("rough_tex",load("res://assets/models/lakeside/tavern/textures/brick_rough.png"))
		_brick_mat.set_shader_parameter("height_tex",load("res://assets/models/lakeside/tavern/textures/brick_height.png"))
		_brick_mat.set_shader_parameter("ao_tex",load("res://assets/models/lakeside/tavern/textures/brick_ao.png"))
		_brick_mat.set_shader_parameter("height_scale",0.030)
		_brick_mat.set_shader_parameter("normal_strength",1.05)
		_brick_mat.set_shader_parameter("rough_bias",0.05)
	return _brick_mat

static func _apply_glass_overrides(root:Node3D)->void:
	# Unified glass library overrides imported GLB glass/bottle/liquid surfaces at runtime.
	for mi in root.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		for si in mi.mesh.get_surface_count():
			var sm=mi.mesh.surface_get_material(si)
			if sm==null:continue
			var nm=sm.resource_name
			var gm=Glass.for_name(nm)
			if gm:mi.set_surface_override_material(si,gm)

static func _fixture_light(parent:Node3D,at:Vector3,color:Color,energy:float,rng:float,atten:=1.25,nm:="FixtureLight")->OmniLight3D:
	# Every practical light in the block is attached to its visible fixture (lantern, pendant, LED strip, flame, etc.).
	var ol:=OmniLight3D.new(); ol.name=nm
	ol.light_color=color; ol.light_energy=energy; ol.omni_range=rng; ol.omni_attenuation=atten; ol.shadow_enabled=false
	ol.position=at; parent.add_child(ol)
	return ol

static func _attach_lakeside_tavern_fixture_lights(inst:Node3D,cn:String)->void:
	match cn:
		"pendant_lamp":
			# light mounted at the pendant's warm bulb under the shade
			_fixture_light(inst,Vector3(0,-0.89,0),Color(1.0,0.78,0.52),1.15,4.8,1.25,"PendantBulbLight")
		"wall_lantern":
			# linear LED bar inside the wall lantern glass box
			_fixture_light(inst,Vector3(0,-0.02,0.14),Color(1.0,0.74,0.46),0.75,3.4,1.3,"LanternLEDLight")
		"backbar":
			# warm LED strips built into the backbar shelves / backlit panel
			for lp in [Vector3(-1.15,1.48,-0.075),Vector3(1.15,1.48,-0.075),Vector3(-1.15,2.08,-0.075),Vector3(1.15,2.08,-0.075)]:
				_fixture_light(inst,lp,Color(1.0,0.80,0.55),0.42,3.2,1.35,"ShelfLEDLight")
		"roof_firepit_lounge":
			_fixture_light(inst,Vector3(0,0.95,0),Color(1.0,0.55,0.25),0.85,4.2,1.3,"FireLight")
		"copper_still":
			_fixture_light(inst,Vector3(0,0.34,0),Color(1.0,0.52,0.22),0.45,2.4,1.3,"StillFireLight")
		"smoker":
			_fixture_light(inst,Vector3(0,0.40,0.33),Color(1.0,0.46,0.20),0.35,2.0,1.3,"SmokerGlowLight")

static func _build_lakeside_tavern(map:Node3D,t:Dictionary)->void:
	# Standalone tavern GLB placed in the open lot between the cafe terrace and RV lot.
	# Imported orientation: +Z = street/front, +X = building right (world south after -90 Y).
	var root=Node3D.new(); root.name="LakesideTavern"; map.add_child(root)
	root.position=Vector3(15.2,float(t.y),-1.0)
	root.rotation.y=-PI*0.5
	var ps=load("res://assets/models/lakeside/tavern/lakeside_tavern_shell.glb")
	var model:Node3D=null
	if ps:
		model=ps.instantiate(); model.name="LakesideTavernModel"; root.add_child(model)
		# keep the warm neon/lantern glow but avoid blowing out daylight windows
		var glow_mats={}
		for mi in model.find_children("*","MeshInstance3D",true,false):
			if mi.mesh==null:continue
			for si in mi.mesh.get_surface_count():
				var sm=mi.mesh.surface_get_material(si)
				if sm is StandardMaterial3D and sm.emission_enabled:
					var nm=sm.resource_name
					if not glow_mats.has(nm):
						var dm:StandardMaterial3D=sm.duplicate()
						if nm=="bulb" or nm=="lantern": dm.emission_energy_multiplier=minf(dm.emission_energy_multiplier,1.2)
						elif nm=="backbar_glow" or nm=="neon_pink" or nm=="neon_white": dm.emission_energy_multiplier=minf(dm.emission_energy_multiplier,1.4)
						glow_mats[nm]=dm
					mi.set_surface_override_material(si,glow_mats[nm])
		# use the RV cabin's lacquered plank floor material (finish.gdshader, mode "planks")
		# for the tavern's wooden floors / deck / plank treads
		var rv_floor_col=str(preload("res://scripts/Installables.gd").PALETTE_DEFAULT.get("floor","b78052"))
		var rv_floor_mat=G.finish(rv_floor_col,"planks")
		for mi in model.find_children("*","MeshInstance3D",true,false):
			if mi.mesh==null:continue
			for si in mi.mesh.get_surface_count():
				var sm=mi.mesh.surface_get_material(si)
				if sm is StandardMaterial3D and sm.resource_name=="planks":
					mi.set_surface_override_material(si,rv_floor_mat)
		# volumetric brick relief for the tavern stone walls (exterior & interior painted brick)
		for mi in model.find_children("*","MeshInstance3D",true,false):
			if mi.mesh==null:continue
			for si in mi.mesh.get_surface_count():
				var sm=mi.mesh.surface_get_material(si)
				if sm is StandardMaterial3D and sm.resource_name=="stone":
					mi.set_surface_override_material(si,_brick_material())
		_apply_glass_overrides(model)
	else:
		push_error("lakeside_tavern.glb missing")
	if model:
		_add_model_mesh_collision(model,["Signs","Windows"])
	# refined split furniture / decoration components from the component kit manifest
	var props:=Node3D.new(); props.name="LakesideTavernProps"; root.add_child(props)
	var mf=FileAccess.get_file_as_string("res://assets/models/lakeside/tavern/components/manifest.json")
	var mdata=JSON.parse_string(mf)
	if mdata is Dictionary:
		var cache={}
		var no_col=["pendant_lamp","wall_lantern","roof_beer_mug","roof_cat","downspout","roof_umbrella_set"]
		for pl in mdata.get("placements",[]):
			var cn=str(pl.get("component",""))
			if cn=="":continue
			if not cache.has(cn):
				cache[cn]=load("res://assets/models/lakeside/tavern/components/"+cn+".glb")
			if cache[cn]==null:continue
			var inst=cache[cn].instantiate() as Node3D
			if inst==null:continue
			var pp=pl.get("pos",[0,0,0])
			inst.position=Vector3(float(pp[0]),float(pp[1]),float(pp[2]))
			inst.rotation_degrees.y=float(pl.get("rot_y",0.0))
			props.add_child(inst)
			_attach_lakeside_tavern_fixture_lights(inst,cn)
			_apply_glass_overrides(inst)
			if cn not in no_col:
				_add_component_box_collision(inst,0.86 if cn in ["dining_chair","dining_table","dining_table_long","bar_stool","keg"] else 0.94)
	else:
		push_error("tavern component manifest missing")
	# walkable ramp over the right-hand external staircase to the roof terrace
	_add_walk_ramp(map,Vector3(14.11,float(t.y)+0.03,10.535),Vector3(19.76,float(t.y)+3.97,10.535),0.82,Vector3(0,0,1))
	# low step ramp at the tavern's front deck step board (deck floor is 0.30 m above ground)
	_add_walk_ramp(map,Vector3(8.15,float(t.y)+0.04,-2.365),Vector3(9.55,float(t.y)+0.34,-2.365),1.9,Vector3(0,0,1))

static func _build_waka_jetty(map:Node3D):
	var w=map.meta.water.lakes.filter(func(l):return l.id=="waka")[0]
	var pts=w.pts;var widths=w.widths
	if pts.size()<2:return
	var c=Vector2(float(pts[0][0]),float(pts[0][1]))
	var c2=Vector2(float(pts[1][0]),float(pts[1][1]))
	var dir=(c2-c).normalized()
	var side=Vector2(-dir.y,dir.x)
	if side.x<0:side=-side
	var shore=c+side*(float(widths[0])+18.0)
	var level=float(w.level)
	var g=G.group(map,Vector3(shore.x,level,shore.y))
	# Keep the original axis and 62 m walkable span. Dress it with the same
	# enamel, brass and warm lanterns as the streets of South Quay.
	g.name="WakaJetty"
	# Keep the deck flush with the landward lip, above both terrain samplers.
	var entry=shore+side*21.
	var ground=maxf(map.height_at(entry.x,entry.y),map.mesh_height_at(entry.x,entry.y))
	g.position.y=maxf(level,ground+.04-.70)
	g.rotation.y=atan2(-side.x,-side.y)
	var timber=ShaderMaterial.new()
	timber.shader=preload("res://shaders/jetty_plank.gdshader")
	var crossboards=timber.duplicate()
	crossboards.set_shader_parameter("along_z",true)
	var frame=PB.planks("87593c",.44)
	var enamel=PB.metal("235653",.45,.58)
	var brass=PB.metal("d69d58",.47,.69)
	var wick=map.get_node("SouthernQuay").get_meta("lamp_wick_mat",brass)
	var lens=map.get_node("SouthernQuay").get_meta("lamp_glass_mat",brass)
	# Short hinged gangway between the sloping diagonal pier and the fixed promenade.
	var foot=Vector3(entry.x-.66,g.position.y+.704,entry.y)
	var lip=Vector3(-403.07,-6.336,entry.y)
	var gangway=_add_walk_ramp(map,foot,lip,2.58,Vector3.BACK)
	gangway.name="PontileGangway"
	var span=foot.distance_to(lip)
	for i in 9:
		TownArch._mats(gangway,Vector3(span*((i+.5)/9.-.5),.012,0),Vector3(span/9.-.006,.096,2.58),crossboards)
	for edge in [-1.,1.]:
		TownArch._mats(gangway,Vector3(0,.039,edge*1.27),Vector3(span,.074,.058),brass)
	var deck=G.wall(g,Vector3(0,.59,10),Vector3(4.2,.22,62.))
	deck.collision_layer=32
	var boards=[]
	var posts=[]
	var bands=[]
	var fittings=[]
	var ropes=[]
	for k in 200:
		var z=-21.+(k+.5)*.31
		boards.append(Transform3D(Basis.from_scale(Vector3(4.18+.035*sin(k*4.6),.136,.302)),Vector3(0,.632,z)))
	for s in [-1.,1.]:
		var x=1.94*s
		TownArch._mats(g,Vector3(x,.445,10),Vector3(.265,.246,62.),frame)
		# Low rub rails along the span. Keep both ends accessible.
		var rail=G.wall(g,Vector3(x,1.1,10),Vector3(.23,.84,60.))
		rail.collision_layer=32
		for k in 11:
			var z=-20.+k*6.
			var pos=g.transform*Vector3(x,0,z)
			var bed=minf(map.height_at(pos.x,pos.z)-g.position.y-.24,.18)
			posts.append(Transform3D(Basis.from_scale(Vector3(.133,1.76-bed,.133)),Vector3(x,(bed+1.76)*.5,z)))
			for y in [.82,1.47,1.722]:
				bands.append(Transform3D(Basis.from_scale(Vector3(.144,.094,.144)),Vector3(x,y,z)))
			fittings.append(Transform3D(Basis.from_scale(Vector3(.154,.045,.154)),Vector3(x,1.79,z)))
			if k%3==0 or k==10:
				var globe=TownArch._mcyl(g,Vector3(x,1.967,z),.128,.315,lens)
				globe.cast_shadow=0
				var bulb=TownArch._mcyl(g,Vector3(x,1.967,z),.051,.256,wick)
				bulb.cast_shadow=0
				TownArch._mcyl(g,Vector3(x,2.145,z),.166,.052,enamel)
				TownArch._mcyl(g,Vector3(x,2.195,z),.075,.058,brass)
				for j in [-1.,1.]:
					TownArch._mats(g,Vector3(x+j*.111,1.97,z),Vector3(.024,.34,.024),enamel)
				if s>0 or k==10:_fixture_light(g,Vector3(x,2.24,z),Color("ffd092"),.44,6.,1.5,"JettyLantern")
			if k==10:continue
			var prev=Vector3(x,1.47,z)
			for j in range(1,9):
				var t=j/8.
				var pt=Vector3(x,1.47-.31*4.*t*(1.-t),z+t*6.)
				var axis=pt-prev
				var basis=Basis(Quaternion(Vector3.UP,axis.normalized()))
				ropes.append(Transform3D(basis*Basis.from_scale(Vector3(.031,axis.length()+.012,.031)),(pt+prev)*.5))
				prev=pt
	_jetty_batch(g,"Deck",boards,timber,false)
	_jetty_batch(g,"Pilings",posts,frame)
	_jetty_batch(g,"Collars",bands,enamel)
	_jetty_batch(g,"BrassCaps",fittings,brass)
	_jetty_batch(g,"Hawsers",ropes,TownArch._flatmat("b09065",.96))
	# Physical wayfinding board at the head of the pier, off the centre line.
	var sign=G.group(g,Vector3(2.88,1.98,-18.))
	for x in [-.74,.74]:TownArch._mcyl(sign,Vector3(x,-.61,0),.064,1.95,frame)
	TownArch._mats(sign,Vector3.ZERO,Vector3(1.96,.84,.12),brass)
	TownArch._mats(sign,Vector3.ZERO,Vector3(1.89,.774,.146),enamel)
	for d in [-1.,1.]:
		var yaw=PI if d<0 else 0.
		G.sign_text(sign,Vector3(0,.126,d*.078),"瓦卡湖栈桥","ffedc1",.244,yaw)
		G.sign_text(sign,Vector3(0,-.177,d*.078),"LAKE   WAKA","ffcb76",.149,yaw)
	var sign_body=G.wall(sign,Vector3(0,-.51,0),Vector3(1.96,1.82,.13))
	sign_body.collision_layer=32

static func _jetty_batch(root:Node3D,id:String,poses:Array,mat:Material,round_shape:=true):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	if round_shape:
		var cylinder=CylinderMesh.new()
		cylinder.top_radius=1.;cylinder.bottom_radius=1.;cylinder.height=1.
		cylinder.rings=1;cylinder.radial_segments=12
		mm.mesh=cylinder
	else:mm.mesh=BoxMesh.new()
	mm.instance_count=poses.size()
	for i in poses.size():mm.set_instance_transform(i,poses[i])
	var mi=MultiMeshInstance3D.new()
	mi.name=id
	mi.multimesh=mm
	mi.material_override=mat
	mi.visibility_range_end=480.
	root.add_child(mi)

# ---------------- TUSSOCK CREEK ----------------
static func _build_tussock(map:Node3D,t:Dictionary):
	_town_ribbon(map,t,[[150,-20],[150,10],[146,45],[149,80],[150,120],[150,165],[151,200],[158,220]],9.2,0.034,"highway","TussockStreet")
	_town_ribbon(map,t,[[90,122],[205,122]],6.6,0.024,"sealed","TussockCross")
	# Compact core around the main street / cross street junction (much tighter than the old spread plan)
	# orchard rows (fenced painted lawn east of the core)
	TownLife.lawn_patch_plan(map,t,193,84,232,116,0.035,false)
	for r in 6:
		for c in 5:
			var p=lp(t,197+c*7.4,89+r*5.0)
			TownLife.tree(map,p,0.72,(r+c)%2)
	for k in 4:
		var rr=lp(t,100+k*4.6,70)
		TownLife.tree(map,rr,0.85,k%2)
	var blds=[
		# west side (front faces +X / main street)
		{x0=112,y0=88,x1=136,y1=108,h=4.1,kind="cafe",roof_style="gable",wall="d9c09a",roof="b76f4a",label="金草面包房",sign="金草面包房 · BAKERY",accent="b76f4a",trim="fff1dc",post_lawn=true},
		{x0=112,y0=130,x1=138,y1=150,h=4.5,kind="museum",roof_style="gable",wall="a49b88",roof="6d6255",label="旧采金博物馆",sign="旧采金博物馆 · MUSEUM",accent="7d7260",trim="f4ebd8"},
		{x0=110,y0=156,x1=136,y1=178,h=6.0,kind="inn",roof_style="gable",wall="d8b988",roof="b55d3f",label="金草酒馆",sign="金草酒馆 & 邮局",accent="8a4936",trim="f8edda",hanging_sign=true},
		# east side (front faces -X / main street)
		{x0=160,y0=88,x1=184,y1=110,h=5.8,kind="coop",roof_style="gable",wall="96785a",roof="6a5a4a",label="合作社",sign="羊毛 & 谷物合作社",accent="6f5a45",trim="f3e6d0"},
		{x0=160,y0=132,x1=190,y1=162,h=5.2,kind="garage",roof_style="flat",wall="5f6c63",roof="b2553b",bays=3,label="回收站 02 & 修车铺",sign="回收站 02 · 修车铺",sign_px=.38,base="8a8577",accent="3f7b76",trim="f2e8d4"},
		{x0=160,y0=168,x1=182,y1=186,h=4.2,kind="store",roof_style="gable",wall="4c7968",roof="3b5850",label="杂货补给",sign="杂货补给 · 柴油",accent="3d6257",trim="f2ead9"},
	]
	for b in blds:_building(map,t,b)
	_silo(map,lp(t,191,94),6.4,1.45)
	_silo(map,lp(t,191,103),6.4,1.45)
	_fuel_pump(map,t,157.2,177)
	_yard_stuff(map,t,194,146,23)
	_camp(map,t,Vector2(198,146),1,1,[Vector2(205,158),Vector2(212,155)])
	# old rail platform ruin moved close to the east core
	var rc=lp(t,192,168);var rg=G.group(map,Vector3(rc.x,float(t.y),rc.z))
	G.box(rg,Vector3(0,.35,0),Vector3(7.2,.7,2.2),"8c8270");G.box(rg,Vector3(-2.8,1.2,0),Vector3(.35,2.4,1.8),"958a77")
	G.box(rg,Vector3(2.8,1.6,-.2),Vector3(2.6,.25,2.4),"6a5b47").rotation.z=.2
	var rw=G.wall(rg,Vector3(0,.35,0),Vector3(7.2,.7,2.2));rw.collision_layer=32
	var rs=G.sign_text(rg,Vector3(0,3.4,0),"旧铁路站台 · OLD RAIL SIDING","f4ead4",.32)
	rs.billboard=BaseMaterial3D.BILLBOARD_ENABLED;rs.outline_size=5;rs.outline_modulate=Color("1b2620");rs.visibility_range_end=260.
	var p=lp(t,174,55)
	# lamps/trees kept near the compact core
	for ly in [42,66,92,136,170,194]:
		_street_lamp(map,t,142 if int(ly)%2==0 else 158,ly)
	for tp in [[100,58],[104,152],[100,184],[194,110],[196,70],[236,100]]:
		var pos=lp(t,tp[0],tp[1]);TownLife.tree(map,pos,1.02+0.18*sin(tp[0]*1.1+tp[1]),int(tp[0]+tp[1])%2)
	var l=G.sign_text(map,lp(t,174,55)+Vector3(0,1.4,0),"RV 停车 & 加水","fff0d2",.34)
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.outline_size=5;l.outline_modulate=Color("1a241f");l.visibility_range_end=170.
	_enrich_tussock(map,t)

# ---------------- SOUTHFIELD ----------------
static func _build_southfield(map:Node3D,t:Dictionary):
	_town_ribbon(map,t,[[152,235],[151,205],[150,180],[150,150],[150,112],[148,78],[148,48],[153,24]],9.2,0.034,"highway","SouthfieldStreet")
	_town_ribbon(map,t,[[90,130],[205,130]],6.6,0.024,"sealed","SouthfieldCross")
	# Compact ranch town core arranged around the main street and cross street
	var blds=[
		# west side
		{x0=106,y0=88,x1=140,y1=114,h=6.0,kind="coop",roof_style="gable",wall="8c6e52",roof="695a4a",label="牧场合作社",sign="牧场合作社 & 羊毛仓",accent="665342",trim="f3e6d0"},
		{x0=112,y0=166,x1=138,y1=184,h=4.2,kind="cafe",roof_style="gable",wall="d8b98c",roof="b56b46",label="商店咖啡馆",sign="南岸商店 & 咖啡馆",accent="a6553d",trim="fff1dc"},
		# east side
		{x0=160,y0=56,x1=180,y1=74,h=3.9,kind="clinic",roof_style="gable",wall="6f8f7e",roof="4d5e56",label="兽医护林站",sign="兽医 & 护林站",accent="536e62",trim="f2ead8"},
		{x0=160,y0=80,x1=190,y1=100,h=5.2,kind="garage",roof_style="flat",wall="5e6b63",roof="b65a3e",bays=2,label="回收站 03 & 拖车改装",sign="回收站 03 · 拖车改装",sign_px=.36,base="8a8577",accent="3f7b76",trim="f2e8d4"},
		{x0=160,y0=104,x1=182,y1=122,h=4.3,kind="station",roof_style="gable",wall="998c7a",roof="5f574b",label="旧火车站",sign="旧火车站 · 旧货仓",awning=false,accent="7d7260",trim="f4ebd8"},
		{x0=160,y0=140,x1=184,y1=158,h=4.4,kind="ferry",roof_style="gable",wall="4c7b6a",roof="3e5b54",label="渡口站房",sign="南岸渡口站房 · FERRY",accent="3e685d",trim="f0e8d6",hanging_sign=true},
		{x0=160,y0=164,x1=186,y1=182,h=4.2,kind="warehouse",roof_style="gable",wall="8d806d",roof="5a5246",label="渡口货仓",sign="渡口货仓 · DEPOT",awning=false,accent="6b5f4d",trim="f0e7d5"},
	]
	for b in blds:_building(map,t,b)
	_silo(map,lp(t,99,94),6.2,1.4)
	_silo(map,lp(t,99,104),6.2,1.4)
	_yard_stuff(map,t,195,90,37)
	_camp(map,t,Vector2(197,100),2,1,[Vector2(203,116),Vector2(215,114)])
	# old station platform ruin beside the old station building
	var rc=lp(t,192,116);var rg=G.group(map,Vector3(rc.x,float(t.y),rc.z))
	G.box(rg,Vector3(0,.45,0),Vector3(7.6,.9,2.2),"8f8575");G.box(rg,Vector3(-2.8,1.6,0),Vector3(.35,3.2,1.8),"9b917d")
	G.box(rg,Vector3(2.4,1.9,-.2),Vector3(3.0,.25,2.4),"6a5b47").rotation.z=-.22
	var rw2=G.wall(rg,Vector3(0,.45,0),Vector3(7.6,.9,2.2));rw2.collision_layer=32
	var p=lp(t,131,70)
	var l=G.sign_text(map,Vector3(p.x,float(t.y)+1.4,p.z),"RV 停车 · 排污加水","fff0d2",.34)
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.outline_size=5;l.outline_modulate=Color("1a241f");l.visibility_range_end=170.
	for ly in [46,74,104,146,172,190]:
		_street_lamp(map,t,142 if int(ly)%2==0 else 158,ly)
	for tp in [[102,134],[100,158],[100,188],[192,134],[194,162],[194,188],[236,132],[92,58],[196,52],[238,60]]:
		var pos=lp(t,tp[0],tp[1]);TownLife.tree(map,pos,1.0+0.2*sin(tp[0]*1.2+tp[1]),int(tp[0]+tp[1])%2)
	_enrich_southfield(map,t)

# ---------------- town enrichment ----------------
static func _pfence(map:Node3D,t:Dictionary,kind:String,pts:Array)->void:
	for i in range(pts.size()-1):
		var a=lp(t,float(pts[i][0]),float(pts[i][1]));var b=lp(t,float(pts[i+1][0]),float(pts[i+1][1]))
		TownLife.fence(map,t,a,b,kind)

static func _fountain(map:Node3D,pos:Vector3,s:=1.0)->void:
	var g:Node3D=G.group(map,pos)
	var stone=G.paint("d9cfbb");var teal=G.paint("5bb9bd")
	# basin
	var bm:=CylinderMesh.new();bm.top_radius=1.95*s;bm.bottom_radius=2.05*s;bm.height=0.48;bm.radial_segments=24
	var b:=MeshInstance3D.new();b.mesh=bm;b.material_override=stone;b.position=Vector3(0,0.24,0);g.add_child(b)
	var wm:=CylinderMesh.new();wm.top_radius=1.66*s;wm.bottom_radius=1.66*s;wm.height=0.05;wm.radial_segments=24
	var w:=MeshInstance3D.new();w.mesh=wm;w.material_override=teal;w.position=Vector3(0,0.49,0);g.add_child(w)
	G.cyl(g,Vector3(0,0.92,0),0.32*s,1.0,"d2c7b2")
	# rounded tiered basin with metal rim tubes & brass ball
	TownArch._mcyl(g,Vector3(0,0.50,0),2.0*s,0.10,PB.metal("b58a52",0.55,0.78),Vector3.ZERO,24)
	TownArch._mcyl(g,Vector3(0,1.36,0),0.98*s,0.16,G.paint("e2d8c4"))
	TownArch._mcyl(g,Vector3(0,1.45,0),0.76*s,0.04,G.paint("6cc2c4"))
	TownArch._torus(g,Vector3(0,1.42,0),Vector3.UP,0.98*s,0.055,PB.metal("b58a52",0.55,0.78))
	TownArch._mcyl(g,Vector3(0,1.68,0),0.15*s,0.56,G.paint("d9cfbb"))
	TownArch._ball(g,Vector3(0,2.02*s,0),0.24*s,PB.metal("c9a45a",0.55,0.85))
	TownArch._ball(g,Vector3(0,0.92,0),0.32*s,G.paint("e7ddc8"))
	# hidden low collider
	var body:=StaticBody3D.new();body.collision_layer=32;body.collision_mask=0;g.add_child(body)
	var cs:=CollisionShape3D.new();var bs:=BoxShape3D.new();bs.size=Vector3(3.7*s,0.9,3.7*s);cs.shape=bs;body.add_child(cs);cs.position=Vector3(0,0.45,0)

static func _enrich_tussock(map:Node3D,t:Dictionary)->void:
	# raised sidewalks along main street core (split around the cross street)
	for seg in [[44,114],[130,194]]:
		TownLife.sidewalk_strip_plan(map,t,143.2,float(seg[0]),145.4,float(seg[1]),0.085)
		TownLife.sidewalk_strip_plan(map,t,154.6,float(seg[0]),156.8,float(seg[1]),0.085)
	# central raised marble plaza (west side south of the core)
	TownLife.raised_pad_plan(map,t,106,58,142,84,0.24,"marble_warm",{"border_col":"f1e8d7","edge_col":"b9ad99","steps":[{"side":"+x","at":0.0,"w":4.4}]})
	_fountain(map,lp(t,121,71),0.92)
	# iron fence on the west & north edges of the plaza
	_pfence(map,t,"iron",[[106,58],[106,84],[120,84]])
	_pfence(map,t,"iron",[[126,84],[142,84]])
	for b in [[113,61,-0.4],[128,61,0.4],[113,80,2.6],[128,80,-2.6]]:
		TownLife.bench(map,lp(t,b[0],b[1]),float(b[2]))
	for fl in [[109,60],[133,60],[109,82],[133,82],[121,85],[121,57]]:
		TownLife.planter(map,lp(t,fl[0],fl[1]),0.0,1.7)
	for fc in [[110,70],[132,70],[110,77],[132,77],[121,62]]:
		TownLife.flower_clump(map,lp(t,fc[0],fc[1])+Vector3(0,0.02,0),"f0b64d" if int(fc[0])%2==0 else "e66b57",1.0)
	TownLife.lamp_post(map,lp(t,108,61)+Vector3(0,0.24,0),PI*0.5)
	TownLife.lamp_post(map,lp(t,140,82)+Vector3(0,0.24,0),-PI*0.5)
	# lawns: west back strips, south-west lawn, front yards, east orchard / old pads
	TownLife.lawn_patch_plan(map,t,94,86,106,114,0.032,true)
	TownLife.lawn_patch_plan(map,t,94,130,106,188,0.032,true)
	TownLife.lawn_patch_plan(map,t,94,44,142,56,0.032,true)
	TownLife.lawn_patch_plan(map,t,193,62,272,116,0.032,false)
	TownLife.lawn_patch_plan(map,t,28,118,78,172,0.032,false)
	TownLife.lawn_patch_plan(map,t,194,132,248,190,0.032,false)
	TownLife.lawn_patch_plan(map,t,82,86,94,114,0.032,false)
	TownLife.lawn_patch_plan(map,t,82,130,94,188,0.032,false)
	TownLife.lawn_patch_plan(map,t,94,188,116,204,0.032,false)
	_pfence(map,t,"split_rail",[[28,118],[78,118],[78,172],[28,172],[28,118]])
	_pfence(map,t,"ranch",[[194,132],[248,132],[248,190],[194,190]])
	_pfence(map,t,"ranch",[[194,132],[194,144]])
	_pfence(map,t,"split_rail",[[94,56],[94,44],[142,44]])
	_pfence(map,t,"picket",[[94,86],[94,114],[104,114]])
	_pfence(map,t,"picket",[[94,130],[94,150],[94,160]])
	_pfence(map,t,"hedge",[[94,160],[94,188],[106,188]])
	_pfence(map,t,"split_rail",[[193,62],[272,62],[272,116],[193,116],[193,84]])
	# orchard fence along ly=84 (side facing cross street) with entry gap
	_pfence(map,t,"split_rail",[[193,84],[205,84]])
	# front yards with different fence styles
	TownLife.lawn_patch_plan(map,t,137.8,88,143.2,108,0.045,false)
	_pfence(map,t,"picket",[[137.8,88],[143.2,88],[143.2,100]])
	_pfence(map,t,"picket",[[143.2,104],[143.2,108],[137.8,108]])
	TownLife.lawn_patch_plan(map,t,139.6,130,143.2,150,0.045,false)
	_pfence(map,t,"hedge",[[143.2,130],[143.2,142]])
	_pfence(map,t,"hedge",[[143.2,146],[143.2,150]])
	TownLife.lawn_patch_plan(map,t,137.8,156,143.2,178,0.045,false)
	_pfence(map,t,"iron",[[143.2,156],[143.2,168]])
	_pfence(map,t,"iron",[[143.2,173],[143.2,178]])
	TownLife.lawn_patch_plan(map,t,156.8,88,158.8,110,0.04,false)
	_pfence(map,t,"stone",[[158.8,88],[158.8,100]])
	_pfence(map,t,"stone",[[158.8,106],[158.8,110]])
	TownLife.lawn_patch_plan(map,t,156.8,168,158.8,186,0.04,false)
	_pfence(map,t,"hedge",[[158.8,168],[158.8,178]])
	_pfence(map,t,"hedge",[[158.8,183],[158.8,186]])
	# RV pad (hand-painted stone, covers old baked pad) & split-rail surround
	TownLife.raised_pad_plan(map,t,160,42,190,80,0.07,"stone_cool",{"collider":false,"border_col":"ddd4c1","edge_col":"a99f8d","steps":[{"side":"-x","at":0.0,"w":6.0,"n":1}]})
	_pfence(map,t,"split_rail",[[160,42],[190,42],[190,80]])
	TownLife.bench(map,lp(t,188,46),PI*0.5)
	TownLife.barrel(map,lp(t,191.2,82),"3f8f8a")
	TownLife.crate(map,lp(t,192.2,76),Vector3(1.1,0.9,1.0),"b48758")
	# west back gardens: trees / flowers / benches
	for tr in [[100,92],[100,106],[100,140],[101,154],[100,170],[101,182],[98,48],[110,48],[132,48]]:
		TownLife.tree(map,lp(t,tr[0],tr[1]),0.95+0.15*sin(tr[0]+tr[1]),int(tr[0]+tr[1])%2)
	for fc in [[104,90],[104,110],[104,136],[104,160],[104,184],[110,54],[126,54],[138,50]]:
		TownLife.flower_clump(map,lp(t,fc[0],fc[1]),"f0b64d" if int(fc[0])%2==0 else "e66b57",1.0)
	TownLife.bench(map,lp(t,98,102),PI*0.5)
	TownLife.bench(map,lp(t,98,146),-PI*0.5)
	# east garden / paddock details
	for tr in [[198,68],[212,68],[228,70],[246,68],[262,68],[200,106],[238,104],[262,106]]:
		TownLife.tree(map,lp(t,tr[0],tr[1]),0.88+0.15*sin(tr[0]+tr[1]),int(tr[0]+tr[1])%2)
	TownLife.hay_bale(map,lp(t,186.4,102),0.95)
	TownLife.hay_bale(map,lp(t,186.2,105),0.85)
	TownLife.bench(map,lp(t,233,92),0.0)
	# props on the big meadow / paddock lawns covering old pads
	for tr in [[36,126],[52,130],[66,142],[44,162],[64,166],[204,140],[224,152],[238,168],[214,176]]:
		TownLife.tree(map,lp(t,tr[0],tr[1]),0.9+0.12*sin(tr[0]+tr[1]),int(tr[0]+tr[1])%2)
	for hb in [[214,146],[218,150],[50,142],[56,146]]:
		TownLife.hay_bale(map,lp(t,hb[0],hb[1]),0.85)
	TownLife.bench(map,lp(t,60,160),0.0)
	TownLife.flower_clump(map,lp(t,40,150),"f0b64d",1.0)
	TownLife.flower_clump(map,lp(t,228,158),"e66b57",1.0)
	# corner props & barrels
	for pz in [[191.8,160],[191.8,163],[191.8,158]]:
		TownLife.barrel(map,lp(t,pz[0],pz[1]),"d9534a" if int(pz[1])%2==0 else "e5893a")
	TownLife.crate(map,lp(t,192.6,168),Vector3(1.2,0.95,1.1),"b48758")
	TownLife.crate(map,lp(t,193.8,169),Vector3(0.95,0.8,0.95),"9f764f")
	TownLife.planter(map,lp(t,159.2,166.0),PI*0.5,2.0)
	TownLife.lamp_post(map,lp(t,144,116),-PI*0.5)
	TownLife.lamp_post(map,lp(t,156,128),PI*0.5)

static func _enrich_southfield(map:Node3D,t:Dictionary)->void:
	for seg in [[44,124],[136,196]]:
		TownLife.sidewalk_strip_plan(map,t,143.2,float(seg[0]),145.4,float(seg[1]),0.085)
		TownLife.sidewalk_strip_plan(map,t,154.6,float(seg[0]),156.8,float(seg[1]),0.085)
	# central raised marble plaza (north-west of the main junction)
	TownLife.raised_pad_plan(map,t,106,138,140.5,160,0.24,"marble",{"border_col":"f2eadb","edge_col":"b7ab97","steps":[{"side":"+x","at":0.0,"w":4.4},{"side":"+z","at":0.0,"w":3.4}]})
	_fountain(map,lp(t,123,149),0.95)
	_pfence(map,t,"stone",[[106,138],[106,160],[118,160]])
	_pfence(map,t,"stone",[[129,160],[140.5,160]])
	_pfence(map,t,"iron",[[106,138],[120,138]])
	_pfence(map,t,"iron",[[127,138],[140.5,138]])
	for b in [[114,142,2.4],[132,142,-2.4],[114,156,0.5],[132,156,-0.5]]:
		TownLife.bench(map,lp(t,b[0],b[1]),float(b[2]))
	for fl in [[109,140],[109,158],[137,140],[137,158]]:
		TownLife.planter(map,lp(t,fl[0],fl[1]),0.0,1.8)
	for fc in [[114,149],[132,149],[123,158],[123,140]]:
		TownLife.flower_clump(map,lp(t,fc[0],fc[1]),"f0b64d" if int(fc[0])%2==0 else "e66b57",1.0)
	TownLife.lamp_post(map,lp(t,108,141)+Vector3(0,0.24,0),PI*0.5)
	TownLife.lamp_post(map,lp(t,138,142)+Vector3(0,0.24,0),-PI*0.5)
	# lawns around old pads & yards
	TownLife.lawn_patch_plan(map,t,92,86,106,124,0.032,true)
	TownLife.lawn_patch_plan(map,t,92,136,106,186,0.032,true)
	TownLife.lawn_patch_plan(map,t,72,58,116,84,0.032,true)       # old far west pad
	TownLife.lawn_patch_plan(map,t,92,188,140,206,0.032,true)      # old coop / north-west
	TownLife.lawn_patch_plan(map,t,194,138,248,178,0.032,false)    # old recycling yard
	TownLife.lawn_patch_plan(map,t,192,34,238,70,0.032,false)      # old ferry pads
	TownLife.lawn_patch_plan(map,t,196,188,234,218,0.032,false)    # old vet pad
	TownLife.lawn_patch_plan(map,t,82,86,92,124,0.032,false)
	TownLife.lawn_patch_plan(map,t,82,136,92,188,0.032,false)
	TownLife.lawn_patch_plan(map,t,82,188,92,206,0.032,false)
	TownLife.lawn_patch_plan(map,t,248,104,316,158,0.032,false)   # old outlying camp meadow
	_pfence(map,t,"split_rail",[[72,58],[116,58],[116,84],[72,84],[72,58]])
	_pfence(map,t,"split_rail",[[248,104],[316,104],[316,158],[248,158]])
	_pfence(map,t,"hedge",[[92,188],[92,206],[120,206]])
	_pfence(map,t,"picket",[[126,206],[140,206],[140,188]])
	_pfence(map,t,"ranch",[[194,138],[248,138],[248,178],[194,178],[194,138]])
	_pfence(map,t,"split_rail",[[192,34],[238,34],[238,70]])
	_pfence(map,t,"picket",[[192,70],[192,50]])
	_pfence(map,t,"stone",[[196,188],[196,218],[234,218],[234,188]])
	_pfence(map,t,"picket",[[92,86],[92,100],[92,114]])
	_pfence(map,t,"hedge",[[92,136],[92,152],[92,166]])
	_pfence(map,t,"stone",[[92,166],[92,186],[106,186]])
	# front yards
	TownLife.lawn_patch_plan(map,t,136.0,88,143.2,114,0.045,false)
	_pfence(map,t,"split_rail",[[136,88],[143.2,88],[143.2,103]])
	_pfence(map,t,"split_rail",[[143.2,109],[143.2,112],[136,112]])
	TownLife.lawn_patch_plan(map,t,139.6,166,143.2,184,0.045,false)
	_pfence(map,t,"picket",[[143.2,166],[143.2,176]])
	_pfence(map,t,"picket",[[143.2,181],[143.2,184],[139.6,184]])
	TownLife.lawn_patch_plan(map,t,156.8,56,158.9,74,0.04,false)
	_pfence(map,t,"hedge",[[158.9,56],[158.9,66]])
	_pfence(map,t,"hedge",[[158.9,71],[158.9,74]])
	TownLife.lawn_patch_plan(map,t,156.8,140,158.9,158,0.04,false)
	_pfence(map,t,"iron",[[158.9,140],[158.9,150]])
	_pfence(map,t,"iron",[[158.9,155],[158.9,158]])
	TownLife.lawn_patch_plan(map,t,156.8,164,158.9,182,0.04,false)
	_pfence(map,t,"stone",[[158.9,164],[158.9,174]])
	_pfence(map,t,"stone",[[158.9,179],[158.9,182]])
	# old RV pad (painted stone pad + split rail on outer sides, open to main street)
	TownLife.raised_pad_plan(map,t,116,56,142,84,0.07,"stone_cool",{"collider":false,"border_col":"ded5c2","edge_col":"a99f8d","steps":[{"side":"+x","at":0.0,"w":6.0,"n":1}]})
	_pfence(map,t,"split_rail",[[116,56],[116,84],[142,84]])
	TownLife.bench(map,lp(t,118,60),-PI*0.3)
	# trees, hay, props
	for tr in [[100,90],[98,108],[98,142],[99,160],[98,180],[82,66],[98,70],[110,63],[204,146],[220,146],[236,146],[206,164],[224,164],[240,164],[200,46],[220,44],[232,54],[200,198],[220,200],[230,204]]:
		TownLife.tree(map,lp(t,tr[0],tr[1]),0.9+0.16*sin(tr[0]*0.9+tr[1]),int(tr[0]+tr[1])%2)
	for fc in [[104,90],[104,120],[104,140],[104,170],[92,70],[110,70],[204,52],[232,62],[202,196],[228,210]]:
		TownLife.flower_clump(map,lp(t,fc[0],fc[1]),"f0b64d" if int(fc[0])%2==0 else "e66b57",1.0)
	for hb in [[142.5,100],[142.4,102.5],[144.0,101.2],[141.3,74],[140.2,72]]:
		TownLife.hay_bale(map,lp(t,hb[0],hb[1]),0.88)
	for tr in [[258,112],[274,118],[292,112],[306,124],[264,140],[282,146],[300,148]]:
		TownLife.tree(map,lp(t,tr[0],tr[1]),0.92+0.12*sin(tr[0]+tr[1]),int(tr[0]+tr[1])%2)
	TownLife.bench(map,lp(t,284,132),PI*0.5)
	TownLife.hay_bale(map,lp(t,302,138),0.9)
	TownLife.hay_bale(map,lp(t,305,141),0.8)
	TownLife.flower_clump(map,lp(t,270,126),"f0b64d",1.0)
	for br in [[193.6,176,"3f8f8a"],[194.4,173,"e5893a"],[194.6,179,"d9534a"]]:
		TownLife.barrel(map,lp(t,br[0],br[1]),str(br[2]))
	TownLife.crate(map,lp(t,193.2,158),Vector3(1.2,0.9,1.05),"b48758")
	TownLife.crate(map,lp(t,194.2,160),Vector3(0.95,0.8,0.95),"9f764f")
	TownLife.planter(map,lp(t,159.0,106.0),PI*0.5,2.0)
	TownLife.planter(map,lp(t,159.0,166.0),PI*0.5,2.0)
	TownLife.lamp_post(map,lp(t,144,124),-PI*0.5)
	TownLife.lamp_post(map,lp(t,156,136),PI*0.5)
	TownLife.bench(map,lp(t,96,120),PI*0.5)
	TownLife.bench(map,lp(t,194,200),-PI*0.5)

