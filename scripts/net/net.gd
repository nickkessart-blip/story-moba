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
var epoch := 0
var _started_peers: Dictionary = {}
var _last_action_ms: Dictionary = {}
var _next_id := 0
var _units: Dictionary = {}
var _last_seen: Dictionary = {}
var _snap_acc := 0.0
var _cleanup_acc := 0.0
var _last_count := -1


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
	epoch += 1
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
	_started_peers.clear()
	_last_action_ms.clear()
	Game.net_mode = "solo"


func mark_in_game() -> void:
	in_game = true
	if is_host and Game.net_mode == "host":
		for id in multiplayer.get_peers():
			send_start(id)


func reset_ids() -> void:
	_next_id = 0
	_units.clear()
	_last_seen.clear()
	_last_count = -1


func next_unit_id() -> int:
	_next_id += 1
	return _next_id


func register_unit(unit: Unit) -> void:
	_units[unit.net_id] = unit
	if not is_host:
		_last_seen[unit.net_id] = Time.get_ticks_msec()


func unit_by_id(id: int) -> Unit:
	return _units.get(id)


func unregister_unit(unit: Unit) -> void:
	_units.erase(unit.net_id)


func _process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or not in_game:
		return
	if is_host:
		_snap_acc += delta
		if _snap_acc >= 0.05:
			_snap_acc = 0.0
			_send_snapshot()
	else:
		_cleanup_acc += delta
		if _cleanup_acc >= 1.0:
			_cleanup_acc = 0.0
			_cleanup_units()


func _send_snapshot() -> void:
	var data: Array = []
	for node in get_tree().get_nodes_in_group("units"):
		if node is Unit:
			var lvl := 0
			if node is Hero:
				lvl = node.level
			data.append([
				node.net_id,
				node.global_position.x,
				node.global_position.y,
				node.global_position.z,
				node.hp,
				lvl,
				1 if node.alive else 0,
			])
	if data.is_empty():
		return
	rpc_snapshot.rpc(data, epoch)


@rpc("authority", "call_remote", "unreliable", 2)
func rpc_snapshot(data: Array, match_epoch: int) -> void:
	if is_host or match_epoch != epoch:
		return
	if data.size() != _last_count:
		_last_count = data.size()
		print("NET units=%d" % _last_count)
	var now := Time.get_ticks_msec()
	for rec in data:
		var id := int(rec[0])
		var unit = _units.get(id)
		if unit == null or not is_instance_valid(unit):
			continue
		var pos := Vector3(float(rec[1]), float(rec[2]), float(rec[3]))
		var is_alive := int(rec[6]) == 1
		if unit is Hero and unit.is_local:
			if unit.global_position.distance_to(pos) > 1.0:
				unit.global_position = pos
		else:
			unit.global_position = unit.global_position.lerp(pos, 0.4)
		unit.set_hp(float(rec[4]))
		unit.alive = is_alive
		unit.visible = is_alive
		unit.collision_layer = 1 if is_alive else 0
		if unit is Hero and int(rec[5]) > 0:
			unit.level = int(rec[5])
		_last_seen[id] = now


func _cleanup_units() -> void:
	var now := Time.get_ticks_msec()
	for id in _units.keys():
		var unit = _units[id]
		if unit == null or not is_instance_valid(unit):
			_units.erase(id)
			continue
		if unit is Hero:
			continue
		if now - int(_last_seen.get(id, now)) > 5000:
			unit.queue_free()
			_units.erase(id)


func peer_count() -> int:
	return multiplayer.get_peers().size()


func broadcast_action(action: String, data: Array) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	rpc_action.rpc(multiplayer.get_unique_id(), action, data)


func broadcast_spawn(id: int, kind: String, team: int, pos: Vector3, tier: float) -> void:
	if not is_host or multiplayer.multiplayer_peer == null:
		return
	rpc_spawn.rpc(id, kind, team, pos, tier, epoch)


