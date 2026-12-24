extends Node
const VERSION=7
const DEFAULT_PATH="user://roadlight_4.json"
var path=DEFAULT_PATH

func save_station(grid,cargo):
	if NetworkManager.online and !NetworkManager.hosting:return
	var car=grid.get_parent()
	var loose=[]
	for id in cargo.goods:
		var b=cargo.goods[id]
		loose.append([id,b.get_meta("kind"),b.hp,b.position.x,b.position.y,b.position.z,b.quaternion.x,b.quaternion.y,b.quaternion.z,b.quaternion.w])
	if 1 not in car.get_parent().players:return
	var player_data=car.get_parent().players[1].life.pack()
	player_data[3]=Array(player_data[3])
	var storage=[]
	for bytes in car.cabin.contents():storage.append(Array(bytes))
	var angles=[]
	for i in 2:angles.append(-1. if car.hinges[i].powered else car.opening[i])
	var data={"utility":car.get_parent().utility.state(),"rig":car.rig.pack(),"leaves":angles,"props":Array(car.get_parent().props.pack()),"tires":car.tire_data(),"drops":car.get_parent().supplies.dropped,"storage":storage,"cap":car.refinery.opened,"version":VERSION,"state":GameState.pack(),"grid":Array(grid.pack()),
		"taken":car.get_parent().supplies.taken,"cabin":car.cabin.pack(),"survivor":player_data,"loose":loose,"stations":cargo.stations,
		"car":[car.position.x,car.position.y,car.position.z,car.rotation.y],
		"switches":[car.headlights,car.opened[0],car.opened[1]]}
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if !f:
		EventBus.notice.emit("存档写入失败")
		return
	f.store_string(JSON.stringify(data))
	f.close()
	if DirAccess.rename_absolute(path+".tmp",path)!=OK:EventBus.notice.emit("无法替换旧存档")

func read_station():
	var source=path
	if path==DEFAULT_PATH and !FileAccess.file_exists(path):
		for previous in ["user://roadlight_31.json","user://roadlight_3.json","user://roadlight_2.json","user://roadlight_1.json"]:
			if FileAccess.file_exists(previous):
				source=previous
				break
	if !FileAccess.file_exists(source):return {}
	var d=JSON.parse_string(FileAccess.get_file_as_string(source))
	if !(d is Dictionary) or int(d.get("version",0)) not in [2,3,4,5,6,VERSION]:return {}
	for key in ["state","grid"]:
		if !(d.get(key) is Array):return {}
		for n in d[key]:
			if typeof(n) not in [TYPE_FLOAT,TYPE_INT,TYPE_BOOL]:return {}
	if d.state.size()!=7 or d.state[4]<1 or d.state[4]>4:return {}
	if d.version>=4:
		if !(d.get("cabin") is Array) or d.cabin.size() not in [9,12,19] or !(d.get("survivor") is Array) or d.survivor.size() not in [6,10,12]:return {}
		if !(d.survivor[3] is Array) or d.survivor[3].size()%2:return {}
		d.survivor[3]=PackedByteArray(d.survivor[3])
		for i in range(3,d.cabin.size()):
			if !(d.cabin[i] is Array) or d.cabin[i].size() not in [8,12]:return {}
			var row=d.cabin[i]
			if row.size()==12:
				if typeof(row[8]) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(row[8]):return {}
				for j in [9,10,11]:
					if !(row[j] is bool):return {}
		if d.survivor.size()==12:
			for j in [10,11]:
				if typeof(d.survivor[j]) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(d.survivor[j]):return {}
	if d.version>=6:
		if !(d.get("cap") is bool) or !(d.get("storage") is Array) or d.storage.size() not in [5,6]:return {}
		for cells in d.storage:
			if !(cells is Array) or cells.size()>162 or cells.size()%2:return {}
			for n in cells:
				if typeof(n) not in [TYPE_FLOAT,TYPE_INT]:return {}
	if d.has("rig") and !preload("res://scripts/ModuleRig.gd").valid(d.rig):return {}
	if d.has("leaves"):
		if !(d.leaves is Array) or d.leaves.size()!=2:return {}
		for v in d.leaves:
			if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or !is_finite(v) or v< -1 or v>1:return {}
	if d.has("props"):
		if !(d.props is Array) or d.props.size()>2805 or d.props.size()%11:return {}
		for v in d.props:
			if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or v<0 or v>255 or v!=int(v):return {}
	if d.has("tires"):
		if !(d.tires is Dictionary):return {}
		for key in ["LF","RF","LB","RB"]:
			if !preload("res://scripts/TireItem.gd").valid(d.tires.get(key)):return {}
	if d.has("drops"):
		if !(d.drops is Array) or d.drops.size()>preload("res://scripts/Supplies.gd").LIMIT:return {}
		var ids={}
		for row in d.drops:
			if !(row is Array) or row.size() not in [5,6]:return {}
			for v in row:
				if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(v):return {}
			if row[0]<0 or row[0]>=14 or row[1]<0 or row[1]>2:return {}
			if row.size()==6:
				var id=int(row[5])
				if id<360 or id>=408 or ids.has(id):return {}
				row[5]=id
				ids[id]=true
			row[0]=int(row[0])
			row[1]=int(row[1])
	if d.version==2:
		if d.grid.size()!=8 or !(d.get("remaining") is Array):return {}
		for k in d.grid:
			if int(k)<-1 or int(k)>2:return {}
	else:
		if !(d.get("loose") is Array) or !(d.get("car") is Array) or !(d.get("switches") is Array):return {}
		if d.car.size()!=4 or d.switches.size()!=3 or d.grid.size()%3!=0 or !d.has("stations"):return {}
		for row in d.loose:
			if !(row is Array) or row.size() not in [6,10]:return {}
			for n in row:
				if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(n):return {}
			if int(row[1]) not in range(22):return {}
	return d

