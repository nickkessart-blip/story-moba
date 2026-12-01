# Attribution

Сторонние компоненты и их лицензии. Обновлять при добавлении любого ассета, плагина или шрифта.

## Движок и инструменты

| Компонент | Лицензия | Использование |
|---|---|---|
| [Godot Engine 4.7.2](https://godotengine.org) | MIT | Движок |
| GDScript runtime | MIT | — |

## Шрифты

Пока используются системные шрифты Godot. При добавлении Inter/Cinzel/Barlow — записать сюда:
название, автор, URL, SIL OFL 1.1, какие файлы включены.

## Ассеты

Внешние ассеты: **CC0 1.0** (Kenney, KayKit, Quaternius); геометрия мира — примитивы
Godot, графика процедурная. Фоны и музыка взяты из личных репозиториев автора
(генерированы для его же проектов) — см. ниже.

| Компонент | Автор | Лицензия | Использование |
|---|---|---|---|
| `assets/audio/music/*.mp3` | авторский процедурный синтез, исходники из личного репозитория Triglav (`tools/compose_music.py`) | собственность автора | 9 контекстных тем: меню, лагерь, руины, боевые, босс, ритуал |
| `assets/audio/music/victory.wav`, `defeat.wav` | сгенерированы `tools/gen_stingers.py` | собственность автора | стингеры победы/поражения |
| `assets/audio/ambience/wind.wav`, `fire.wav` | сгенерированы `tools/gen_ambience.py` | собственность автора | тихий эмбиент меню/арены/руин/лагеря |
| `ash-drift.ogg` | оригинальная процедурная композиция AshVeil (генератор автора) | собственность автора | исторический трек, кодом не используется |
| `assets/audio/sfx/roar.wav` | сгенерирован `tools/gen_sfx.py` | собственность автора | рёв боссов (аналога в Kenney нет) |
| `assets/audio/sfx/*.ogg` | Kenney (kenney.nl): ui-audio, impact-sounds, rpg-audio, music-jingles | **CC0 1.0** | клик, удар, шаг, каст, лечение, смерть, стингер уровня |
| `assets/ui/kenney/*.png` | Kenney (kenney.nl): game-icons | **CC0 1.0** | системные иконки, реликвии, fallback типов способностей |
| `assets/ui/cursors/crosshair_aim.png` | Kenney (kenney.nl): crosshair-pack | **CC0 1.0** | прицел при удержании способности |
| `assets/ui/prompts/*.png` | Kenney (kenney.nl): input-prompts 1.5 | **CC0 1.0** | клавиши Q/W/E/R, F, Space, Alt и мышь для HUD |
| `assets/ui/items/*.png` | Рендеры моделей KayKit Resource/RPG Tools и Quaternius Fantasy Props | **CC0 1.0** | иконки экипировки и расходников |
| `assets/ui/missions/*.png` | Kenney (kenney.nl): isometric miniature dungeon/farm/library/bases | **CC0 1.0** | изометрические иконки миссий на карте |
| `assets/textures/light_masks/*.png` | Kenney (kenney.nl): light-masks-1.0 | **CC0 1.0** | пятна света у костра, фонарей, алтаря |
| `assets/ui/portraits/*.svg` | оригинальная векторная графика проекта | собственность автора | портреты героев |
| `assets/ui/menu_keyart.jpg` | иллюстрация из личного репозитория автора Triglav (`assets/ui/menu.jpg`, сгенерирована по `ART_PROMPTS.json`) | собственность автора | фон меню и выбора миссий |
| `assets_src/thirdparty/dungeon/character-*.glb` | Kenney (kenney.nl): Graveyard Kit 5.0 | **CC0 1.0** | skeleton/zombie/vampire/keeper/ghost, node-анимации |
| `assets_src/thirdparty/dungeon/*.gltf` | Kay Lousberg (kaylousberg.com): KayKit Dungeon Pack 1.1 | **CC0 1.0** | пол, стены, арка, колонна, факел, сундук, лестница |
| `assets_src/thirdparty/village/*.gltf` | Quaternius (quaternius.com): Ultimate Fantasy RTS (Aug 2022) | **QAL Standard / CC0 1.0** (в поставке `License_Standard.txt` и `LICENSE_quaternius_rts.txt`) | дома, рынок, амбар, мельница, ферма, частокол, бочки/ящики/брёвна, дальние горы |
| `assets_src/thirdparty/citadel/*.gltf` | Quaternius (quaternius.com): Ultimate Fantasy RTS (Aug 2022) | **QAL Standard / CC0 1.0** (`LICENSE_quaternius_rts.txt`) | храм, ратуша, зубчатые стены, ворота, сторожевые башни, чудо, разрушенные дома, камни, сосны, бочки/ящики финальной цитадели |
| `assets_src/thirdparty/village/graveyard/*.glb` | Kenney (kenney.nl): Graveyard Kit 5.0 | **CC0 1.0** | надгробия, кресты, гроб, кованая ограда, камни |
| `assets_src/thirdparty/village/cart.glb`, `fountain-round.glb` | Kenney (kenney.nl): Fantasy Town Kit 2.0 | **CC0 1.0** | повозка и фонтан/колодец в деревне |
| `assets_src/thirdparty/environment/nature/*` | Quaternius (quaternius.com): Stylized Nature | **CC0 1.0** | берёзы, сухие деревья, кусты — используются и в деревне |
| `assets_src/thirdparty/loot/*` | KayKit Resource/RPG Tools (kaylousberg.com) + Quaternius Fantasy Props | **CC0 1.0** | 3D-лут: золото, слитки, зелье, свиток, факел, фонарь, кирка |

CC0 не требует атрибуции; credit оставлен для прозрачности. Точный маппинг
файлов — `docs/RESOURCE_REPLACEMENT.md`, лицензии паков — в
`docs/models/REFERENCES.md` и рядом с копиями (`LICENSE.txt`).

Не используются: модели и звуки из Rubezh/AshVeil/NeoGrad с неустановленным
происхождением.

При добавлении:

```
### <Название>
- Автор:
- Источник (URL):
- Лицензия: CC0 1.0 / CC BY 4.0 / purchased / commissioned
- Изменения: <что изменено>
- Файлы: assets/...
```

## Плагины

Пока не подключены. Планируемые: Dialogue Manager (MIT), Beehave (MIT), GUT (MIT).
При подключении — версия, коммит/релиз, лицензия.

## Правила

- CC BY требует атрибуции в этой форме и в экране Credits игры.
- CC BY-NC, CC BY-SA и «editorial use» не используются в коммерческом проекте.
- Mixamo: только запечённые на собственную модель клипы, без распространения исходников.
- Sonniss: без распространения файлов и обучения AI.
- Неизвестное происхождение ассета — удалить, а не «разобраться потом».
