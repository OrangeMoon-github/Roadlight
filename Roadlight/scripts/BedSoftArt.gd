extends RefCounted
## Soft, plush bed dressing for the RV single bed: replaces the hard block mattress,
## flat pillow and slab bedspread/throw with puffed superquadric cloth meshes mapped
## with tileable woven/quilted/knit albedo + normal textures and a soft-cloth shader.
const TEX="res://assets/textures/furniture/"
const SHADER=preload("res://shaders/soft_fabric.gdshader")
const HIDE_PARTS=["Mattress","MattressPiping","Pillow","PillowPiping","BedspreadTop","BedspreadSide_L","BedspreadSide_R","BedspreadFoot","BedspreadFold","ThrowLower","ThrowUpper"]
static var _mats={}

static func _mat(name:String,scale:float,nd:float,rough:float,fuzz:float)->ShaderMaterial:
	var key=name+"_%.2f"%scale
	if _mats.has(key):return _mats[key]
	var m=ShaderMaterial.new()
	m.shader=SHADER
	m.set_shader_parameter("albedo_tex",load(TEX+name+"_albedo.png"))
	m.set_shader_parameter("normal_tex",load(TEX+name+"_normal.png"))
	m.set_shader_parameter("tex_scale",scale)
	m.set_shader_parameter("normal_depth",nd)
	m.set_shader_parameter("roughness",rough)
	m.set_shader_parameter("fuzz",fuzz)
	m.set_shader_parameter("ao_strength",0.09)
	_mats[key]=m
	return m

static func _sp(a:float,e:float)->float:
	return signf(a)*pow(absf(a),e)

static func _point(sx:float,sy:float,sz:float,e1:float,e2:float,v:float,u:float,wrinkle:float,seed:float)->Vector3:
	var cv:=cos(v);var sv:=sin(v);var cu:=cos(u);var su:=sin(u)
	var x:=sx*_sp(cv,e1)*_sp(cu,e2)
	var z:=sz*_sp(cv,e1)*_sp(su,e2)
	var y:=sy*_sp(sv,e1)
	if wrinkle>0.0:
		var wx:=x/maxf(sx,0.0001);var wz:=z/maxf(sz,0.0001)
		var topf:=clampf(0.5+0.5*(y/maxf(sy,0.0001)),0.0,1.0)
		var fold:=sin(wx*4.6+seed)*0.55+sin(wz*6.7+seed*1.7+wx*2.1)*0.45+sin((wx+wz)*9.0+seed*0.7)*0.22
		y+=fold*wrinkle*(0.20+0.80*topf)
		x+=sin(wz*5.3+seed*1.3)*wrinkle*0.35*wx*topf
		z+=sin(wx*5.9+seed*0.9)*wrinkle*0.30*wz*topf
	return Vector3(x,y,z)

