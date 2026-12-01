# Кооп 2–4 игрока без выделенного сервера

## Статус

- [x] `Net` автолоад: ENet host/join, учёт пиров, сигналы.
- [x] `InputFrame` — структура ввода для будущей передачи по RPC.
- [x] Старт матча по сети: хост и клиент поднимают одну миссию с общим seed.
- [x] Второй герой (Рин) и RPC действий move/cast/stop.
- [x] Seeded RNG для спавна; бот без случайного каста.
- [x] Снапшоты юнитов 20 Гц: позиция, HP, уровень, `alive`.
- [x] Очистка осиротевших юнитов на клиенте (5 с без снапшота), герои не удаляются.
- [x] Клиент не авторитетен: без урона и ИИ для чужих юнитов; атака/цель идут RPC.
- [x] Хост назначает ID; спавн/деспавн идут RPC, клиент не запускает EncounterRunner.
- [x] Этапы и финал миссии синхронизируются RPC.
- [x] Эпоха матча: старые RPC отбрасываются, вход клиента перезапускает всех.
- [x] Выход клиента убирает его героя; дисконнект хоста возвращает клиента в меню.
- [x] Ввод: whitelist действий и лимит 16 мс на пакет.
- [x] Предсказание своего героя: клиент симулирует его сразу, ошибку от хоста гасит
      экспоненциально (12/с); жёсткий снап — только смерть/респавн/разрыв > 3 м.
- [x] Интерполяция остальных: буфер на серверных метках отправки, рендер на 100 мс позади,
      `unreliable_ordered` (поздние пакеты отбрасываются, а не ломают таймлайн).
- [x] Пинг 1 Гц (`ping_ms`) и счётчики (`snapshots_received/sent`, `avg_corr`, `interp`, `starved`).
- [x] Автопроверка петли: `.\coop-check.bat` — headless-хост + headless-клиент, автопилот
      двигает героя через RPC действий, критерий PASS в логе клиента.
- [x] Два окна на одной машине (окно-хост + окно-клиент): оба героя видны, снапшоты идут,
      хост 44 fps / клиент 29 fps при 940×540 на GT 620M. Скриншоты:
      `docs/screenshots/coop_host.png`, `docs/screenshots/coop_client.png`.
- [x] Исправлен баг оконного dev-хоста: `COOP=host` ставил режим после загрузки `main.tscn`,
      сцена успевала показать интро и оставить дерево на паузе — снапшоты не шли.
      Теперь режим ставится синхронно в `Net._ready()`, а `main._ready()` снимает паузу в сети.
- [x] Смерть и респавн удалённых юнитов: клиент запускает растворение по переходу `alive`
      в снапшоте, хост рассылает деспавн после анимации (0.58 с), а не сразу.
- [ ] LAN-тест на двух машинах — **NOT RUN**, нужны два ПК (см. § «Тест на двух машинах»).
- [ ] Кулдауны/мана/отказы каста не реконсилятся: если хост отклонил каст, у клиента
      остаётся локальный откат. Следующий шаг — `InputFrame` с seq/ack.
- [ ] `InputFrame` пока не гоняется по сети: действия событийные (клик/каст), не поток 30 Гц.

Тест соединения:

```powershell
$env:COOP='host'; $env:COOP_SECONDS='20'; godot --headless --path . res://main.tscn
$env:COOP='join'; $env:COOP_SECONDS='20'; godot --headless --path . res://menu.tscn
```

Клиент стартует из меню: `rpc_start` сам переключит его на `main.tscn`. Если запустить
сразу `main.tscn`, клиент успеет поднять соло-матч до подключения — лишняя работа.

Быстрая проверка без второго ПК:

```powershell
.\coop-check.bat 12        # 12 с статистики, логи в logs/coop-*.log
$env:NET_DEBUG='1'         # вкл. NETDBG: задержка буфера, спейсинг, тонкие буферы
```

Host-authoritative: хост = игрок 1 и одновременно авторитет. Выделенного сервера нет.
Это осознанный компромисс: хост может читерить, зато нет инфраструктуры и NAT-проблем на LAN.

## Топология

| Параметр | Значение |
|---|---|
| Тик физики | 60 Гц (дефолт Godot; отдельного 30 Гц тика нет) |
| Снапшоты | 20 Гц, `unreliable_ordered`, канал 2, метка времени хоста |
| Ввод клиента | событийный RPC (move/cast/attack/stop/blink), `action_id` для кастов; лимит 16 мс на пакет, касты/блик не режутся |
| Рендер чужих юнитов | `now - 100 мс` по серверному таймлайну, без экстраполяции |
| Реконсиляция своего героя | мягкая, 12/с; жёсткий снап > 3 м или респавн |
| Пинг | 1 Гц, не влияет на симуляцию |
| Трафик | 40 юнитов ≈ 530 Б/снапшот → **10.6 КБ/с на клиента** |
| Подключение | прямой IP (`create_client`), порт 27015 |

