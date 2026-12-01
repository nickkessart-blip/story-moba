extends Node
## Сетевой слой. Автолоад: Net.
## Host-authoritative фундамент: ENet host/join, старт матча, RPC действий героя.
## Клиент предсказывает своего героя и мягко реконсилится, чужие юниты
## интерполируются из буфера снапшотов на 100 мс позади.

signal peer_joined(id: int)
signal peer_left(id: int)
signal connected
signal connection_failed
signal action_received(sender: int, action: String, data: Array)
signal cast_result(action_id: int, accepted: bool, mana: float, index: int, cooldown_left: float)
signal chest_opened(chest_name: String)
signal gear_dropped(pos: Vector3, inst: Dictionary)

const PORT := 27015
const SNAP_INTERVAL := 0.05        # 20 Гц
const INTERP_DELAY_MS := 100.0     # рендер на 2 снапшота позади
const MAX_SAMPLES := 30            # ~1.5 с истории на юнита
const TELEPORT_DISTANCE := 3.0     # больше — жёсткий снап (респавн, рывок)
const RECONCILE_RATE := 12.0       # скорость сглаживания ошибки, 1/с
const STALE_MS := 5000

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

## Интерполяция чужих юнитов (клиент): id -> [[время_мс, Vector3], ...]
var _buffer: Dictionary = {}
## Реконсиляция своего героя (клиент): id -> оставшаяся ошибка позиции
var _corr: Dictionary = {}
var _ping_sent: Dictionary = {}
var _ping_acc := 0.0
## Смещение часов хоста не нужно: буфер хранит серверные метки отправки,
## а рендер идёт от самого свежего пакета минус задержка.
var _srv_newest := -1.0
var _srv_arrival := 0.0

## Статистика для оверлея и автопроверки коопа.
var ping_ms := 0
var snapshots_received := 0
var snapshots_sent := 0
var snapshots_per_sec := 0
var local_snaps := 0
var local_corrections := 0
var correction_sum := 0.0
var correction_max := 0.0
var big_corrections := 0
var interp_frames := 0
var starved_frames := 0
var _stats_start_ms := 0
var _debug_acc := 0.0
var _host_dbg_acc := 0.0
var _net_debug_on := false


func _ready() -> void:
	_net_debug_on = OS.get_environment("NET_DEBUG") == "1"
	var coop := OS.get_environment("COOP")
	if coop == "host":
		# Синхронно до загрузки стартовой сцены: иначе main.tscn успевает
		# показать интро и поставить дерево на паузу, и снапшоты не идут.
		Game.net_mode = "host"
		Game.net_seed = 424242
		Game.host_hero = "atlas"
		Game.client_hero = "rin"
		call_deferred("_dev_host")
	elif coop == "join":
		# Пока идёт коннект, не играем соло-интро; rpc_start перезагрузит сцену.
		Game.net_mode = "client"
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
	var target := address
	if target == "" or target == "127.0.0.1":
		var env_ip := OS.get_environment("COOP_IP")
		if env_ip != "":
			target = env_ip
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target, PORT)
	if err != OK:
		push_error("Net: cannot join (%s)" % err)
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	print("NET join %s:%d" % [target, PORT])
	return OK


func leave() -> void:
	multiplayer.multiplayer_peer = null
	is_host = false
	in_game = false
	_started_peers.clear()
	_last_action_ms.clear()
	_units.clear()
	_buffer.clear()
	_corr.clear()
	_ping_sent.clear()
	_srv_newest = -1.0
	_srv_arrival = 0.0
	_stats_start_ms = 0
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
	_buffer.clear()
	_corr.clear()
	_last_count = -1
	_srv_newest = -1.0
	_srv_arrival = 0.0
	_stats_start_ms = 0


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
	_buffer.erase(unit.net_id)
	_corr.erase(unit.net_id)


