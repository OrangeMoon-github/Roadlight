extends CharacterBody3D
const G = preload("res://scripts/Geo.gd")
const CAM = preload("res://assets/Camper.glb")
const PALETTE = {"Rubber":"222739","Trim":"274450","Belt":"429e98","Tail":"ee4933","Porcelain":"f5edda","Rim":"e39a52","Lamp":"fff4c2","Glass":"428e9f","Lens":"bddfe5","Amber":"ffa742","Nickel":"b9c7c8"}
const WheelUnit=preload("res://scripts/WheelUnit.gd")
const Tire=preload("res://scripts/TireItem.gd")
const DB=preload("res://scripts/Installables.gd")
const WheelArch=preload("res://scripts/WheelArch.gd")
const SLOTS=["LF","RF","LB","RB"]
const MID=1.25
var wheels={}
var wheel_installed={"LF":true,"RF":true,"LB":true,"RB":true}
var wheel_stock=[]
var cab_installed=true
var chassis_installed=true
var fuel_tank_installed=true
var fuel_tank_pos=Vector3(.55,.50,1.55)
var tank_node=null
var deck_node=null
var _deck_sig=""
var guards_node=null
var guard_body_nodes=[]
var guard_trim_nodes=[]
var cab_nodes=[]
var chassis_mesh=null
var chassis_node=null
var cab_belt_nodes=[]
var cab_body_nodes=[]
var hinges=[]
var fittings=[]
var rig

var speed := 0.0
var exp_turbo:=1.0
var exp_stalled=false
var steer_phi := 0.0
var yaw_rate := 0.0
var driver := 0
var in_sand=false
var obstacle_box:BoxShape3D
var cockpit
var dash
var steer
var refinery=preload("res://scripts/Refinery.gd").new()
var mirrors
var cluster
var glass=ShaderMaterial.new()
var cover=ShaderMaterial.new()
var km
var shell
var cabin



