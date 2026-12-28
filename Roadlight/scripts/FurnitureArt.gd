extends RefCounted
## Procedural furniture models authored around each definition's local bounding
## box (X width, Y height, Z depth, centre at origin).
const G=preload("res://scripts/Geo.gd")
const BedSoftArt=preload("res://scripts/BedSoftArt.gd")

static func build(k:int,parent:Node3D,d:Dictionary,normal:=Vector3.ZERO):
	var s:Vector3=d.size
	var hx=s.x*.5
	var hy=s.y*.5
	var hz=s.z*.5
	var c=d.get("color","c58750")
	# Optional external model drop-in. The PackedScene must be authored in the
	# same canonical local bounds (X width, Y height, Z depth, centred at origin).
	# Dynamic node names: Light / Bulb / Rotor / Sail / Degrees.
	# "model_flat" is the variant used on horizontal surfaces (ceiling, roof).
	var flat=absf(normal.y)>.5 or normal.length_squared()<.01
	var model_path=str(d.get("model_flat","")) if flat else ""
	var flat_used=model_path!="" and ResourceLoader.exists(model_path)
	if !flat_used:model_path=str(d.get("model",""))
	if model_path!="" and ResourceLoader.exists(model_path):
		var packed=load(model_path)
		if packed is PackedScene:
			var inst=packed.instantiate()
			parent.add_child(inst)
			inst.name="Model"
			var off=d.get("model_offset",Vector3.ZERO)
			var scl=d.get("model_scale",Vector3.ONE)
			if inst is Node3D:
				inst.position=off
				inst.scale=scl
				if flat_used:inst.set_meta("flat",true)
				_setup(inst,str(d.get("id","")))
				orient(inst,d,normal)
			return parent
	match d.id:
		"launcher_bench":
			for side in [-1.,1.]:
				for z in [-.206,.206]:
					G.part(parent,Vector3(side*.448,-.218,z),Vector3(.07,.754,.07),"234452","steel",.01)
					G.part(parent,Vector3(side*.448,-.564,z),Vector3(.085,.059,.085),"c49454","alloy",.01)
				G.part(parent,Vector3(side*.445,-.402,0),Vector3(.058,.046,.42),"388782","enamel")
			G.part(parent,Vector3(0,-.374,0),Vector3(.9,.042,.42),"986444","oak")
			G.part(parent,Vector3(0,.086,0),Vector3(1.01,.13,.474),"24625f","enamel")
			for x in [-.241,.241]:
				G.part(parent,Vector3(x,.086,.242),Vector3(.458,.101,.024),"32837e","enamel")
				G.part(parent,Vector3(x,.09,.263),Vector3(.144,.018,.026),"daa15c","alloy",.006)
			G.part(parent,Vector3(0,.187,0),Vector3(1.08,.072,.56),"b57a4a","oak",.018)
			G.part(parent,Vector3(.054,.226,.03),Vector3(.634,.009,.374),"213943","rubber",.004)
			G.part(parent,Vector3(0,.406,-.247),Vector3(.997,.375,.044),"243f47","steel")
			for i in 12:
				G.part(parent,Vector3(-.447+i*.081,.409,-.217),Vector3(.013,.302,.014),"486161","alloy",.004)
			for i in 4:
				var x=-.338+i*.192
				G.cyl(parent,Vector3(x,.43,-.19),.019,.168,"bec6bd")
				G.part(parent,Vector3(x,.36,-.19),Vector3(.044,.106,.046),"e0ab59" if i%2 else "429c91","enamel")
			G.part(parent,Vector3(0,.57,-.19),Vector3(.995,.04,.138),"347872","enamel")
			G.part(parent,Vector3(0,.548,-.154),Vector3(.88,.012,.035),"ffdc94","enamel")
			G.cyl(parent,Vector3(-.365,.246,.145),.089,.046,"3a545a")
			for x in [-.4,-.316]:
				G.part(parent,Vector3(x,.31,.145),Vector3(.058,.117,.126),"327a76","enamel")
				G.part(parent,Vector3(x,.37,.145),Vector3(.065,.018,.143),"c5c7b8","alloy")
			G.cyl(parent,Vector3(-.372,.3,.145),.019,.254,"d8ae62").rotation.z=PI*.5
			for i in 3:G.cyl(parent,Vector3(.417,.265,i*.085-.077),.035,.084,"c28745")
		"island":
			G.part(parent,Vector3(0,-.04,0),Vector3(s.x-.04,s.y-.12,s.z-.04),"865837","oak",.025)
			G.part(parent,Vector3(0,hy-.045,0),Vector3(s.x+.03,.07,s.z+.03),"d5a066","oak",.02)
			for sz in [-1,1]:
				for i in 2:
					var z=sz*(hz*.5*(1 if i==0 else .52))
					G.part(parent,Vector3(0,-.05,z),Vector3(s.x-.08,s.y*.72,s.z*.46),"cc9963","oak",.016)
					G.part(parent,Vector3(0,.02,z),Vector3(s.x-.16,.025,.06),"f0d8ad","hide",.006)
					G.part(parent,Vector3(s.x*.5-.005,-.03,z),Vector3(.018,.16,.028),"ffb64f","alloy",.006)
		"bed":
			G.part(parent,Vector3(0,-hy+.18,0),Vector3(s.x-.03,.34,s.z-.04),"885435","oak",.025)
			G.part(parent,Vector3(0,-hy+.02,0),Vector3(s.x,.07,s.z),"573b2b","oak",.012)
			G.part(parent,Vector3(0,-hy+.40,0),Vector3(s.x-.06,.16,s.z-.12),"fff3d8","hide",.055)
			G.part(parent,Vector3(0,-hy+.47,hz*.28),Vector3(s.x-.05,.10,s.z*.46),"297473","hide",.045)
			G.part(parent,Vector3(0,-hy+.50,-hz*.33),Vector3(s.x-.18,.13,s.z*.26),"fff4dc","hide",.07)
			for i in 3:
				G.part(parent,Vector3(s.x*.5-.004,-hy+.18,-hz*.3+i*hz*.3),Vector3(.018,.22,s.z*.26),"d59a60","oak",.01)
				G.part(parent,Vector3(s.x*.5+.006,-hy+.20,-hz*.3+i*hz*.3),Vector3(.012,.032,.12),"33817d","alloy",.004)
		"lamp":
			G.cyl(parent,Vector3(0,hy-.02,0),hx*.8,.055,"33817d",1.,32)
			G.cyl(parent,Vector3(0,hy-.055,0),hx*.78,.025,"ffb64f",1.,32)
			var bulb=G.oval(parent,Vector3(0,hy-.095,0),Vector3(s.x*.76,.16,s.x*.76),"fff4c2")
			bulb.name="Bulb"
			var mat=G.paint("fff4c2").duplicate()
			mat.emission_enabled=true
			mat.emission=Color("ffcc84")
			mat.emission_energy_multiplier=2.0
			bulb.material_override=mat
			var l=OmniLight3D.new()
			l.name="Light"
			l.light_color=Color("ffdb99")
			l.light_energy=2.0
			l.omni_range=4.5
			parent.add_child(l)
		"fan","fan_auto":
			G.part(parent,Vector3(0,0,-hz*.72),Vector3(s.x*.82,s.y*.78,.06),"788677","alloy",.03)
			var ring=G.cyl(parent,Vector3(0,0,-hz*.45),hx*.86,.07,"33817d",1.,28)
			ring.rotation.x=PI*.5
			var rotor=G.group(parent,Vector3(0,0,-hz*.45))
			rotor.name="Rotor"
			for i in 5:
				var b=G.group(rotor)
				b.rotation.z=i*TAU/5.
				G.part(b,Vector3(0,hx*.45,0),Vector3(hx*.36,hx*.72,.015),"d7e2df","enamel",.01).rotation.y=.24
			G.cyl(rotor,Vector3(0,0,.03),.07,.09,"ffb64f",1.,16).rotation.x=PI*.5
		"thermometer":
			G.part(parent,Vector3(0,0,0),Vector3(s.x,s.y,.045),"264b51","enamel",.02)
			G.part(parent,Vector3(0,0,hz*.6),Vector3(s.x*.78,s.y*.68,.012),"5d9b95","enamel",.01)
			var l=G.sign_text(parent,Vector3(0,0,hz+.02),"22.0°C","f2fff7",.038)
			l.name="Degrees"
		"stool","chair":
			if d.id=="chair":
				G.part(parent,Vector3(0,hy*.45,-hz*.36),Vector3(s.x*.9,s.y*.5,.07),"33736d","hide",.04)
				for sx in [-1,1]:
					for sz in [-1,1]:
						G.cyl(parent,Vector3(sx*hx*.8,-hy*.2,sz*hz*.7),.022,s.y*.92,"c58750",1.,10)
				G.part(parent,Vector3(0,hy*.02,0),Vector3(s.x*.9,.07,s.z*.82),"5c9b92","hide",.045)
			else:
				G.part(parent,Vector3(0,hy-.035,0),Vector3(s.x,.07,s.z),"d5a066","oak",.035)
				for sx in [-1,1]:
					G.cyl(parent,Vector3(sx*hx*.75,-hy*.1,0),.022,s.y*.88,"c58750",1.,10)
		"cabinet_short","cabinet_long":
			G.part(parent,Vector3(0,0,0),Vector3(s.x,s.y,s.z),"865837","oak",.02)
			var doors=3 if d.id=="cabinet_long" else 2
			for i in doors:
				var x=((i+.5)/doors-.5)*(s.x-.08)
				G.part(parent,Vector3(x,0,hz-.018),Vector3((s.x-.09)/doors,s.y-.07,.032),"cc9963","oak",.015)
				G.part(parent,Vector3(x,.04,hz+.004),Vector3(.05,.022,.026),"f0d8ad","hide",.006)
				G.cyl(parent,Vector3(x,.03,hz+.014),.016,.04,"ffb64f",1.,10).rotation.x=PI*.5
			G.part(parent,Vector3(0,-hy+.03,hz-.01),Vector3(s.x-.05,.03,.02),"ffde9a","enamel",.005)
		"cabinet_tall":
			G.part(parent,Vector3(0,0,0),Vector3(s.x,s.y,s.z),"264b51","enamel",.025)
			G.part(parent,Vector3(0,0,hz-.02),Vector3(s.x-.07,s.y-.07,.03),"bf935b","oak",.018)
			for i in 3:
				G.part(parent,Vector3(0,hy*.28-i*hy*.27,hz+.002),Vector3(s.x-.12,.018,.02),"ffde9a","enamel",.006)
			G.cyl(parent,Vector3(s.x*.28,0,hz+.02),.018,.085,"ffb64f",1.,10).rotation.x=PI*.5
		"cabinet_drawer":
			G.part(parent,Vector3(0,0,0),Vector3(s.x,s.y,s.z),"cc9963","oak",.022)
			for i in 2:
				var y=hy*.42-i*hy*.42
				G.part(parent,Vector3(0,y,hz-.015),Vector3(s.x-.07,s.y*.37,.03),"d9a46a","oak",.014)
				G.part(parent,Vector3(0,y+.025,hz+.005),Vector3(s.x*.26,.028,.026),"ffb64f","alloy",.008)
			G.part(parent,Vector3(0,hy-.015,0),Vector3(s.x+.02,.03,s.z+.02),"f0d8ad","hide",.008)
		"cooktop":
			G.part(parent,Vector3(0,-hy*.2,0),Vector3(s.x,s.y*.72,s.z),"44796f","enamel",.025)
			G.part(parent,Vector3(0,hy-.035,0),Vector3(s.x+.02,.07,s.z+.02),"264b51","steel",.018)
			for sx in [-1,1]:
				for sz in [-1,1]:
					var ring=G.cyl(parent,Vector3(sx*hx*.42,hy+.006,sz*hz*.35),s.x*.16,.012,"222e36",1.,24)
					ring.scale.y=.8
					G.cyl(parent,Vector3(sx*hx*.42,hy+.014,sz*hz*.35),s.x*.11,.014,"ec8056",1.,24)
			G.part(parent,Vector3(0,0,hz+.006),Vector3(s.x*.6,.05,.02),"ffb64f","alloy",.008)
			G.part(parent,Vector3(0,-hy*.28,hz-.012),Vector3(s.x*.82,s.y*.52,.014),"286059","enamel",.015)
		"fridge":
			G.part(parent,Vector3(0,0,0),Vector3(s.x,s.y,s.z),"dfe8e2","enamel",.03)
			G.part(parent,Vector3(0,hy*.06,hz-.025),Vector3(s.x-.08,s.y*.8,.045),"c7d6d2","enamel",.022)
			G.part(parent,Vector3(0,-hy*.15,hz+.004),Vector3(s.x-.16,.022,.04),"9fb3b0","alloy",.008)
			G.cyl(parent,Vector3(s.x*.30,-hy*.05,hz+.012),.022,.25,"33817d",1.,12)
			G.part(parent,Vector3(0,hy*.18,hz+.008),Vector3(.1,.05,.02),"83e9d3","enamel",.006)
		"solar_small","solar_array":
			G.part(parent,Vector3(0,-hy*.15,0),Vector3(s.x,s.y*.72,s.z),"9faaa4","alloy",.014)
			var panel=G.part(parent,Vector3(0,hy*.35,0),Vector3(s.x,s.y*.55,s.z),"1b3140","enamel",.012)
			for ix in 4:
				G.part(parent,Vector3((ix-1.5)*s.x*.235,hy*.58,0),Vector3(.012,s.y*.45,s.z*.94),"416579","alloy",.002)
			for iz in 3:
				G.part(parent,Vector3(0,hy*.58,(iz-1)*s.z*.3),Vector3(s.x*.94,.012,.014),"416579","alloy",.002)
		"awning":
			G.part(parent,Vector3(0,0,0),Vector3(s.x-.08,.09,.1),"274450","steel",.03)
			for sx in [-1,1]:G.cyl(parent,Vector3(sx*(hx-.12),0,0),.045,.16,"ffb64f",1.,14).rotation.z=PI*.5
			var sail=G.group(parent,Vector3(0,-.02,0))
			sail.name="Sail"
			for i in 6:
				var x=(i-2.5)*s.x*.15
				G.part(sail,Vector3(x,-hy*.3,0),Vector3(s.x*.15,.035,s.z*2.6),"3b7f79" if i%2 else "2f6c68","hide",.025).rotation.x=-.12
		"painting":
			G.part(parent,Vector3(0,0,0),Vector3(s.x,s.y,s.z*.8),"ffde9a","oak",.012)
			G.part(parent,Vector3(0,0,hz*.75),Vector3(s.x*.84,s.y*.82,.016),"e6f0e2","enamel",.008)
			G.box(parent,Vector3(-s.x*.12,-.02,hz*.85),Vector3(s.x*.34,s.y*.25,.016),"4d8c84")
			G.box(parent,Vector3(s.x*.14,.05,hz*.86),Vector3(s.x*.26,s.y*.32,.014),"e6a24f")
			G.box(parent,Vector3(s.x*.20,-s.y*.2,hz*.87),Vector3(s.x*.2,.05,.014),"2c5960")
		"shelf":
			G.part(parent,Vector3(0,0,-hz*.4),Vector3(s.x,s.y,.05),"c08b5c","oak",.016)
			for i in 3:
				var y=(i-1)*s.y*.36
				G.part(parent,Vector3(0,y,0),Vector3(s.x,.045,s.z),"d5a066","oak",.014)
			for sx in [-1,1]:G.part(parent,Vector3(sx*(hx-.03),0,0),Vector3(.045,s.y,s.z),"865837","oak",.012)
			# a few pinned small items
			G.part(parent,Vector3(-hx*.35,hy*.18,0),Vector3(.16,.18,.16),"f4c473","enamel",.025)
			G.part(parent,Vector3(hx*.28,hy*.18,-.02),Vector3(.12,.24,.12),"80ceb3","enamel",.03)
		_:
			G.part(parent,Vector3.ZERO,s,c,"enamel",.03)
	return parent

