# Музыка и звуковой слой

## Происхождение

Фоновые треки v2 — собственный процедурный синтез проекта: `tools/gen_music_v2.py`
(Python 3 + numpy, стандартный `wave`, без ffmpeg и сэмплов). Ориентир настроения —
атмосферный тёмный русский хип-хоп/трэп 2014+ (в духе ATL): глубокий 808, полутарный
бит, разреженные колокола и пэды, винил и дождь. Мелодии и партии оригинальные,
чужие треки не используются и не цитируются. Только инструментал, без вокала.
Треки бесшовно зациклены (сшивка хвоста с началом) и лежат в `assets/audio/music_v2/`.

Старые треки из [nickkessart-blip/Triglav](https://github.com/nickkessart-blip/Triglav)
(`assets/audio/music/*.mp3`) оставлены в репозитории как архив и больше не играют.
Стингеры `victory.wav` и `defeat.wav` синтезированы локально скриптом
`tools/gen_stingers.py`.

Стингеры `victory.wav` и `defeat.wav` синтезированы локально скриптом
`tools/gen_stingers.py` (Python 3 + numpy, стандартный модуль `wave`, без ffmpeg).

Сторонние сэмплы в музыке и эмбиенте не используются: только собственный синтез.
Короткие SFX с 01.12.2026 взяты из Kenney CC0 — см. раздел «SFX» ниже.

## Контекстные треки

Целевая громкость музыки — **-14 dB**; к каждому треку добавлена индивидуальная
поправка (trim), чтобы плотные боевые темы не перекрывали спокойные.

| Трек | Файл | Контекст | Длительность | BPM | Trim |
|---|---|---|---:|---:|---:|
| `menu` | `assets/audio/music_v2/menu.wav` | главное меню | 22.5 с | 128 | -1.0 dB |
| `camp` | `assets/audio/music_v2/camp.wav` | лагерь, `play_hub()` | 24.0 с | 120 | -0.5 dB |
| `ruins` | `assets/audio/music_v2/ruins.wav` | руины, `play_hub(true)` | 26.7 с | 108 | -1.5 dB |
| `battle_forest` | `assets/audio/music_v2/battle_forest.wav` | `prologue`, `tutorial`, `defense`, `escort` | 20.0 с | 144 | +0.5 dB |
| `battle_stone` | `assets/audio/music_v2/battle_stone.wav` | `siege`, `warden` | 20.9 с | 138 | 0.0 dB |
| `battle_swamp` | `assets/audio/music_v2/battle_swamp.wav` | `oracle` | 21.8 с | 132 | -1.0 dB |
| `battle_ice` | `assets/audio/music_v2/battle_ice.wav` | `colossus` | 19.7 с | 146 | +1.0 dB |
| `boss` | `assets/audio/music_v2/boss.wav` | сигнал `EventBus.boss_engaged` | 19.2 с | 150 | +1.5 dB |
| `ritual` | `assets/audio/music_v2/ritual.wav` | миссия `ritual` | 24.4 с | 118 | -1.0 dB |

WAV: 16-bit mono, 22.05 kHz, RMS ≈ −14 dBFS, пик −0.9 dBFS. Плейлист зацикливается
через `AudioStreamWAV.LOOP_FORWARD` в `Music._configure_loop()`. Размеры 0.7–1.1 МБ.

Маршрутизация миссий задана в `MISSION_TRACKS` внутри `scripts/core/music.gd`.
Неизвестный `mission_id` безопасно откатывается на `battle_forest`.

## Кроссфейд

`scripts/core/music.gd` держит два `AudioStreamPlayer` (`_player_a`, `_player_b`) и
переключает их встречным затуханием:

- длительность перехода — **1.2 с**, кривая `TRANS_SINE` / `EASE_IN_OUT`;
- новый трек стартует с -80 dB и поднимается до `-14 dB + trim`;
- старый трек одновременно уходит в -80 dB и останавливается после перехода;
- повторный запрос уже играющего трека игнорируется;
- если файла нет (`ResourceLoader.exists` == false), запрос тихо игнорируется.

В headless-режиме плееры не создаются и ресурсы не загружаются, поэтому
серверные прогоны и CI не трогают аудио.

## Зацикливание

- `AudioStreamMP3.loop = true` — все фоновые MP3 зациклены;
- `AudioStreamOggVorbis.loop = true` — поддержано для совместимости со старыми
  OGG-ассетами;
- `AudioStreamWAV.loop_mode = LOOP_DISABLED` — стингеры играют один раз.

Треки написаны по 16 тактов, хвосты реверба генератор заворачивает через границу
петли, поэтому стык не даёт слышимого разрыва. Старый `battle.wav` (8 с, 22.05 kHz,
моно) больше не используется: он зацикливался с разрывом.

## Эмбиент

Под музыкой идёт тихий слой окружения (не заменяет музыку):

| Файл | Контекст | Громкость | Генератор |
|---|---|---:|---|
| `assets/audio/ambience/wind.wav` | меню, арена, руины | -30…-32 dB | `tools/gen_ambience.py` |
| `assets/audio/ambience/fire.wav` | лагерь (костёр) | -26 dB | `tools/gen_ambience.py` |

Оба файла — 12 с, 22.05 kHz, 16 бит, моно, петля через `AudioStreamWAV.LOOP_FORWARD`
(длина считается из `get_length() * mix_rate`, чтобы работало и с QOA-импортом).
Кроссфейд 1 с, два плеера; в headless автолоад `Ambience` не создаёт плееры.

## SFX

`scripts/core/sfx.gd` держит пул из 8 `AudioStreamPlayer` на шине `SFX` и API
`Sfx.play(key)`. Ключи не менялись; значения — один путь или массив вариантов.

| Ключ | Файлы | Источник (CC0 1.0) |
|---|---|---|
| `click` | `click_1..3.ogg` | kenney_ui-audio, click1–3 |
| `hit` | `hit_1..5.ogg` | kenney_impact-sounds, impactPlate_medium_000–004 |
| `step` | `step_1..5.ogg` | kenney_impact-sounds, footstep_concrete_000–004 |
| `cast` | `cast_1..3.ogg` | kenney_rpg-audio, cloth1–3 |
| `heal` | `heal_1..3.ogg` | kenney_impact-sounds, impactBell_heavy_000–002 |
| `death` | `death_1..2.ogg` | kenney_impact-sounds, impactSoft_heavy_003–004 |
| `level` | `level_1..2.ogg` | kenney_music-jingles, Pizzicato 00–01 (короткий стингер) |
| `roar` | `roar.wav` | процедурный `tools/gen_sfx.py` — аналога в паках нет |

Варианты выбираются случайно на вызов (`randi()`), кэш ресурсов — по пути,
а не по ключу. В headless плееры не создаются. Полная инвентаризация —
`docs/RESOURCE_REPLACEMENT.md`.

## Громкость

Музыка, SFX и эмбиент выведены на отдельные шины `Music`, `SFX`, `Ambience`; автолоад
`Settings` хранит громкости (0–1) и тряску камеры в `user://settings.json`.
Экран настроек открывается из меню и паузы; изменения применяются сразу.
В QA-прогонах с `QA_READONLY=1` файл не пишется.

## Стингеры

| Файл | Событие | Длительность | Формат |
|---|---|---|---:|---|
| `assets/audio/music/victory.wav` | победа (`winner_team == 0`) | 4.2 с | 44.1 kHz, 16 bit, stereo |
| `assets/audio/music/defeat.wav` | поражение (`winner_team != 0`) | 4.6 с | 44.1 kHz, 16 bit, stereo |

`victory.wav` — восходящее мажорное арпеджио C-dur с тёплой подложкой.
`defeat.wav` — нисходящее минорное арпеджио a-moll с низким дроном.
Оба файла имеют плавную атаку, экспоненциальное затухание, стерео-эхо и
финальный фейд. Пик нормализован до **0.820** (ниже 0.9), клиппинга нет.

После сигнала `match_ended` стингер звучит поверх музыки. Через **5.5 с**
фоновая музыка плавно уходит в тишину за **1.5 с**. Стингеры не зациклены.

## API

Автолоад `Music` (`scripts/core/music.gd`):

```gdscript
Music.play_menu()                  # главное меню
Music.play_hub(false)              # лагерь
Music.play_hub(true)               # руины
Music.play_mission("ritual")       # боевая тема по mission_id
Music.play_boss()                  # тема босса
Music.play_victory()               # стингер победы
Music.play_defeat()                # стингер поражения

# Совместимость со старыми вызовами:
Music.play_calm()                  # = play_menu()
Music.play_battle()                # = play_mission(Game.selected_mission_id)
```

Автоподписки:

- `EventBus.boss_engaged(boss_name)` → `play_boss()`;
- `EventBus.match_ended(winner_team)` → `play_victory()` при `winner_team == 0`,
  иначе `play_defeat()`.

## Правила

- Только собственный процедурный синтез автора; никаких сторонних сэмплов,
  трекеров, рипов из игр и музыки неизвестного происхождения.
- Новые фоновые треки добавляются в `assets/audio/music/` и регистрируются в
  `music.gd`; для них задаётся trim и контекст.
- Стингеры пересобираются воспроизводимо: `python tools/gen_stingers.py`.
- Старые `ash-drift.ogg` и `battle.wav` оставлены в проекте для истории, но
  кодом больше не используются.
### Как обновить треки из Triglav

`gh api` отдаёт JSON, поэтому `>` в PowerShell портит бинарные данные. Надёжный способ —
Python (без сторонних пакетов):

```python
import base64, json, subprocess, pathlib
src = "assets/music/title.mp3"
dst = pathlib.Path("assets/audio/music/menu.mp3")
raw = subprocess.run(
    ["gh", "api", f"repos/nickkessart-blip/Triglav/contents/{src}"],
    capture_output=True, text=True, check=True,
).stdout
dst.write_bytes(base64.b64decode(json.loads(raw)["content"]))
```

Маппинг файлов: `title` → `menu`, `hub` → `camp`, `caves` → `ruins`,
`arena_forest/stone/swamp/ice` → `battle_*`, `boss` → `boss`, `ritual` → `ritual`.

## Проверка

После открытия проекта Godot импортирует MP3/WAV в `.godot/imported/`.
Проверить в движке: кроссфейд между меню и боем, бесшовность петли, смену темы
по `boss_engaged`, стингер и затухание после `match_ended`, отсутствие ошибок
`ResourceLoader` при старте.
