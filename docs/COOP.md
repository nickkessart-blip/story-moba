# Кооп 2–4 игрока без выделенного сервера

## Статус

- [x] `Net` автолоад: ENet host/join, учёт пиров, сигналы.
- [x] `InputFrame` — структура ввода для будущей передачи по RPC.
- [x] Старт матча по сети: хост и клиент поднимают одну миссию с общим seed.
- [x] Второй герой (Рин) и RPC действий move/cast/stop.
- [x] Seeded RNG для спавна; бот без случайного каста.
- [x] Снапшоты юнитов 20 Гц: позиция, HP, уровень; мягкая коррекция на клиенте.
- [x] Очистка осиротевших юнитов на клиенте (5 с без снапшота), герои не удаляются.
- [x] Клиент не авторитетен: без урона и ИИ для чужих юнитов; атака/цель идут RPC.
- [x] Хост назначает ID; спавн/деспавн идут RPC, клиент не запускает EncounterRunner.
- [x] Этапы и финал миссии синхронизируются RPC.
- [x] Эпоха матча: старые RPC отбрасываются, вход клиента перезапускает всех.
- [x] Выход клиента убирает его героя; дисконнект хоста возвращает клиента в меню.
- [x] Ввод: whitelist действий и лимит 16 мс на пакет.
- [ ] Предсказание своего героя и интерполяция остальных — после LAN-теста.

Тест соединения:

```powershell
$env:NET='host'; godot --headless --path . res://main.tscn
$env:NET='join'; godot --headless --path . res://main.tscn
```

Host-authoritative: хост = игрок 1 и одновременно авторитет. Выделенного сервера нет.
Это осознанный компромисс: хост может читерить, зато нет инфраструктуры и NAT-проблем на LAN.

## Топология

| Параметр | Значение |
|---|---|
| Тик симуляции | 30 Гц (`Engine.physics_ticks_per_second = 30`) |
| Снапшоты | 20 Гц, `unreliable`, канал 2 |
| Ввод клиента | 30 Гц, `unreliable_ordered`, канал 1 |
| Запись юнита | ~13 байт: u16 id, 3×half позиция, half yaw, u16 hp, u8 state |
| Трафик | 40 юнитов ≈ 530 Б/снапшот → **10.6 КБ/с на клиента**, ~32 КБ/с исходящих на хосте при 4 игроках |
| Подключение | прямой IP (`create_client`), хост отвечает welcome: seed, tick, ростер |

## Что менять в текущем каркасе

1. **Ввод вынести из `Hero`.** `Hero._unhandled_input` → `HeroInputSampler`, который раз в физический тик пишет `InputFrame {tick, move, aim, ability, seq}`.
2. **Симуляция только на хосте.** `Minion`, `Tower`, `Projectile` на клиентах не думают: они создаются/удаляются по появлению в снапшоте.
3. **Герой:** хост симулирует всех; локальный герой дополнительно предсказывает и реконсилится; удалённые — интерполируются из буфера 100 мс.
4. **Каст:** `try_cast()` возвращает `bool` и выполняется только на хосте. Клиент проигрывает косметический замах и отменяет его при отказе.
5. **Спавн:** ручной `spawn_hero.rpc(peer_id, hero_id)` вместо `MultiplayerSpawner` — у spawner-а больно с путями и таймингом.

`MultiplayerSpawner`/`MultiplayerSynchronizer` годятся только для редких мета-данных (ник, скин, ready).
Для 40 юнитов нужен один общий снапшот: 40 отдельных синхронизаторов — это 40 потоков свойств и никакой дельты.

## Подключение

```gdscript
# net.gd — автолоад
const PORT := 27015

func host(max_players := 4) -> Error:
	var e := ENetMultiplayerPeer.new()
	var err := e.create_server(PORT, max_players - 1)  # хост = peer 1
	if err != OK:
		return err
	multiplayer.multiplayer_peer = e
	return OK

func join(ip: String) -> Error:
	var e := ENetMultiplayerPeer.new()
	var err := e.create_client(ip, PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = e
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1))
	return OK

@rpc("any_peer", "call_remote", "reliable")
func _hello() -> void:
	if multiplayer.is_server():
		_welcome.rpc_id(multiplayer.get_remote_sender_id(), Game.match_seed, Game.tick)
```