static func _setup(inst:Node3D,id:String):
	# GLB models carry their moving parts as named nodes. The light, the glowing
	# bulbs and the readout that the procedural models owned are filled in here.
	if id=="bed":
		BedSoftArt.decorate(inst)
	if id=="lamp":
		var light=inst.find_child("Light",true,false)
		if light:
			var l=OmniLight3D.new()
			l.name="Omni"
			l.light_color=Color("ffdb99")
			l.light_energy=2.0
			l.omni_range=4.5
			light.add_child(l)
		for b in inst.find_children("Bulb*","MeshInstance3D",true,false):
			var src=b.get_active_material(0)
			if src is BaseMaterial3D:
				var mat:BaseMaterial3D=src.duplicate()
				mat.emission_enabled=true
				b.material_override=mat
	elif id=="thermometer":
		var deg=inst.find_child("Degrees",true,false)
		if deg and deg.get_child_count()==0:
			G.sign_text(deg,Vector3.ZERO,"22.0°C","f2fff7",.028)

static func orient(model:Node3D,d:Dictionary,normal:Vector3):
	# Only the visual turns or slides; collision, placement and saves keep the
	# declared box. Fans are modelled for ceilings, so on a wall the model tips
	# forward and moves back to the wall. Flat variants sit against the surface.
	var id=str(d.get("id",""))
	var flat=absf(normal.y)>.5 or normal.length_squared()<.01
	var size:Vector3=d.size
	if (id=="fan" or id=="fan_auto") and !flat:
		model.rotation.x=PI*.5
		model.position.z-=(size.z-size.y)*.5
	elif flat and model.has_meta("flat"):
		var span:=_span(model,1)
		model.position.y+=(size.y*.5-span.y) if normal.y<0. else (-size.y*.5-span.x)

# Local extent along one axis (0=x, 1=y, 2=z) of every mesh under node.
static func _span(node:Node3D,axis:int) -> Vector2:
	var lo:=INF
	var hi:=-INF
	var inv:=node.transform.affine_inverse()
	for mi in node.find_children("*","MeshInstance3D",true,false):
		var xf:=Transform3D.IDENTITY
		var p:Node=mi
		while p!=null and p!=node:
			xf=(p as Node3D).transform*xf
			p=p.get_parent()
		var box:AABB=(mi as MeshInstance3D).get_aabb()
		for i in 8:
			var v:float=(inv*xf*box.get_endpoint(i))[axis]
			lo=minf(lo,v)
			hi=maxf(hi,v)
	return Vector2(lo,hi)

static func visual_size(d:Dictionary) -> Vector3:
	return d.size