static func _make_cloth(sx:float,sy:float,sz:float,e1:float,e2:float,su:int,sv:int,wrinkle:float,seed:float)->ArrayMesh:
	var cols:=su+1
	var rows:=sv+1
	var pos:Array=[];pos.resize(rows*cols)
	for j in rows:
		var v:float=-PI*0.5+PI*float(j)/float(sv)
		for i in cols:
			var u:float=TAU*float(i)/float(su)
			pos[j*cols+i]=_point(sx,sy,sz,e1,e2,v,u,wrinkle,seed)
	# orientation: ensure faces point outward from origin
	var oriented:Array=[]
	var nrm:Array=[];nrm.resize(pos.size());nrm.fill(Vector3.ZERO)
	for j in sv:
		for i in su:
			var a:=j*cols+i;var b:=a+1;var c:=(j+1)*cols+i;var d:=c+1
			for raw in [[a,c,b],[b,c,d]]:
				var ia:int=raw[0];var ib:int=raw[1];var ic:int=raw[2]
				var pa:Vector3=pos[ia];var pb:Vector3=pos[ib];var pc:Vector3=pos[ic]
				var fn:=(pb-pa).cross(pc-pa)
				if fn.length_squared()<1e-12:continue
				var ctr:=(pa+pb+pc)/3.0
				if fn.dot(ctr)<0.0:
					var tmp:=ib;ib=ic;ic=tmp;fn=-fn
				oriented.append([ia,ib,ic])
				nrm[ia]=nrm[ia]+fn;nrm[ib]=nrm[ib]+fn;nrm[ic]=nrm[ic]+fn
	var normals:PackedVector3Array=[];normals.resize(pos.size())
	for k in pos.size():
		var n:Vector3=nrm[k]
		normals[k]=n.normalized() if n.length_squared()>1e-12 else Vector3.UP
	# pole caps
	for i in cols:
		normals[i]=Vector3.DOWN
		normals[sv*cols+i]=Vector3.UP
	# average normals across UV seam columns
	for j in rows:
		var a0:=j*cols;var a1:=j*cols+su
		var n0:=normals[a0];var n1:=normals[a1]
		var navg:=(n0+n1).normalized() if (n0+n1).length_squared()>1e-10 else n0
		normals[a0]=navg;normals[a1]=navg
	# verts / uv / tangents
	var arr_v:=PackedVector3Array();arr_v.resize(pos.size())
	var arr_n:=PackedVector3Array();arr_n.resize(pos.size())
	var arr_t:=PackedFloat32Array();arr_t.resize(pos.size()*4)
	var arr_uv:=PackedVector2Array();arr_uv.resize(pos.size())
	for j in rows:
		var vcoord:=float(j)/float(sv)
		for i in cols:
			var k:=j*cols+i
			arr_v[k]=pos[k];arr_n[k]=normals[k]
			arr_uv[k]=Vector2(float(i)/float(su),vcoord)
			var left:Vector3=pos[j*cols+maxi(i-1,0)] if i>0 else pos[j*cols+1]
			var right:Vector3=pos[j*cols+mini(i+1,su)] if i<cols-1 else pos[j*cols+su-1]
			var tan:=(right-left)
			if tan.length_squared()<1e-10:tan=Vector3(1,0,0)
			tan=tan.normalized()
			arr_t[k*4]=tan.x;arr_t[k*4+1]=tan.y;arr_t[k*4+2]=tan.z;arr_t[k*4+3]=1.0
	var idx:=PackedInt32Array()
	# Godot uses clockwise front faces: emit reversed winding while keeping outward normals.
	for t in oriented:
		idx.append(int(t[0]));idx.append(int(t[2]));idx.append(int(t[1]))
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=arr_v;arrays[Mesh.ARRAY_NORMAL]=arr_n
	arrays[Mesh.ARRAY_TANGENT]=arr_t;arrays[Mesh.ARRAY_TEX_UV]=arr_uv
	arrays[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func _add(parent:Node3D,name:String,mesh:ArrayMesh,mat:ShaderMaterial,pos:Vector3,rot:=Vector3.ZERO,cast:=true)->MeshInstance3D:
	var mi:=MeshInstance3D.new()
	mi.name=name;mi.mesh=mesh;mi.material_override=mat
	mi.position=pos;mi.rotation=rot
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func decorate(inst:Node3D):
	if inst.has_meta("soft_bed_done"):return
	inst.set_meta("soft_bed_done",true)
	var bed:Node3D=inst.get_node_or_null("bed")
	if bed==null:bed=inst
	for nm in HIDE_PARTS:
		var old=bed.find_child(nm,true,false) as Node3D
		if old:old.visible=false
	# mattress: rounded washed-cotton sheet pad
	var m_matt=_make_cloth(.43,.112,.955,.36,.28,40,14,.0018,0.7)
	_add(bed,"SoftMattress",m_matt,_mat("bed_sheet",2.3,.50,.93,.20),Vector3(0,.1375,.035))
	# pillow: plush oat linen cushion with soft folds, resting beside the duvet head edge
	var m_pillow=_make_cloth(.326,.074,.198,.58,.54,44,18,.0040,2.3)
	_add(bed,"SoftPillow",m_pillow,_mat("bed_pillow",2.6,.80,.94,.30),Vector3(0,.286,-.785),Vector3(0.004,0.05,0.016))
	# duvet: thick boxy-soft quilted teal blanket draping over the mattress with gentle folds
	var m_duvet=_make_cloth(.475,.088,.810,.30,.42,56,22,.0050,5.1)
	_add(bed,"SoftDuvet",m_duvet,_mat("bed_quilt",1.55,.85,.92,.26),Vector3(0,.232,.215))
	# folded cherry knit throw at the foot (two stacked soft folds)
	var m_t1=_make_cloth(.362,.030,.168,.26,.30,44,14,.0020,8.2)
	_add(bed,"SoftThrowLower",m_t1,_mat("bed_throw",2.8,.75,.95,.34),Vector3(0,.337,.760),Vector3(0,-0.02,0))
	var m_t2=_make_cloth(.340,.025,.134,.27,.32,40,12,.0024,9.4)
	_add(bed,"SoftThrowUpper",m_t2,_mat("bed_throw",2.8,.75,.95,.34),Vector3(0,.374,.776),Vector3(0,0.03,0))