func _ready():
	obstacle_box=BoxShape3D.new()
	obstacle_box.size=Vector3(2.9,2.2,8.6)
	glass.shader=preload("res://shaders/auto_glass.gdshader")
	glass.set_shader_parameter("tint",Color(0.74,0.90,0.94))
	glass.set_shader_parameter("tint_strength",0.32)
	glass.set_shader_parameter("opacity",0.075)
	glass.set_shader_parameter("edge_opacity",0.48)
	glass.set_shader_parameter("fresnel_power",3.0)
	glass.set_shader_parameter("roughness",0.036)
	glass.set_shader_parameter("refraction",0.011)
	glass.set_shader_parameter("reflection",2.2)
	glass.set_shader_parameter("sky_variation",0.90)
	glass.set_shader_parameter("tint_strength",0.36)
	cover.shader=glass.shader
	cover.set_shader_parameter("lens",true)
	collision_layer = 2
	collision_mask = 0
	# High-friction cargo floor mat: cargo bodies rest on layer-16 grip surface
	# instead of sliding across the smooth cabin shell and damaging themselves.
	var grip=StaticBody3D.new()
	grip.name="CargoFloorGrip"
	grip.collision_layer=16
	grip.collision_mask=0
	var gmat=PhysicsMaterial.new()
	gmat.friction=8.0
	gmat.bounce=0.0
	gmat.rough=true
	grip.physics_material_override=gmat
	var gcol=CollisionShape3D.new()
	var gshape=BoxShape3D.new()
	gshape.size=Vector3(2.1,.04,6.5)
	gcol.shape=gshape
	gcol.position=Vector3(0,.68,2.05)
	grip.add_child(gcol)
	add_child(grip)
	# Fixed cab and chassis colliders. The coach shell, walls and doors are
	# generated dynamically by RVBuild/BuildArt from the installed extensions.
	for row in [
		[0,.931,-3.372,2.94,.914,.46],
		[0,.55,1.25,2.374,.29,8.96],
		[0,2.93,-2.20,3.08,.17,2.12],
		[0,1.78,-3.16,3.06,2.2,.17],[-1.5,2.08,-2.215,.12,1.60,1.97],
		[1.5,2.08,-2.215,.12,1.6,1.97]]:
		G.collider(self,Vector3(row[0],row[1],row[2]),Vector3(row[3],row[4],row[5]))
	# Leave real openings for the four moving tire colliders and keep wheel wells.
	for side in [-1,1]:
		for z in [-2.06,4.56]:
			G.collider(self,Vector3(side*(1.07 if z<0 else 1.17),.873,z),Vector3(.086,.83,1.48))
			G.collider(self,Vector3(side*1.365,1.28,z),Vector3(.35,.057,1.48))
	var models={}
	shell = CAM.instantiate()
	add_child(shell)
	# Hide the legacy factory coach shell: the new component system renders the
	# parametrised cabin, walls, doors and windows from installed components.
	# Godot imports glTF suffixes as "_001"/"_002" so match real imported names.
	var hide_prefixes=["CoachTour","CoachAlpine","BodySeam","Gutter","RoofRail","RoofVent","RoofVentBase","VentSlot","DoorRebate","SideDoor","TailDoor","RearBumper","BumperLip","RearStop","ReverseLens","DoorLeaf","DoorBand","DoorStripe"]
	var hide_exact=["BeltSide","BeltSide_002","Pinstripe","Pinstripe_002",
		"Marker","Marker_001","Marker_002","Marker_004","Marker_005","Marker_006",
		"Shoulder","Shoulder_001",
		"ArchLiner","ArchLiner_002","Lip","Lip_002",
		"Rocker","Rocker_001","RockerLine","RockerLine_001",
		"WheelArch","WheelArch_002","WheelBackplate","WheelBackplate_002",
		"WheelWell","WheelWell_001","WheelWellEnd","WheelWellEnd_001","WheelWellEnd_002","WheelWellEnd_003",
		"WheelWellTop","WheelWellTop_001","SplashGuard","SplashGuard_002"]
	for n in shell.find_children("*","Node3D",true,false):
		var nm=String(n.name)
		var hide=nm in hide_exact or nm.begins_with("CabPlug")
		if !hide:
			for pref in hide_prefixes:
				if nm.begins_with(pref):
					hide=true
					break
		if hide:n.visible=false
	for n in shell.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree():
			if String(n.name)=="Underbody":chassis_mesh=n
			else:cab_nodes.append(n)
	for n in shell.find_children("*","Node3D"):
		if n.name.begins_with("Wheel_"):
			models[String(n.name).trim_prefix("Wheel_")]=n
		if n is MeshInstance3D:
			var mat = n.mesh.surface_get_material(0)
			var key = mat.resource_name if mat else ""
			if key in PALETTE:
				var m=G.paint(PALETTE[key])
				if key in ["Porcelain","Belt","Nickel","Rim","Trim","Rubber","Tail","Amber"]:
					var mode={"Nickel":"chrome","Rim":"alloy","Rubber":"rubber","Trim":"alloy"}.get(key,"enamel")
					m=G.finish(PALETTE[key],mode)
				if key in ["Glass","Lens"]:
					m=glass if key=="Glass" else cover
					n.cast_shadow=0
				if key=="Lamp":
					m.emission_enabled=true
					m.emission=Color("fff1c1")
				if n.name.begins_with("Headlight"):
					m=m.duplicate()
					lenses.append(m)
				n.material_override=m
				if key=="Belt" and n.is_visible_in_tree():
					cab_belt_nodes.append(n)
				if key=="Porcelain" and n.is_visible_in_tree():
					cab_body_nodes.append(n)
	_fix_cab_rear_normals()
	dash=G.group(self,Vector3(0,0,0))
	mirrors=preload("res://scripts/Mirrors.gd").new()
	add_child(mirrors)
	add_child(refinery)
	_build_tank_visual()
	_build_chassis_visual()
	_build_wheel_guards()
	_build_deck_node()
	cockpit=preload("res://scripts/Cockpit.gd").new()
	dash.add_child(cockpit)
	cockpit.build(self)
	km=cockpit.fascia
	cluster=cockpit.cluster
	steer=cockpit.wheel
	build_driver_console()
	build_front_trim()
	G.box(dash,Vector3(.01,2.83,-1.66),Vector3(.21,.033,1.38),"fff5da")

	for key in SLOTS:
		var unit=WheelUnit.new()
		unit.setup(self,_wheel_model(key),key)
		wheels[key]=unit
	build_controls()
	rig=preload("res://scripts/RVBuild.gd").new()
	add_child(rig)
	cabin=preload("res://scripts/FurnitureSystem.gd").new()
	add_child(cabin)
	reset_car()

signal impact(strength:float)
signal honked
var doors=[null,null]
var leaf_hits=[null,null]
var opening=[1.,1.]
var opened=[true,true]
var controls=[]
var beams=[]
var lenses=[]
var headlights=false
var horn_serial=0
var horn_time=0.
var heave=0.
var pitch_speed=0.
var roll_speed=0.
var contacts=0
var impact_wait=0.
const OPEN_ANGLES=[-PI*.5,deg_to_rad(-110.)]
const CLOSED_ANGLES=[PI*.5,0.]
const LABELS={"aux1":"辅助 A1","aux2":"辅助 A2","seat":"主驾驶座","lamp":"车灯","horn":"喇叭","interior":"室内顶灯","fan":"舱内风扇","side":"侧门","rear":"后门","leave":"离开驾驶位"}
const SEAT=Vector3(-.42,.72,-1.66)

func _build_deck_node():
	if deck_node:return
	deck_node=Node3D.new()
	deck_node.name="ChassisDeck"
	add_child(deck_node)
	_rebuild_deck()

