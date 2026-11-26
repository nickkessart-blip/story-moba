extends Node
## Сетевой слой. Автолоад: Net.
## Host-authoritative фундамент: ENet host/join, старт матча, RPC действий героя.
## Синхронизация всех юнитов и коррекция дрейфа — следующий шаг.

signal peer_joined(id: int)
signal peer_left(id: int)
signal connected
signal connection_failed
signal action_received(sender: int, action: String, data: Array)

const PORT := 27015

var is_host := false
var in_game := false
var _started_peers: Dictionary = {}


func _ready() -> void:
	var coop := OS.get_environment("COOP")
	if coop == "host":
		call_deferred("_dev_host")
	elif coop == "join":
		call_deferred("_dev_join")


func host_game(max_players := 4) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, max_players - 1)
	if err != OK:
		push_error("Net: cannot host (%s)" % err)
		return err
	multiplayer.multiplayer_peer = peer
	is_host = true
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	print("NET host on %d" % PORT)
	return OK


func join_game(address := "127.0.0.1") -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, PORT)
	if err != OK:
		push_error("Net: cannot join (%s)" % err)
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	print("NET join %s:%d" % [address, PORT])
	return OK


func leave() -> void:
	multiplayer.multiplayer_peer = null
	is_host = false
	in_game = false


func mark_in_game() -> void:
	in_game = true
	if is_host and Game.net_mode == "host":
		for id in multiplayer.get_peers():
			send_start(id)


func peer_count() -> int:
	return multiplayer.get_peers().size()


func broadcast_action(action: String, data: Array) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	rpc_action.rpc(multiplayer.get_unique_id(), action, data)


@rpc("any_peer", "call_remote", "reliable")
func rpc_action(sender: int, action: String, data: Array) -> void:
	action_received.emit(sender, action, data)


@rpc("authority", "call_remote", "reliable")
func rpc_start(mission: String, seed: int, host_hero: String, client_hero: String) -> void:
	Game.net_mode = "client"
	Game.selected_mission_id = mission
	Game.net_seed = seed
	Game.host_hero = host_hero
	Game.client_hero = client_hero
	Game.continue_from_save = false
	get_tree().change_scene_to_file("res://main.tscn")


func send_start(peer_id: int) -> void:
	if _started_peers.has(peer_id):
		return
	_started_peers[peer_id] = true
	rpc_start.rpc_id(peer_id, Game.selected_mission_id, Game.net_seed, Game.host_hero, Game.client_hero)


func _on_peer_connected(id: int) -> void:
	print("NET peer joined %d" % id)
	peer_joined.emit(id)
	if Game.net_mode == "host" and in_game:
		send_start(id)
		get_tree().reload_current_scene()


func _on_peer_disconnected(id: int) -> void:
	print("NET peer left %d" % id)
	_started_peers.erase(id)
	peer_left.emit(id)


func _on_connected() -> void:
	print("NET connected")
	connected.emit()


func _on_connection_failed() -> void:
	print("NET connection failed")
	connection_failed.emit()


func _on_server_disconnected() -> void:
	print("NET server disconnected")


func _dev_host() -> void:
	if host_game() != OK:
		get_tree().quit()
		return
	Game.net_mode = "host"
	Game.net_seed = 424242
	Game.host_hero = "atlas"
	Game.client_hero = "rin"
	get_tree().change_scene_to_file("res://main.tscn")
	await get_tree().create_timer(25.0).timeout
	print("NET host done")
	get_tree().quit()


func _dev_join() -> void:
	if join_game() != OK:
		get_tree().quit()
		return
	await get_tree().create_timer(15.0).timeout
	print("NET client timeout")
	get_tree().quit()
