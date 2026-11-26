extends Node
## Сетевой слой. Автолоад: Net.
## Шаг 1: host/join на ENet и учёт пиров. Синхронизация мира — следующий шаг.

signal peer_joined(id: int)
signal peer_left(id: int)
signal connected
signal connection_failed

const PORT := 27015

var is_host := false


func _ready() -> void:
	var mode := OS.get_environment("NET")
	if mode == "host":
		call_deferred("_dev_host")
	elif mode == "join":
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


func peer_count() -> int:
	return multiplayer.get_peers().size()


func _on_peer_connected(id: int) -> void:
	print("NET peer joined %d" % id)
	peer_joined.emit(id)


func _on_peer_disconnected(id: int) -> void:
	print("NET peer left %d" % id)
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
	host_game()
	await get_tree().create_timer(12.0).timeout
	print("NET host done peers=%d" % peer_count())
	get_tree().quit()


func _dev_join() -> void:
	await get_tree().create_timer(0.5).timeout
	join_game()
	await get_tree().create_timer(5.0).timeout
	print("NET client done")
	get_tree().quit()