func _rebuild_deck():
	if !deck_node:return
	var has=rig and rig.has_method("has_main") and rig.has_main()
	var b:AABB=rig.main_box() if has else AABB()
	var sig="none"
	if has:sig="%.3f_%.3f"%[b.end.z,b.size.x]
	if sig==_deck_sig:return
	_deck_sig=sig
	for c in deck_node.get_children():
		deck_node.remove_child(c)
		c.queue_free()
	var zmin=-3.11
	var zmax=5.61 if !has else maxf(zmin+.3,b.end.z-.08)
	if zmax<=zmin+.15:return
	var zmid=(zmin+zmax)*.5
	var zlen=zmax-zmin
	G.part(deck_node,Vector3(0,.694,zmid),Vector3(2.1,.022,zlen),"a47256","oak",.004)
	for i in range(1,10):
		G.box(deck_node,Vector3((i-5)*.24,.708,zmid),Vector3(.009,.003,zlen),"64473e")
	# Keep the deck strictly inside the current cabin's inner half-width and
	# stop it before the rear wall; no wood pokes through compact/narrow shells.
	var side_outer=1.428
	if has:side_outer=minf(1.428,(b.size.x*.5-.06)-.045)
	var side_w=side_outer-1.05
	if side_w>.04:
		for side in [-1,1]:
			for seg in [[-2.966,.287],[1.245,5.12],[5.458,.304]]:
				var s0=float(seg[0])-float(seg[1])*.5
				var s1=minf(float(seg[0])+float(seg[1])*.5,zmax)
				if s1<=s0+.02:continue
				G.part(deck_node,Vector3(side*(1.05+side_w*.5),.694,(s0+s1)*.5),Vector3(side_w,.022,s1-s0),"a47256","oak",.004)
			var e0=4.56-.755
			var e1=minf(4.56+.755,zmax)
			if e1>e0+.02:
				G.part(deck_node,Vector3(side*1.099,.694,(e0+e1)*.5),Vector3(.098,.022,e1-e0),"a47256","oak",.004)

func _wheel_model(key:String) -> Node3D:
	# wheel_road is its own model. Left wheels turn the outer face inboard; the
	# cab file only carries the legacy wheel when the part model is missing.
	var path=str(DB.BASE_COMPONENTS.wheel_road.get("model",""))
	if path!="" and ResourceLoader.exists(path):
		var inst:Node3D=load(path).instantiate()
		inst.name="Wheel_"+key
		add_child(inst)
		inst.position=DB.BASE_COMPONENTS.chassis_standard.wheel_anchors[key]
		if key.begins_with("L"):inst.rotation.y=PI
		return inst
	var legacy=shell.find_child("Wheel_"+key,true,false)
	if legacy is Node3D:return legacy
	var blank:=Node3D.new()
	blank.name="Wheel_"+key
	add_child(blank)
	blank.position=DB.BASE_COMPONENTS.chassis_standard.wheel_anchors[key]
	return blank

func _build_chassis_visual():
	if chassis_node:return
	chassis_node=Node3D.new()
	chassis_node.name="Chassis"
	add_child(chassis_node)
	var td=DB.BASE_COMPONENTS.chassis_standard
	var path=str(td.get("model",""))
	if path=="" or !ResourceLoader.exists(path):return
	var inst:Node3D=load(path).instantiate()
	chassis_node.add_child(inst)
	inst.position=td.origin
	var legacy=shell.find_child("Underbody",true,false)
	if legacy:legacy.visible=false
	chassis_mesh=inst

func _build_tank_visual():
	if tank_node:return
	tank_node=Node3D.new()
	tank_node.name="FuelTank"
	add_child(tank_node)
	var td=DB.BASE_COMPONENTS.fuel_tank
	var c:Vector3=td.origin
	var sz:Vector3=td.size
	var path=str(td.get("model",""))
	if path!="" and ResourceLoader.exists(path):
		var inst:Node3D=load(path).instantiate()
		tank_node.add_child(inst)
		inst.position=c
		return
	G.part(tank_node,c,sz,"cf8c3c","enamel",.055)
	G.part(tank_node,c+Vector3(0,sz.y*.5+.015,0),Vector3(sz.x*.62,.05,sz.z*.78),"d7a33f","alloy",.018)
	for z in [-.32,.32]:
		G.part(tank_node,c+Vector3(0,0,z*sz.z),Vector3(sz.x+.035,.045,sz.z*.075),"27343c","rubber",.01)
	G.cyl(tank_node,c+Vector3(-sz.x*.28,sz.y*.5+.04,sz.z*.28),.065,.09,"27343c",1.,14)

func _build_wheel_guards():
	if guards_node:return
	guards_node=Node3D.new()
	guards_node.name="WheelGuards"
	add_child(guards_node)
	# Semicircular rounded rear wheel arches + interior wheel boxes on the chassis.
	for side in [-1,1]:
		var result=WheelArch.build(side)
		var body_mi=MeshInstance3D.new()
		body_mi.name="WheelArchBody"
		body_mi.mesh=result.body
		guards_node.add_child(body_mi)
		guard_body_nodes.append(body_mi)
		var trim_mi=MeshInstance3D.new()
		trim_mi.name="WheelArchTrim"
		trim_mi.mesh=result.trim
		guards_node.add_child(trim_mi)
		guard_trim_nodes.append(trim_mi)

func fuel_capacity() -> float:
	if !fuel_tank_installed:return 0.
	return float(DB.BASE_COMPONENTS.fuel_tank.get("capacity",100.))

func set_fuel_tank_installed(value:bool):
	fuel_tank_installed=value
	if value:GameState.fuel=minf(GameState.fuel,fuel_capacity())
	if tank_node:tank_node.visible=value
	if refinery:
		refinery.visible=value
		if !value:refinery.opened=false

