extends Node
const PORT = 24680
const CAPACITY = 2
signal lost(reason: String)
signal joined
var online := false
var hosting := false

func _ready():
	multiplayer.connected_to_server.connect(func(): joined.emit())
	multiplayer.connection_failed.connect(func(): lost.emit("连接失败，请检查 IP 和 UDP 24680"))
	multiplayer.server_disconnected.connect(func(): lost.emit("房主已离开，连接已关闭"))

func host() -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, CAPACITY - 1)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		online = true
		hosting = true
	return err

func join(ip: String) -> Error:
	if not ip.is_valid_ip_address():
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORT)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		online = true
	return err

func close():
	if online:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	hosting = false
