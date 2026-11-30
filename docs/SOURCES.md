# Источники из личных репозиториев автора

Дата аудита: 26.11.2026. Аккаунт: [github.com/nickkessart-blip](https://github.com/nickkessart-blip).
Цель: найти готовые авторские ассеты, не нарушая лицензии и не смешивая стили.
Полный разбор репозиториев и идей — в [AUDIT.md](AUDIT.md); здесь только то, что реально
взято в этот проект и что сознательно отклонено.

## Что просмотрено

| Репозиторий | Что внутри | Вывод для story-moba |
|---|---|---|
| [Triglav](https://github.com/nickkessart-blip/Triglav) | 9 процедурных музыкальных тем (`assets/music`), генератор `tools/compose_music.py`, иллюстрации хабов (`assets/rework`), 2D-спрайты | **Музыка и фон меню взяты.** 2D-арт не подходит к 3D, но стиль и палитра — референс |
| [NeoGrad](https://github.com/nickkessart-blip/NeoGrad) / Riftblade | OGG/MP3 музыка, WAV-звуки, 2D-арт | Музыкальные файлы `music_boss/combat/hub.mp3` совпадают по размеру (дубликат-заглушка) — не берём |
| [AshVeil](https://github.com/nickkessart-blip/AshVeil) | SCI-FI `.glb` персонажи (Quaternius, CC0), `ash-drift.ogg`, арт-конструктор | Модели CC0, но sci-fi и не по жанру — не берём; аудио AshVeil уже частично в проекте |
| [Rubezh](https://github.com/nickkessart-blip/Rubezh) | Godot/web survival: деревья, камни, мебель `.glb`, CC0-звуки, процедурные текстуры | Пропы не взяты: лицензия подтверждена только для мебели Kenney (CC0), остальное — неизвестно |
| [GameDevkit](https://github.com/nickkessart-blip/GameDevkit) | Blockbench-модели и пайплайн, Three.js/Phaser шаблоны | Полезно как пайплайн для будущих low-poly моделей |
| [games-workspace](https://github.com/nickkessart-blip/games-workspace) | Карта репозиториев, аудит 2026-11-17, планы релизов | Подтверждает происхождение и статус проектов |

Полный `asset-pack` Triglav (126 ресурсов) и `BUILD_MANIFEST.json` сверены аудитом
от 2026-11-17; музыка в нём описана как авторский процедурный синтез.

## Что взято

| Файл | Источник | Автор / лицензия | Использование |
|---|---|---|---|
| `assets/ui/menu_keyart.jpg` | Triglav, `assets/ui/menu.jpg` | иллюстрация автора по `assets/rework/ART_PROMPTS.json` (промпт `hall`/`domain`-серии) | фон меню и выбора миссий |
| `assets/audio/music/*.mp3` | Triglav, `assets/music/*.mp3` | авторский процедурный синтез (`tools/compose_music.py`), без сэмплов | 9 контекстных тем: меню, лагерь, руины, 4 боевые, босс, ритуал |
| стиль и палитра | Triglav, `assets/rework/*` | автор | тёмное славянское фэнтези: сине-бирюзовые тени, золото огней, багровые акценты |

> AI-арт Triglav сгенерирован автором, промпты сохранены в `ART_PROMPTS.json`.
> Перед публичным релизом сверить условия генератора (ToS) — пункт из [AUDIT.md](AUDIT.md).

Подробности по музыке — [AUDIO.md](AUDIO.md); атрибуция — [../ATTRIBUTION.md](../ATTRIBUTION.md).

## Что не взято и почему

- **Rubezh `.glb`** (`pine`, `rocks`, `campfire-logs`, мебель): в репозитории есть
  `furniture_LICENSE.txt` (Kenney CC0), но для остальных моделей лицензия не указана.
  Не подключаем, пока не подтверждена.
- **Rubezh/AshVeil/NeoGrad аудио**: часть CC0/CC BY, часть неизвестна. Своя музыка
  закрывает потребность, атрибуцию не раздуваем.
- **AshVeil `.glb`**: sci-fi персонажи (soldier, swat, blaster) не по жанру.
- **Triglav 2D-арт**: спрайты и UI рассчитаны на 2D-камеру; в 3D не переносятся.
- **Mixamo/Sonniss**: правила проекта запрещают распространение исходников и обучение AI.

## Как повторить загрузку

`gh api` отдаёт JSON; для бинарников нужен base64 или байтовый поток. Надёжный способ
на Windows — Python:

```python
import base64, json, subprocess, pathlib
path = "assets/music/title.mp3"
raw = subprocess.run(["gh", "api", f"repos/nickkessart-blip/Triglav/contents/{path}"],
                     capture_output=True, text=True, check=True).stdout
data = base64.b64decode(json.loads(raw)["content"])
pathlib.Path("assets/audio/music/menu.mp3").write_bytes(data)
```

`gh api ... > file` в PowerShell портит бинарные данные — не использовать.

## CC0-ассеты Kenney (добавлено 01.12.2026)

Не из личных репозиториев, а из локального набора `C:\Users\user\Desktop\assets`
(49 паков). Скопированы только перечисленные файлы; лицензия каждого пака
прочитана в `License.txt` — **CC0 1.0**, атрибуция не обязательна, credit
фиксируем для прозрачности. Полная инвентаризация и маппинг —
[RESOURCE_REPLACEMENT.md](RESOURCE_REPLACEMENT.md).

| Пак | Что взято | Куда | Файлов |
|---|---|---|---:|
| `kenney_game-icons` | системные иконки White/2x | `assets/ui/kenney/` | 18 |
| `kenney_crosshair-pack` | Outline/crosshair-050 | `assets/ui/cursors/crosshair_aim.png` | 1 |
| `kenney_light-masks-1.0` | circle_a_noise, circle_rings_b, shape_b | `assets/textures/light_masks/` | 3 |
| `kenney_ui-audio` | click1–3 | `assets/audio/sfx/click_1..3.ogg` | 3 |
| `kenney_impact-sounds` | plate medium, soft heavy, concrete steps, bell heavy | `assets/audio/sfx/` | 15 |
| `kenney_rpg-audio` | cloth1–3 | `assets/audio/sfx/cast_1..3.ogg` | 3 |
| `kenney_music-jingles` | Pizzicato 00–01 (только стингер уровня) | `assets/audio/sfx/level_1..2.ogg` | 2 |

Рекомендуемая строка в Credits:

```
2D/UI/SFX: Kenney (kenney.nl), CC0 1.0.
```

## Правила

- Берём только CC0 или собственные материалы автора; неизвестное — не берём.
- Каждый взятый файл фиксируется в `ATTRIBUTION.md`.
- Стиль заимствуем, пиксели — только с подтверждённой лицензией.