func fuel_tank_limits() -> Vector2:
	var zmin=-.30
	var zmax=3.12
	if rig and rig.has_method("has_main") and rig.has_main():
		var b=rig.main_box()
		zmin=maxf(zmin,b.position.z+.34+.55)
		zmax=minf(zmax,b.end.z-1.0)
	if zmax<zmin:zmax=zmin
	return Vector2(zmin,zmax)

func set_fuel_tank_pos(pos:Vector3):
	var lim=fuel_tank_limits()
	fuel_tank_pos=Vector3(clampf(pos.x,-1.0,1.0),.50,clampf(pos.z,lim.x,lim.y))
	refresh_base_fit()

func _fix_cab_rear_normals():
	# The legacy glb cab shell carries corrupted custom normals on its rear
	# 10cm junction strip (normals point diagonally even on flat sides), which
	# rendered as a dark seam at the cabin joint. Rebuild outward rounded-box
	# normals for the rear strip so it blends cleanly into FrontCollar.
	var cab=shell.find_child("CabShell",true,false)
	if cab==null or !(cab.mesh is ArrayMesh):return
	var arr=cab.mesh.surface_get_arrays(0)
	if arr[Mesh.ARRAY_VERTEX]==null or arr[Mesh.ARRAY_NORMAL]==null:return
	var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var ns:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var half=Vector3(1.55,1.275,1.06)
	var inner=half-Vector3.ONE*.22
	var center=Vector3(0,0,-3.44)
	for i in vs.size():
		var v:Vector3=vs[i]
		if v.z<=-2.52:continue
		var p=v-center
		var q=Vector3(clampf(p.x,-inner.x,inner.x),clampf(p.y,-inner.y,inner.y),clampf(p.z,-inner.z,inner.z))
		var n:Vector3
		if p.distance_squared_to(q)>.000001:
			n=(p-q).normalized()
		else:
			var ax=absf(p.x/half.x);var ay=absf(p.y/half.y);var az=absf(p.z/half.z)
			if ax>=ay and ax>=az:n=Vector3(signf(p.x),0.,0.)
			elif ay>=az:n=Vector3(0.,signf(p.y),0.)
			else:n=Vector3(0.,0.,signf(p.z))
		ns[i]=n
	arr[Mesh.ARRAY_NORMAL]=ns
	var nm=ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	cab.mesh=nm

func refresh_base_fit():
	if cab_belt_nodes or cab_body_nodes or !guard_body_nodes.is_empty():
		var trim="33817d"
		var body="f3ead6"
		if rig and rig.has_method("style"):
			trim=str(rig.style().get("trim","33817d"))
			body=str(rig.style().get("body","f3ead6"))
		var mat=G.finish(trim,"enamel")
		for n in cab_belt_nodes:
			if is_instance_valid(n):n.material_override=mat
		for n in guard_trim_nodes:
			if is_instance_valid(n):n.material_override=mat
		var body_mat=G.finish(body,"enamel")
		for n in cab_body_nodes:
			if is_instance_valid(n):n.material_override=body_mat
		for n in guard_body_nodes:
			if is_instance_valid(n):n.material_override=body_mat
	var td=DB.BASE_COMPONENTS.fuel_tank
	if tank_node:
		tank_node.position=fuel_tank_pos-td.origin
	if refinery:
		var side=1. if fuel_tank_pos.x>=0. else -1.
		var fx=1.27
		var fy=.86
		var fz=fuel_tank_pos.z
		if rig and rig.has_main():
			var b=rig.main_box()
			fx=b.end.x+.085
			fy=minf(1.033,b.end.y-.45)
			fz=clampf(fuel_tank_pos.z,b.position.z+.89,b.end.z-.5)
		refinery.position=Vector3(side*fx,fy,fz)
		refinery.rotation.y=0. if side>0. else PI
	_rebuild_deck()

func reset_car():
	fuel_tank_pos=Vector3(.55,.50,1.55)
	if rig:rig.reset()
	if cabin:cabin.reset()
	refinery.opened=false
	transform=Transform3D.IDENTITY
	speed=0.
	exp_turbo=1.0
	steer_phi=0.
	yaw_rate=0.
	driver=0
	heave=0.
	pitch_speed=0.
	roll_speed=0.
	impact_wait=0.
	steer.rotation.z=0
	opened=[true,true]
	opening=[1.,1.]
	headlights=false
	horn_time=0.
	in_sand=false
	contacts=0
	for unit in wheels.values():unit.reset()
	for key in SLOTS:
		wheel_installed[key]=true
		var un=wheels[key]
		if un:
			un.wheel.visible=true
			un.collider.disabled=false
	wheel_stock.clear()
	cab_installed=true
	chassis_installed=true
	set_fuel_tank_installed(true)
	refresh_base_fit()
	if guards_node:guards_node.visible=true
	if shell:shell.visible=true
	for n in cab_nodes:
		if is_instance_valid(n):n.visible=true
	if chassis_node:chassis_node.visible=true
	if chassis_mesh and is_instance_valid(chassis_mesh):chassis_mesh.visible=true
	refresh_controls()

