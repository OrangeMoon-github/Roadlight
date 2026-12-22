extends Node
# Exercise normal menu and keyboard handlers, including W held on arrival.
func press(key,down=true):
	var e=InputEventKey.new()
	e.keycode=key
	e.pressed=down
	Input.parse_input_event(e)
	await get_tree().physics_frame
	await get_tree().physics_frame

func _ready():
	SaveSystem.path="user://input_test_%s.json"%OS.get_process_id()
	var w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	await get_tree().process_frame
	w.ui.options[0].pressed.emit()
	assert(w.active)
	await press(KEY_W)
	for i in 1300:
		if GameState.parked:
			break
		await get_tree().physics_frame
	await press(KEY_W,false)
	assert(GameState.parked and GameState.leg==1 and w.cargo.goods.size()==7)
	assert(absf(GameState.fuel-50)<.02)
	await press(KEY_E)
	await press(KEY_E,false)
	await press(KEY_F)
	await press(KEY_F,false)
	assert(!w.players[1].inside)
	await press(KEY_F)
	await press(KEY_F,false)
	assert(w.players[1].inside)
	await press(KEY_E)
	await press(KEY_E,false)
	assert(w.players[1].driving())
	await press(KEY_SPACE)
	await press(KEY_SPACE,false)
	assert(!GameState.parked and w.car.position.z==0)
	print("PASS menu, normal road, auto-stop, keyboard transitions and departure")
	get_tree().quit()
