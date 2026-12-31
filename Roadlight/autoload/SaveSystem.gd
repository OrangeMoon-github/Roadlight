extends Node
## Version 8 save format for the rebuilt extension + furniture systems.
## Old version 2-7 saves are backed up to *.legacy.bak and not loaded (the
## systems were deliberately redesigned; user approved breaking old saves).
const VERSION=8
const DEFAULT_PATH="user://roadlight_4.json"
var path=DEFAULT_PATH

func save_station(grid,cargo):
	if NetworkManager.online and !NetworkManager.hosting:return
	var car=grid.get_parent()
	var world=car.get_parent()
	if world.get("expedition_session")==true:return
	if 1 not in world.players:return
	var rig=car.rig
	var cabin=car.cabin
	var survivor=world.players[1].life
	if world.get("combat") and world.combat.relay.active():survivor=world.combat.relay.road_life
	var player_data=survivor.pack()
	player_data[3]=Array(player_data[3])
	var contents=[]
	for bytes in cabin.contents():contents.append(Array(bytes))
	var loose=[]
	for id in cargo.goods:
		var b=cargo.goods[id]
		loose.append([id,b.get_meta("kind"),b.hp,b.position.x,b.position.y,b.position.z,
			b.quaternion.x,b.quaternion.y,b.quaternion.z,b.quaternion.w])
	var data={
		"version":VERSION,
		"state":GameState.pack(),
		"build":rig.pack(),
		"furniture":cabin.pack(),
		"contents":contents,
		"utility":world.utility.state(),
		"grid":Array(grid.pack()),
		"loose":loose,
		"stations":cargo.stations,
		"taken":world.supplies.taken,
		"drops":world.supplies.dropped,
		"props":Array(world.props.pack()),
		"tires":car.tire_data(),
		"refinery":car.refinery.opened,
		"car":[car.position.x,car.position.y,car.position.z,car.rotation.y],
		"switches":[car.headlights,car.opened[0],car.opened[1]],
		"survivor":player_data,
		"maps":GameState.pack_maps()
	}
	# Keep a backup when replacing an older-format save.
	if FileAccess.file_exists(path):
		var old=JSON.parse_string(FileAccess.get_file_as_string(path))
		if old is Dictionary and int(old.get("version",0))!=VERSION:
			DirAccess.copy_absolute(path,path+".legacy.bak")
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if !f:
		EventBus.notice.emit("存档写入失败")
		return
	f.store_string(JSON.stringify(data))
	f.close()
	if DirAccess.rename_absolute(path+".tmp",path)!=OK:EventBus.notice.emit("无法替换旧存档")

func read_station():
	if !FileAccess.file_exists(path):return {}
	var d=JSON.parse_string(FileAccess.get_file_as_string(path))
	if !(d is Dictionary) or int(d.get("version",0))!=VERSION:return {}
	for key in ["state","build","furniture","contents","utility","grid","loose","survivor","car","switches"]:
		if !d.has(key):return {}
	if !(d.build is Dictionary) or !d.build.has("main"):return {}
	if !(d.furniture is Array) or d.furniture.size()<2:return {}
	if !(d.contents is Array) or !(d.utility is Array) or !(d.loose is Array):return {}
	if !(d.state is Array) or d.state.size()!=7:return {}
	if !(d.car is Array) or d.car.size()!=4 or !(d.switches is Array) or d.switches.size()!=3:return {}
	if !(d.survivor is Array) or d.survivor.size()<4 or !(d.survivor[3] is Array) or d.survivor[3].size()%2:return {}
	for row in d.loose:
		if !(row is Array) or row.size() not in [6,10]:return {}
	for row in d.contents:
		if !(row is Array) or row.size()%2:return {}
	return d

func restore(data,grid,cargo):
	var car=grid.get_parent()
	var world=car.get_parent()
	var rig=car.rig
	var cabin=car.cabin
	world.supplies.sync(int(data.get("taken",0)))
	world.supplies.sync_drops(data.get("drops",[]))
	world.props.sync(PackedByteArray(data.get("props",[])))
	car.restore_tires(data.get("tires",{}))
	GameState.unpack(data.state)
	GameState.unpack_maps(data.get("maps",{}))
	GameState.parked=true
	# Restore vehicle build first so furniture validation sees the right geometry.
	rig.syncing=true
	rig.sync(data.build)
	rig.syncing=false
	cabin.sync(data.furniture)
	cabin.restore_contents(data.contents)
	world.utility.restore(data.utility)
	car.position=Vector3(data.car[0],data.car[1],data.car[2])
	car.rotation.y=data.car[3]
	car.headlights=data.switches[0]
	car.opened=[data.switches[1],data.switches[2]]
	car.opening=[1. if car.opened[0] else 0.,1. if car.opened[1] else 0.]
	car.refinery.opened=bool(data.get("refinery",false))
	grid.sync(PackedByteArray(data.grid))
	cargo.stations=int(data.get("stations",0))
	cargo.clear_all()
	cargo.stations=int(data.get("stations",0))
	for r in data.loose:
		var b=cargo.create(int(r[0]),int(r[1]),Vector3(r[3],r[4],r[5]))
		b.hp=int(r[2])
		if r.size()==10:
			var q=Quaternion(r[6],r[7],r[8],r[9])
			if q.length_squared()>.001:b.quaternion=q.normalized()
	var survivor=data.survivor.duplicate()
	survivor[3]=PackedByteArray(survivor[3])
	data.survivor=survivor
	car.refresh_controls()