func control(key,p,radius,node=null):
	controls.append({"key":key,"p":p,"r":radius,"node":node})

func build_front_trim():
	for x in [-.55,-.282]:
		var pedal=G.group(dash,Vector3(x,.87,-2.491))
		pedal.rotation.x=-.39
		G.part(pedal,Vector3(0,.072,-.072),Vector3(.046,.286,.07),"344451","alloy")
		G.part(pedal,Vector3.ZERO,Vector3(.129,.187,.047),"a19e8e","steel")
		for i in 5:
			G.part(pedal,Vector3(0,i*.031-.062,.026),Vector3(.095,.014,.01),"152f36","rubber",.004)
	G.part(dash,Vector3(-.401,.718,-2.17),Vector3(.831,.019,1.201),"1b363d","rubber",.009)
	for i in 12:
		G.box(dash,Vector3(-.405,.729,-2.561+.057*i),Vector3(.681,.005,.018),"355054")

func build_driver_console():
	# Join the wheel housing to the dash without covering glass or curtain rails.
	var n=G.group(dash)
	n.name="DriverConsole"
	G.part(n,Vector3(-.944,.985,-2.134),Vector3(.289,.55,1.521),"44796f","enamel",.042)
	G.collider(self,Vector3(-.944,1.017,-2.134),Vector3(.289,.612,1.521))
	G.part(n,Vector3(-1.106,1.268,-1.938),Vector3(.64,.069,1.94),"dc9d60","maple",.026)
	G.part(n,Vector3(-1.365,1.335,-1.957),Vector3(.072,.103,1.71),"74492e","oak",.019)
	# Two soft leather panels with contrasting piping for the left elbow.
	G.part(n,Vector3(-.958,1.352,-1.645),Vector3(.293,.113,.769),"824432","hide",.052)
	G.part(n,Vector3(-.958,1.391,-1.645),Vector3(.29,.076,.766),"c68c5d","hide",.034)
	for side in [-1,1]:
		G.part(n,Vector3(-.958+.106*side,1.429,-1.645),Vector3(.005,.003,.665),"fad994","hide",.001)
	# Rubber cup wells, a lidded travel mug and a folded map in the side tray.
	for z in [-2.177,-2.438]:
		G.cyl(n,Vector3(-.985,1.309,z),.119,.022,"a8b8b5",1.,32)
		G.cyl(n,Vector3(-.985,1.321,z),.101,.01,"18323e",1.,32)
	G.cyl(n,Vector3(-.985,1.429,-2.177),.079,.215,"dc8e33",1.10,32)
	G.cyl(n,Vector3(-.985,1.449,-2.177),.087,.101,"235257",1.02,32)
	G.cyl(n,Vector3(-.985,1.548,-2.177),.093,.035,"20343d",1.,32)
	G.part(n,Vector3(-.954,1.57,-2.177),Vector3(.075,.018,.038),"bfc6bb","alloy",.008)
	G.part(n,Vector3(-1.218,1.317,-1.664),Vector3(.189,.033,.63),"173742","rubber")
	for i in 3:
		var page=G.group(n,Vector3(-1.216,1.343+i*.009,-1.71+i*.077))
		page.rotation.y=.04+i*.051
		G.part(page,Vector3.ZERO,Vector3(.142,.009,.288),"efd7a2","hide",.004)
		G.box(page,Vector3(.018,.006,-.036),Vector3(.077,.003,.182),"91b89a")
		G.box(page,Vector3(-.041,.006,.015),Vector3(.019,.003,.21),"be7346")

func build_controls():
	# Exterior lever controls are replaced by the build editor and by directly
	# installing doors. Keep empty groups for compatibility with UI lookups.
	for i in 2:fittings.append(G.group(dash))
	fittings[0].visible=false
	fittings[1].visible=false
	for s in [-1,1]:
		var spot=SpotLight3D.new()
		add_child(spot)
		spot.position=Vector3(.945*s,.98,-3.62)
		spot.rotation.x=-.105
		spot.light_color=Color("ffe4af")
		spot.light_energy=26.
		spot.light_volumetric_fog_energy=.45
		spot.shadow_enabled=true
		spot.shadow_blur=1.4
		spot.spot_range=44.
		spot.spot_angle=26.
		spot.spot_attenuation=.62
		beams.append(spot)
	G.part(fittings[0],Vector3(1.69,.375,-.51),Vector3(.43,.08,.95),"324951","steel",0.016)
	G.part(fittings[1],Vector3(0,.37,6.02),Vector3(1.49,.08,.39),"324951","steel",0.016)
	G.part(fittings[0],Vector3(1.69,.375,-.51),Vector3(0,0,0),"324951","steel",0.016).visible=false
	G.part(fittings[1],Vector3(0,.37,6.02),Vector3(0,0,0),"324951","steel",0.016).visible=false

func target(p):
	return aimed_control(p).get("key","")

