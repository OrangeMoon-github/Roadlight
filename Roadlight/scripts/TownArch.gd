extends RefCounted
## Tavern-standard hand-painted building generator, now tuned toward the Blizzard-style reference:
## heavy chunky rounded silhouettes, lots of painted-metal 3D edge trims, pipes, curved canopies,
## rounded-corner window/sign frames, medallions, vertical blade signs, fire escapes & roof hardware.
## Clean low-detail cartoon PBR materials do the heavy lifting for volume & bump.
const G=preload("res://scripts/Geo.gd")
const Glass=preload("res://scripts/Glass.gd")
const PB=preload("res://scripts/PaintedBuilding.gd")
static var _flat_cache={}

static func _m(col:String)->Material:return G.paint(col)

static func _flatmat(col:String,rough:=0.58,metal:=0.0,double_sided:=true)->StandardMaterial3D:
	var key=col+"|"+str(rough)+"|"+str(metal)+"|"+str(double_sided)
	if _flat_cache.has(key):return _flat_cache[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(col)
	m.roughness=rough
	m.metallic=metal
	m.metallic_specular=0.45
	m.rim_enabled=true
	m.rim=0.10
	m.rim_tint=0.4
	if double_sided:m.cull_mode=BaseMaterial3D.CULL_DISABLED
	_flat_cache[key]=m
	return m

static func _box(parent:Node3D,pos:Vector3,size:Vector3,col:String,rot:=Vector3.ZERO)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=size;mi.mesh=bm
	mi.material_override=G.paint(col);mi.position=pos;mi.rotation=rot;parent.add_child(mi);return mi

static func _mats(parent:Node3D,pos:Vector3,size:Vector3,mat:Material,rot:=Vector3.ZERO)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=size;mi.mesh=bm
	mi.material_override=mat;mi.position=pos;mi.rotation=rot;parent.add_child(mi);return mi

static func _mcyl(parent:Node3D,pos:Vector3,r:float,h:float,mat:Material,rot:=Vector3.ZERO,sides:=14)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=r;cm.bottom_radius=r;cm.height=h;cm.radial_segments=sides;cm.rings=1
	mi.mesh=cm;mi.material_override=mat;mi.position=pos;mi.rotation=rot;parent.add_child(mi);return mi

static func _cyl(parent:Node3D,pos:Vector3,r:float,h:float,col:String,rot:=Vector3.ZERO,sides:=14)->MeshInstance3D:
	return _mcyl(parent,pos,r,h,G.paint(col),rot,sides)

static func _oval(parent:Node3D,pos:Vector3,size:Vector3,col:String)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=0.5;sm.height=1.0;sm.radial_segments=12;sm.rings=6
	mi.mesh=sm;mi.material_override=G.paint(col);mi.position=pos;mi.scale=size;parent.add_child(mi);return mi

static func _moval(parent:Node3D,pos:Vector3,size:Vector3,mat:Material)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=0.5;sm.height=1.0;sm.radial_segments=14;sm.rings=7
	mi.mesh=sm;mi.material_override=mat;mi.position=pos;mi.scale=size;parent.add_child(mi);return mi

static func _ball(parent:Node3D,pos:Vector3,r:float,mat:Material)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=r;sm.height=r*2.0;sm.radial_segments=12;sm.rings=6
	mi.mesh=sm;mi.material_override=mat;mi.position=pos;parent.add_child(mi);return mi

static func _tube(parent:Node3D,a:Vector3,b:Vector3,r:float,mat:Material,sides:=10)->MeshInstance3D:
	var d=b-a;var ln=d.length()
	if ln<0.002:return null
	var mi:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=r;cm.bottom_radius=r;cm.height=ln;cm.radial_segments=sides;cm.rings=1
	mi.mesh=cm;mi.material_override=mat
	var dir=d/ln
	var basis:Basis
	if dir.dot(Vector3.UP)<-0.9999:basis=Basis(Vector3.RIGHT,PI)
	else:basis=Basis(Quaternion(Vector3.UP,dir))
	mi.transform=Transform3D(basis,(a+b)*0.5)
	parent.add_child(mi);return mi

static func _arc_tube(parent:Node3D,center:Vector3,u:Vector3,v:Vector3,radius:float,tr:float,a0:float,a1:float,mat:Material,seg:=12,sides:=8)->MeshInstance3D:
	# sweep a round tube along a circular arc in the plane spanned by unit vectors u,v
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pn=u.cross(v).normalized()
	for i in seg+1:
		var a=lerp(a0,a1,float(i)/float(seg))
		var radial=(u*cos(a)+v*sin(a)).normalized()
		var p=center+radial*radius
		var tan=(-u*sin(a)+v*cos(a)).normalized()
		var n2=tan.cross(pn).normalized()
		for k in sides:
			var b=TAU*float(k)/float(sides)
			var off=(pn*cos(b)+n2*sin(b))*tr
			st.set_normal(off.normalized());st.add_vertex(p+off)
	for i in seg:
		for k in sides:
			var k2=(k+1)%sides
			var a0i=i*sides+k;var a1i=i*sides+k2
			var b0i=(i+1)*sides+k;var b1i=(i+1)*sides+k2
			st.add_index(a0i);st.add_index(b0i);st.add_index(a1i)
			st.add_index(a1i);st.add_index(b0i);st.add_index(b1i)
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=mat;parent.add_child(mi);return mi

static func _frame_rounded(parent:Node3D,center:Vector3,u:Vector3,v:Vector3,hw:float,hh:float,cr:float,tr:float,mat:Material)->void:
	# rounded-rectangle metal frame in plane (u,v), used for signs, shopfronts, plaques & bay frames
	cr=minf(cr,minf(hw,hh)*0.9)
	_tube(parent,center-u*(hw-cr)+v*hh,center+u*(hw-cr)+v*hh,tr,mat,8)
	_tube(parent,center-u*(hw-cr)-v*hh,center+u*(hw-cr)-v*hh,tr,mat,8)
	_tube(parent,center-u*hw+v*(cr),center-u*hw+v*(hh-cr),tr,mat,8)
	_tube(parent,center-u*hw-v*(cr),center-u*hw-v*(hh-cr),tr,mat,8)
	_tube(parent,center+u*hw+v*(cr),center+u*hw+v*(hh-cr),tr,mat,8)
	_tube(parent,center+u*hw-v*(cr),center+u*hw-v*(hh-cr),tr,mat,8)
	var cc=[center+u*(hw-cr)+v*(hh-cr),center-u*(hw-cr)+v*(hh-cr),center-u*(hw-cr)-v*(hh-cr),center+u*(hw-cr)-v*(hh-cr)]
	_arc_tube(parent,cc[0],u,v,cr,tr,0.0,PI*0.5,mat,5,7)
	_arc_tube(parent,cc[1],u,v,cr,tr,PI*0.5,PI,mat,5,7)
	_arc_tube(parent,cc[2],u,v,cr,tr,PI,PI*1.5,mat,5,7)
	_arc_tube(parent,cc[3],u,v,cr,tr,PI*1.5,TAU,mat,5,7)

static func _wall_pt(axis:String,sgn:float,wallhalf:float,along:float,y:float,off:float)->Vector3:
	if axis=="x":return Vector3(sgn*(wallhalf+off),y,along)
	return Vector3(along,y,sgn*(wallhalf+off))
static func _tang(axis:String)->Vector3:return Vector3(0,0,1) if axis=="x" else Vector3(1,0,0)
static func _nrm(axis:String,sgn:float)->Vector3:return Vector3(sgn,0,0) if axis=="x" else Vector3(0,0,sgn)

static func _wbox(g:Node3D,axis:String,sgn:float,wallhalf:float,along:float,y:float,off:float,width:float,height:float,depth:float,mat:Material)->MeshInstance3D:
	var pos:Vector3;var size:Vector3
	if axis=="x":
		pos=Vector3(sgn*(wallhalf+off),y,along);size=Vector3(depth,height,width)
	else:
		pos=Vector3(along,y,sgn*(wallhalf+off));size=Vector3(width,height,depth)
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=size;mi.mesh=bm;mi.material_override=mat;mi.position=pos;g.add_child(mi);return mi

static func plan_world(t:Dictionary,lx:float,ly:float)->Vector3:
	var ax=0.0 if str(t.id)=="lakeside" else float(t.main_x)
	return Vector3(ax+(lx-150.0),float(t.y),float(t.main_z)-(ly-125.0))

static func build_plan(map:Node3D,t:Dictionary,spec:Dictionary)->Node3D:
	var x0=float(spec.x0);var y0=float(spec.y0);var x1=float(spec.x1);var y1=float(spec.y1)
	var c=plan_world(t,(x0+x1)*0.5,(y0+y1)*0.5)
	var w=absf(x1-x0);var d=absf(y1-y0)
	return build_world(map,t,c.x,c.z,w,d,spec,true)

static func build_world(map:Node3D,t:Dictionary,cx:float,cz:float,w:float,d:float,spec:Dictionary,plan_coords:=false)->Node3D:
	var kind=str(spec.get("kind","shop"))
	var h=float(spec.get("h",4.0))
	var plinth=float(spec.get("plinth",0.24 if kind=="shed" else 0.48))
	var wall=str(spec.get("wall","d8c8a8"))
	var roof_col=str(spec.get("roof","b85f43"))
	var trim=str(spec.get("trim","f2e8d4"))
	var accent=str(spec.get("accent","2f8f8a"))
	var base=str(spec.get("base","a79d8d"))
	var front=float(spec.get("front", 1.0 if (plan_coords and float(spec.x0)<150.0) else (1.0 if cx<0.0 else -1.0)))
	if plan_coords:
		front=float(spec.get("front", 1.0 if float(spec.x0)<150.0 else -1.0))
	if str(spec.get("bespoke",""))=="clinic":
		return _build_clinic(map,t,cx,cz,w,d,spec,front)
	var g:Node3D=G.group(map,Vector3(cx,float(t.y),cz))
	var sign_text=str(spec.get("sign",spec.get("label","")))
	g.name="Bld_"+kind+("_"+sign_text.substr(0,4) if sign_text!="" else "")
	var rng:=RandomNumberGenerator.new();rng.seed=hash(Vector2i(int(round(cx*3.0)),int(round(cz*3.0))))^0x71a2

	# cartoon metal palette: chunky painted metal trims & frames in bronze / teal / copper / brass / gunmetal
	var metal_map={"inn":"b58a52","hotel":"b58a52","tavern":"b58a52","cafe":"3f6d6b","bakery":"3f6d6b","shop":"3f6d6b","store":"3f6d6b","garage":"3f6d6b","workshop":"3f4b50","supply":"b58a52","clinic":"3f6d6b","office":"3f4b50","museum":"b58a52","station":"3f6d6b","ferry":"3f6d6b","coop":"b36b43","warehouse":"b36b43","barn":"b36b43","house":"b36b43","cottage":"b58a52","post":"b36b43","boat":"3f6d6b","boathouse":"3f6d6b","shed":"3f4b50"}
	var metal_col=str(spec.get("metal", metal_map.get(kind,"b58a52")))
	var m_wall=PB.plaster(wall,float(spec.get("wall_uv",0.22)))
	var m_trim=_m(trim)
	var m_accent=_m(accent)
	var m_roof=PB.roof(roof_col,float(spec.get("roof_uv",0.145)))
	var m_plinth=PB.stone(base,0.44)
	var m_wood=PB.planks("b98b5f",0.42)
	var m_glass=Glass.material("window")
	var m_metal=PB.metal(metal_col,0.55,0.80)
	var m_metal2=PB.metal(str(spec.get("metal2","3b474b")),0.6,0.72)

	# ---------------- raised stone plinth with rounded corners + metal base band ----------------
	_mats(g,Vector3(0,(plinth-0.14)*0.5,0),Vector3(w+0.42,plinth+0.14,d+0.42),m_plinth)
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:
			# rounded stone corner posts + metal collar
			_mcyl(g,Vector3(sx*(w*.5+0.19),plinth*0.5-0.05,sz*(d*.5+0.19)),0.32,plinth+0.16,PB.stone("958d7f",0.55),Vector3.ZERO,14)
			_mcyl(g,Vector3(sx*(w*.5+0.19),plinth-0.04,sz*(d*.5+0.19)),0.37,0.14,m_metal,Vector3.ZERO,14)
	# chunky rounded metal band around the top & bottom of the plinth
	_tube(g,Vector3(-w*.5-0.22,plinth-0.02,d*.5+0.26),Vector3(w*.5+0.22,plinth-0.02,d*.5+0.26),0.075,m_metal)
	_tube(g,Vector3(-w*.5-0.22,plinth-0.02,-d*.5-0.26),Vector3(w*.5+0.22,plinth-0.02,-d*.5-0.26),0.075,m_metal)
	_tube(g,Vector3(w*.5+0.26,plinth-0.02,-d*.5-0.22),Vector3(w*.5+0.26,plinth-0.02,d*.5+0.22),0.075,m_metal)
	_tube(g,Vector3(-w*.5-0.26,plinth-0.02,-d*.5-0.22),Vector3(-w*.5-0.26,plinth-0.02,d*.5+0.22),0.075,m_metal)
	_tube(g,Vector3(-w*.5-0.26,0.10,d*.5+0.26),Vector3(w*.5+0.26,0.10,d*.5+0.26),0.06,m_metal2)
	_tube(g,Vector3(-w*.5-0.26,0.10,-d*.5-0.26),Vector3(w*.5+0.26,0.10,-d*.5-0.26),0.06,m_metal2)
	_tube(g,Vector3(w*.5+0.26,0.10,-d*.5-0.26),Vector3(w*.5+0.26,0.10,d*.5+0.26),0.06,m_metal2)
	_tube(g,Vector3(-w*.5-0.26,0.10,-d*.5-0.26),Vector3(-w*.5-0.26,0.10,d*.5+0.26),0.06,m_metal2)

	# ---------------- body walls with rounded metal corner columns ----------------
	_mats(g,Vector3(0,plinth+h*0.5,0),Vector3(w,h,d),m_wall)
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:
			# thick cylindrical metal corner wrap from plinth to eave with collars
			var cx0=sx*(w*.5+0.07);var cz0=sz*(d*.5+0.07)
			_mcyl(g,Vector3(cx0,plinth+h*0.5,cz0),0.23,h+0.10,m_metal,Vector3.ZERO,14)
			_mcyl(g,Vector3(cx0,plinth+0.18,cz0),0.29,0.24,m_metal,Vector3.ZERO,14)
			_mcyl(g,Vector3(cx0,plinth+h-0.18,cz0),0.29,0.24,m_metal,Vector3.ZERO,14)
			_ball(g,Vector3(cx0,plinth+h+0.12,cz0),0.26,m_metal)
	# stone wainscot on street wall + rounded metal rail on top
	_mats(g,Vector3(front*(w*.5+0.035),plinth+0.36,0),Vector3(0.09,0.58,d-0.3),PB.stone("b3a894",0.5))
	_tube(g,Vector3(front*(w*.5+0.10),plinth+0.69,-d*.5+0.35),Vector3(front*(w*.5+0.10),plinth+0.69,d*.5-0.35),0.055,m_metal)

	# ---------------- roof (rounded metal eaves/ridge/parapet tubes) ----------------
	var roof_style=str(spec.get("roof_style","gable"))
	if roof_style=="auto":roof_style="flat" if kind in ["garage","workshop"] else "gable"
	var eave_y=plinth+h
	var rh=float(spec.get("roof_h",clampf((w if roof_style=="gable_x" else d)*0.17,1.1,2.5)))
	var has_gable=roof_style!="flat"
	if roof_style=="gable":
		_gable_roof_z(g,w,d,eave_y,rh,0.58,m_roof,m_wall,m_glass,m_metal,spec)
	elif roof_style=="gable_x":
		_gable_roof_x(g,w,d,eave_y,rh,0.58,m_roof,m_wall,m_glass,m_metal,spec)
	else:
		_flat_roof(g,w,d,eave_y,m_roof,m_metal,spec)

	# ---------------- windows (rounded frames / hoods) ----------------
	var floors=maxi(1,int(round(h/3.0)))
	if h<4.4:floors=1
	elif floors<2:floors=2
	var fl_h=h/float(floors)
	var door_z=float(spec.get("door_z", -d*0.20))
	var bays=int(spec.get("bays",0))
	var front_n=maxi(2,int(round(d/3.2)))
	for fl in floors:
		var wy=plinth+float(fl)*fl_h+fl_h*0.52
		var wh=clampf(fl_h*0.40,1.0,1.36)
		var ww=clampf(wh*0.82,0.86,1.06)
		for i in front_n:
			var pz=lerpf(-d*.5+1.25,d*.5-1.25,(float(i)+0.5)/float(front_n))
			if fl==0 and absf(pz-door_z)<1.22:continue
			if fl==0 and bays>0 and absf(pz)<d*.5-1.0:continue
			var shopwin=(fl==0 and kind in ["cafe","shop","store","bakery","clinic","office","museum","station","supply"] and absf(pz-door_z)>1.15 and i==int(front_n/2))
			var use_w=1.78 if shopwin else ww
			var use_h=clampf(fl_h*0.50,1.22,1.72) if shopwin else wh
			_window(g,"x",front,w*.5,pz,wy,use_w,use_h,trim,accent,not shopwin,fl==0 and i%2==0 and not shopwin,m_glass,m_metal,shopwin)
		for i in maxi(1,int(round(d/4.6))):
			var pz=lerpf(-d*.5+1.5,d*.5-1.5,(float(i)+0.5)/float(maxi(1,int(round(d/4.6)))))
			if fl==0 and absf(pz-door_z)<1.15:continue
			_window(g,"x",-front,w*.5,pz,wy,ww*.88,wh*.90,trim,accent,false,false,m_glass,m_metal,false)
		for sz in [-1.0,1.0]:
			for i in maxi(1,int(round(w/4.2))):
				var px=lerpf(-w*.5+1.3,w*.5-1.3,(float(i)+0.5)/float(maxi(1,int(round(w/4.2)))))
				_window(g,"z",sz,d*.5,px,wy,ww*.88,wh*.90,trim,accent,fl==0,false,m_glass,m_metal,false)
		if floors>1 and fl>0:
			_tube(g,Vector3(front*(w*.5+0.10),plinth+float(fl)*fl_h,d*.5-0.2),Vector3(front*(w*.5+0.10),plinth+float(fl)*fl_h,-d*.5+0.2),0.065,m_metal)
			_tube(g,Vector3(-w*.5+0.2,plinth+float(fl)*fl_h,d*.5+0.09),Vector3(w*.5-0.2,plinth+float(fl)*fl_h,d*.5+0.09),0.055,m_metal)
			_tube(g,Vector3(-w*.5+0.2,plinth+float(fl)*fl_h,-d*.5-0.09),Vector3(w*.5-0.2,plinth+float(fl)*fl_h,-d*.5-0.09),0.055,m_metal)

	# ---------------- door, steps & rounded metal door arch ----------------
	if bays>0:
		_roller_bays(g,front,w,d,plinth,bays,trim,accent,m_glass,m_metal)
	_door(g,front,w,door_z,plinth,trim,accent,kind,spec,m_glass,m_plinth,m_metal)

	# ---------------- curved canopy / porch / balcony ----------------
	var shop_like=kind in ["cafe","shop","store","bakery","clinic","office","museum","supply","station"]
	if shop_like and bool(spec.get("awning",true)):
		var aw=clampf(float(spec.get("awning_w",d*0.62)),4.0,7.0)
		_curved_canopy(g,front,w*.5,door_z*0.35,aw,plinth+2.74,accent,m_metal,0.94,0.55)
	if kind in ["house","cottage","inn","post","boat","boathouse","ferry"]:
		_porch_canopy(g,front,w*.5,door_z,plinth,trim,accent,m_roof,m_metal,kind)
	if kind=="inn" or kind=="hotel" or bool(spec.get("balcony",false)):
		_balcony(g,front,w,d,h,plinth,floors,trim,m_metal)

	# ---------------- pipework / fire escape / roof hardware ----------------
	_downspouts(g,front,w,d,plinth,eave_y,m_metal,m_metal2,kind)
	if floors>=2 and kind in ["inn","hotel","store","office","clinic","shop","ferry","station","museum","supply","coop","warehouse","garage","workshop"]:
		_fire_escape(g,front,w,d,plinth,floors,fl_h,door_z,m_metal2)
	_rooftop_kit(g,w,d,eave_y,rh,roof_style,kind,m_metal,m_metal2,rng)

	# ---------------- signage: rounded metal-framed board + blade/medallion ----------------
	if sign_text!="":
		var px=float(spec.get("sign_px",0.38))
		var units:=0.0
		for ci in sign_text.length():
			var uc=sign_text.unicode_at(ci)
			units+=1.0 if uc>0x2E80 else 0.56
		var use_medal=bool(spec.get("medallion", kind in ["cafe","bakery","garage","workshop","coop","warehouse","station","ferry","inn","hotel","tavern","store","shop","museum"]))
		var board_cap=d*0.86
		if use_medal:board_cap=d*0.62
		var board_w=clampf(units*px*1.06+0.66,2.0,minf(board_cap,7.0))
		var px_eff=minf(px,(board_w-0.42)/maxf(units*1.04,1.0))
		var sign_y=eave_y-0.52 if roof_style=="flat" else eave_y-0.58
		if bays>0:sign_y=eave_y-0.44
		_sign_board(g,front,w*.5,float(spec.get("sign_z",door_z*0.15)),sign_y,board_w,0.84,sign_text,accent,m_metal,px_eff,str(spec.get("sign_text_col","fff3db")))
		var use_blade=bool(spec.get("vertical_sign",spec.get("hanging_sign",kind in ["inn","hotel","tavern"])))
		if use_blade:
			_blade_sign(g,front,w*.5,door_z+minf(1.75,d*0.29),plinth+2.55,sign_text,accent,m_metal)
		if use_medal:
			var medal_txt=str(spec.get("emblem",{"cafe":"C","bakery":"B","garage":"R","workshop":"W","coop":"C","warehouse":"D","station":"F","ferry":"F","inn":"I","hotel":"H","tavern":"T","store":"S","shop":"S","museum":"M","clinic":"+"}.get(kind,"M")))
			var mz=(1.0 if door_z<0.0 else -1.0)*(d*0.5-0.82)
			_medallion_sign(g,front,w*.5,mz,eave_y-0.62,0.56,medal_txt,accent,m_metal)

	# ---------------- kind-specific dressing ----------------
	match kind:
		"garage","workshop":
			for k in 2:
				var zz=(-d*.26+d*.52*float(k))
				_mcyl(g,Vector3(w*0.10,eave_y+0.78,zz),0.46,1.2,G.paint("8a9692"))
				_mcyl(g,Vector3(w*0.10,eave_y+1.48,zz),0.56,0.16,m_metal,Vector3.ZERO,14)
				_ball(g,Vector3(w*0.10,eave_y+1.60,zz),0.30,m_metal)
			_props_cluster(g,front,w*.5,door_z,d,rng,true)
			_roof_sign(g,w,d,eave_y,rh if roof_style!="flat" else 0.2,sign_text,accent,m_metal,spec)
		"inn","hotel":
			for cz2 in [-d*.27,d*.25]:
				var cy2=eave_y+(_roof_ridge(rh,w) if roof_style=="gable" else 0.55)
				_mats(g,Vector3(-w*.22,cy2,cz2),Vector3(0.86,1.75,0.86),PB.plaster("c9b7a2",0.5))
				_mcyl(g,Vector3(-w*.22,cy2+0.94,cz2),0.58,0.16,m_metal,Vector3.ZERO,14)
				_ball(g,Vector3(-w*.22,cy2+1.06,cz2),0.22,m_metal)
			_props_cluster(g,front,w*.5,door_z+1.8,d,rng,false)
			_roof_cupola(g,w,d,eave_y,rh if roof_style=="gable" else 0.3,trim,accent,m_metal)
		"cafe","shop","store","bakery":
			_props_cluster(g,front,w*.5,door_z-1.6,d,rng,false)
			# rounded A-board menu sign with metal frame
			_box(g,Vector3(front*(w*.5+0.42),plinth+0.58,door_z+1.85),Vector3(0.10,0.92,0.66),"2f4a48")
			_frame_rounded(g,Vector3(front*(w*.5+0.48),plinth+0.58,door_z+1.85),Vector3(0,0,1),Vector3.UP,0.36,0.50,0.14,0.035,m_metal)
		"barn","coop","warehouse":
			_barn_door(g,front,w*.5,d,plinth,trim,accent,m_wood,m_metal)
			_props_cluster(g,front,w*.5,door_z-2.0,d,rng,true)
			_roof_cupola(g,w,d,eave_y,rh if roof_style=="gable" else 0.25,trim,accent,m_metal)
		"clinic","office","museum":
			_props_cluster(g,front,w*.5,door_z-1.5,d,rng,false)
		"boat","boathouse":
			_props_cluster(g,front,w*.5,door_z+1.7,d,rng,true)
		"post","house","cottage":
			_props_cluster(g,front,w*.5,door_z+1.5,d,rng,false)
			var cyh=eave_y+(_roof_ridge(rh,w) if roof_style=="gable" else 0.45)
			_mats(g,Vector3(w*.20,cyh,d*.22),Vector3(0.66,1.4,0.66),PB.plaster("b6a391",0.55))
			_mcyl(g,Vector3(w*.20,cyh+0.78,d*.22),0.44,0.16,m_metal,Vector3.ZERO,14)
	if kind=="ferry" or kind=="station":
		_props_cluster(g,front,w*.5,door_z-1.7,d,rng,false)

	# ---------------- collision ----------------
	var col_h=plinth+h+1.0
	var body:=StaticBody3D.new();body.name="BldBody";body.collision_layer=32;body.collision_mask=0;g.add_child(body)
	var cs:=CollisionShape3D.new();var bs:=BoxShape3D.new();bs.size=Vector3(w+0.42,col_h,d+0.42);cs.shape=bs;body.add_child(cs)
	cs.position=Vector3(0,col_h*0.5,0)
	return g

static func _roof_ridge(rh:float,w:float)->float:return rh

static func _roof_medallion_check(_g,_front,_w,_d,_eave_y,_rh,_kind,_sign,_accent,_m_metal,_spec)->void:
	pass

# ---------------- roofs ----------------
static func _gable_roof_z(g:Node3D,w:float,d:float,eave_y:float,rh:float,ov:float,m_roof:Material,m_wall:Material,m_glass:Material,m_metal:Material,spec:Dictionary)->void:
	var half_run=w*0.5
	var ang=atan2(rh,half_run)
	var low_y=eave_y-rh*ov/half_run
	var top_y=eave_y+rh
	var mid_y=(top_y+low_y)*0.5
	var run=half_run+ov
	var slope_len=run*absf(1.0/cos(ang))
	for s in [-1.0,1.0]:
		var mid_x=s*run*0.5
		_mats(g,Vector3(mid_x,mid_y+0.02,0),Vector3(slope_len,0.18,d+2*ov),m_roof,Vector3(0,0,-s*ang))
		# thick rounded metal bargeboards / slope edge tubes on both gable ends
		for ze in [-1.0,1.0]:
			_tube(g,Vector3(0,top_y+0.10,ze*(d*0.5+ov+0.02)),Vector3(s*(run+0.06),low_y,ze*(d*0.5+ov+0.02)),0.12,m_metal)
		# rounded rolled metal eave fascia tube
		_tube(g,Vector3(s*(run+0.04),low_y-0.02,-d*0.5-ov-0.05),Vector3(s*(run+0.04),low_y-0.02,d*0.5+ov+0.05),0.13,m_metal)
	# rounded ridge cap tube + ball finials
	_tube(g,Vector3(0,top_y+0.14,-d*0.5-ov-0.06),Vector3(0,top_y+0.14,d*0.5+ov+0.06),0.14,m_metal)
	_ball(g,Vector3(0,top_y+0.16,d*0.5+ov+0.06),0.16,m_metal)
	_ball(g,Vector3(0,top_y+0.16,-d*0.5-ov-0.06),0.16,m_metal)
	# gable wall triangles + round attic porthole
	for ze in [-1.0,1.0]:
		var pm:=PrismMesh.new();pm.size=Vector3(w,rh,0.22)
		var mi:=MeshInstance3D.new();mi.mesh=pm;mi.material_override=m_wall
		mi.position=Vector3(0,eave_y+rh*0.5,ze*(d*0.5-0.11));g.add_child(mi)
		if w>7.0 and rh>1.0:
			_round_window(g,"z",ze,d*0.5+0.04,0.0,eave_y+rh*0.42,0.36,m_glass,m_metal)

static func _gable_roof_x(g:Node3D,w:float,d:float,eave_y:float,rh:float,ov:float,m_roof:Material,m_wall:Material,m_glass:Material,m_metal:Material,spec:Dictionary)->void:
	var half_run=d*0.5
	var ang=atan2(rh,half_run)
	var low_y=eave_y-rh*ov/half_run
	var top_y=eave_y+rh
	var mid_y=(top_y+low_y)*0.5
	var run=half_run+ov
	var slope_len=run*absf(1.0/cos(ang))
	for s in [-1.0,1.0]:
		var mid_z=s*run*0.5
		_mats(g,Vector3(0,mid_y+0.02,mid_z),Vector3(w+2*ov,0.18,slope_len),m_roof,Vector3(s*ang,0,0))
		for xe in [-1.0,1.0]:
			_tube(g,Vector3(xe*(w*0.5+ov+0.02),top_y+0.10,0),Vector3(xe*(w*0.5+ov+0.02),low_y,s*(run+0.06)),0.12,m_metal)
		_tube(g,Vector3(-w*0.5-ov-0.05,low_y-0.02,s*(run+0.04)),Vector3(w*0.5+ov+0.05,low_y-0.02,s*(run+0.04)),0.13,m_metal)
	_tube(g,Vector3(-w*0.5-ov-0.06,top_y+0.14,0),Vector3(w*0.5+ov+0.06,top_y+0.14,0),0.14,m_metal)
	_ball(g,Vector3(w*0.5+ov+0.06,top_y+0.16,0),0.16,m_metal)
	_ball(g,Vector3(-w*0.5-ov-0.06,top_y+0.16,0),0.16,m_metal)
	for xe in [-1.0,1.0]:
		var pm:=PrismMesh.new();pm.size=Vector3(d,rh,0.22)
		var mi:=MeshInstance3D.new();mi.mesh=pm;mi.material_override=m_wall
		mi.position=Vector3(xe*(w*0.5-0.11),eave_y+rh*0.5,0);mi.rotation.y=PI*0.5;g.add_child(mi)
		if d>7.0 and rh>1.0:
			_round_window(g,"x",xe,w*0.5+0.04,0.0,eave_y+rh*0.42,0.36,m_glass,m_metal)

static func _flat_roof(g:Node3D,w:float,d:float,eave_y:float,m_roof:Material,m_metal:Material,spec:Dictionary)->void:
	_mats(g,Vector3(0,eave_y+0.16,0),Vector3(w+0.94,0.24,d+0.94),m_roof)
	# chunky rolled metal cornice tubes around the whole roof edge with ball corners
	var ex=w*.5+0.54;var ez=d*.5+0.54
	_tube(g,Vector3(-ex,eave_y+0.15,ez),Vector3(ex,eave_y+0.15,ez),0.14,m_metal)
	_tube(g,Vector3(-ex,eave_y+0.15,-ez),Vector3(ex,eave_y+0.15,-ez),0.14,m_metal)
	_tube(g,Vector3(ex,eave_y+0.15,-ez),Vector3(ex,eave_y+0.15,ez),0.14,m_metal)
	_tube(g,Vector3(-ex,eave_y+0.15,-ez),Vector3(-ex,eave_y+0.15,ez),0.14,m_metal)
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:_ball(g,Vector3(sx*ex,eave_y+0.15,sz*ez),0.19,m_metal)
	# rounded parapet top rail
	_tube(g,Vector3(-w*.5-0.38,eave_y+0.44,ez-0.10),Vector3(w*.5+0.38,eave_y+0.44,ez-0.10),0.09,m_metal)
	_tube(g,Vector3(-w*.5-0.38,eave_y+0.44,-ez+0.10),Vector3(w*.5+0.38,eave_y+0.44,-ez+0.10),0.09,m_metal)
	_box(g,Vector3(0,eave_y+0.27,0),Vector3(w*.52,0.10,d*.52),"6d746f")

# ---------------- windows ----------------
static func _window(g:Node3D,axis:String,sgn:float,wallhalf:float,along:float,y:float,ww:float,wh:float,trim:String,accent:String,shutters:bool,flower:bool,m_glass:Material,m_metal:Material,metal_frame:=false)->void:
	var dark:=_m("243139");var mt:=_m(trim);var ma:=_m(accent)
	var tg=_tang(axis);var nv=_nrm(axis,sgn)
	# recess + glass
	_wbox(g,axis,sgn,wallhalf,along,y,0.02,ww+0.18,wh+0.18,0.08,dark)
	_wbox(g,axis,sgn,wallhalf,along,y,0.075,ww,wh,0.03,m_glass)
	if metal_frame:
		var fc:=_wall_pt(axis,sgn,wallhalf,along,y,0.10)
		_frame_rounded(g,fc,tg,Vector3.UP,ww*0.5+0.09,wh*0.5+0.09,0.17,0.075,m_metal)
		# metal sill/ledge tube
		_tube(g,_wall_pt(axis,sgn,wallhalf,along-ww*.5-0.12,y-wh*.5-0.14,0.16),_wall_pt(axis,sgn,wallhalf,along+ww*.5+0.12,y-wh*.5-0.14,0.16),0.065,m_metal)
	else:
		# chunky rounded painted frame tubes
		var fr=0.075
		_tube(g,_wall_pt(axis,sgn,wallhalf,along-ww*.5-0.10,y+wh*.5+0.08,0.10),_wall_pt(axis,sgn,wallhalf,along+ww*.5+0.10,y+wh*.5+0.08,0.10),fr,mt)
		_tube(g,_wall_pt(axis,sgn,wallhalf,along-ww*.5-0.12,y-wh*.5-0.10,0.10),_wall_pt(axis,sgn,wallhalf,along+ww*.5+0.12,y-wh*.5-0.10,0.10),0.09,mt)
		_tube(g,_wall_pt(axis,sgn,wallhalf,along-ww*.5-0.09,y-wh*.5-0.05,0.10),_wall_pt(axis,sgn,wallhalf,along-ww*.5-0.09,y+wh*.5+0.05,0.10),fr,mt)
		_tube(g,_wall_pt(axis,sgn,wallhalf,along+ww*.5+0.09,y-wh*.5-0.05,0.10),_wall_pt(axis,sgn,wallhalf,along+ww*.5+0.09,y+wh*.5+0.05,0.10),fr,mt)
		# single rounded vertical mullion + rounded metal hood
		_tube(g,_wall_pt(axis,sgn,wallhalf,along,y-wh*.5+0.02,0.11),_wall_pt(axis,sgn,wallhalf,along,y+wh*.5-0.02,0.11),0.032,mt,8)
		_tube(g,_wall_pt(axis,sgn,wallhalf,along-ww*.5-0.20,y+wh*.5+0.24,0.13),_wall_pt(axis,sgn,wallhalf,along+ww*.5+0.20,y+wh*.5+0.24,0.13),0.065,m_metal)
	if shutters:
		for s in [-1.0,1.0]:
			var so=along+s*(ww*.5+0.33)
			_wbox(g,axis,sgn,wallhalf,so,y,0.05,0.33,wh+0.06,0.075,ma)
			# rounded shutter top/bottom caps
			_tube(g,_wall_pt(axis,sgn,wallhalf,so-0.15,y+wh*.5+0.07,0.10),_wall_pt(axis,sgn,wallhalf,so+0.15,y+wh*.5+0.07,0.10),0.04,ma,8)
			_tube(g,_wall_pt(axis,sgn,wallhalf,so-0.15,y-wh*.5-0.07,0.10),_wall_pt(axis,sgn,wallhalf,so+0.15,y-wh*.5-0.07,0.10),0.04,ma,8)
	if flower:
		_wbox(g,axis,sgn,wallhalf,along,y-wh*.5-0.36,0.30,ww+0.14,0.22,0.34,_m("9a6d45"))
		_wbox(g,axis,sgn,wallhalf,along,y-wh*.5-0.23,0.32,ww+0.02,0.09,0.26,_m("5f8e4c"))
		for k in 3:
			var t=lerpf(-ww*.30,ww*.30,float(k)/2.0)
			var p=Vector3(along+t,y-wh*.5-0.12,0.40)
			var pos:=_wall_pt(axis,sgn,wallhalf,along+t,y-wh*.5-0.12,0.40)
			_oval(g,pos,Vector3(0.26,0.24,0.26),"f1b64f" if k%2==0 else "e66d57")

static func _round_window(g:Node3D,axis:String,sgn:float,wallhalf:float,along:float,y:float,r:float,m_glass:Material,m_metal:Material)->void:
	var nv=_nrm(axis,sgn)
	var p0=_wall_pt(axis,sgn,wallhalf,along,y,0.03)
	# dark backing disc + glass disc + torus metal ring, all facing along wall normal
	var dm:=_m("243139")
	_cyl_disc(g,p0,nv,r*1.10,0.08,dm)
	_cyl_disc(g,_wall_pt(axis,sgn,wallhalf,along,y,0.085),nv,r*0.92,0.03,m_glass)
	_torus(g,_wall_pt(axis,sgn,wallhalf,along,y,0.15),nv,r,0.085,m_metal)

static func _cyl_disc(parent:Node3D,pos:Vector3,normal:Vector3,r:float,h:float,mat:Material)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=r;cm.bottom_radius=r;cm.height=h;cm.radial_segments=20;cm.rings=1
	mi.mesh=cm;mi.material_override=mat
	mi.transform=Transform3D(Basis(Quaternion(Vector3.UP,normal.normalized())),pos)
	parent.add_child(mi);return mi

static func _torus(parent:Node3D,pos:Vector3,normal:Vector3,main_r:float,tube_r:float,mat:Material)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var tm:=TorusMesh.new();tm.inner_radius=maxf(main_r-tube_r,0.01);tm.outer_radius=main_r+tube_r;tm.rings=28;tm.ring_segments=10
	mi.mesh=tm;mi.material_override=mat
	mi.transform=Transform3D(Basis(Quaternion(Vector3.UP,normal.normalized())),pos)
	parent.add_child(mi);return mi

# ---------------- door, steps, bays ----------------
static func _door(g:Node3D,front:float,w:float,door_z:float,plinth:float,trim:String,accent:String,kind:String,spec:Dictionary,m_glass:Material,m_plinth:Material,m_metal:Material)->void:
	var mt:=_m(trim);var ma:=_m(accent);var dark:=_m("243139")
	var dw=1.12;var dh=2.10
	# landing slab + 2 rounded-nose stone steps
	_mats(g,Vector3(front*(w*.5+0.54),plinth-0.07,door_z),Vector3(1.05,0.14,1.78),m_plinth)
	_tube(g,Vector3(front*(w*.5+1.08),plinth-0.06,door_z-0.89),Vector3(front*(w*.5+1.08),plinth-0.06,door_z+0.89),0.06,m_metal)
	var mid_h=plinth*0.52
	_mats(g,Vector3(front*(w*.5+1.06),mid_h*0.5-0.02,door_z),Vector3(0.44,mid_h+0.04,1.84),m_plinth)
	_tube(g,Vector3(front*(w*.5+1.29),mid_h-0.02,door_z-0.92),Vector3(front*(w*.5+1.29),mid_h-0.02,door_z+0.92),0.055,m_metal)
	# recess & door panel
	_wbox(g,"x",front,w*.5,door_z,plinth+1.06,0.02,dw+0.16,dh+0.14,0.08,dark)
	var door_col=accent
	_wbox(g,"x",front,w*.5,door_z,plinth+1.06,0.075,dw,dh,0.10,i_doormat(kind,door_col))
	# two rounded inset panels (less detail) + round porthole on shop doors
	var m_panel=G.paint(trim)
	if kind in ["cafe","shop","store","bakery","clinic","office","museum","supply","station","inn","hotel","tavern","house","cottage","post"]:
		# round porthole
		_cyl_disc(g,Vector3(front*(w*.5+0.135),plinth+1.46,door_z),Vector3(front,0,0),0.20,0.035,Glass.material("window"))
		_torus(g,Vector3(front*(w*.5+0.17),plinth+1.46,door_z),Vector3(front,0,0),0.22,0.045,m_metal)
		_wbox(g,"x",front,w*.5,door_z,plinth+0.62,0.13,dw-0.34,0.72,0.035,m_panel)
	else:
		_wbox(g,"x",front,w*.5,door_z,plinth+0.62,0.13,dw-0.34,0.60,0.035,m_panel)
		_wbox(g,"x",front,w*.5,door_z,plinth+1.40,0.13,dw-0.34,0.60,0.035,m_panel)
	_ball(g,Vector3(front*(w*.5+0.17),plinth+1.02,door_z+0.36),0.065,PB.metal("c8a45a",0.6,0.9))
	# rounded metal door frame + arch eyebrow above transom
	var tg=Vector3(0,0,1)
	_frame_rounded(g,Vector3(front*(w*.5+0.11),plinth+dh*0.5+0.12,door_z),tg,Vector3.UP,dw*0.5+0.16,dh*0.5+0.16,0.20,0.075,m_metal)
	_arc_tube(g,Vector3(front*(w*.5+0.14),plinth+dh+0.08,door_z),Vector3(0,0,1),Vector3.UP,dw*0.5+0.16,0.065,0.0,PI,m_metal,12,8)
	# transom window
	_wbox(g,"x",front,w*.5,door_z,plinth+dh+0.30,0.065,dw-0.16,0.26,0.03,m_glass)
	# rounded wall lanterns (fixture-attached warm light)
	_lantern(g,front,w*.5,door_z-dw*.5-0.55,plinth+2.12,true,m_metal)
	if kind in ["inn","hotel","cafe","shop","store","bakery","station","clinic","office","museum","supply","ferry"]:
		_lantern(g,front,w*.5,door_z+dw*.5+0.55,plinth+2.12,false,m_metal)

static func i_doormat(kind:String,col:String)->Material:
	if kind in ["barn","coop","warehouse","house","cottage","post","shed","inn","hotel"]:
		return PB.planks(col,0.42) if col.begins_with("b") or col.begins_with("8") else G.paint(col)
	return G.paint(col)

static func _lantern(g:Node3D,front:float,wallhalf:float,along:float,y:float,with_light:bool,m_metal:Material)->void:
	# wall plate + horizontal arm + curved brace + hanging lamp: every piece touches & connects
	var wx=front*wallhalf
	var arm_x=front*(wallhalf+0.50)
	var arm_y=y+0.42
	# wall mounting plate & arm
	TA_plate_disc(g,Vector3(front*(wallhalf+0.04),arm_y,along),Vector3(front,0,0),0.12,0.08,m_metal)
	_tube(g,Vector3(front*(wallhalf+0.02),arm_y,along),Vector3(arm_x,arm_y,along),0.05,m_metal,9)
	_ball(g,Vector3(arm_x,arm_y,along),0.09,m_metal)
	# curved support bracket from wall (below) to arm (outer) — quarter arc closed by a short vertical
	_arc_tube(g,Vector3(wx,arm_y-0.42,along),Vector3(front,0,0),Vector3.UP,0.42,0.038,0.0,PI*0.5,m_metal,8,7)
	_tube(g,Vector3(front*(wallhalf+0.42),arm_y-0.42,along),Vector3(front*(wallhalf+0.42),arm_y,along),0.038,m_metal,7)
	# vertical hanger + lamp cap + glowing bulb + bottom finial
	_tube(g,Vector3(arm_x,arm_y,along),Vector3(arm_x,y+0.06,along),0.032,m_metal,8)
	_mcyl(g,Vector3(arm_x,y+0.02,along),0.17,0.10,m_metal,Vector3.ZERO,12)
	var lamp:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=0.165;sm.height=0.30;sm.radial_segments=10;sm.rings=5
	var em:=StandardMaterial3D.new();em.albedo_color=Color("ffe7b0");em.emission_enabled=true;em.emission=Color("ffd280");em.emission_energy_multiplier=1.5;em.roughness=0.35
	lamp.mesh=sm;lamp.material_override=em;lamp.position=Vector3(arm_x,y-0.14,along);g.add_child(lamp)
	_mcyl(g,Vector3(arm_x,y-0.32,along),0.05,0.07,m_metal,Vector3.ZERO,8)
	if with_light:
		var ol:=OmniLight3D.new();ol.name="FixtureLight_Door"
		ol.light_color=Color("ffd9a0");ol.light_energy=0.55;ol.omni_range=4.6;ol.omni_attenuation=1.5;ol.shadow_enabled=false
		lamp.add_child(ol)

static func TA_plate_disc(g:Node3D,pos:Vector3,normal:Vector3,r:float,h:float,mat:Material)->void:
	_cyl_disc(g,pos,normal,r,h,mat)

static func Wall_pt_plate(front:float,wallhalf:float,along:float,y:float)->Vector3:
	return Vector3(front*(wallhalf+0.05),y,along)

static func _roller_bays(g:Node3D,front:float,w:float,d:float,plinth:float,bays:int,trim:String,accent:String,m_glass:Material,m_metal:Material)->void:
	var mt:=_m(trim)
	var bay_w=clampf((d-2.4)/float(bays)-0.5,2.0,3.0)
	for k in bays:
		var pz=lerpf(-d*.5+1.5,d*.5-1.5,(float(k)+0.5)/float(bays))
		var bh=2.85
		_wbox(g,"x",front,w*.5,pz,plinth+bh*.5,0.02,bay_w+0.30,bh+0.24,0.10,_m("2b3438"))
		_wbox(g,"x",front,w*.5,pz,plinth+bh*.5,0.075,bay_w,bh,0.08, _flatmat(accent,0.6,0.0))
		# bold rounded horizontal slats (4 tubes instead of many boxes)
		for j in 4:
			_tube(g,Vector3(front*(w*.5+0.14),plinth+0.40+float(j)*0.62,pz-bay_w*.42),Vector3(front*(w*.5+0.14),plinth+0.40+float(j)*0.62,pz+bay_w*.42),0.05,_m("e7dcc7"),8)
		_wbox(g,"x",front,w*.5,pz,plinth+bh-0.52,0.13,bay_w-0.34,0.28,0.03,m_glass)
		_frame_rounded(g,Vector3(front*(w*.5+0.13),plinth+bh*.5+0.06,pz),Vector3(0,0,1),Vector3.UP,bay_w*.5+0.17,bh*.5+0.17,0.24,0.085,m_metal)

# ---------------- curved metal canopy, porch, balcony, barn door ----------------
static func _curved_canopy(g:Node3D,front:float,wallhalf:float,center_z:float,width:float,ywall:float,accent:String,m_metal:Material,R:=0.90,drop:=0.52)->void:
	# quarter-barrel curved canopy surface + thick metal front roll, ribs & wall bar
	var z0=center_z-width*.5;var z1=center_z+width*.5
	var na=9
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=_flatmat(accent,0.56,0.0,true)
	for i in na:
		var a0=float(i)/float(na)*PI*0.5;var a1=float(i+1)/float(na)*PI*0.5
		var p00=Vector3(front*(wallhalf+R*sin(a0)),ywall-R*(1.0-cos(a0)),z0)
		var p01=Vector3(front*(wallhalf+R*sin(a0)),ywall-R*(1.0-cos(a0)),z1)
		var p10=Vector3(front*(wallhalf+R*sin(a1)),ywall-R*(1.0-cos(a1)),z0)
		var p11=Vector3(front*(wallhalf+R*sin(a1)),ywall-R*(1.0-cos(a1)),z1)
		var n0=Vector3(front*sin(a0),cos(a0),0).normalized();var n1=Vector3(front*sin(a1),cos(a1),0).normalized()
		for tri in [[p00,n0,p10,n1,p01,n0],[p01,n0,p10,n1,p11,n1]]:
			for k in 3:
				st.set_normal(tri[k*2+1]);st.add_vertex(tri[k*2])
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=mat;mi.cast_shadow=0;g.add_child(mi)
	# thick rolled metal front edge + end ball finials
	var outer_x=front*(wallhalf+R);var outer_y=ywall-R
	_tube(g,Vector3(outer_x,outer_y,z0-0.04),Vector3(outer_x,outer_y,z1+0.04),0.115,m_metal)
	_ball(g,Vector3(outer_x,outer_y,z0-0.04),0.13,m_metal)
	_ball(g,Vector3(outer_x,outer_y,z1+0.04),0.13,m_metal)
	# curved metal ribs at both ends and middle
	for z in [z0+0.02,(z0+z1)*0.5,z1-0.02]:
		_arc_tube(g,Vector3(front*wallhalf,outer_y,z),Vector3(front,0,0),Vector3.UP,R,0.055,0.0,PI*0.5,m_metal,10,7)
	# wall mounting bar & brackets
	_tube(g,Vector3(front*(wallhalf+0.05),ywall+0.03,z0-0.03),Vector3(front*(wallhalf+0.05),ywall+0.03,z1+0.03),0.075,m_metal)
	# warm bulb string under the front edge (emissive spheres only, fixture-attached)
	var nb=maxi(3,int(round(width/0.9)))
	for i in nb:
		var bz=lerpf(z0+0.25,z1-0.25,float(i)/float(maxi(1,nb-1)))
		var bm:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=0.085;sm.height=0.17;sm.radial_segments=8;sm.rings=4
		var em:=StandardMaterial3D.new();em.albedo_color=Color("ffe4a8");em.emission_enabled=true;em.emission=Color("ffcf7a");em.emission_energy_multiplier=1.2;em.roughness=0.35
		bm.mesh=sm;bm.material_override=em;bm.position=Vector3(outer_x-front*0.17,outer_y-0.10,bz);g.add_child(bm)

static func _porch_canopy(g:Node3D,front:float,wallhalf:float,door_z:float,plinth:float,trim:String,accent:String,m_roof:Material,m_metal:Material,kind:String)->void:
	var depth=1.18
	var y=plinth+2.55
	# two round columns with ball caps & collars + curved canopy
	for s in [-1.0,1.0]:
		var pzz=door_z+s*1.02
		var px=front*(wallhalf+depth)
		_mcyl(g,Vector3(px,plinth+1.28,pzz),0.10,2.56,PB.planks("b98b5f",0.45),Vector3.ZERO,12)
		_mcyl(g,Vector3(px,plinth+0.10,pzz),0.17,0.20,m_metal,Vector3.ZERO,12)
		_ball(g,Vector3(px,plinth+2.60,pzz),0.15,m_metal)
		_tube(g,Vector3(px,plinth+2.24,pzz),Vector3(front*wallhalf,plinth+2.66,pzz),0.05,m_metal,8)
	# curved small porch roof (quarter barrel) + metal front tube
	var z0=door_z-1.22;var z1=door_z+1.22;var R=0.95
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a0=float(i)/8.0*PI*0.5;var a1=float(i+1)/8.0*PI*0.5
		var p00=Vector3(front*(wallhalf+R*sin(a0)),y+0.42-R*(1.0-cos(a0)),z0)
		var p01=Vector3(front*(wallhalf+R*sin(a0)),y+0.42-R*(1.0-cos(a0)),z1)
		var p10=Vector3(front*(wallhalf+R*sin(a1)),y+0.42-R*(1.0-cos(a1)),z0)
		var p11=Vector3(front*(wallhalf+R*sin(a1)),y+0.42-R*(1.0-cos(a1)),z1)
		var n0=Vector3(front*sin(a0),cos(a0),0).normalized();var n1=Vector3(front*sin(a1),cos(a1),0).normalized()
		for tri in [[p00,n0,p10,n1,p01,n0],[p01,n0,p10,n1,p11,n1]]:
			for k in 3:st.set_normal(tri[k*2+1]);st.add_vertex(tri[k*2])
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=m_roof;mi.cast_shadow=0;g.add_child(mi)
	_tube(g,Vector3(front*(wallhalf+R),y+0.42-R,z0-0.02),Vector3(front*(wallhalf+R),y+0.42-R,z1+0.02),0.085,m_metal)
	for z in [z0+0.02,z1-0.02]:
		_arc_tube(g,Vector3(front*wallhalf,y+0.42-R,z),Vector3(front,0,0),Vector3.UP,R,0.05,0.0,PI*0.5,m_metal,8,7)

static func _balcony(g:Node3D,front:float,w:float,d:float,h:float,plinth:float,floors:int,trim:String,m_metal:Material)->void:
	if floors<2:return
	var bw=clampf(d*0.56,2.8,4.8)
	var deck_y=plinth+h/float(floors)-0.10
	var bx=front*(w*.5+0.56)
	_mats(g,Vector3(bx,deck_y,0),Vector3(1.06,0.12,bw),PB.planks("a97b50",0.45))
	_tube(g,Vector3(front*(w*.5+1.10),deck_y-0.02,-bw*.5-0.04),Vector3(front*(w*.5+1.10),deck_y-0.02,bw*.5+0.04),0.07,m_metal)
	# rounded support columns + curved brackets
	for s in [-1.0,1.0]:
		var pz=s*(bw*.5-0.12)
		_tube(g,Vector3(front*(w*.5+1.00),plinth,pz),Vector3(front*(w*.5+1.00),deck_y+0.90,pz),0.065,m_metal,8)
		_ball(g,Vector3(front*(w*.5+1.00),deck_y+0.97,pz),0.10,m_metal)
		_arc_tube(g,Vector3(front*w*.5,deck_y-0.46,pz),Vector3(front,0,0),Vector3.UP,0.46,0.05,0.0,PI*0.5,m_metal,7,7)
	# top & bottom rails as tubes + fewer round balusters
	_tube(g,Vector3(front*(w*.5+1.03),deck_y+0.92,-bw*.5-0.03),Vector3(front*(w*.5+1.03),deck_y+0.92,bw*.5+0.03),0.065,m_metal)
	_tube(g,Vector3(front*(w*.5+1.03),deck_y+0.24,-bw*.5),Vector3(front*(w*.5+1.03),deck_y+0.24,bw*.5),0.045,m_metal,8)
	var nb=maxi(5,int(round(bw/0.42)))
	for i in nb:
		var z=lerpf(-bw*.5+0.14,bw*.5-0.14,float(i)/float(nb-1))
		_tube(g,Vector3(front*(w*.5+1.03),deck_y+0.24,z),Vector3(front*(w*.5+1.03),deck_y+0.92,z),0.032,m_metal,7)
	# balcony door & small flower boxes
	_wbox(g,"x",front,w*.5,0,deck_y+1.08,0.075,0.96,1.95,0.08,_m("2f4a48"))
	_wbox(g,"x",front,w*.5,0,deck_y+1.08,0.12,0.72,1.72,0.03,Glass.material("window"))
	_frame_rounded(g,Vector3(front*(w*.5+0.15),deck_y+1.09,0),Vector3(0,0,1),Vector3.UP,0.58,0.99,0.16,0.06,m_metal)
	for s in [-1.0,1.0]:
		_box(g,Vector3(front*(w*.5+1.12),deck_y+0.26,s*bw*.31),Vector3(0.30,0.24,0.86),"9a6d45")
		for k in 3:_oval(g,Vector3(front*(w*.5+1.14),deck_y+0.44,s*bw*.31-0.28+float(k)*0.28),Vector3(0.20,0.18,0.20),"f1b64f" if k%2==0 else "e66d57")

static func _barn_door(g:Node3D,front:float,wallhalf:float,d:float,plinth:float,trim:String,accent:String,m_wood:Material,m_metal:Material)->void:
	var dw=minf(3.4,d*0.42);var dh=2.85
	var pz=-d*0.16
	_wbox(g,"x",front,wallhalf,pz,plinth+dh*.5,0.02,dw+0.34,dh+0.26,0.10,_m("3a3028"))
	_wbox(g,"x",front,wallhalf,pz,plinth+dh*.5,0.075,dw,dh,0.09,m_wood)
	for s in [-1.0,1.0]:
		_wbox(g,"x",front,wallhalf,pz+s*dw*.25,plinth+dh*.5,0.125,dw*0.5-0.08,dh-0.14,0.035,_flatmat(accent,0.62,0.0))
		# rounded diagonal metal cross brace
		_tube(g,Vector3(front*(wallhalf+0.16),plinth+0.18,pz+s*dw*.25-dw*.20),Vector3(front*(wallhalf+0.16),plinth+dh-0.18,pz+s*dw*.25+dw*.20),0.055,m_metal)
		_tube(g,Vector3(front*(wallhalf+0.16),plinth+dh-0.18,pz+s*dw*.25-dw*.20),Vector3(front*(wallhalf+0.16),plinth+0.18,pz+s*dw*.25+dw*.20),0.055,m_metal)
		# chunky rounded hinges
		for hy in [plinth+0.5,plinth+2.3]:
			_tube(g,Vector3(front*(wallhalf+0.18),hy,pz+s*dw*.5-0.08),Vector3(front*(wallhalf+0.18),hy,pz+s*dw*.5-0.55),0.055,m_metal,8)
	_frame_rounded(g,Vector3(front*(wallhalf+0.13),plinth+dh*.5+0.02,pz),Vector3(0,0,1),Vector3.UP,dw*0.5+0.19,dh*0.5+0.17,0.24,0.09,m_metal)
	_arc_tube(g,Vector3(front*(wallhalf+0.15),plinth+dh+0.08,pz),Vector3(0,0,1),Vector3.UP,dw*0.5+0.16,0.07,0.0,PI,m_metal,12,8)

# ---------------- signs ----------------
static func _sign_board(g:Node3D,front:float,wallhalf:float,center_z:float,y:float,width:float,height:float,text:String,accent:String,m_metal:Material,px:float,text_col:String)->void:
	var x=front*(wallhalf+0.18)
	_box(g,Vector3(x,y,center_z),Vector3(0.10,height,width),accent)
	_frame_rounded(g,Vector3(front*(wallhalf+0.26),y,center_z),Vector3(0,0,1),Vector3.UP,width*0.5+0.08,height*0.5+0.08,0.17,0.075,m_metal)
	var l:Label3D=G.sign_text(g,Vector3(front*(wallhalf+0.34),y,center_z),text,text_col,px,PI*0.5*front)
	l.outline_size=4;l.outline_modulate=Color("1c2825");l.double_sided=false

static func _blade_sign(g:Node3D,front:float,wallhalf:float,along:float,y:float,text:String,accent:String,m_metal:Material)->void:
	# vertical stacked-letter blade sign, rounded metal capsule frame, visible down the street both ways
	var chars:Array=[]
	var txt=text.split("·")[0].strip_edges()
	for i in txt.length():
		var ch=txt.substr(i,1)
		if ch!=" " and ch!="/":chars.append(ch)
	if chars.size()>6:chars=chars.slice(0,6)
	if chars.is_empty():chars.append("店")
	var stack:="";
	for ci in chars.size():
		if ci>0:stack+="\n"
		stack+=str(chars[ci])
	var bh=maxf(1.2,float(chars.size())*0.46+0.35)
	var bw=0.78
	var cx=front*(wallhalf+1.00)
	# arm & brace tubes
	_tube(g,Vector3(front*wallhalf,y+bh*0.5-0.10,along),Vector3(cx,y+bh*0.5-0.10,along),0.065,m_metal)
	_ball(g,Vector3(front*(wallhalf+0.04),y+bh*0.5-0.10,along),0.09,m_metal)
	_tube(g,Vector3(front*(wallhalf+0.04),y+bh*0.5-0.62,along),Vector3(front*(wallhalf+0.64),y+bh*0.5-0.14,along),0.045,m_metal,8)
	_box(g,Vector3(cx,y,along),Vector3(bw,0.16,bh),accent)
	var u=Vector3(1,0,0);var v=Vector3.UP
	_frame_rounded(g,Vector3(cx,y,along),u,v,bw*0.5+0.05,bh*0.5+0.05,bw*0.48,0.065,m_metal)
	_ball(g,Vector3(cx,y+bh*0.5+0.10,along),0.11,m_metal)
	_ball(g,Vector3(cx,y-bh*0.5-0.10,along),0.11,m_metal)
	var px=minf(0.34,(bh-0.30)/maxf(float(chars.size())*1.06,1.0))
	var l1:Label3D=G.sign_text(g,Vector3(cx,y,along+0.095),stack,"fff3db",px,0.0)
	l1.outline_size=4;l1.outline_modulate=Color("1c2825");l1.double_sided=false
	var l2:Label3D=G.sign_text(g,Vector3(cx,y,along-0.095),stack,"fff3db",px,PI)
	l2.outline_size=4;l2.outline_modulate=Color("1c2825");l2.double_sided=false

static func _medallion_sign(g:Node3D,front:float,wallhalf:float,along:float,y:float,r:float,text:String,accent:String,m_metal:Material)->void:
	# big round metal-ring emblem like the reference round shop sign, mounted proud of the facade corner
	var cx=front*(wallhalf+0.38)
	var nv=Vector3(front,0,0)
	_cyl_disc(g,Vector3(cx,y,along),nv,r,0.14,_flatmat(accent,0.5,0.0))
	_torus(g,Vector3(cx+front*0.07,y,along),nv,r+0.02,0.10,m_metal)
	_torus(g,Vector3(cx+front*0.085,y,along),nv,r*0.78,0.035,PB.metal("d8c48a",0.6,0.85))
	# backing plate on wall + mounting tubes
	_mcyl(g,Vector3(front*(wallhalf+0.08),y,along),r*0.45,0.24,m_metal,Vector3(0,0,PI*0.5),14)
	_tube(g,Vector3(cx,y+r*0.55,along),Vector3(front*(wallhalf+0.10),y+r*0.72,along),0.05,m_metal,8)
	_tube(g,Vector3(cx,y-r*0.55,along),Vector3(front*(wallhalf+0.10),y-r*0.72,along),0.05,m_metal,8)
	var px=r*1.15 if text.length()<=1 else r*0.82
	var l:Label3D=G.sign_text(g,Vector3(cx+front*0.10,y,along),text,"f7ecd2",px,PI*0.5*front)
	l.outline_size=4;l.outline_modulate=Color("1c2825");l.double_sided=false

static func _roof_sign(g:Node3D,w:float,d:float,eave_y:float,rh:float,sign_text:String,accent:String,m_metal:Material,spec:Dictionary)->void:
	if sign_text=="":return
	var y=eave_y+(rh*0.5 if rh>0.4 else 0.35)+0.95
	for sx in [-minf(1.6,d*.28),minf(1.6,d*.28)]:
		_mcyl(g,Vector3(-w*.12,y-0.52,sx),0.085,1.15,m_metal,Vector3.ZERO,10)
		_ball(g,Vector3(-w*.12,y+0.08,sx),0.11,m_metal)
	var bw2=clampf(float(sign_text.length())*0.30+1.0,2.4,5.6)
	_box(g,Vector3(-w*.12,y+0.28,0),Vector3(0.14,0.86,bw2),accent)
	_frame_rounded(g,Vector3(-w*.12,y+0.28,0),Vector3(0,0,1),Vector3.UP,bw2*.5+0.06,0.49,0.16,0.065,m_metal)
	var sgn:=1.0 if bool(spec.get("_front_sign",true)) else -1.0
	var l:Label3D=G.sign_text(g,Vector3(-w*.12+sgn*0.11,y+0.28,0),sign_text,"fff3db",float(spec.get("sign_px",0.4))*0.9,PI*0.5*sgn)
	l.outline_size=5;l.outline_modulate=Color("1c2825");l.double_sided=false
	var l2:Label3D=G.sign_text(g,Vector3(-w*.12-sgn*0.11,y+0.28,0),sign_text,"fff3db",float(spec.get("sign_px",0.4))*0.9,PI*0.5*(-sgn))
	l2.outline_size=5;l2.outline_modulate=Color("1c2825");l2.double_sided=false

static func _roof_cupola(g:Node3D,w:float,d:float,eave_y:float,rh:float,trim:String,accent:String,m_metal:Material)->void:
	var cy=eave_y+rh*0.55
	_mcyl(g,Vector3(-w*.10,cy+0.45,0),0.56,0.95,PB.plaster(trim,0.35),Vector3.ZERO,12)
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:
			_tube(g,Vector3(-w*.10+sx*0.50,cy-0.02,sz*0.50),Vector3(-w*.10+sx*0.50,cy+0.98,sz*0.50),0.055,m_metal,8)
	_mcyl(g,Vector3(-w*.10,cy+0.98,0),0.72,0.12,m_metal,Vector3.ZERO,14)
	var cm:=CylinderMesh.new();cm.top_radius=0.0;cm.bottom_radius=0.82;cm.height=0.66;cm.radial_segments=12
	var mi:=MeshInstance3D.new();mi.mesh=cm;mi.material_override=_flatmat(accent,0.5,0.0);mi.position=Vector3(-w*.10,cy+1.38,0);g.add_child(mi)
	_ball(g,Vector3(-w*.10,cy+1.80,0),0.13,m_metal)

# ---------------- pipes, fire escape, rooftop kit ----------------
static func _downspouts(g:Node3D,front:float,w:float,d:float,plinth:float,eave_y:float,m_metal:Material,m_metal2:Material,kind:String)->void:
	if kind=="shed":return
	for zs in [-1.0,1.0]:
		var pz=zs*(d*.5-0.42)
		var px=front*(w*.5+0.30)
		# vertical pipe from just under the eave down to near ground, then connected elbow + outlet
		var top_y=eave_y-0.08;var bot_y=0.42
		_tube(g,Vector3(px,top_y,pz),Vector3(px,bot_y,pz),0.065,m_metal,9)
		_arc_tube(g,Vector3(px,0.18,pz),Vector3(front,0,0),Vector3.UP,0.24,0.06,0.0,PI*0.5,m_metal,8,8)
		_tube(g,Vector3(px+front*0.24,0.18,pz),Vector3(px+front*0.24,0.07,pz),0.06,m_metal,8)
		# top hopper connected to the wall/eave
		_tube(g,Vector3(front*(w*.5+0.05),top_y+0.05,pz),Vector3(px,top_y+0.05,pz),0.065,m_metal,8)
		for hy in [plinth+0.95,plinth+2.2]:
			_mcyl(g,Vector3(px,hy,pz),0.095,0.10,m_metal2,Vector3.ZERO,10)
			_tube(g,Vector3(px,hy,pz),Vector3(front*(w*.5+0.04),hy,pz),0.032,m_metal2,7)
	if kind in ["garage","workshop","coop","warehouse","station","ferry","supply"]:
		var py=plinth+0.42
		var pipe_x=front*(w*.5+0.18)
		_tube(g,Vector3(pipe_x,py,-d*.5+0.7),Vector3(pipe_x,py,d*.5-0.7),0.06,m_metal,9)
		_ball(g,Vector3(pipe_x,py,-d*.5+0.7),0.085,m_metal)
		_ball(g,Vector3(pipe_x,py,d*.5-0.7),0.085,m_metal)
		for zz in [-d*.25,0.0,d*.25]:
			_tube(g,Vector3(pipe_x,py,zz),Vector3(front*(w*.5+0.04),py,zz),0.028,m_metal2,7)
		_torus(g,Vector3(pipe_x+front*0.09,py,0.0),Vector3(front,0,0),0.15,0.032,m_metal2)

static func _fire_escape(g:Node3D,front:float,w:float,d:float,plinth:float,floors:int,fl_h:float,door_z:float,m_metal:Material)->void:
	# rounded metal fire-escape: platforms, tube railings, diagonal ladders at upper floors
	var fw=2.0
	var fz=(-1.0 if door_z<0 else 1.0)*(d*.5-1.55)
	var px=front*(w*.5+0.58)
	var ys:Array=[]
	for fl in range(1,floors):
		var fy=plinth+float(fl)*fl_h-0.02
		ys.append(fy)
		# deck slab + rounded edge tube
		_mats(g,Vector3(px,fy,fz),Vector3(1.0,0.08,fw),G.paint("4a5a5c"))
		_tube(g,Vector3(px+front*0.50,fy+0.03,fz-fw*.5),Vector3(px+front*0.50,fy+0.03,fz+fw*.5),0.06,m_metal)
		# wall brackets
		for bz in [fz-fw*.35,fz+fw*.35]:
			_tube(g,Vector3(front*(w*.5+0.03),fy-0.62,bz),Vector3(px+front*0.48,fy-0.04,bz),0.045,m_metal,8)
			_ball(g,Vector3(front*(w*.5+0.04),fy-0.62,bz),0.075,m_metal)
		# railings: top rail, mid rail, round posts
		var rx=px+front*0.50
		for yy in [fy+0.92,fy+0.50,fy+0.16]:
			_tube(g,Vector3(rx,yy,fz-fw*.5),Vector3(rx,yy,fz+fw*.5),0.04 if yy<fy+0.9 else 0.055,m_metal,8)
		for bz in [fz-fw*.5+0.04,fz,fz+fw*.5-0.04]:
			_tube(g,Vector3(rx,fy+0.05,bz),Vector3(rx,fy+0.95,bz),0.04,m_metal,8)
			_ball(g,Vector3(rx,fy+0.99,bz),0.06,m_metal)
		for s in [-1.0,1.0]:
			_tube(g,Vector3(px+front*0.02,fy+0.92,fz+s*fw*.5),Vector3(rx,fy+0.92,fz+s*fw*.5),0.05,m_metal,8)
			_tube(g,Vector3(px+front*0.02,fy+0.16,fz+s*fw*.5),Vector3(rx,fy+0.16,fz+s*fw*.5),0.035,m_metal,7)
	# diagonal ladder tubes & rungs between platforms / down to plinth
	var levels:Array=[plinth+0.15]+ys
	for i in range(levels.size()-1):
		var y0=float(levels[i]);var y1=float(levels[i+1])
		var z0=fz-0.55;var z1=fz+0.55-0.15
		var lx=px+front*0.36
		_tube(g,Vector3(lx,y0,z0),Vector3(lx,y1,z1),0.045,m_metal,8)
		_tube(g,Vector3(lx,y0,z0+0.38),Vector3(lx,y1,z1+0.38),0.045,m_metal,8)
		var n=4
		for k in range(1,n):
			var t=float(k)/float(n)
			var yy=lerpf(y0,y1,t);var zz=lerpf(z0,z1,t)
			_tube(g,Vector3(lx,yy,zz),Vector3(lx,yy,zz+0.38),0.033,m_metal,7)

static func _rooftop_kit(g:Node3D,w:float,d:float,eave_y:float,rh:float,roof_style:String,kind:String,m_metal:Material,m_metal2:Material,rng)->void:
	var flat=roof_style=="flat"
	var base_y=eave_y+(0.30 if flat else (_roof_ridge(rh,w)*0.55 if roof_style=="gable" else rh*0.35))
	# round water tank on a metal cradle (flat roofs & barn/coop/hotel/garage/warehouse)
	if kind in ["garage","workshop","coop","warehouse","inn","hotel","station","ferry","store"]:
		var tx=-w*0.22;var tz=d*(0.24 if rng.randf()>0.5 else -0.22)
		var ty=base_y
		for s in [-1.0,1.0]:
			_tube(g,Vector3(tx+s*0.44,ty-0.10,tz-0.35),Vector3(tx+s*0.44,ty+0.55,tz-0.35),0.055,m_metal2,8)
			_tube(g,Vector3(tx+s*0.44,ty-0.10,tz+0.35),Vector3(tx+s*0.44,ty+0.55,tz+0.35),0.055,m_metal2,8)
		_mcyl(g,Vector3(tx,ty+1.08,tz),0.64,1.10,PB.planks("b98b5f",0.55),Vector3.ZERO,14)
		for by in [0.72,1.08,1.44]:
			_mcyl(g,Vector3(tx,ty+by,tz),0.67,0.075,m_metal,Vector3.ZERO,14)
		_cyl_cap(g,Vector3(tx,ty+1.68,tz),0.66,0.26,m_metal)
	# round stove/vent pipe with curved cowl
	if kind in ["cafe","shop","store","bakery","house","cottage","inn","hotel","clinic","office"]:
		var vx=w*0.20;var vz=-d*0.20
		_tube(g,Vector3(vx,base_y-0.15,vz),Vector3(vx,base_y+0.82,vz),0.11,m_metal2,10)
		_arc_tube(g,Vector3(vx+0.22,base_y+0.82,vz),Vector3(1,0,0),Vector3.UP,0.22,0.105,PI*0.5,PI,m_metal2,7,9)
		_cyl_cap(g,Vector3(vx+0.22,base_y+0.60,vz),0.19,0.08,m_metal,Vector3(0,0,PI*0.5))
	# thin antenna mast with ring
	if kind in ["station","ferry","clinic","inn","hotel","office"]:
		var ax=w*0.26;var az=d*0.25
		_tube(g,Vector3(ax,base_y-0.20,az),Vector3(ax,base_y+2.15,az),0.045,m_metal2,8)
		_tube(g,Vector3(ax-0.55,base_y+1.75,az),Vector3(ax+0.55,base_y+1.75,az),0.03,m_metal2,7)
		_tube(g,Vector3(ax-0.36,base_y+1.42,az),Vector3(ax+0.36,base_y+1.42,az),0.028,m_metal2,7)
		_ball(g,Vector3(ax,base_y+2.20,az),0.08,m_metal)

static func _cyl_cap(g:Node3D,pos:Vector3,r:float,h:float,mat:Material,rot:=Vector3.ZERO)->MeshInstance3D:
	var cm:=CylinderMesh.new();cm.top_radius=0.02;cm.bottom_radius=r;cm.height=h;cm.radial_segments=12
	var mi:=MeshInstance3D.new();mi.mesh=cm;mi.material_override=mat;mi.position=pos;mi.rotation=rot;g.add_child(mi);return mi


# =====================================================================
# BESPOKE LAKESIDE CLINIC · eco-medical field station (light sci-fi)
# Big rounded blocks: barrel-vault hall + glowing arched medallion face,
# corner glass rotunda tower with beacon, lab wing roof with solar panels,
# comms dish & med-drone dock, curved glass conservatory wing, rounded
# entrance portal + sliding doors + visor canopy + loop handrails.
# =====================================================================
static var _em_cache={}
static func _emissive(col:String,energy:=1.0,albedo:="")->StandardMaterial3D:
	var key=col+"|"+str(energy)+"|"+albedo
	if _em_cache.has(key):return _em_cache[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(albedo if albedo!="" else col)
	m.emission_enabled=true
	m.emission=Color(col)
	m.emission_energy_multiplier=energy
	m.roughness=0.32
	m.metallic=0.0
	m.rim_enabled=true;m.rim=0.25;m.rim_tint=0.35
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	_em_cache[key]=m
	return m

static func _capsule_mesh(parent:Node3D,center:Vector3,dir:Vector3,radius:float,total_len:float,mat:Material)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var cm:=CapsuleMesh.new()
	cm.radius=radius;cm.height=maxf(total_len,radius*2.0+0.02);cm.radial_segments=12;cm.rings=6
	mi.mesh=cm;mi.material_override=mat
	var dn=dir.normalized()
	var basis:Basis
	if dn.dot(Vector3.UP)<-0.9999:basis=Basis(Vector3.RIGHT,PI)
	else:basis=Basis(Quaternion(Vector3.UP,dn))
	mi.transform=Transform3D(basis,center)
	parent.add_child(mi);return mi

static func _clinic_capsule_window(g:Node3D,axis:String,sgn:float,wallhalf:float,along:float,y:float,length:float,radius:float,m_metal:Material,m_glass:Material)->void:
	# oval porthole window: thick silver metal rim + recessed dark interior + real reflective glass pane
	var tg=_tang(axis)
	var metal_c=_wall_pt(axis,sgn,wallhalf,along,y,0.04)
	var dark_c=_wall_pt(axis,sgn,wallhalf,along,y,0.14)
	var glass_c=_wall_pt(axis,sgn,wallhalf,along,y,0.225)
	_capsule_mesh(g,metal_c,tg,radius+0.095,length+0.20,m_metal)
	_capsule_mesh(g,dark_c,tg,radius+0.02,length+0.04,_flatmat("1c2c35",0.30,0.05))
	_capsule_mesh(g,glass_c,tg,radius,length,m_glass)
	# slim inner glass sheen band near the top to read as a curved pane
	var shine_c=_wall_pt(axis,sgn,wallhalf,along,y+radius*0.42,0.255)
	_capsule_mesh(g,shine_c,tg,radius*0.16,length*0.62,_emissive("cfe8ee",0.18,"e6f3f6"))
	# small rounded metal end bosses
	for s in [-1.0,1.0]:
		var ep=_wall_pt(axis,sgn,wallhalf,along+s*length*0.5,y,0.23)
		_ball(g,ep,radius*0.23,m_metal)

static func _clinic_barrel_roof(g:Node3D,x0:float,x1:float,z0:float,z1:float,eave:float,rise:float,mat:Material,m_metal:Material,m_glow:Material)->void:
	var zc=(z0+z1)*0.5;var half=(z1-z0)*0.5
	var nz=18
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows=[]
	for i in nz+1:
		var u=lerpf(-1.0,1.0,float(i)/float(nz))
		var y=eave+rise*(1.0-u*u)
		var z=zc+u*half
		var n=Vector3(0,1.0,2.0*rise*u/half).normalized()
		rows.append({"y":y,"z":z,"n":n})
	for i in nz:
		var a=rows[i];var b=rows[i+1]
		var p00=Vector3(x0,a.y,a.z);var p10=Vector3(x1,a.y,a.z);var p01=Vector3(x0,b.y,b.z);var p11=Vector3(x1,b.y,b.z)
		for tri in [[p00,a.n,p01,b.n,p10,a.n],[p10,a.n,p01,b.n,p11,b.n]]:
			for k in 3:
				st.set_normal(tri[k*2+1]);st.add_vertex(tri[k*2])
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=mat;g.add_child(mi)
	# eave tubes along X + ball ends
	for zz in [z0,z1]:
		_tube(g,Vector3(x0-0.05,eave-0.02,zz),Vector3(x1+0.05,eave-0.02,zz),0.12,m_metal,12)
		_ball(g,Vector3(x0-0.05,eave-0.02,zz),0.15,m_metal)
		_ball(g,Vector3(x1+0.05,eave-0.02,zz),0.15,m_metal)
	# curved ribs over the vault + front/back fascia tubes
	for xx in [x0+0.18,(x0+x1)*0.5-1.0,(x0+x1)*0.5+1.0,x1-0.18]:
		for i in nz:
			var a=rows[i];var b=rows[i+1]
			_tube(g,Vector3(xx,a.y+0.075,a.z),Vector3(xx,b.y+0.075,b.z),0.075,m_metal,8)
	for xx in [x0-0.02,x1+0.02]:
		for i in nz:
			var a=rows[i];var b=rows[i+1]
			_tube(g,Vector3(xx,a.y+0.13,a.z),Vector3(xx,b.y+0.13,b.z),0.105,m_metal,8)
		_ball(g,Vector3(xx,eave-0.02,z0),0.15,m_metal)
		_ball(g,Vector3(xx,eave-0.02,z1),0.15,m_metal)
	# glowing strip along front fascia ridge? subtle thin emissive line at top of front arch handled in panel

static func _arch_panel(g:Node3D,x:float,z0:float,z1:float,y_bottom:float,half_span:float,rise:float,y_base:float,shrink_top:float,mat:Material)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=22
	var nrm=Vector3(1,0,0)
	for i in n:
		var za=lerpf(z0,z1,float(i)/float(n));var zb=lerpf(z0,z1,float(i+1)/float(n))
		var ya=y_base+rise*(1.0-pow(za/half_span,2.0))-shrink_top
		var yb=y_base+rise*(1.0-pow(zb/half_span,2.0))-shrink_top
		ya=maxf(ya,y_bottom+0.02);yb=maxf(yb,y_bottom+0.02)
		var p00=Vector3(x,y_bottom,za);var p10=Vector3(x,ya,za);var p01=Vector3(x,y_bottom,zb);var p11=Vector3(x,yb,zb)
		for tri in [[p00,p01,p10],[p10,p01,p11]]:
			for k in 3:st.set_normal(nrm);st.add_vertex(tri[k])
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=mat;g.add_child(mi)

static func _clinic_curve_tube(g:Node3D,x:float,z0:float,z1:float,y_base:float,half_span:float,rise:float,r:float,mat:Material,segs:=18,shr:=0.0)->void:
	for i in segs:
		var za=lerpf(z0,z1,float(i)/float(segs));var zb=lerpf(z0,z1,float(i+1)/float(segs))
		var ya=y_base+rise*(1.0-pow(za/half_span,2.0))-shr
		var yb=y_base+rise*(1.0-pow(zb/half_span,2.0))-shr
		_tube(g,Vector3(x,ya,za),Vector3(x,yb,zb),r,mat,8)

static func _clinic_greenhouse(g:Node3D,x0:float,x1:float,z_back:float,z_front:float,y_back:float,y_front:float,plinth:float,m_teal:Material,m_glow:Material)->void:
	# curved glass-like lean-to roof (parabolic arc dropping to the front)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu=12
	var roof_mat=_flatmat("8fd8cc",0.16,0.28)
	for i in nu:
		var u0=float(i)/float(nu);var u1=float(i+1)/float(nu)
		var f0=sqrt(maxf(1.0-u0*u0,0.0));var f1=sqrt(maxf(1.0-u1*u1,0.0))
		var z0=lerpf(z_back,z_front,u0);var z1=lerpf(z_back,z_front,u1)
		var y0=y_front+(y_back-y_front)*f0;var y1=y_front+(y_back-y_front)*f1
		var dyz0=-(y_back-y_front)*u0/maxf(f0,0.12)/(z_front-z_back)
		var dyz1=-(y_back-y_front)*u1/maxf(f1,0.12)/(z_front-z_back)
		var n0=Vector3(0,1,-dyz0).normalized();var n1=Vector3(0,1,-dyz1).normalized()
		var p00=Vector3(x0,y0,z0);var p10=Vector3(x1,y0,z0);var p01=Vector3(x0,y1,z1);var p11=Vector3(x1,y1,z1)
		for tri in [[p00,n0,p01,n1,p10,n0],[p10,n0,p01,n1,p11,n1]]:
			for k in 3:st.set_normal(tri[k*2+1]);st.add_vertex(tri[k*2])
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=roof_mat;mi.cast_shadow=0;g.add_child(mi)
	# curved teal metal ribs at x intervals + front rolled eave tube + glowing grow-light strip
	var ribs=maxi(4,int(round((x1-x0)/3.0))+1)
	for i in ribs:
		var xx=lerpf(x0+0.1,x1-0.1,float(i)/float(ribs-1))
		# sample polyline
		var prev=Vector3.ZERO
		for k in nu+1:
			var u=float(k)/float(nu);var f=sqrt(maxf(1.0-u*u,0.0))
			var p=Vector3(xx,y_front+(y_back-y_front)*f+0.07,lerpf(z_back,z_front,minf(u,0.985)))
			if k>0:_tube(g,prev,p,0.065,m_teal,8)
			prev=p
	_tube(g,Vector3(x0-0.05,y_front,z_front),Vector3(x1+0.05,y_front,z_front),0.10,m_teal,10)
	_ball(g,Vector3(x0-0.05,y_front,z_front),0.13,m_teal)
	_ball(g,Vector3(x1+0.05,y_front,z_front),0.13,m_teal)
	_tube(g,Vector3(x0,y_back+0.02,z_back-0.05),Vector3(x1,y_back+0.02,z_back-0.05),0.08,m_teal,9)
	_tube(g,Vector3(x0+0.4,y_front-0.14,z_front-0.28),Vector3(x1-0.4,y_front-0.14,z_front-0.28),0.03,m_glow,7)
	# front columns supporting the curved eaves
	for i in 5:
		var xx=lerpf(x0+0.7,x1-0.7,float(i)/4.0)
		_mcyl(g,Vector3(xx,plinth+(y_front-plinth)*0.5-0.06,z_front-0.16),0.065,maxf(y_front-plinth-0.12,0.2),m_teal,Vector3.ZERO,10)
		_mcyl(g,Vector3(xx,plinth+0.07,z_front-0.16),0.15,0.14,m_teal,Vector3.ZERO,12)
		_ball(g,Vector3(xx,y_front-0.02,z_front-0.16),0.10,m_teal)
	# planter troughs + lush cartoon herbs & glowing blossoms
	_mats(g,Vector3((x0+x1)*0.5,plinth+0.22,z_back+1.25),Vector3(x1-x0-0.8,0.44,1.15),PB.stone("c9c2b2",0.5))
	_mats(g,Vector3((x0+x1)*0.5,plinth+0.46,z_back+1.25),Vector3(x1-x0-0.9,0.08,1.0),_flatmat("5d4634",0.9,0.0))
	_mats(g,Vector3((x0+x1)*0.5,plinth+0.22,z_front-1.25),Vector3(x1-x0-0.8,0.44,1.10),PB.stone("c9c2b2",0.5))
	_mats(g,Vector3((x0+x1)*0.5,plinth+0.46,z_front-1.25),Vector3(x1-x0-0.9,0.08,0.96),_flatmat("5d4634",0.9,0.0))
	var greens=["5f9a4e","4f8a45","6aa258","79ad5a"]
	var blooms=["f0b64d","e66b57","f5ecd6","e8744f","9fe6d8"]
	var gi=0
	for row in 2:
		var rz=z_back+1.25 if row==0 else z_front-1.25
		var n=9
		for i in n:
			var xx=lerpf(x0+1.1,x1-1.1,float(i)/float(n-1))
			var base_y=plinth+0.50
			var hs=0.55+0.32*sin(float(i)*1.7+row*1.3)
			G.cyl(g,Vector3(xx,base_y+hs*0.5,rz),0.045,hs,"4f8a45",1.0,7)
			for k in 3:
				var a=float(k)*2.094+float(i)*0.7
				_oval(g,Vector3(xx+cos(a)*0.24,base_y+hs*(0.55+0.14*float(k)),rz+sin(a)*0.24),Vector3(0.56,0.48,0.56)*0.9,greens[(i+row+k)%greens.size()])
			_oval(g,Vector3(xx,base_y+hs+0.16,rz),Vector3(0.32,0.28,0.32),blooms[(i+row*2)%blooms.size()])
			gi+=1

static func _clinic_med_drone(g:Node3D,pos:Vector3,pad_top:float,m_teal:Material,m_coral:Material)->void:
	# cute rounded med-drone sitting on the roof pad, tethered by a charging cable
	var gd:Node3D=G.group(g,pos)
	# skids & legs (touching pad)
	for sx in [-0.42,0.42]:
		_tube(gd,Vector3(sx,pad_top+0.05,-0.52),Vector3(sx,pad_top+0.05,0.52),0.055,m_teal,8)
		_ball(gd,Vector3(sx,pad_top+0.05,-0.52),0.075,m_teal)
		_ball(gd,Vector3(sx,pad_top+0.05,0.52),0.075,m_teal)
		for sz in [-0.34,0.34]:
			_tube(gd,Vector3(sx,pad_top+0.05,sz),Vector3(sx*0.72,pad_top+0.34,sz),0.035,m_teal,7)
	# body capsule / oval
	var white=_flatmat("f2f3ea",0.32,0.15)
	_moval(gd,Vector3(0,pad_top+0.68,0),Vector3(1.25,0.74,0.92),white)
	_mcyl(gd,Vector3(0,pad_top+0.67,0),0.50,0.20,m_teal,Vector3.ZERO,16)
	_mcyl(gd,Vector3(0,pad_top+0.68,0),0.53,0.08,m_teal,Vector3.ZERO,16)
	# top ducted fan ring (rounded thruster) connected by short pylon
	_mcyl(gd,Vector3(0,pad_top+1.12,0),0.10,0.22,m_teal,Vector3.ZERO,10)
	_torus(gd,Vector3(0,pad_top+1.26,0),Vector3.UP,0.52,0.11,m_teal)
	_mcyl(gd,Vector3(0,pad_top+1.26,0),0.40,0.05,_flatmat("274c5c",0.2,0.2),Vector3.ZERO,16)
	# glowing front eye + side cross
	_ball(gd,Vector3(0.62,pad_top+0.82,0),0.13,_emissive("9ff0e0",1.3,"d8fbf5"))
	_ball(gd,Vector3(-0.62,pad_top+0.82,0),0.10,_emissive("9ff0e0",0.9,"d8fbf5"))
	# emissive cross on side
	_tube(gd,Vector3(0,pad_top+0.54,0.47),Vector3(0,pad_top+0.86,0.47),0.06,m_coral,7)
	_tube(gd,Vector3(-0.16,pad_top+0.70,0.47),Vector3(0.16,pad_top+0.70,0.47),0.06,m_coral,7)
	# charging cable from drone underside to pad socket (connected)
	_tube(gd,Vector3(0,pad_top+0.38,0.0),Vector3(0,pad_top+0.10,0.0),0.03,m_teal,6)
	_tube(gd,Vector3(0,pad_top+0.10,0.0),Vector3(0.55,pad_top+0.08,0.55),0.03,m_teal,6)
	_ball(gd,Vector3(0.55,pad_top+0.08,0.55),0.07,m_teal)

static func _clinic_comm_dish(g:Node3D,pos:Vector3,roof_y:float,m_steel:Material,m_teal:Material,m_glow:Material)->void:
	var gd:Node3D=G.group(g,pos)
	_mcyl(gd,Vector3(0,roof_y+0.10,0),0.22,0.20,m_teal,Vector3.ZERO,12)
	_tube(gd,Vector3(0,roof_y+0.15,0),Vector3(0,roof_y+1.55,0),0.065,m_steel,10)
	_ball(gd,Vector3(0,roof_y+1.58,0),0.14,m_teal)
	# tilted rounded dish facing up/forward (+X)
	var dg:Node3D=G.group(gd,Vector3(0,roof_y+1.82,0));dg.rotation.z=-0.95
	var cm:=CylinderMesh.new();cm.top_radius=0.72;cm.bottom_radius=0.16;cm.height=0.30;cm.radial_segments=18
	var mi:=MeshInstance3D.new();mi.mesh=cm;mi.material_override=m_steel;dg.add_child(mi)
	_torus(dg,Vector3(0,0.15,0),Vector3.UP,0.72,0.05,m_teal)
	_tube(dg,Vector3(0,0.10,0),Vector3(0,0.62,0),0.035,m_teal,8)
	_ball(dg,Vector3(0,0.66,0),0.09,m_glow)
	_tube(gd,Vector3(0,roof_y+1.40,0),Vector3(0.28,roof_y+1.70,0),0.04,m_teal,8)

static func _clinic_solar_panel(g:Node3D,pos:Vector3,roof_y:float,m_teal:Material,m_panel:Material)->void:
	var a=-0.26
	var pg:Node3D=G.group(g,Vector3(pos.x,roof_y,pos.z));pg.rotation.z=a
	var py=0.50
	_mats(pg,Vector3(0,py,0),Vector3(2.4,0.09,1.55),m_panel)
	for sz in [-0.78,0.78]:
		_tube(pg,Vector3(-1.22,py+0.06,sz),Vector3(1.22,py+0.06,sz),0.055,m_teal,8)
	for sx in [-1.22,1.22]:
		_tube(pg,Vector3(sx,py+0.06,-0.78),Vector3(sx,py+0.06,0.78),0.055,m_teal,8)
	for sx in [-0.42,0.42]:
		_mats(pg,Vector3(sx,py+0.07,0),Vector3(0.035,0.02,1.42),PB.metal("7f9896",0.45,0.5))
	# four connected support legs from the roof up to the tilted panel underside
	for sx in [-0.95,0.95]:
		for sz in [-0.60,0.60]:
			var ly=py-0.08
			var tx=pos.x+cos(a)*sx - sin(a)*ly
			var ty=roof_y+sin(a)*sx + cos(a)*ly
			var bx=pos.x+sx*0.82
			_tube(g,Vector3(bx,roof_y+0.02,pos.z+sz),Vector3(tx,ty,pos.z+sz),0.045,m_teal,7)
			_ball(g,Vector3(tx,ty,pos.z+sz),0.06,m_teal)
	# conduit from panel side to roof power box
	_tube(g,Vector3(pos.x+1.18,roof_y+0.22,pos.z-0.25),Vector3(-1.5,roof_y+0.20,pos.z+0.75),0.035,m_teal,7)

static func _build_clinic(map:Node3D,t:Dictionary,cx:float,cz:float,w:float,d:float,spec:Dictionary,front:float)->Node3D:
	var ty=float(t.y)
	var g:Node3D=G.group(map,Vector3(cx,ty,cz))
	if front<0.0:g.rotation.y=PI
	g.name="Bld_clinic_bespoke"
	var plinth=0.58
	var H=4.55
	var eave=plinth+H
	var hx0=-w*0.5+1.0      # -15
	var hx1=w*0.5-5.0       # +11
	var hz0=-d*0.5+4.0      # -7
	var hz1=d*0.5-4.0       # +7
	var wall_col="f1f3e8";var mint="8fb8a8";var teal_col="3f6d6b";var roof_col="5f938c";var coral="e8744f"
	var m_wall=PB.plaster(wall_col,0.22)
	var m_mint=PB.plaster(mint,0.24)
	var m_stone=PB.stone("c7c0af",0.45)
	var m_teal=PB.metal("c6cfd3",0.55,0.82)  # silver metal replaces dark green trims & structures (roof stays dark teal)
	var m_steel=PB.metal("d3ded8",0.55,0.5)
	var m_gold=PB.metal("c9a45a",0.55,0.85)
	var m_roof=PB.roof(roof_col,0.15)
	var m_glass=Glass.material("window")
	var m_planks=PB.planks("b98b5f",0.42)
	var m_dark=_flatmat("1f2f38",0.30,0.06)
	var m_panel=_flatmat("24505b",0.22,0.35)
	var m_coral=_flatmat(coral,0.5,0.15)
	var m_glow=_emissive("4fe0cb",1.05,"8ff2e2")
	var m_glow_soft=_emissive("86e2d2",0.34,"aeeade")
	var m_coral_glow=_emissive("ff5a2c",1.25,"ff5a2c")

	# ---------------- plinths / floor slabs ----------------
	var hall_cx=(hx0+hx1)*0.5;var hall_w=hx1-hx0;var hall_d=hz1-hz0
	_mats(g,Vector3(hall_cx,(plinth-0.15)*0.5,0),Vector3(hall_w+0.55,plinth+0.15,hall_d+0.55),m_stone)
	# lab wing (north/local -Z side) plinth
	var lab_x0=-13.5;var lab_x1=7.4;var lab_z0=-d*0.5+0.1;var lab_z1=hz0-0.05
	var lab_cx=(lab_x0+lab_x1)*0.5;var lab_cz=(lab_z0+lab_z1)*0.5
	_mats(g,Vector3(lab_cx,(plinth-0.12)*0.5,lab_cz),Vector3(lab_x1-lab_x0+0.55,plinth+0.12,lab_z1-lab_z0+0.55),m_stone)
	# greenhouse wing (south/local +Z side) slab
	var gh_x0=-13.5;var gh_x1=8.5;var gh_z0=hz1+0.05;var gh_z1=d*0.5-0.05
	var gh_cx=(gh_x0+gh_x1)*0.5
	_mats(g,Vector3(gh_cx,(plinth-0.12)*0.5,(gh_z0+gh_z1)*0.5),Vector3(gh_x1-gh_x0+0.55,plinth+0.12,gh_z1-gh_z0+0.55),m_stone)

	# ---------------- main hall body ----------------
	_mats(g,Vector3(hall_cx,plinth+H*0.5,0),Vector3(hall_w,H,hall_d),m_wall)
	# stone wainscot band around hall front/back/sides + teal metal cap tube
	_mats(g,Vector3(hx1+0.035,plinth+0.34,0),Vector3(0.08,0.62,hall_d-0.25),PB.stone("d3ccbc",0.48))
	_mats(g,Vector3(hx0-0.035,plinth+0.34,0),Vector3(0.08,0.62,hall_d-0.25),PB.stone("d3ccbc",0.48))
	_mats(g,Vector3(hall_cx,plinth+0.34,hz1+0.035),Vector3(hall_w-0.25,0.62,0.08),PB.stone("d3ccbc",0.48))
	_mats(g,Vector3(hall_cx,plinth+0.34,hz0-0.035),Vector3(hall_w-0.25,0.62,0.08),PB.stone("d3ccbc",0.48))
	for sgn in [1.0,-1.0]:
		var xx=hx1+0.09 if sgn>0 else hx0-0.09
		_tube(g,Vector3(xx,plinth+0.68,-hall_d*.5+0.35),Vector3(xx,plinth+0.68,hall_d*.5-0.35),0.065,m_teal)
	# mint + coral horizontal bands
	for yy in [plinth+3.05]:
		_mats(g,Vector3(hx1+0.045,yy,0),Vector3(0.07,0.42,hall_d-0.4),m_mint)
		_mats(g,Vector3(hx0-0.045,yy,0),Vector3(0.07,0.42,hall_d-0.4),m_mint)
		_mats(g,Vector3(hall_cx,yy,hz1+0.045),Vector3(hall_w-0.4,0.42,0.07),m_mint)
		_mats(g,Vector3(hall_cx,yy,hz0-0.045),Vector3(hall_w-0.4,0.42,0.07),m_mint)
		_tube(g,Vector3(hx1+0.10,yy, -hall_d*.5+0.3),Vector3(hx1+0.10,yy,hall_d*.5-0.3),0.04,m_coral_glow,8)
	# chunky teal metal corner columns & belts on hall
	for sx in [hx0,hx1]:
		for sz in [hz0,hz1]:
			_mcyl(g,Vector3(sx,(plinth+eave)*0.5,sz),0.30,eave-plinth+0.1,m_teal,Vector3.ZERO,14)
			_mcyl(g,Vector3(sx,plinth+0.20,sz),0.38,0.26,m_teal,Vector3.ZERO,14)
			_mcyl(g,Vector3(sx,eave-0.18,sz),0.38,0.24,m_gold,Vector3.ZERO,14)
			_ball(g,Vector3(sx,eave+0.12,sz),0.28,m_teal)
	# eave belt tubes
	_tube(g,Vector3(hx0,eave-0.05,hz1+0.12),Vector3(hx1,eave-0.05,hz1+0.12),0.085,m_teal)
	_tube(g,Vector3(hx0,eave-0.05,hz0-0.12),Vector3(hx1,eave-0.05,hz0-0.12),0.085,m_teal)

	# ---------------- big barrel-vault roof + glowing arch medallion face ----------------
	var r_x0=hx0-0.45;var r_x1=hx1+0.45;var r_z0=hz0-0.32;var r_z1=hz1+0.32
	var roof_rise=2.55
	_clinic_barrel_roof(g,r_x0,r_x1,r_z0,r_z1,eave,roof_rise,m_roof,m_teal,m_glow)
	var half_span=(r_z1-r_z0)*0.5
	var zc=(r_z0+r_z1)*0.5
	# dark backing arch panel, glowing frosted arch panel, gold/teal frames & mullions, big glowing cross medallion
	var ax=r_x1+0.06
	_arch_panel(g,ax,zc-half_span+0.22,zc+half_span-0.22,eave+0.06,half_span,roof_rise,eave,0.30,m_dark)
	_arch_panel(g,ax+0.035,zc-half_span+0.75,zc+half_span-0.75,eave+0.32,half_span,roof_rise,eave,0.62,m_glow_soft)
	# outer arch frame follows roof curve (base eave, half_span, rise) slightly proud
	for i in 20:
		var za=lerpf(zc-half_span,zc+half_span,float(i)/20.0);var zb=lerpf(zc-half_span,zc+half_span,float(i+1)/20.0)
		var ya=eave+roof_rise*(1.0-pow((za-zc)/half_span,2.0));var yb=eave+roof_rise*(1.0-pow((zb-zc)/half_span,2.0))
		_tube(g,Vector3(ax+0.12,ya+0.10,za),Vector3(ax+0.12,yb+0.10,zb),0.13,m_teal,8)
		_tube(g,Vector3(ax+0.14,ya+0.10,za),Vector3(ax+0.14,yb+0.10,zb),0.045,m_gold,7)
	_tube(g,Vector3(ax+0.12,eave+0.06,zc-half_span+0.2),Vector3(ax+0.12,eave+0.06,zc+half_span-0.2),0.10,m_teal,10)
	# window mullions across the glowing arch
	for mz in [-4.6,-2.7,-0.9,0.9,2.7,4.6]:
		var top_y=eave+roof_rise*(1.0-pow(mz/half_span,2.0))-0.72
		_tube(g,Vector3(ax+0.095,eave+0.34,zc+mz),Vector3(ax+0.095,maxf(top_y,eave+0.42),zc+mz),0.055,m_teal,8)
	for my in [eave+0.95,eave+1.60]:
		_tube(g,Vector3(ax+0.095,my,zc-half_span+0.85),Vector3(ax+0.095,my,zc+half_span-0.85),0.055,m_teal,8)
	# big medallion disc + gold ring + glowing coral cross
	var mcx=ax+0.17;var mcy=eave+1.32;var mcz=zc
	_cyl_disc(g,Vector3(mcx,mcy,mcz),Vector3(1,0,0),1.04,0.12,_flatmat("f6f2e4",0.35,0.0))
	_torus(g,Vector3(mcx+0.07,mcy,mcz),Vector3(1,0,0),1.04,0.10,m_gold)
	_torus(g,Vector3(mcx+0.08,mcy,mcz),Vector3(1,0,0),0.86,0.035,m_teal)
	var cx_x=mcx+0.17
	_tube(g,Vector3(cx_x,mcy-0.66,mcz),Vector3(cx_x,mcy+0.66,mcz),0.20,m_coral_glow,10)
	_ball(g,Vector3(cx_x,mcy-0.68,mcz),0.20,m_coral_glow)
	_ball(g,Vector3(cx_x,mcy+0.68,mcz),0.20,m_coral_glow)
	_tube(g,Vector3(cx_x,mcy,mcz-0.48),Vector3(cx_x,mcy,mcz+0.48),0.20,m_coral_glow,10)
	_ball(g,Vector3(cx_x,mcy,mcz-0.50),0.20,m_coral_glow)
	_ball(g,Vector3(cx_x,mcy,mcz+0.50),0.20,m_coral_glow)

	# front wall capsule windows & entrance portal/visor/sign/steps
	var z_ent=zc+0.65
	_clinic_capsule_window(g,"x",1.0,hx1,zc-3.95,plinth+1.82,2.25,0.62,m_teal,m_glass)
	_clinic_capsule_window(g,"x",1.0,hx1,zc+4.35,plinth+1.82,1.85,0.62,m_teal,m_glass)
	# portal recess + glowing interior backing + sliding doors
	_wbox(g,"x",1.0,hx1,z_ent,plinth+1.28,0.02,3.15,2.55,0.08,m_dark)
	# glass vestibule interior: dark recessed lobby + real glass sliding doors + glass transom
	_wbox(g,"x",1.0,hx1,z_ent,plinth+1.24,0.045,2.90,2.30,0.03,_flatmat("17262e",0.28,0.08))
	_wbox(g,"x",1.0,hx1,z_ent,plinth+2.27,0.085,2.72,0.22,0.03,m_glass)
	_tube(g,Vector3(hx1+0.12,plinth+2.35,z_ent-1.28),Vector3(hx1+0.12,plinth+2.35,z_ent+1.28),0.025,m_glow,6)
	for side in [-1.0,1.0]:
		var dz=z_ent+side*0.68
		_wbox(g,"x",1.0,hx1,dz,plinth+1.20,0.09,1.34,2.28,0.04,m_glass)
		var fc=Vector3(hx1+0.14,plinth+1.20,dz)
		_frame_rounded(g,fc,Vector3(0,0,1),Vector3.UP,0.70,1.15,0.24,0.045,m_teal)
		_tube(g,Vector3(hx1+0.17,plinth+0.84,dz-side*0.42),Vector3(hx1+0.17,plinth+1.56,dz-side*0.42),0.04,m_gold,8)
		# diagonal glass sheen highlight strip
		_tube(g,Vector3(hx1+0.185,plinth+1.95,dz-0.30),Vector3(hx1+0.185,plinth+1.38,dz+0.30),0.022,_emissive("cfe8ee",0.16,"e6f3f6"),6)
	# sliding door header + 24H label + threshold
	_mats(g,Vector3(hx1+0.13,plinth+2.48,z_ent),Vector3(0.08,0.26,3.0),m_teal)
	_tube(g,Vector3(hx1+0.20,plinth+2.42,z_ent-1.35),Vector3(hx1+0.20,plinth+2.42,z_ent+1.35),0.025,m_glow,6)
	_tube(g,Vector3(hx1+0.22,plinth+0.04,z_ent-1.45),Vector3(hx1+0.22,plinth+0.04,z_ent+1.45),0.055,m_teal,8)
	var l24:Label3D=G.sign_text(g,Vector3(hx1+0.19,plinth+2.48,z_ent),"24H","d8fff5",0.20,PI*0.5)
	l24.outline_size=3;l24.outline_modulate=Color("1c3f3f")
	# small glowing cross on left door panel
	_tube(g,Vector3(hx1+0.245,plinth+1.05,z_ent-0.70),Vector3(hx1+0.245,plinth+1.38,z_ent-0.70),0.045,m_coral_glow,7)
	_tube(g,Vector3(hx1+0.245,plinth+1.22,z_ent-0.84),Vector3(hx1+0.245,plinth+1.22,z_ent-0.56),0.045,m_coral_glow,7)
	# big rounded portal frame (large corner radius)
	_frame_rounded(g,Vector3(hx1+0.15,plinth+1.30,z_ent),Vector3(0,0,1),Vector3.UP,1.86,1.56,0.62,0.125,m_teal)
	_frame_rounded(g,Vector3(hx1+0.20,plinth+1.30,z_ent),Vector3(0,0,1),Vector3.UP,1.70,1.40,0.52,0.035,m_gold)
	# curved visor canopy + glowing underside strip
	_curved_canopy(g,1.0,hx1,z_ent,6.1,plinth+3.75,"7fc9b7",m_teal,0.96,0.55)
	_tube(g,Vector3(hx1+0.78,plinth+2.86,z_ent-2.55),Vector3(hx1+0.78,plinth+2.86,z_ent+2.55),0.04,m_glow,7)
	# signboard: dark teal plate, rounded gold frame, CN + EN labels + glowing cross icon
	var sy=eave-0.44;var sw=9.4
	_mats(g,Vector3(hx1+0.17,sy,z_ent),Vector3(0.14,0.84,sw),PB.metal("8b9ba2",0.55,0.82))
	_frame_rounded(g,Vector3(hx1+0.25,sy,z_ent),Vector3(0,0,1),Vector3.UP,sw*0.5+0.10,0.52,0.32,0.085,m_gold)
	var lcn:Label3D=G.sign_text(g,Vector3(hx1+0.27,sy+0.13,z_ent+0.42),"湖畔诊所 · 护林站","173038",0.58,PI*0.5)
	lcn.outline_size=3;lcn.outline_modulate=Color("eef4f4")
	var len_:Label3D=G.sign_text(g,Vector3(hx1+0.27,sy-0.23,z_ent+0.42),"LAKESIDE CLINIC · RANGER POST","2f5c66",0.22,PI*0.5)
	len_.outline_size=2;len_.outline_modulate=Color("eef4f4")
	# sign cross icon
	var icx=hx1+0.27;var icy=sy;var icz=z_ent-3.85
	_ball(g,Vector3(icx,icy,icz),0.30,m_gold)
	_cyl_disc(g,Vector3(icx+0.02,icy,icz),Vector3(1,0,0),0.25,0.06,_flatmat("f6f2e4",0.35,0.0))
	_tube(g,Vector3(icx+0.07,icy-0.17,icz),Vector3(icx+0.07,icy+0.17,icz),0.055,m_coral_glow,7)
	_tube(g,Vector3(icx+0.07,icy,icz-0.12),Vector3(icx+0.07,icy,icz+0.12),0.055,m_coral_glow,7)
	# landing, 3 rounded steps + coral/teal nosings + loop handrails
	var land_top=plinth
	_mats(g,Vector3(hx1+1.05,plinth*0.5,z_ent),Vector3(2.1,plinth,5.3),m_stone)
	_tube(g,Vector3(hx1+2.10,land_top+0.03,z_ent-2.65),Vector3(hx1+2.10,land_top+0.03,z_ent+2.65),0.08,m_teal)
	for k in 3:
		var sh=plinth*(3.0-float(k))/3.0
		var sx=hx1+2.10+0.42+float(k)*0.42
		_mats(g,Vector3(sx,sh*0.5-0.03,z_ent),Vector3(0.44,sh+0.02,5.2),PB.stone("d5cebd",0.48))
		_tube(g,Vector3(sx+0.20,sh-0.02,z_ent-2.55),Vector3(sx+0.20,sh-0.02,z_ent+2.55),0.045,m_teal if k%2==0 else m_coral,7)
	# loop handrails at both sides of steps
	for hs in [-1.0,1.0]:
		var hz=z_ent+hs*2.48
		var p0=Vector3(hx1+0.55,land_top+0.92,hz)
		var p1=Vector3(hx1+3.45,0.92,hz)
		_mcyl(g,Vector3(hx1+0.65,land_top+0.50,hz),0.06,1.0,m_teal,Vector3.ZERO,9)
		_mcyl(g,Vector3(hx1+3.15,0.55,hz),0.06,1.1,m_teal,Vector3.ZERO,9)
		_tube(g,Vector3(hx1+0.55,land_top+0.96,hz),Vector3(hx1+3.45,0.96,hz),0.055,m_teal,9)
		_ball(g,Vector3(hx1+0.55,land_top+0.96,hz),0.085,m_gold)
		_ball(g,Vector3(hx1+3.45,0.96,hz),0.085,m_gold)
		# mid rail
		_tube(g,Vector3(hx1+0.75,land_top+0.56,hz),Vector3(hx1+3.25,0.56,hz),0.035,m_teal,7)
	# info kiosk totem beside steps (rounded pylon + glowing screen)
	var kp=Vector3(hx1+2.25,0.0,z_ent+3.25)
	_mcyl(g,kp+Vector3(0,0.10,0),0.28,0.20,m_stone,Vector3.ZERO,14)
	_mcyl(g,kp+Vector3(0,0.98,0),0.18,1.65,m_teal,Vector3.ZERO,14)
	_ball(g,kp+Vector3(0,1.84,0),0.20,m_teal)
	_mats(g,Vector3(hx1+2.25,1.18,z_ent+3.25+0.16),Vector3(0.26,0.62,0.06),m_glow_soft)
	_frame_rounded(g,Vector3(hx1+2.25,1.18,z_ent+3.25+0.20),Vector3(1,0,0),Vector3.UP,0.17,0.36,0.12,0.035,m_gold)
	# round tub planters flanking steps
	for ps in [-1.0,1.0]:
		var pp=Vector3(hx1+1.55,0.0,z_ent+ps*3.55)
		_mcyl(g,pp+Vector3(0,0.30,0),0.46,0.60,m_planks,Vector3.ZERO,14)
		_mcyl(g,pp+Vector3(0,0.56,0),0.50,0.12,m_teal,Vector3.ZERO,14)
		_torus(g,pp+Vector3(0,0.64,0),Vector3.UP,0.50,0.04,m_gold)
		for k in 3:
			var a=float(k)*2.094+ps
			_oval(g,pp+Vector3(cos(a)*0.24,0.80,sin(a)*0.24),Vector3(0.52,0.48,0.52),"5f9a4e" if k%2==0 else "4f8a45")
		_oval(g,pp+Vector3(0,0.98,0),Vector3(0.28,0.26,0.28),"f0b64d" if ps<0 else "e66b57")

	# ---------------- corner glass rotunda tower (healing pod) + beacon ----------------
	var rx=hx1-0.50;var rz=hz0-1.55;var rr=2.35;var rbase=plinth+0.12
	_mcyl(g,Vector3(rx,(plinth+0.06)*0.5,rz),rr+0.28,plinth+0.16,m_stone,Vector3.ZERO,24)
	_mcyl(g,Vector3(rx,plinth+0.10,rz),rr+0.32,0.14,m_teal,Vector3.ZERO,24)
	# inner dark-green backdrop & glowing vertical energy strips
	_mcyl(g,Vector3(rx,plinth+1.70,rz),rr-0.55,3.05,_emissive("8fc7d6",0.42,"a9d7e4"),Vector3.ZERO,20)
	for k in 6:
		var a=float(k)*TAU/6.0+0.3
		var px=rx+cos(a)*(rr-0.36);var pz=rz+sin(a)*(rr-0.36)
		_tube(g,Vector3(px,plinth+0.45,pz),Vector3(px,plinth+2.95,pz),0.035,m_glow,6)
	# outer glass shell (transparent cylinder) + teal mullions & rings
	_mcyl(g,Vector3(rx,plinth+1.70,rz),rr-0.16,3.0,m_glass,Vector3.ZERO,28)
	for k in 10:
		var a=float(k)*TAU/10.0
		var px=rx+cos(a)*(rr-0.08);var pz=rz+sin(a)*(rr-0.08)
		_tube(g,Vector3(px,plinth+0.24,pz),Vector3(px,plinth+3.18,pz),0.065,m_teal,8)
	for hy in [plinth+0.22,plinth+1.68,plinth+3.14]:
		_torus(g,Vector3(rx,hy,rz),Vector3.UP,rr-0.08,0.09,m_teal)
	_torus(g,Vector3(rx,plinth+1.68,rz),Vector3.UP,rr-0.02,0.025,m_glow)
	# top cap / dome + beacon mast + antenna
	var cap_y=plinth+3.34
	_mcyl(g,Vector3(rx,cap_y,rz),rr+0.12,0.30,PB.plaster("eef2e6",0.35),Vector3.ZERO,24)
	_torus(g,Vector3(rx,cap_y+0.16,rz),Vector3.UP,rr+0.10,0.085,m_teal)
	_moval(g,Vector3(rx,cap_y+0.28,rz),Vector3(rr*2.02,1.55,rr*2.02),PB.plaster("6fa99a",0.35))
	_torus(g,Vector3(rx,cap_y+0.34,rz),Vector3.UP,rr*0.72,0.07,m_teal)
	_tube(g,Vector3(rx,cap_y+0.70,rz),Vector3(rx,cap_y+1.90,rz),0.055,m_steel,9)
	_ball(g,Vector3(rx,cap_y+1.24,rz),0.22,m_glow_soft)
	_torus(g,Vector3(rx,cap_y+1.24,rz),Vector3.UP,0.30,0.035,m_glow)
	_torus(g,Vector3(rx,cap_y+1.24,rz),Vector3(0,0,1),0.36,0.03,m_gold)
	_ball(g,Vector3(rx,cap_y+1.96,rz),0.11,m_gold)
	# cross round sign mounted on tower front (+X)
	var crx=rx+rr-0.02;var cry=plinth+1.75;var crz=rz
	_cyl_disc(g,Vector3(crx,cry,crz),Vector3(1,0,0),0.66,0.10,_flatmat("f6f2e4",0.35,0.0))
	_torus(g,Vector3(crx+0.07,cry,crz),Vector3(1,0,0),0.66,0.085,m_gold)
	_tube(g,Vector3(crx+0.15,cry-0.36,crz),Vector3(crx+0.15,cry+0.36,crz),0.14,m_coral_glow,9)
	_tube(g,Vector3(crx+0.15,cry,crz-0.26),Vector3(crx+0.15,cry,crz+0.26),0.14,m_coral_glow,9)

	# ---------------- lab wing (north side): walls, capsule windows, flat roof + tech gear ----------------
	var lab_h=2.85;var lab_eave=plinth+lab_h
	_mats(g,Vector3(lab_cx,plinth+lab_h*0.5,lab_cz),Vector3(lab_x1-lab_x0,lab_h,lab_z1-lab_z0),m_wall)
	# mint band & stone wainscot on lab wing
	_mats(g,Vector3(lab_cx,plinth+0.30,lab_z0-0.035),Vector3(lab_x1-lab_x0-0.3,0.55,0.07),PB.stone("d3ccbc",0.48))
	_mats(g,Vector3(lab_cx,plinth+2.15,lab_z0-0.04),Vector3(lab_x1-lab_x0-0.3,0.34,0.07),m_mint)
	_mats(g,Vector3(lab_x1+0.035,plinth+2.15,lab_cz),Vector3(0.07,0.34,lab_z1-lab_z0-0.3),m_mint)
	# corner columns
	for sx in [lab_x0,lab_x1]:
		for sz in [lab_z0,lab_z1]:
			_mcyl(g,Vector3(sx,(plinth+lab_eave)*0.5,sz),0.23,lab_h+0.06,m_teal,Vector3.ZERO,12)
			_mcyl(g,Vector3(sx,lab_eave-0.10,sz),0.29,0.18,m_gold,Vector3.ZERO,12)
	# capsule windows on lab wing outer wall (-Z) and front (+X)
	_clinic_capsule_window(g,"z",-1.0,abs(lab_z0),-9.0,plinth+1.42,2.55,0.52,m_teal,m_glass)
	_clinic_capsule_window(g,"z",-1.0,abs(lab_z0),-3.5,plinth+1.42,2.55,0.52,m_teal,m_glass)
	_clinic_capsule_window(g,"z",-1.0,abs(lab_z0),2.0,plinth+1.42,2.55,0.52,m_teal,m_glass)
	_clinic_capsule_window(g,"x",1.0,lab_x1,lab_cz,plinth+1.40,1.65,0.50,m_teal,m_glass)
	# flat rounded roof slab + rolled metal cornice tubes + ball corners
	var lab_roof_y=lab_eave+0.12
	_mats(g,Vector3(lab_cx,lab_eave+0.08,lab_cz),Vector3(lab_x1-lab_x0+0.55,0.22,lab_z1-lab_z0+0.55),m_roof)
	var lr_x0=lab_x0-0.32;var lr_x1=lab_x1+0.32;var lr_z0=lab_z0-0.34;var lr_z1=lab_z1+0.34
	_tube(g,Vector3(lr_x0,lab_roof_y,lr_z0),Vector3(lr_x1,lab_roof_y,lr_z0),0.085,m_teal,10)
	_tube(g,Vector3(lr_x0,lab_roof_y,lr_z1),Vector3(lr_x1,lab_roof_y,lr_z1),0.085,m_teal,10)
	_tube(g,Vector3(lr_x0,lab_roof_y,lr_z0),Vector3(lr_x0,lab_roof_y,lr_z1),0.085,m_teal,10)
	_tube(g,Vector3(lr_x1,lab_roof_y,lr_z0),Vector3(lr_x1,lab_roof_y,lr_z1),0.085,m_teal,10)
	for sx in [lr_x0,lr_x1]:
		for sz in [lr_z0,lr_z1]:_ball(g,Vector3(sx,lab_roof_y,sz),0.12,m_gold)
	# solar panels
	_clinic_solar_panel(g,Vector3(-8.3,0,lab_cz),lab_roof_y,m_teal,m_panel)
	_clinic_solar_panel(g,Vector3(-4.9,0,lab_cz),lab_roof_y,m_teal,m_panel)
	# power box + conduit tubes to drone pad & down wall
	_mats(g,Vector3(-1.5,lab_roof_y+0.28,lab_cz+0.85),Vector3(1.35,0.56,0.62),m_teal)
	_tube(g,Vector3(-0.85,lab_roof_y+0.30,lab_cz+0.85),Vector3(3.2,lab_roof_y+0.30,lab_cz+0.85),0.045,m_teal,8)
	_tube(g,Vector3(3.2,lab_roof_y+0.30,lab_cz+0.85),Vector3(3.2,lab_roof_y+0.12,lab_cz+0.85),0.045,m_teal,8)
	_ball(g,Vector3(3.2,lab_roof_y+0.10,lab_cz+0.85),0.08,m_glow)
	# comms dish
	_clinic_comm_dish(g,Vector3(-11.2,0,lab_cz),lab_roof_y,m_steel,m_teal,m_glow)
	# drone pad + drone (attached)
	var pad_pos=Vector3(3.2,0,lab_cz)
	_mcyl(g,Vector3(pad_pos.x,lab_roof_y+0.05,pad_pos.z),1.55,0.12,_flatmat("dfe5dd",0.45,0.15),Vector3.ZERO,24)
	_torus(g,Vector3(pad_pos.x,lab_roof_y+0.12,pad_pos.z),Vector3.UP,1.50,0.085,m_teal)
	_torus(g,Vector3(pad_pos.x,lab_roof_y+0.13,pad_pos.z),Vector3.UP,1.10,0.035,m_glow)
	# glowing cross landing mark
	_tube(g,Vector3(pad_pos.x-0.52,lab_roof_y+0.14,pad_pos.z),Vector3(pad_pos.x+0.52,lab_roof_y+0.14,pad_pos.z),0.045,m_glow,6)
	_tube(g,Vector3(pad_pos.x,lab_roof_y+0.14,pad_pos.z-0.52),Vector3(pad_pos.x,lab_roof_y+0.14,pad_pos.z+0.52),0.045,m_glow,6)
	_clinic_med_drone(g,pad_pos,lab_roof_y+0.12,m_teal,m_coral_glow)

	# ---------------- greenhouse wing (south side) ----------------
	var gh_y_back=plinth+2.68;var gh_y_front=2.12
	_clinic_greenhouse(g,gh_x0+0.2,gh_x1-0.25,gh_z0-0.05,gh_z1+0.05,gh_y_back,gh_y_front,plinth,m_teal,m_glow)
	# low white back wall/cornice tying greenhouse to main hall
	_mats(g,Vector3(gh_cx,plinth+0.30,gh_z0+0.05),Vector3(gh_x1-gh_x0-0.4,0.55,0.10),m_stone)

	# ---------------- rear wall windows, energy tanks & pipes ----------------
	_clinic_capsule_window(g,"x",-1.0,abs(hx0),-3.4,plinth+2.55,2.5,0.52,m_teal,m_glass)
	_clinic_capsule_window(g,"x",-1.0,abs(hx0),0.0,plinth+2.55,2.5,0.52,m_teal,m_glass)
	_clinic_capsule_window(g,"x",-1.0,abs(hx0),3.4,plinth+2.55,2.5,0.52,m_teal,m_glass)
	for tz in [-5.5,5.5]:
		var tx=hx0-0.22;var ty0=plinth
		_mcyl(g,Vector3(tx,ty0+0.92,tz),0.40,1.72,PB.metal("e4ebe5",0.5,0.35),Vector3.ZERO,16)
		for by in [ty0+0.30,ty0+0.92,ty0+1.54]:
			_torus(g,Vector3(tx,by,tz),Vector3.UP,0.40,0.055,m_teal)
		_moval(g,Vector3(tx,ty0+1.78,tz),Vector3(0.84,0.52,0.84),PB.metal("8fd8cc",0.5,0.45))
		_tube(g,Vector3(tx+0.22,ty0+0.95,tz),Vector3(tx+0.22,ty0+1.32,tz),0.045,m_glow,6)
		# connected pipe from tank into wall
		_ball(g,Vector3(tx+0.26,ty0+1.34,tz),0.10,m_gold)
		_tube(g,Vector3(tx+0.24,ty0+1.34,tz),Vector3(hx0+0.02,ty0+1.34,tz),0.06,m_teal,8)
	# main roof beacon/antenna near rear ridge
	var ant_x=hx0+2.2;var ant_z=0.0
	var roof_y_at=eave+roof_rise*(1.0-pow(0.0,2.0))
	_mcyl(g,Vector3(ant_x,roof_y_at+0.02,ant_z),0.20,0.24,m_teal,Vector3.ZERO,12)
	_tube(g,Vector3(ant_x,roof_y_at+0.10,ant_z),Vector3(ant_x,roof_y_at+1.55,ant_z),0.055,m_steel,9)
	_ball(g,Vector3(ant_x,roof_y_at+1.25,ant_z),0.16,m_glow)
	_torus(g,Vector3(ant_x,roof_y_at+1.25,ant_z),Vector3.UP,0.26,0.03,m_glow)
	_torus(g,Vector3(ant_x,roof_y_at+1.25,ant_z),Vector3(0,0,1),0.32,0.028,m_gold)
	_ball(g,Vector3(ant_x,roof_y_at+1.61,ant_z),0.10,m_gold)
	# slim service door on rear wall + pipes
	_wbox(g,"x",-1.0,abs(hx0),-5.9,plinth+1.05,0.06,1.0,2.05,0.10,_flatmat("2e5b58",0.42,0.2))
	_frame_rounded(g,Vector3(hx0-0.12,plinth+1.10,-5.9),Vector3(0,0,1),Vector3.UP,0.58,1.08,0.22,0.06,m_teal)
	# vertical conduit pipe on front-right wall near sign & glow bands
	_tube(g,Vector3(hx1+0.30,plinth+0.52,hz0+0.6),Vector3(hx1+0.30,eave-0.35,hz0+0.6),0.06,m_teal,8)
	for cyi in [plinth+1.0,plinth+2.0,plinth+3.0]:
		_mcyl(g,Vector3(hx1+0.30,cyi,hz0+0.6),0.085,0.10,m_gold,Vector3.ZERO,10)

	# ---------------- collision ----------------
	var minx=hx0-0.45;var maxx=rx+rr+0.05;var minz=-d*0.5-0.05;var maxz=d*0.5+0.05
	var col_h=eave+roof_rise+1.0
	var body:=StaticBody3D.new();body.name="BldBody";body.collision_layer=32;body.collision_mask=0;g.add_child(body)
	var cs:=CollisionShape3D.new();var bs:=BoxShape3D.new()
	bs.size=Vector3(maxx-minx,col_h,maxz-minz);cs.shape=bs;body.add_child(cs)
	cs.position=Vector3((minx+maxx)*0.5,col_h*0.5,(minz+maxz)*0.5)
	return g

static func PB_oval_col(hex:String)->StandardMaterial3D:
	return PB.plaster(hex,0.35)


# ---------------- props ----------------
static func _props_cluster(g:Node3D,front:float,wallhalf:float,door_z:float,d:float,rng,rustic:bool)->void:
	var side=-1.0 if door_z<0.0 else 1.0
	var pz=clampf(door_z+side*2.3,-d*.5+0.9,d*.5-0.9)
	var px=front*(wallhalf+0.95)
	# round metal planter tub + 3 big blooms
	_mcyl(g,Vector3(px,0.30,pz),0.44,0.60,_flatmat("9a6d45",0.65,0.0),Vector3.ZERO,12)
	_mcyl(g,Vector3(px,0.64,pz),0.48,0.08,PB.metal("b58a52",0.55,0.7),Vector3.ZERO,12)
	for k in 3:
		_oval(g,Vector3(px,0.80,pz-0.28+float(k)*0.28),Vector3(0.30,0.26,0.30),"f1b64f" if k%2==0 else "e66d57")
	# barrel / crate in rounded style
	var pz2=clampf(door_z-side*2.4,-d*.5+0.8,d*.5-0.8)
	if rustic:
		_mcyl(g,Vector3(px,0.52,pz2),0.33,1.04,_flatmat("3f8f8a",0.55,0.25),Vector3.ZERO,12)
		_mcyl(g,Vector3(px,1.04,pz2),0.35,0.07,PB.metal("b58a52",0.55,0.7),Vector3.ZERO,12)
		_mats(g,Vector3(px,0.42,pz2+side*0.88),Vector3(0.84,0.84,0.94),PB.planks("b48758",0.45))
	else:
		# round tub planter with chunky metal rim & lush blooms
		_mcyl(g,Vector3(px,0.34,pz2),0.34,0.66,PB.planks("a97b50",0.45),Vector3.ZERO,14)
		_mcyl(g,Vector3(px,0.64,pz2),0.38,0.12,PB.metal("3f6d6b",0.55,0.75),Vector3.ZERO,14)
		_torus(g,Vector3(px,0.71,pz2),Vector3.UP,0.38,0.04,PB.metal("c9a45a",0.55,0.85))
		for k in 3:
			var aa=float(k)*2.094+0.5
			_oval(g,Vector3(px+cos(aa)*0.16,0.86,pz2+sin(aa)*0.16),Vector3(0.44,0.40,0.44),"5f9a4e" if k%2==0 else "4f8a45")
		_oval(g,Vector3(px,1.02,pz2),Vector3(0.26,0.24,0.26),"f1b64f" if pz2>0 else "e66d57")