## Ввод

```gdscript
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _submit_input(tick: int, move: Vector2, aim: Vector2, ability: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != _hero_owner_for(sender):
		return                                    # чужой герой
	if not _rate_ok(sender):
		return                                    # ≤ 35 кадров/с, ≤ 8 кастов/с
	_server_buf[sender].push({
		tick = tick,
		move = move.limit_length(1.0),
		aim = aim.limit_length(64.0),
		ability = clampi(ability, -1, 3),
	})
```

## Снапшот

```gdscript
@rpc("authority", "call_remote", "unreliable", 2)
func _snapshot(tick: int, data: PackedByteArray) -> void:
	var sp := StreamPeerBuffer.new()
	sp.data_array = data
	for i in sp.get_u16():
		var id := sp.get_u16()
		var pos := Vector3(sp.get_half(), sp.get_half(), sp.get_half())
		var yaw := sp.get_half()
		var hp := sp.get_u16()
		sp.get_u8()
		var u: Unit = Net.units.get(id)
		if u == null:
			continue
		if u == local_hero:
			u.reconcile(tick, pos, hp)
		else:
			u.remote_buffer.push(tick, pos, yaw, hp)
	server_tick = tick
```

## Реконсиляция

Хост хранит на клиента: `last_acked_tick`, кольцо `{tick, InputFrame}` (64), историю `{tick, pos, vel, hp, mana, cd[4]}` (128).

Клиент хранит: `pending` (неподтверждённые вводы), `predicted_history` (tick → позиция), `server_tick`.

```
каждый тик:
  f = sample(); f.seq = ++seq; pending.append(f)
  predict_local(f); _submit_input.rpc_id(1, ...)

на снапшот(tick):
  если tick <= server_tick: выход
  для своего героя:
    если |server_pos - predicted[tick]| > 0.05: жёсткий снап + replay pending
    иначе: мягкая коррекция lerp(pos, server_pos, 0.2)
  pending = pending.filter(f.tick > tick)
  удалённые герои → буфер, рендер на 2 снапшота позади
```

## Steam (позже)

`SteamMultiplayerPeer` реализует тот же интерфейс `MultiplayerPeer`, поэтому меняется только фабрика:
`create_server(virtual_port, max_clients)` / `create_client(steam_id, virtual_port)` + лобби.
Relay через Steam Datagram Relay: без проброса портов, +20–60 мс.

Для LAN-демо и itch **ENet достаточно**: хост пробрасывает порт или игроки в ZeroTier.

## Тест на одной слабой машине

```powershell
# хост без рендера: ~200–350 МБ
godot --headless --path . -- --host

# клиент в окне: ~500–700 МБ
godot --path . -- --join 127.0.0.1
```

5.8 ГБ хватает на один headless + один windowed. В `--headless` нет рендера, шейдеров,
частиц и реального ввода — визуальную часть так не проверить. Для нагрузки подключить
скриптового бота, который шлёт `InputFrame`.

## Безопасность

Валидировать на хосте: владельца героя (`get_remote_sender_id()`), индекс способности,
кулдаун, ману, дальность, скорость перемещения (`max_speed * dt * 1.15`), частоту ввода,
размер пакетов. Античит, обфускация и шифрование в listen-server коопе бессмысленны.

## Грабли Godot

1. Пути нод должны совпадать на всех пирах, иначе spawner/synchronizer молча ломается.
2. `set_multiplayer_authority()` рекурсивен: вызывать после `add_child`, но до первых `@rpc`.
3. Не добавлять ноды вручную под `spawn_path` — будут дубликаты.
4. 3D physics interpolation конфликтует с ручным сглаживанием снапшотов — отключить на удалённых героях.
5. Никакого глобального `randi()` в симуляции: только `RandomNumberGenerator` с `match_seed` на хосте.
6. `change_scene_to_file()` на хосте рассинхронизирует клиентов — нужен `Game.reset()` в одной сцене.
7. На `peer_disconnected` удалить героя, буферы и сообщить ростеру; если ушёл хост — матч завершить.

> Часть сигнатур (`get_half`, каналы RPC, флаги physics interpolation) проверена по 4.2–4.4.
> Перед реализацией сверить с класс-референсом 4.7 в редакторе.