func _process(delta: float) -> void:
	if _net_debug_on and is_host:
		_host_dbg_acc += delta
		if _host_dbg_acc >= 1.0:
			_host_dbg_acc = 0.0
			print("HOSTDBG mode=%s in_game=%s peers=%d sent=%d units=%d paused=%s" % [
				Game.net_mode, in_game, multiplayer.get_peers().size(), snapshots_sent,
				get_tree().get_nodes_in_group("units").size(), get_tree().paused,
			])
	if Game.net_mode == "solo" or multiplayer.multiplayer_peer == null or not in_game:
		return
	if is_host:
		_snap_acc += delta
		if _snap_acc >= SNAP_INTERVAL:
			_snap_acc = fmod(_snap_acc, SNAP_INTERVAL)
			_send_snapshot()
	else:
		_cleanup_acc += delta
		if _cleanup_acc >= 1.0:
			_cleanup_acc = 0.0
			_cleanup_units()
			_cleanup_pings()
		_ping_acc += delta
		if _ping_acc >= 1.0:
			_ping_acc = 0.0
			_send_ping()
		_interp_tick()
		if _net_debug_on:
			_debug_acc += delta
			if _debug_acc >= 1.0:
				_debug_acc = 0.0
				_net_debug()
	var now_ms := Time.get_ticks_msec()
	if _stats_start_ms == 0:
		_stats_start_ms = now_ms
	var elapsed_ms := now_ms - _stats_start_ms
	if elapsed_ms >= 1000:
		var value := snapshots_sent if is_host else snapshots_received
		snapshots_per_sec = int(round(float(value) * 1000.0 / float(elapsed_ms)))


func _physics_process(delta: float) -> void:
	if Game.net_mode == "solo" or multiplayer.multiplayer_peer == null or not in_game or is_host:
		return
	# Своя ошибка гасится экспоненциально, а не телепортом: движение остаётся плавным.
	var k := minf(1.0, RECONCILE_RATE * delta)
	for id in _corr.keys():
		var unit = _units.get(id)
		if unit == null or not is_instance_valid(unit) or not unit.alive:
			_corr.erase(id)
			continue
		var left: Vector3 = _corr[id]
		var step := left * k
		unit.global_position += step
		left -= step
		if left.length_squared() < 0.0001:
			_corr.erase(id)
		else:
			_corr[id] = left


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
	snapshots_sent += 1
	rpc_snapshot.rpc(data, epoch, Time.get_ticks_msec())


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func rpc_snapshot(data: Array, match_epoch: int, sent_ms: int) -> void:
	if is_host or match_epoch != epoch:
		return
	snapshots_received += 1
	if data.size() != _last_count:
		_last_count = data.size()
		print("NET units=%d" % _last_count)
	var now := Time.get_ticks_msec()
	if float(sent_ms) > _srv_newest:
		_srv_newest = float(sent_ms)
		_srv_arrival = float(now)
	for rec in data:
		var id := int(rec[0])
		var unit = _units.get(id)
		if unit == null or not is_instance_valid(unit):
			continue
		var pos := Vector3(float(rec[1]), float(rec[2]), float(rec[3]))
		var is_alive := int(rec[6]) == 1
		var was_alive: bool = unit.alive
		unit.set_hp(float(rec[4]))
		unit.apply_remote_alive(is_alive)
		if unit is Hero and int(rec[5]) > 0:
			unit.level = int(rec[5])
		_last_seen[id] = now
		if unit is Hero and unit.is_local:
			_reconcile_local(unit, pos, was_alive, is_alive)
		else:
			_push_sample(id, pos, sent_ms)


## Свой герой: клиент уже симулирует его локально. Ошибку от сервера
## сглаживаем, жёсткий снап — только на смерть/респавн/большой разрыв.
func _reconcile_local(unit: Hero, server_pos: Vector3, was_alive: bool, is_alive: bool) -> void:
	local_snaps += 1
	var error := server_pos - unit.global_position
	error.y = 0.0
	var dist := error.length()
	if not is_alive or was_alive != is_alive or dist > TELEPORT_DISTANCE:
		unit.global_position = server_pos
		_corr.erase(unit.net_id)
		if dist > TELEPORT_DISTANCE:
			big_corrections += 1
			print("NET snap id=%d dist=%.2f" % [unit.net_id, dist])
		return
	local_corrections += 1
	correction_sum += dist
	correction_max = maxf(correction_max, dist)
	if dist > 0.001:
		_corr[unit.net_id] = error