func aimed_control(p):
	var eye=to_local(p.eye())
	var ray=global_basis.inverse()*p.aim()
	var best=1e8
	var choice={}
	for c in controls:
		if c.has("fitting") and !fittings[c.fitting].visible:continue
		if c.key in ["aux1","aux2"] and !get_parent().utility.console:continue
		if c.key=="seat" and (p.driving() or !p.inside):continue
		if c.key=="leave" and !p.driving():continue
		if !p.inside:
			if c.key not in ["side","rear"] or c.p.z< -2.:continue
			if c.key=="side" and eye.x*signf(c.p.x)<1.:continue
			if c.key=="rear" and eye.z<3.:continue
		var d=c.p-eye
		var depth=d.dot(ray)
		if depth<.03 or depth>2.32:continue
		var error=(d-ray*depth).length()/c.r
		if error<1. and error<best:
			choice=c
			best=error
	return choice

func operate(key):
	match key:
		"lamp":headlights=!headlights
		"side","rear":
			if rig:rig.toggle_door_group("side" if key=="side" else "rear")
		"interior","fan":
			var index=2 if key=="interior" else 3
			var piece=cabin.pieces[index]
			if !piece.placed or (!piece.on and !get_parent().utility.powered(index)):return
			piece.on=!piece.on
			cabin.refresh(index)
		"horn":
			horn_serial+=1
			sound_horn()
	refresh_controls()

func sound_horn():
	horn_time=.36
	honked.emit()

func refresh_controls():
	cover.set_shader_parameter("illuminated",headlights)
	for i in 2:
		if beams.size()>i:beams[i].visible=headlights
	for lens in lenses:
		lens.emission_enabled=headlights
		lens.emission_energy_multiplier=4.0
	for c in controls:
		if !c.node:continue
		var on=headlights if c.key=="lamp" else horn_time>0 if c.key=="horn" else (opened[0] if c.key=="side" else opened[1] if c.key=="rear" else false)
		c.node.rotation.z=.43 if on else -.43
	if cabin:cockpit.refresh()

func _process(dt):
	if horn_time>0:
		horn_time=maxf(0.,horn_time-dt)
		if horn_time==0.:refresh_controls()
	cluster.refresh(self)
	cockpit.refresh()

func controls_tick(_dt):
	refresh_controls()

# ---------------------------------------------------------------------------
# Vehicle base component staging: wheels / cab / chassis
# ---------------------------------------------------------------------------
func all_wheels_installed() -> bool:
	for key in SLOTS:
		if !wheel_installed.get(key,false):return false
	return true

func remove_wheel(slot:String) -> Resource:
	if !wheel_installed.get(slot,false) or !wheels.has(slot):return null
	var unit=wheels[slot]
	wheel_installed[slot]=false
	unit.contact=false
	unit.travel=0.
	unit.vertical_speed=0.
	unit.peak_impact=0.
	if unit.wheel:unit.wheel.visible=false
	if unit.collider:unit.collider.set_deferred("disabled",true)
	return unit.tire

func install_wheel(slot:String, tire) -> bool:
	if !wheels.has(slot) or tire==null or wheel_installed.get(slot,false):return false
	for key in SLOTS:
		if wheel_installed.get(key,false) and wheels[key].tire==tire:return false
	var unit=wheels[slot]
	unit.tire=tire
	wheel_installed[slot]=true
	unit.height=INF
	unit.travel=0.
	unit.vertical_speed=0.
	unit.contact=false
	unit.pose()
	if unit.wheel:unit.wheel.visible=true
	if unit.collider:unit.collider.set_deferred("disabled",false)
	return true

func add_wheel_stock(tire):
	if tire!=null and !(tire in wheel_stock):wheel_stock.append(tire)

func take_wheel_stock(index:int=-1):
	if wheel_stock.is_empty():return null
	if index<0:index=wheel_stock.size()-1
	if index<0 or index>=wheel_stock.size():return null
	return wheel_stock.pop_at(index)

func set_cab_installed(value:bool):
	cab_installed=value
	for n in cab_nodes:
		if is_instance_valid(n):n.visible=value
	if shell and !chassis_installed:shell.visible=false

func set_chassis_installed(value:bool):
	chassis_installed=value
	if shell:shell.visible=value
	if guards_node:guards_node.visible=value
	if chassis_node:chassis_node.visible=value
	if chassis_mesh and is_instance_valid(chassis_mesh):chassis_mesh.visible=value

func set_wheel_state(flags:Array, stock_rows:Array, cab_ok:bool, chassis_ok:bool):
	if stock_rows is Array:
		wheel_stock.clear()
		for row in stock_rows:
			var t=Tire.new()
			if row is Array and row.size()==3:t.restore(row)
			wheel_stock.append(t)
	if flags is Array and flags.size()==4:
		for i in SLOTS.size():
			var key=SLOTS[i]
			var on=bool(flags[i])
			wheel_installed[key]=on
			var unit=wheels[key]
			if unit:
				if unit.wheel:unit.wheel.visible=on and chassis_ok
				if unit.collider:unit.collider.set_deferred("disabled",!on)
				if !on:unit.contact=false
	set_chassis_installed(chassis_ok)
	set_cab_installed(cab_ok)

# Stable axle keys are shared by save files, wheel meshes and network snapshots.
func tire_data():
	var result={}
	for key in SLOTS:result[key]=wheels[key].tire.pack()
	return result

