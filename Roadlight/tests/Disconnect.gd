extends Node
var w
var client
var seen=false
var elapsed=0.0
func _ready():
	SaveSystem.path="user://disconnect_m2_%d.json"%OS.get_process_id()
	client="client" in OS.get_cmdline_user_args()
	w=preload("res://scenes/Main.tscn").instantiate()
	add_child(w)
	w.menu("join" if client else "host")

func _process(dt):
	elapsed+=dt
	if elapsed>16:
		print("FAIL disconnect test")
		get_tree().quit(1)
		return
	if !client:
		if w.players.size()==2:
			if !seen:
				elapsed=0.0
				seen=true
			if elapsed>1.0:
				w.finish("")
				print("PASS host quit")
				get_tree().quit()
	elif w.active:
		seen=true
	elif seen and w.ui.front.visible and !NetworkManager.online:
		print("PASS client returned to menu")
		get_tree().quit()