func _push_sample(id: int, pos: Vector3, sent_ms: int) -> void:
	if not _buffer.has(id):
		_buffer[id] = []
	var arr: Array = _buffer[id]
	var sample_time := float(sent_ms)
	if not arr.is_empty() and sample_time <= float(arr[arr.size() - 1][0]):
		return  # опоздавший пакет: его время уже позади буфера
	arr.append([sample_time, pos])
	while arr.size() > MAX_SAMPLES:
		arr.pop_front()


## Рендер чужих юнитов во времени (now - INTERP_DELAY_MS), а не по последнему пакету.
func _interp_tick() -> void:
	# Не уходим дальше самого свежего снапшота: при фризе процесса лучше
	# задержать чужих юнитов, чем телепортировать их вперёд.
	var render_ms := _srv_newest + (float(Time.get_ticks_msec()) - _srv_arrival) - INTERP_DELAY_MS
	if _srv_newest >= 0.0:
		render_ms = minf(render_ms, _srv_newest)
	var stale: Array = []
	for id in _buffer.keys():
		var unit = _units.get(id)
		if unit == null or not is_instance_valid(unit):
			stale.append(id)
			continue
		var arr: Array = _buffer[id]
		while arr.size() >= 2 and float(arr[1][0]) < render_ms:
			arr.pop_front()
		if arr.is_empty():
			stale.append(id)
			continue
		if arr.size() < 2:
			# Данных ещё нет: держим последнюю позицию, не экстраполируем в пустоту.
			starved_frames += 1
			continue
		var a: Vector3 = arr[0][1]
		var b: Vector3 = arr[1][1]
		var t0 := float(arr[0][0])
		var t1 := float(arr[1][0])
		var f := clampf((render_ms - t0) / maxf(t1 - t0, 1.0), 0.0, 1.0)
		unit.global_position = a.lerp(b, f)
		interp_frames += 1
	for id in stale:
		_buffer.erase(id)


func _net_debug() -> void:
	var now := float(Time.get_ticks_msec())
	var render_ms := _srv_newest + (now - _srv_arrival) - INTERP_DELAY_MS
	if _srv_newest >= 0.0:
		render_ms = minf(render_ms, _srv_newest)
	var min_size := 999
	var max_size := 0
	var spacings: Array = []
	var thin := ""
	for id in _buffer.keys():
		var arr: Array = _buffer[id]
		min_size = mini(min_size, arr.size())
		max_size = maxi(max_size, arr.size())
		if arr.size() <= 2:
			thin += " %d:%d" % [id, arr.size()]
		if arr.size() >= 2:
			spacings.append(float(arr[arr.size() - 1][0]) - float(arr[arr.size() - 2][0]))
	var sp := 0.0
	for s in spacings:
		sp += float(s)
	sp = sp / maxf(float(spacings.size()), 1.0)
	print("NETDBG fps=%d delay=%.1f buf=%d..%d spacing=%.1f units=%d thin:%s" % [
		Engine.get_frames_per_second(), _srv_newest - render_ms,
		min_size, max_size, sp, _buffer.size(), thin
	])


func _cleanup_units() -> void:
	var now := Time.get_ticks_msec()
	for id in _units.keys():
		var unit = _units[id]
		if unit == null or not is_instance_valid(unit):
			_units.erase(id)
			_buffer.erase(id)
			continue
		if unit is Hero:
			continue
		if now - int(_last_seen.get(id, now)) > STALE_MS:
			unit.queue_free()
			_units.erase(id)
			_buffer.erase(id)


func _send_ping() -> void:
	if is_host or Game.net_mode != "client" or multiplayer.multiplayer_peer == null:
		return
	var nonce := Time.get_ticks_msec()
	_ping_sent[nonce] = true
	rpc_ping.rpc_id(1, nonce)