func restore_tires(data):
	for key in SLOTS:
		if data.has(key):wheels[key].tire.restore(data[key])

# A future garage/inventory can reclaim the old tire. Refuse duplicate mounts.
func exchange_tire(key:String,item:Tire):
	if !multiplayer.is_server() or absf(speed)>.12 or !wheels.has(key) or !item or !Tire.valid(item.pack()):return null
	for unit in wheels.values():
		if unit.tire==item:return null
	var previous=wheels[key].tire
	wheels[key].tire=item
	return previous

func wheel_snapshot():
	var rows=[]
	for key in SLOTS:rows.append(wheels[key].snapshot())
	return rows

func sync_wheels(data):
	contacts=0
	for i in SLOTS.size():
		var unit=wheels[SLOTS[i]]
		unit.sync(data[i])
		if unit.contact:contacts+=1

func wheel_target(camera):
	var a=camera.global_position
	var q=PhysicsRayQueryParameters3D.create(a,a-camera.global_basis.z*4.5,G.INTERACT_MASK)
	var hit=get_world_3d().direct_space_state.intersect_ray(q)
	if !hit or hit.collider!=self:return null
	var node=shape_owner_get_owner(shape_find_owner(hit.shape))
	return wheels.get(node.get_meta("wheel_slot",""))

# Quarter-car model. Substep the tire contact stiffness at >= 360 Hz.
func suspend(dt):
	var motion=Vector3.FORWARD.rotated(Vector3.UP,rotation.y)*speed
	var space=get_world_3d().direct_space_state
	var center=to_global(Vector3(0,0,MID)).y
	var units=[]
	for key in SLOTS:
		if wheel_installed.get(key,true):units.append(wheels[key])
	var load_ratio=rig.mass/2640. if rig else 0.
	var bias=rig.moment/2640. if rig else Vector3.ZERO
	for unit in units:
		var steer_angle=0.
		if unit.arm<0:
			var angle=steer.rotation.z*.275
			steer_angle=atan(tan(angle)/(1.+unit.mount.x*tan(angle)/6.62))
		unit.steer=move_toward(unit.steer,steer_angle,dt*1.91)
		unit.sample(space,self,motion,dt)
	var steps=maxi(1,ceili(dt*360.))
	var h=dt/steps
	var pitch=rotation.x
	var roll=rotation.z
	var airborne=contacts==0
	for step in steps:
		var accel=-WheelUnit.GRAVITY
		var torque=Vector2.ZERO
		var up=cos(pitch)*cos(roll)
		var correction=0.
		for unit in units:
			var x=unit.mount.x
			var rest=center+cos(pitch)*sin(roll)*x-sin(pitch)*unit.arm+up*Tire.RADIUS
			var body_v=heave-pitch_speed*unit.arm+roll_speed*x
			var force=unit.integrate(h,rest,body_v)
			accel+=force*.25/(1.+load_ratio)
			torque+=Vector2(-unit.arm*force/10.96,x*force*.5)*.25
			correction=maxf(correction,unit.ground-rest-up*WheelUnit.BUMP-.028)
		torque+=Vector2(bias.z*.094,-bias.x*.50)*WheelUnit.GRAVITY
		heave+=accel*h
		# A compressed bump stop transfers the remaining landing impulse.
		if correction>0.:
			center+=correction
			heave=maxf(heave,-.45)
		center+=heave*h
		pitch_speed+=(torque.x-pitch*6.8-pitch_speed*2.1)*h
		roll_speed+=(torque.y-roll*10.-roll_speed*2.7)*h
		pitch=clampf(pitch+pitch_speed*h,-.43,.43)
		roll=clampf(roll+roll_speed*h,-.25,.25)
	rotation=Vector3(pitch,rotation.y,roll)
	position.y=center+sin(pitch)*MID
	contacts=0
	var impact_speed=0.
	for unit in units:
		unit.finish(self,dt)
		if unit.contact:contacts+=1
		impact_speed=maxf(impact_speed,unit.peak_impact)
	if airborne and impact_speed>6.:shock(impact_speed*1.55)

func shock(strength):
	if impact_wait<=0 and strength>3.:
		impact_wait=.48
		impact.emit(strength)