func restore(data,grid,cargo):
	var car=grid.get_parent()
	car.get_parent().supplies.sync_drops(data.get("drops",[]))
	car.get_parent().props.sync(PackedByteArray(data.get("props",[])))
	car.restore_tires(data.get("tires",{}))
	GameState.unpack(data.state)
	GameState.parked=true
	if data.version==4:car.cabin.restore_legacy(data.cabin)
	elif data.version>=5:car.cabin.sync(data.cabin)
	if data.version>=6:
		car.cabin.restore_contents(data.storage)
		car.refinery.opened=data.cap
	if data.version==2:
		GameState.leg=clampi(GameState.leg,1,GameState.STOPS)
		car.position.z=-GameState.leg*GameState.DISTANCE
		# Every old slot has its own 2x2 block, so migration always fits.
		for i in 8:
			if data.grid[i]>=0:grid.put(grid.legacy_cell(i*4),int(data.grid[i]))
		cargo.populate(GameState.leg)
		for id in cargo.goods.keys():
			if float(id%10) not in data.remaining:cargo.remove(id)
		return
	car.position=Vector3(data.car[0],data.car[1],data.car[2])
	car.rotation.y=data.car[3]
	car.headlights=data.switches[0]
	car.opened=[data.switches[1],data.switches[2]]
	car.opening=[float(car.opened[0]),float(car.opened[1])]
	if data.has("leaves"):
		for i in 2:
			if data.leaves[i]>=0.:
				car.hinges[i].powered=false
				car.opening[i]=data.leaves[i]
	if data.has("rig"):car.rig.sync(data.rig,true)
	if data.has("utility"):car.get_parent().utility.restore(data.utility)
	car.refresh_controls()
	var rows=data.grid.duplicate()
	if data.version<5:
		for i in range(0,rows.size(),3):rows[i]=grid.legacy_cell(int(rows[i]))
	grid.sync(rows)
	cargo.stations=int(data.stations)
	for r in data.loose:
		var b=cargo.create(int(r[0]),int(r[1]),Vector3(r[3],r[4],r[5]))
		b.hp=int(r[2])
		if r.size()==10:
			var q=Quaternion(r[6],r[7],r[8],r[9])
			if q.length_squared()>.001:b.quaternion=q.normalized()