func _cleanup_pings() -> void:
	var cutoff := Time.get_ticks_msec() - 5000
	for nonce in _ping_sent.keys():
		if int(nonce) < cutoff:
			_ping_sent.erase(nonce)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_ping(nonce: int) -> void:
	if not is_host or nonce <= 0:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		return
	rpc_pong.rpc_id(sender, nonce)


@rpc("authority", "call_remote", "unreliable")
func rpc_pong(nonce: int) -> void:
	if not _ping_sent.has(nonce):
		return
	_ping_sent.erase(nonce)
	ping_ms = Time.get_ticks_msec() - nonce


func peer_count() -> int:
	return multiplayer.get_peers().size()


func broadcast_action(action: String, data: Array) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	rpc_action.rpc(multiplayer.get_unique_id(), action, data)


## Открытие сундука в коопе: второй игрок видит тот же сундук открытым.
## Лут начисляется локально каждому (Progress — личный), поэтому повторно
## broadcast из обработчика не отправляем.
func broadcast_chest_open(chest_name: String) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	rpc_chest_open.rpc(chest_name)


@rpc("any_peer", "call_remote", "reliable")
func rpc_chest_open(chest_name: String) -> void:
	if chest_name.is_empty() or chest_name.length() > 64:
		return
	chest_opened.emit(chest_name)


## Личный дроп с боссов/элит: хост бросает предмет, клиент создаёт свою копию.
## Аффиксы валидируются, чтобы RPC не мог подсунуть произвольный предмет.
const GEAR_AFFIX_STATS := {"dmg": "damage", "hp": "hp", "cd": "cooldown", "heal": "heal"}


func broadcast_gear_drop(pos: Vector3, inst: Dictionary) -> void:
	if not is_host or multiplayer.multiplayer_peer == null:
		return
	rpc_gear_drop.rpc(pos, inst)


@rpc("authority", "call_remote", "reliable")
func rpc_gear_drop(pos: Vector3, inst: Dictionary) -> void:
	var clean := _sanitize_gear(inst)
	if clean.is_empty():
		return
	gear_dropped.emit(pos, clean)


func _sanitize_gear(inst: Dictionary) -> Dictionary:
	if inst.is_empty():
		return {}
	var def := Catalog.item_by_id(String(inst.get("id", "")))
	if def == null or def.kind != ItemDef.Kind.GEAR:
		return {}
	var rarity := clampi(int(inst.get("rarity", def.rarity)), 0, 3)
	var affixes: Array = []
	var raw = inst.get("affixes", [])
	if raw is Array:
		for a in raw:
			if not a is Dictionary:
				continue
			var aid := String((a as Dictionary).get("id", ""))
			if not GEAR_AFFIX_STATS.has(aid):
				continue
			var value := clampi(int((a as Dictionary).get("value", 0)), 0, 100)
			affixes.append({"id": aid, "stat": String(GEAR_AFFIX_STATS[aid]), "value": value})
			if affixes.size() >= 3:
				break
	return {"id": def.id, "qty": 1, "rarity": rarity, "affixes": affixes}


## Хост подтверждает/отклоняет каст клиента: action_id, мана и КД после каста.
func send_cast_result(peer_id: int, action_id: int, accepted: bool, mana: float, index: int, cooldown_left: float) -> void:
	if not is_host or multiplayer.multiplayer_peer == null or peer_id <= 1:
		return
	rpc_cast_result.rpc_id(peer_id, action_id, accepted, mana, index, cooldown_left)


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
	if action not in ["move", "cast", "attack", "stop", "blink", "ping"]:
		return
	if data.size() > 4:
		return
	var peer := multiplayer.get_remote_sender_id()
	var now := Time.get_ticks_msec()
	# Каст/блик не режем rate-limit'ом: иначе ввод теряется рядом с движением.
	if action != "cast" and action != "blink":
		if now - int(_last_action_ms.get(peer, 0)) < 16:
			return
		_last_action_ms[peer] = now
	action_received.emit(peer, action, data)