func drive(dt:float,axes:Vector2):
	controls_tick(dt)
	impact_wait-=dt
	var cap=(14.+GameState.motor*3.)*exp_turbo
	var util=get_parent().utility
	cap*=util.factor()
	if rig:cap/=1.+(rig.overhang.x+rig.overhang.y)*.065
	in_sand=false
	for patch in GameState.sand_patches():
		if absf(position.z-patch.y)<3.5 and absf(position.x-patch.x)<2.65:
			in_sand=true
			cap=minf(cap,5.5)
	# --- longitudinal motion: softer throttle, progressive braking, coast rolling drag ---
	var grade=sin(rotation.x) if contacts>0 else 0.
	var drive_in=clampf(-axes.y,-1.0,1.0)
	var steer_in=clampf(-axes.x,-1.0,1.0)
	var load_ratio=rig.mass/2640. if rig else 0.0
	var mass_factor=1.0+maxf(0.0,load_ratio)*0.85
	var no_power=exp_stalled or util.factor()<=0 or !all_wheels_installed() or !fuel_tank_installed or fuel_capacity()<=0.
	var previous=speed
	if !driver or no_power or absf(drive_in)<0.02:
		var coast:=8.0 if !driver else (1.05+0.022*speed*speed)*(0.6 if in_sand else 1.0)
		if no_power and driver:coast=maxf(coast,3.0)
		speed=move_toward(speed,0.0,dt*coast)
	else:
		var rev_cap=minf(6.0,cap*0.45)
		var target_speed=drive_in*(cap if drive_in>0.0 else rev_cap)
		target_speed-=absf(drive_in)*grade*6.5
		if speed*target_speed<-0.02:
			# pressing against current motion: progressive braking to a stop, then reverse
			var brake_rate=(9.0 if absf(drive_in)>0.3 else 6.2)/mass_factor
			if in_sand:brake_rate*=0.85
			speed=move_toward(speed,0.0,dt*brake_rate)
		else:
			var want_away:=absf(target_speed)>absf(speed)
			var rate:=0.0
			if want_away:
				rate=((4.4 if drive_in>0.0 else 3.4)*maxf(0.35,util.factor())*exp_turbo)/mass_factor
			else:
				rate=1.6/(1.0+maxf(0.0,load_ratio)*0.35)
			speed=move_toward(speed,target_speed,dt*rate)
	# --- steering / yaw inertia ---
	# cockpit wheel + front wheel visuals still follow input quickly (kept compatible with tests)
	steer.rotation.z=move_toward(steer.rotation.z,-axes.x*.61,dt*5.)
	var speed_frac=clampf(absf(speed)/maxf(cap,1.0),0.0,1.0)
	var steer_limit=lerpf(1.0,0.72,speed_frac)
	var steer_target=steer_in*steer_limit
	if !driver:
		steer_target=0.0
	var srate:=7.2 if (absf(steer_target)<0.02 or steer_target*steer_phi<0.0) else 3.7
	if !driver:srate=8.0
	steer_phi=move_toward(steer_phi,steer_target,dt*srate)
	# low-speed yaw ramps in; high speed reduces yaw gain and clamps lateral acceleration
	var grip_low=clampf(absf(speed)/0.85,0.0,1.0)
	var yaw_gain=lerpf(1.04,0.36,speed_frac)
	var yaw_target=steer_phi*yaw_gain*grip_low*signf(speed)
	var max_lat=4.2 if !in_sand else 3.0
	if absf(speed)>1.0:
		var max_yaw=max_lat/absf(speed)
		yaw_target=clampf(yaw_target,-max_yaw,max_yaw)
	var yaw_accel=4.0*(1.0-maxf(0.0,load_ratio)*0.10)
	if in_sand:yaw_accel*=0.80
	if !driver:yaw_accel=9.0
	yaw_rate=move_toward(yaw_rate,yaw_target,dt*yaw_accel)
	if absf(speed)<0.04:yaw_rate=move_toward(yaw_rate,0.0,dt*10.0)
	if absf(yaw_rate)>0.0001:
		rotation.y=wrapf(rotation.y+yaw_rate*dt,-PI,PI)
	var before=position
	position+=Vector3.FORWARD.rotated(Vector3.UP,rotation.y)*speed*dt
	# Open world 16 x 10 km: no road corridor clamp. Bound by map edges, deep water
	# and solid town buildings / landmark walls.
	var inside=position.x>=GameState.WORLD_MIN_X and position.x<=GameState.WORLD_MAX_X and position.z>=GameState.WORLD_MIN_Z and position.z<=GameState.WORLD_MAX_Z
	var blocked=!inside or GameState.is_deep_water(position)
	if !blocked and obstacle_box:
		var space=get_world_3d().direct_space_state
		var q=PhysicsShapeQueryParameters3D.new()
		q.shape=obstacle_box
		q.transform=Transform3D(Basis(Vector3.UP,rotation.y),Vector3(position.x,position.y+1.5,position.z))
		q.collision_mask=32
		blocked=space.intersect_shape(q,1).size()>0
	if blocked:
		position=before
		if absf(speed)>.5:
			if rig:rig.strike(signf(before.x),absf(speed)*.35)
			shock(absf(speed)*.45)
			speed=move_toward(speed,0.,dt*30.)
		yaw_rate=move_toward(yaw_rate,0.0,dt*6.0)
	if rig and speed!=0. and rig.obstacle(before):
		position=before
		shock(absf(speed))
		speed=0.
		yaw_rate=0.0
	roll_speed+=clampf(-clampf(yaw_rate,-.55,.55)*speed*.22,-1.15,1.15)*dt*(1.+(rig.moment.y/2050. if rig else 0.))
	pitch_speed-=(speed-previous)*.021
	suspend(dt)
	var distance=Vector2(position.x-before.x,position.z-before.z).length()
	GameState.fuel=maxf(0.,GameState.fuel-GameState.fuel_cost(distance,rig.mass if rig else 0.))
	GameState.parked=absf(speed)<.12