## Что сделано и что осталось в каркасе

1. **Ввод вынести из `Hero`.** Частично: клик/каст остаются в `Hero._unhandled_input`, но
   уходят на хост как событийные RPC. Поток `InputFrame {tick, move, aim, ability, seq}` —
   следующий шаг; он нужен для ack/seq-реконсиляции кулдаунов и отказов каста.
2. **Симуляция только на хосте.** Сделано: `Unit._physics_process` на клиенте выходит для
   всех, кроме своего героя. Спавн/деспавн — RPC.
3. **Герой:** хост симулирует всех; локальный герой клиента предсказывается и мягко
   реконсилится; удалённые — интерполируются из буфера 100 мс. **Сделано.**
4. **Каст:** клиент предсказывает каст и шлёт `action_id`; хост валидирует и
   возвращает accept/reject + ману/КД. При отказе клиент откатывает ману/КД;
   визуальный эффект остаётся локальным (полный откат эффектов — следующий шаг).
   `tests/net_cast_check.tscn` PASS.
5. **Спавн:** ручной `spawn_hero.rpc(peer_id, hero_id)` вместо `MultiplayerSpawner` — по-прежнему
   ручные `rpc_spawn`/`rpc_despawn` с ID от хоста.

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

**Сейчас (простая версия, без ack):** клиент симулирует своего героя сразу; на снапшоте

```
ошибка = server_pos - pos
если !alive или сменился alive или |ошибка| > 3 м: жёсткий снап
иначе: ошибка гасится экспоненциально 12/с (не телепорт)
```

Чужой юнит: буфер `[метка_отправки_хоста, позиция]`, рендер на 100 мс позади самого
свежего пакета; при нехватке данных позиция держится, экстраполяции нет.
Метки отправки — не локальные часы: пакеты могут прийти пачкой при низком FPS, а
серверные интервалы остаются 50 мс.

**Целевая версия (когда появится поток ввода):** хост хранит `last_acked_tick`, кольцо
`{tick, InputFrame}` (64), историю `{tick, pos, vel, hp, mana, cd[4]}` (128).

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
# хост в окне (940×540), клиент — второе окно рядом
$env:COOP='host'; $env:COOP_SECONDS='20'; $env:QA_READONLY='1'
godot --audio-driver Dummy --resolution 940x540 --position 0,0 --path . res://main.tscn

$env:COOP='join'; $env:COOP_SECONDS='20'; $env:QA_READONLY='1'
godot --audio-driver Dummy --resolution 940x540 --position 960,0 --path . res://menu.tscn
```

`COOP=join` включает автопилот (двигает героя через те же RPC, что и клики), поэтому
сессию можно проверить без второго человека. Обычный игрок подключается через меню
«Кооп: подключиться» и управляет героем сам.

Замер на GT 620M, два окна 940×540, 11 юнитов: хост ~44 fps, клиент ~29 fps
(два экземпляра делят один GPU). На двух машинах каждый получает полный кадр;
LAN-тест всё ещё требует двух ПК.

5.8 ГБ хватает на один headless + один windowed. В `--headless` нет рендера, шейдеров,
частиц и реального ввода — визуальную часть так не проверить.

## Тест на двух машинах (LAN) — NOT RUN

Нужны два ПК в одной сети. Порт **27015/UDP**, Windows Firewall спросит разрешение
при первом запуске хоста.

```powershell
# ПК 1 (хост): узнать IP — ipconfig, затем запустить
$env:COOP='host'; $env:COOP_SECONDS='90'; .\run.bat res://main.tscn

# ПК 2 (клиент): адрес хоста через COOP_IP (по умолчанию 127.0.0.1)
$env:COOP='join'; $env:COOP_IP='192.168.1.50'; $env:COOP_SECONDS='90'; $env:NET_DEBUG='1'
.\run.bat res://menu.tscn
```

Что проверить:

| Метрика | Ожидание |
|---|---|
| `ping` в F3-оверлее | 1–15 мс на LAN |
| `snapshots_per_sec` | ~20 |
| `avg_corr` своего героя | < 0.75 м, без видимого резинового шнура |
| `top big corrections` | только на смерть/респавн |
| визуально | чужие юниты идут плавно, без рывков на 20 Гц |
| `starved_frames` | единицы; рост означает потерю пакетов/фризы |

Результат записать в `HANDOFF.md` § «Проверки» (PASS/FAIL + ping/avg_corr).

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
