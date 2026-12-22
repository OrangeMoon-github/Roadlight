extends Node3D
const G=preload("res://scripts/Geo.gd")
const Cargo=preload("res://scripts/CargoSystem.gd")
const COLUMNS = 4
var cells = [-1,-1,-1,-1,-1,-1,-1,-1]
var temperature = [22.0,22.0]
var installed={}
var selection
var timer=0.0

func _ready():
	for i in cells.size():
		var p=at(i)
		G.box(self,p,Vector3(.552,.04,.592),"164856" if i<4 else "704b36")
		G.box(self,p+Vector3.UP*.019,Vector3(.497,.012,.527),"476b73" if i<4 else "a66a43")
		G.sign_text(self,p+Vector3.UP*.03,code(i),"ffeda2",.172).rotation.x=-PI/2
	selection=G.group(self)
	for s in [-1,1]:
		G.box(selection,Vector3(.276*s,.051,0),Vector3(.024,.051,.59),"74ffc0")
		G.box(selection,Vector3(0,.051,.285*s),Vector3(.56,.051,.023),"74ffc0")
	selection.hide()

func at(i):
	return Vector3(-.706 if i<4 else .706,.733,.54+.642*(i%4))

func code(i):
	return ("A" if i<4 else "B")+str(i%4+1)

func free_cell(i):
	for j in cells.size():
		var k=posmod(i+j,cells.size())
		if cells[k]<0:
			return k
	return -1

func put(i,k):
	if i<0 or i>=cells.size() or cells[i]>=0 or k<0 or k>=Cargo.TYPES.size():
		return false
	cells[i]=k
	draw_grid()
	EventBus.cargo_installed.emit(floori(i/4.0),i%4,k)
	return true

func draw_grid():
	for i in cells.size():
		if installed.has(i) and installed[i].get_meta("kind")!=cells[i]:
			installed[i].queue_free()
			installed.erase(i)
		if cells[i]>=0 and !installed.has(i):
			var n=Cargo.model(self,cells[i])
			n.position=at(i)+Vector3.UP*.266
			n.set_meta("kind",cells[i])
			installed[i]=n

func tick(dt):
	timer+=dt
	while timer>=1.0:
		timer-=1.0
		for bay in 2:
			var target=22.0
			for j in COLUMNS:
				var k=cells[bay*COLUMNS+j]
				if k>=0:
					target+=Cargo.TYPES[k].heat
			temperature[bay]=lerpf(temperature[bay],target,.18)

func total():
	var sum=0
	for k in cells:
		if k>=0:
			sum+=Cargo.TYPES[k].value
	return sum

func sell():
	var amount=total()
	GameState.credits+=amount
	cells.fill(-1)
	draw_grid()
	return amount

func compress(i):
	if i<0 or i>=8 or cells[i]<0 or GameState.fuel>=99.99:
		return false
	GameState.fuel=minf(100,GameState.fuel+Cargo.TYPES[cells[i]].liters)
	cells[i]=-1
	draw_grid()
	return true