func broadcast_despawn(id: int) -> void:
	if not is_host or multiplayer.multiplayer_peer == null:
		return
	rpc_despawn.rpc(id, epoch)


func broadcast_stage(index: int, total: int, title: String, hint: String) -> void:
	if not is_host or multiplayer.multiplayer_peer == null:
		return
	rpc_stage.rpc(index, total, title, hint, epoch)


func broadcast_finish(winner: int) -> void:
	if not is_host or multiplayer.multiplayer_peer == null:
		return
	rpc_finish.rpc(winner, epoch)


@rpc("authority", "call_remote", "reliable")
func rpc_spawn(id: int, kind: String, team: int, pos: Vector3, tier: float, match_epoch: int) -> void:
	if is_host or match_epoch != epoch:
		return
	var unit := UnitFactory.make(kind, team, tier)
	unit.net_id = id
	var parent := get_tree().current_scene
	if parent == null:
		return
	parent.add_child(unit)
	unit.global_position = pos


@rpc("authority", "call_remote", "reliable")
func rpc_despawn(id: int, match_epoch: int) -> void:
	if is_host or match_epoch != epoch:
		return
	var unit := unit_by_id(id)
	if unit != null and not (unit is Hero):
		unit.queue_free()


@rpc("authority", "call_remote", "reliable")
func rpc_stage(index: int, total: int, title: String, hint: String, match_epoch: int) -> void:
	if match_epoch != epoch:
		return
	print("NET stage %d/%d: %s" % [index + 1, total, title])
	EventBus.encounter_stage.emit(index, total, title)
	if hint != "":
		EventBus.encounter_hint.emit(hint)


@rpc("authority", "call_remote", "reliable")
func rpc_finish(winner: int, match_epoch: int) -> void:
	if match_epoch != epoch:
		return
	Game.end_match(winner)


@rpc("any_peer", "call_remote", "reliable", 1)
func rpc_action(_sender: int, action: String, data: Array) -> void:
	if action not in ["move", "cast", "attack", "stop"]:
		return
	if data.size() > 4:
		return
	var peer := multiplayer.get_remote_sender_id()
	var now := Time.get_ticks_msec()
	if now - int(_last_action_ms.get(peer, 0)) < 16:
		return
	_last_action_ms[peer] = now
	action_received.emit(peer, action, data)


@rpc("authority", "call_remote", "reliable")
func rpc_start(mission: String, seed: int, host_hero: String, client_hero: String, match_epoch: int) -> void:
	Game.net_mode = "client"
	Game.selected_mission_id = mission
	Game.net_seed = seed
	Game.host_hero = host_hero
	Game.client_hero = client_hero
	Game.net_epoch = match_epoch
	Game.continue_from_save = false
	epoch = match_epoch
	get_tree().change_scene_to_file("res://main.tscn")


func send_start(peer_id: int) -> void:
	if _started_peers.has(peer_id):
		return
	_started_peers[peer_id] = true
	rpc_start.rpc_id(peer_id, Game.selected_mission_id, Game.net_seed, Game.host_hero, Game.client_hero, epoch)


func restart_all() -> void:
	epoch += 1
	_started_peers.clear()
	Game.net_epoch = epoch
	for id in multiplayer.get_peers():
		send_start(id)
	get_tree().reload_current_scene()


func _on_peer_connected(id: int) -> void:
	print("NET peer joined %d" % id)
	peer_joined.emit(id)
	if Game.net_mode == "host" and in_game:
		restart_all()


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
	Game.net_mode = "solo"
	get_tree().change_scene_to_file("res://menu.tscn")


func _dev_host() -> void:
	if host_game() != OK:
		get_tree().quit()
		return
	Game.net_mode = "host"
	Game.net_seed = 424242
	Game.host_hero = "atlas"
	Game.client_hero = "rin"
	Game.net_epoch = epoch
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