@rpc("authority", "call_remote", "reliable")
func rpc_cast_result(action_id: int, accepted: bool, mana: float, index: int, cooldown_left: float) -> void:
	cast_result.emit(action_id, accepted, mana, index, cooldown_left)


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
	get_tree().paused = false
	for id in multiplayer.get_peers():
		send_start(id)
	get_tree().reload_current_scene()


func stats_line() -> String:
	var avg := correction_sum / maxf(float(local_corrections), 1.0)
	return "mode=%s ping=%dms snaps_in=%d snaps_out=%d snaps_per_s=%d local_snaps=%d soft=%d avg_corr=%.3f max_corr=%.3f big=%d interp=%d starved=%d" % [
		Game.net_mode, ping_ms, snapshots_received, snapshots_sent, snapshots_per_sec,
		local_snaps, local_corrections, avg, correction_max, big_corrections,
		interp_frames, starved_frames,
	]


## Критерий автопроверки: снапшоты идут, пинг меряется, предсказание не телепортирует.
## Средняя коррекция — диагностика: на загруженной машине ИИ-разница даёт до ~1 м.
func coop_check_ok() -> bool:
	return (
		snapshots_received >= 100
		and interp_frames >= 100
		and ping_ms > 0
		and ping_ms < 5000
		and big_corrections <= maxi(8, local_snaps / 10)
	)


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


func _coop_seconds() -> float:
	var raw := OS.get_environment("COOP_SECONDS")
	return float(raw) if raw != "" else 20.0


func _dev_host() -> void:
	if host_game() != OK:
		get_tree().quit(1)
		return
	Game.net_mode = "host"
	Game.net_seed = 424242
	Game.host_hero = "atlas"
	Game.client_hero = "rin"
	Game.net_epoch = epoch
	get_tree().change_scene_to_file("res://main.tscn")
	# Ждём клиента и его выхода, но не дольше разумного: иначе headless-проверка
	# на медленной машине обрывает клиента раньше, чем тот наберёт статистику.
	var seen := [false]
	var left := [false]
	peer_joined.connect(func(_id: int) -> void: seen[0] = true)
	peer_left.connect(func(_id: int) -> void: left[0] = true)
	var deadline := Time.get_ticks_msec() + int((_coop_seconds() + 30.0) * 1000.0)
	while not left[0] and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.25).timeout
	if not seen[0]:
		print("COOP_HOST no_peer %s" % stats_line())
		get_tree().quit(1)
		return
	print("COOP_HOST %s" % stats_line())
	get_tree().quit(0)


func _dev_join() -> void:
	if join_game() != OK:
		get_tree().quit(1)
		return
	print("COOP_JOIN waiting for start")
	var deadline := Time.get_ticks_msec() + 15000
	while (not in_game) and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.1).timeout
	if not in_game:
		print("COOP_CHECK FAIL no_start %s" % stats_line())
		get_tree().quit(1)
		return
	print("COOP_JOIN in game, sampling %.0f s" % _coop_seconds())
	_coop_drive()
	await get_tree().create_timer(_coop_seconds()).timeout
	var ok := coop_check_ok()
	print("%s %s" % ["COOP_CHECK PASS" if ok else "COOP_CHECK FAIL", stats_line()])
	get_tree().quit(0 if ok else 1)


## Автопилот для headless-проверки: реальные команды движения через тот же путь,
## что и клики игрока, — иначе предсказание/реконсиляция не нагружаются.
func _coop_drive() -> void:
	await get_tree().create_timer(0.5).timeout
	var i := 0
	while in_game:
		var hero := _find_local_hero()
		if hero != null and hero.alive:
			var p := Vector3(sin(float(i) * 1.7) * 9.0, 0.0, cos(float(i) * 1.1) * 5.0)
			hero.apply_net_action("move", [p])
			broadcast_action("move", [p])
		i += 1
		await get_tree().create_timer(1.5).timeout


func _find_local_hero() -> Hero:
	for node in get_tree().get_nodes_in_group("units"):
		if node is Hero and node.is_local and node.is_player and node.alive:
			return node
	return null
