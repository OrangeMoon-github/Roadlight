extends Node
const VERSION=2
var path="user://roadlight_1.json"

func save_station(grid,cargo):
	if !multiplayer.is_server() or !GameState.parked:
		return
	# Save the remaining IDs so selling, then loading, never duplicates goods.
	var data={"version":VERSION,"state":GameState.pack(),"grid":grid.cells,
		"temp":grid.temperature,"remaining":cargo.goods.keys()}
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if !f:
		EventBus.notice.emit("站点存档写入失败")
		return
	f.store_string(JSON.stringify(data))
	f.close()
	if DirAccess.rename_absolute(path+".tmp",path)!=OK:
		EventBus.notice.emit("无法替换旧存档")

func read_station():
	if !FileAccess.file_exists(path):
		return {}
	var d=JSON.parse_string(FileAccess.get_file_as_string(path))
	if !(d is Dictionary) or d.get("version")!=VERSION:
		return {}
	for key in ["state","grid","temp","remaining"]:
		if !(d.get(key) is Array):
			return {}
	if d.state.size()!=7 or d.grid.size()!=8 or d.temp.size()!=2 or !d.state[6]:
		return {}
	for key in ["state","grid","temp","remaining"]:
		for n in d[key]:
			if typeof(n) not in [TYPE_FLOAT,TYPE_INT,TYPE_BOOL]:
				return {}
	if d.state[4]<1 or d.state[4]>4:
		return {}
	return d
