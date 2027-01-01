extends Node3D
const G=preload("res://scripts/Geo.gd")
const MOUTH=AABB(Vector3(-.09,-.36,-.41),Vector3(.63,.72,.82))
var opened=false
var hinge
var gauge
var sign_label
var world
var shown_cap=-1.

func _ready():
	world=get_parent().get_parent()
	position=Vector3(1.58,1.033,1.75)
	G.part(self,Vector3.ZERO,Vector3(.096,.815,.967),"273d46","rubber",.043)
	G.part(self,Vector3(.041,0,0),Vector3(.045,.763,.92),"de9338","alloy",.021)
	G.part(self,Vector3(.059,0,0),Vector3(.027,.692,.854),"0f2026","rubber",.012)
	for signum in [-1,1]:
		for i in 7:
			G.part(self,Vector3(.079,signum*.302,(i-3)*.112),Vector3(.025,.048,.069),"ffa835").rotation.x=.38
		for j in 8:
			G.part(self,Vector3(.079,signum*.216,(j-3.5)*.096),Vector3(.04,.077,.073),"6b7977","steel",.013)
	gauge=G.sign_text(self,Vector3(.088,0,0),"","9bffdc",.112,PI*.5)
	hinge=G.group(self,Vector3(.11,.411,0))
	G.part(hinge,Vector3(0,-.41,0),Vector3(.068,.802,.951),"f5edda","enamel",.032)
	G.part(hinge,Vector3(.036,-.24,0),Vector3(.022,.203,.95),"297872","enamel",.009)
	sign_label=G.sign_text(hinge,Vector3(.05,-.24,0),"FUEL   /   %d L"%int(capacity()),"fff7de",.108,PI*.5)
	G.part(hinge,Vector3(.034,-.585,0),Vector3(.034,.124,.31),"213942","rubber")
	G.part(hinge,Vector3(.058,-.557,0),Vector3(.036,.04,.27),"db9944","alloy")
	for z in [-.32,.32]:
		G.cyl(hinge,Vector3(0,0,z),.043,.184,"526065").rotation.x=PI*.5

func capacity() -> float:
	var c=get_parent()
	if c and c.has_method("fuel_capacity"):return c.fuel_capacity()
	return 100.

func _process(dt):
	hinge.rotation.z=move_toward(hinge.rotation.z,1.79 if opened else 0.,dt*5.)
	var cap=capacity()
	if cap!=shown_cap:
		shown_cap=cap
		if sign_label:sign_label.text="FUEL   /   %d L"%int(roundi(cap))
	if !visible:return
	gauge.text="%03d / %d L"%[roundi(minf(GameState.fuel,cap)),roundi(cap)]

func aimed(p):
	if !visible or !is_visible_in_tree() or capacity()<=0.:return false
	if p.inside or p.hammer:return false
	var a=to_local(p.eye())
	if a.x<.035:return false
	var b=a+global_basis.inverse()*p.aim()*3.8
	return AABB(Vector3(-.04,-.43,-.51),Vector3(.21,.88,1.02)).intersects_segment(a,b)!=null

func staged():
	return to_global(Vector3(.435,0,0))

func interact(p):
	var cap=capacity()
	if cap<=0.:return
	if !GameState.parked:
		world.note(p,"请先停车")
	elif p.held<0:
		opened=!opened
	elif !opened:world.note(p,"先放下货物，打开油箱盖")
	elif GameState.fuel>=cap-.01:world.note(p,"油箱已满")
	elif p.held in world.cargo.goods:
		var b=world.cargo.goods[p.held]
		if b.get_meta("holder")!=p.peer:return
		if !MOUTH.grow(.16).has_point(to_local(b.position)):
			world.note(p,"让货物靠近压油口")
		elif consume(p.held,b):p.held=-1

# Only accept cargo released by a gravity gun. Parked or carried loads are safe.
func tick():
	var cap=capacity()
	if !visible or !GameState.parked or cap<=0.:opened=false
	if !opened or GameState.fuel>=cap-.01:return
	for id in world.cargo.goods.keys():
		var b=world.cargo.goods[id]
		if b.get_meta("holder")!=0 or b.get_meta("released",-300)<Engine.get_physics_frames()-120:continue
		if MOUTH.has_point(to_local(b.position)):consume(id,b)

func consume(id,b):
	var cap=capacity()
	if cap<=0. or b.get_meta("kind")>=3 or b.hp<=0 or GameState.fuel>=cap-.01:return false
	var amount=minf(cap-GameState.fuel,world.cargo.TYPES[b.get_meta("kind")].liters)
	GameState.fuel+=amount
	world.cargo.remove(id)
	var msg="压油完成    + %.1f L"%amount
	world.toast(msg)
	if NetworkManager.hosting:world.toast.rpc(msg)
	SaveSystem.save_station(world.grid,world.cargo)
	return true

func describe(p,ui,goods):
	if !aimed(p):return
	var cap=capacity()
	ui.detail.text="压油口   /   %.1f L  ·  %d L"%[GameState.fuel,roundi(cap)]
	if !GameState.parked:ui.bottom.text="停车后可加油"
	elif !opened:ui.bottom.text="E 打开油箱盖" if p.held<0 else "先放下货物，打开油箱盖"
	elif p.held not in goods:ui.bottom.text="E 关闭油箱盖    /    用牵引手套投入货物"
	elif GameState.fuel>=cap-.01:ui.bottom.text="油箱已满"
	else:
		var liters=world.cargo.TYPES[goods[p.held].get_meta("kind")].liters
		ui.bottom.text="E 放入    /    右键 投入    /    消耗货物  + %.1f L"%minf(liters,cap-GameState.fuel)
