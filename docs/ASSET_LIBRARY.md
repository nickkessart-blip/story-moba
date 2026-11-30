# Библиотека ассетов: инвентаризация и пайплайн

Статус на 30.11.2026. Документ — только инвентаризация и план. Код, сцены,
`.import` и `assets/` не менялись; ассеты в проект не копировались.

Источники:

- `C:\Users\user\Desktop\assets` — 49 распакованных паков, **22 246 файлов, 2,78 ГБ**.
- `C:\Users\user\Downloads` — zip тех же паков (проверялись листингом, без распаковки).
- Цифры получены листингом файлов и разбором glTF/GLB JSON: треугольники,
  primitives/surfaces, материалы, кости, клипы, габариты. Это измерения, не оценки.
- Лицензии прочитаны из файлов `License*`/`Readme*` внутри паков, а не с сайтов.

> Правило `docs/ART.md` («внешние модели не подключаем, пока не подтверждено
> происхождение») не отменяется. Ниже — что можно взять, когда будет решение
> об импорте.

## 1. Сводка

| Показатель | Значение |
|---|---|
| Паков | **49** |
| Из них Quaternius | 16 (13 CC0, 2 QAL, 1 без лицензии) |
| Из них KayKit | 4 (все CC0) |
| Из них Kenney | 29 (все CC0) |
| CC0 1.0 | **46 паков** |
| Quaternius Asset License (QAL) v1.0 | **2 пака** (Bestiary, Characters — Fantasy Races) |
| Лицензия не подтверждена | **1 пак** (Pirate Kit) |
| Требуется атрибуция | **нет ни для одного из 48 подтверждённых паков**; credit рекомендуется, но не обязателен |
| Коммерческое использование | разрешено для 48 паков; Pirate Kit — до подтверждения нельзя |

## 2. Полная инвентаризация

### 2.1. Quaternius: персонажи и анимации

| Пак | Файлы / объём | Что внутри (проверено) | Форматы | Лицензия | Атрибуция | Коммерция |
|---|---:|---|---|---|---|---|
| `Universal Base Characters[Standard]` | 112 / 126,4 МБ | 2 базовых тела (M/F), 6 причёсок + 2 меша бровей; 65 костей | glTF, FBX, PNG | **CC0 1.0** | не требуется | да |
| `Modular Character Outfits - Fantasy[Standard]` | 121 / 291,8 МБ | 4 готовых костюма (Ranger/Peasant, M/F) + 20 модульных частей (Peasant 4+4, Ranger 6+6); 65 костей | glTF, FBX, PNG | **CC0 1.0** | не требуется | да |
| `Universal Animation Library[Standard]` | 9 / 60,7 МБ | 43 клипа, 65 костей; варианты с root motion (`_RM`) и без | GLB, FBX, Blend | **CC0 1.0** | не требуется | да |
| `Universal Animation Library 2[Standard]` | 13 / 69,4 МБ | 43 клипа, 65 костей + female mannequin | GLB, FBX, Blend | **CC0 1.0** | не требуется | да |
| `Characters - Fantasy Races Kit[Standard]` | 47 / 96,5 МБ | Elf/Orc, M/F; 12,7–13,2k tri; 65 костей; клипов в файлах нет | glTF, FBX, PNG | **QAL v1.0** | не требуется | да, без перепродажи сырых ассетов |
| `Bestiary - Dungeon Monsters Kit[Standard]` | 22 / 46,5 МБ | Imp 15,2k tri / 5 surfaces; Puglin 7,5k / 3; 55 костей; клипов нет | glTF, FBX, PNG | **QAL v1.0** | не требуется | да, без перепродажи сырых ассетов |

### 2.2. Quaternius: окружение, пропы, старые паки

| Пак | Файлы / объём | Что внутри (проверено) | Форматы | Лицензия | Атрибуция | Коммерция |
|---|---:|---|---|---|---|---|
| `Fantasy Props MegaKit[Standard]` | 517 / 155,3 МБ | 94 пропа: мебель, свечи, книги, бочки, верстаки, баннеры, стойки | glTF, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `Medieval Village MegaKit[Standard]` | 936 / 166,3 МБ | 176 модульных деталей: стены, крыши, окна, двери, лестницы, балконы | glTF, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `Medieval Village Pack - Dec 2020` | 178 / 36,9 МБ | 44 модели старой серии (деревня) | FBX, OBJ, Blend | **CC0 1.0** | не требуется | да |
| `Ultimate Modular Ruins Pack - Aug 2021` | 373 / 100,8 МБ | 92 детали руин: арки, колонны, стены, статуи, ловушки, деревья | FBX, OBJ, Blend | **CC0 1.0** | не требуется | да |
| `Ultimate Fantasy RTS - Aug 2022` | 780 / 238,4 МБ | 128 моделей: дома, ратуши, стены, башни, фермы, шахты, корабли, ресурсы | glTF, FBX, OBJ, Blend | **CC0 1.0** | не требуется | да |
| `Stylized Nature MegaKit[Standard]` | 454 / 116,5 МБ | 68 моделей (free 68/116): деревья, кусты, трава, камни, цветы | glTF, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `Ultimate Stylized Nature - May 2022` | 369 / 449,3 МБ | 63 модели, 36 в glTF: берёзы, клёны, мёртвые деревья, кусты, трава | glTF, FBX, OBJ, Blend | **CC0 1.0** | не требуется | да |
| `Ultimate Modular Men- Feb 2022` | 111 / 264,2 МБ | 11 аутфитов; 62 кости; 24 клипа (в glTF) | FBX, Blend, glTF | **CC0 1.0** | не требуется | да |
| `Ultimate Modular Women - April 2022` | 101 / 221,5 МБ | 10 аутфитов; 62 кости; 24 клипа | FBX, Blend, glTF | **CC0 1.0** | не требуется | да |
| `Pirate Kit - Nov 2023` | 361 / 163,8 МБ | 72 модели: 9 персонажей, корабли, доки, пальмы, оружие, UI | glTF, FBX, OBJ, Blend | **не подтверждено** | — | **нельзя до подтверждения** |

### 2.3. KayKit

| Пак | Файлы / объём | Что внутри (проверено) | Форматы | Лицензия | Атрибуция | Коммерция |
|---|---:|---|---|---|---|---|
| `KayKit_Dungeon_Pack_1.1_FREE` | 1 303 / 49,2 МБ | 211 моделей: стены, полы, лестницы, двери, факелы, сундуки, мебель, баннеры; атлас 1024² | glTF, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `KayKit_FantasyWeaponsBits_1.0_FREE` | 196 / 5,9 МБ | 30 моделей оружия: мечи A–E, топоры, молоты, алебарда, копьё, луки, кинжалы, посохи, щиты; атлас 1024² | glTF, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `KayKit_ResourceBits_1.0_FREE` | 466 / 16,8 МБ | 76 моделей: слитки, руда, брёвна, доски, кирпич, ткань, паллеты | glTF, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `KayKit_RPGToolsBits_1.0_FREE` | 339 / 6,7 МБ | 49 моделей: наковальня, инструменты, карты, журналы, факелы, верёвки | glTF, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |

### 2.4. Kenney: 3D-киты

| Пак | Файлы / объём | Что внутри (проверено) | Форматы | Лицензия | Атрибуция | Коммерция |
|---|---:|---|---|---|---|---|
| `kenney_castle-kit` | 397 / 6,5 МБ | 76 моделей: стены, башни, ворота, мосты, осадные машины; атлас 512² | GLB, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `kenney_fantasy-town-kit_2.0` | 847 / 10,2 МБ | 167 моделей: дома, крыши, стены, дороги, фонтаны, рынок, мельницы | GLB, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `kenney_graveyard-kit_5.0` | 465 / 12,0 МБ | 91 модель: склепы, могилы, ограды, фонари + 5 анимированных персонажей (ghost, keeper, skeleton, vampire, zombie) | GLB, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `kenney_modular-dungeon-kit_1.0` | 209 / 18,7 МБ | 39 модульных комнат/коридоров/лестниц/ворот | GLB, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `kenney_modular-cave-kit_1.0` | 214 / 16,7 МБ | 40 модульных пещер/коридоров/ворот | GLB, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `kenney_mini-arena` | 120 / 2,1 МБ | 22 модели: арена, стены, колонны, статуя, солдат, оружие | GLB, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |
| `kenney_retro-fantasy-kit` | 562 / 5,3 МБ | 105 моделей: стены, башни, доки, крыши, лестницы, деревья | GLB, FBX, OBJ, PNG | **CC0 1.0** | не требуется | да |

### 2.5. Kenney: 2D, UI, аудио, утилиты

| Пак | Файлы / объём | Что внутри (проверено) | Форматы | Лицензия |
|---|---:|---|---|---|
| `kenney_game-icons` | 434 / 3,9 МБ | 105 иконок × 4 размера (black/white, 1x/2x) + 4 spritesheet + XML | PNG, SVG, XML | **CC0 1.0** |
| `kenney_input-prompts_1.5` | 4 667 / 5,7 МБ | 3 056 PNG + 1 504 SVG, 17 наборов платформ (PC, Xbox, PS, Switch, touch…) | PNG, SVG, XML, OTF/TTF | **CC0 1.0** |
| `mobile-controls-1` | 1 435 / 3,2 МБ | 948 PNG + 462 SVG: виртуальные стики/кнопки | PNG, SVG, XML | **CC0 1.0** |
| `kenney_smoke-particles` | 80 / 5,7 МБ | 77 кадров: black smoke 25, white puff 25, explosion 9, flash 9 | PNG | **CC0 1.0** |
| `kenney_foliage-sprites` | 107 / 2,8 МБ | 102 PNG-спрайта листвы | PNG, SVG | **CC0 1.0** |
| `kenney_crosshair-pack` | 2 013 / 2,8 МБ | 1 609 PNG + 400 SVG прицелов | PNG, SVG | **CC0 1.0** |
| `kenney_pattern-pack` | 256 / 1,3 МБ | 171 PNG + 84 SVG паттернов | PNG, SVG | **CC0 1.0** |
| `kenney_pattern-pack-extra` | 258 / 1,8 МБ | 171 PNG + 84 SVG паттернов | PNG, SVG | **CC0 1.0** |
| `kenney_light-masks-1.0` | 460 / 14,7 МБ | 457 PNG масок света (Default/Inverted/Transparent) | PNG | **CC0 1.0** |
| `kenney_development-essentials` | 22 / 1,1 МБ | 19 служебных PNG: 1×1, шахматка, градиенты, шум, normal/UV | PNG | **CC0 1.0** |
| `kenney_yellow-paint-pack` | 43 / 0,1 МБ | 27 PNG + 13 SVG мазков | PNG, SVG | **CC0 1.0** |
| `kenney_isometric-miniature-bases` | 329 / 5,9 МБ | 2D-спрайты bases в 4 ракурсах | PNG | **CC0 1.0** |
| `kenney_isometric-miniature-dungeon` | 753 / 13,5 МБ | 288 изометрических + 288 угловых 2D-спрайтов | PNG | **CC0 1.0** |
| `kenney_isometric-miniature-farm` | 463 / 9,6 МБ | 2D-спрайты фермы | PNG | **CC0 1.0** |
| `kenney_isometric-miniature-library` | 297 / 5,5 МБ | 2D-спрайты библиотеки | PNG | **CC0 1.0** |
| `kenney_holiday-kit` | 509 / 10,1 МБ | 99 моделей: зима/праздник/подарки | GLB, FBX, OBJ, PNG | **CC0 1.0** |
| `kenney_rpg-audio` | 55 / 1,0 МБ | 51 OGG: шаги, ткань, кожа, металл, двери, монеты, книги | OGG | **CC0 1.0** |
| `kenney_impact-sounds` | 133 / 1,0 МБ | 130 OGG: удары metal/plate/wood/punch/glass/soft, шаги, колокол | OGG | **CC0 1.0** |
| `kenney_ui-audio` | 55 / 0,5 МБ | 52 OGG: click, rollover, switch | OGG | **CC0 1.0** |
| `kenney_music-jingles` | 89 / 1,4 МБ | 85 OGG: 8-bit, hit, pizzicato, sax, steel | OGG | **CC0 1.0** |
| `kenney_voiceover-pack` | 99 / 1,9 МБ | 92 OGG (46 male + 46 female), английский аркадный announcer | OGG | **CC0 1.0** |
| `kenney_digital-audio` | 67 / 1,0 МБ | 63 OGG: laser/beeps/down/up, sci-fi | OGG | **CC0 1.0** |

> В счётчиках файлов учтены лицензии, превью и дубли форматов, поэтому число
> файлов не равно числу моделей/звуков.

## 3. Измеренные модели

`Surfaces` — число `primitives` в glTF; в Godot это примерно столько же
surface/draw, если не сливать по материалу. `Кости` — число joints в skin.

| Объект | Tris | Surfaces | Материалы | Кости | Размер | Клипы |
|---|---:|---:|---:|---:|---|---:|
| `Male_Ranger.gltf` | **26 982** | **10** | 2 | **65** | 1,865 м | 0 |
| `Female_Ranger.gltf` | 26 966 | 10 | 2 | 65 | — | 0 |
| `Male_Peasant.gltf` | **12 894** | **5** | 2 | 65 | — | 0 |
| `Female_Peasant.gltf` | 13 568 | 4 | 1 | 65 | — | 0 |
| `Superhero_Male_FullBody.gltf` | **14 318** | **3** | 3 | **65** | 1,810 м | 0 |
| `Superhero_Female_FullBody.gltf` | 15 060 | 3 | 3 | 65 | — | 0 |
| `Elf_Male.glb` | 13 153 | 4 | 3 | 65 | — | 0 |
| `Orc_Male.glb` | 12 704 | 3 | 3 | 65 | — | 0 |
| `Imp.glb` | **15 232** | **5** | 1 | **55** | — | 0 |
| `Puglin.glb` | **7 528** | **3** | 1 | **55** | — | 0 |
| `UAL1_Standard.glb` | — | — | — | 65 | — | 43 |
| `UAL2_Standard.glb` | — | — | — | 65 | — | 43 |
| `kenney/character-ghost.glb` | **413** | 3 | 1 | 0 skin (node anim) | — | 32 |
| `kenney/character-skeleton.glb` | **658** | 6 | 1 | 0 skin | — | 32 |
| `kenney/character-vampire.glb` | **1 100** | 6 | 1 | 0 skin | — | 32 |
| `kenney/character-soldier.glb` | 513 | 2 | 1 | 7 | — | 25 |
| `KayKit/sword_A.gltf` | 292 | 1 | 1 | — | 1,774 м | — |
| `KayKit/halberd.gltf` | 1 496 | 1 | 1 | — | 2,747 м | — |
| `KayKit/shield_A.gltf` | 354 | 1 | 1 | — | 0,98 м | — |
| `KayKit/torch.gltf` | 216 | 1 | 1 | — | — | — |
| `Fantasy Props/Barrel.gltf` | 824 | 2 | 2 | — | — | — |
| `Medieval Village/Wall_Plaster_Straight.gltf` | 86 | 2 | 2 | — | — | — |
| `RTS/Houses_FirstAge_1_Level1.gltf` | 404 | 2 | 2 | — | — | — |
| `RTS/TownCenter_FirstAge_Level1.gltf` | 772 | 2 | 2 | — | — | — |
| `RTS/Resource_Tree1.gltf` | 552 | 2 | 2 | — | — | — |
| `RTS/Resource_PineTree.gltf` | 345 | 2 | 2 | — | — | — |
| `Stylized Nature/CommonTree_1.gltf` | 6 265 | 2 | 2 | — | — | — |
| `Ultimate Nature/BirchTree_1.gltf` | 4 596 | 2 | 2 | — | — | — |

### 3.1. Анатомия рига

- 65-костный UE-риг совпадает по именам у `Male_Ranger`, `Superhero_Male/Female`,
  `Elf/Orc` и обоих UAL: `root`, `pelvis`, `spine_01..03`, `neck_01`, `Head`,
  `clavicle_l/r`, `upperarm_l/r`, `lowerarm_l/r`, `hand_l/r`, пальцы, `thigh/calf/foot/ball`.
- Проверено сравнением списков joints в glTF/GLB: списки **идентичны**.
- `Bestiary` — 55 костей, набор отличается; прямого воспроизведения UAL нет.
- `Ultimate Modular Men/Women` — 62 кости, 24 клипа; это другой риг, не UAL.
- Kenney graveyard-персонажи — не skin, а node-анимация частей; 32 клипа.

## 4. Лицензии

### 4.1. Сводка

| Лицензия | Паки | Атрибуция | Коммерция | Ограничения |
|---|---|---|---|---|
| **CC0 1.0** | 46 паков: все 29 Kenney, 4 KayKit, 13 Quaternius (UBC, UAL1/2, Outfits, Fantasy Props, Medieval Village MegaKit, Medieval Village Pack 2020, Stylized Nature, Ultimate Nature, UMM, UMW, Ruins, Ultimate Fantasy RTS) | **не требуется** (credit рекомендуется) | **да** | нет (public domain dedication) |
| **QAL v1.0** | `Bestiary`, `Characters - Fantasy Races` | **не требуется** | **да** | нельзя перепродавать/перераздавать сами ассеты как ассеты; нельзя выдавать авторство за своё |
| **Не подтверждено** | `Pirate Kit` | — | **нельзя** | в паке нет `License`/`Readme`; авторство в файлах не указано |

QAL v1.0: <https://quaternius.com/license.html>. В файлах указано
«Last updated: 8/28/2026». Кратко: использование, изменение и коммерческая
эксплуатация готового продукта разрешены; перепродажа сырых ассетов — нет.

### 4.2. Нюансы и то, что нельзя утверждать

- **CC0 не требует атрибуции.** Строка в Credits — рекомендация, не обязанность.
  Рекомендуемая строка: `3D: Quaternius (quaternius.com), KayKit / Kay Lousberg
  (kaylousberg.com), Kenney (kenney.nl)`.
- **Bestiary и Fantasy Races — не CC0**, хотя старые `docs/ART.md` и `docs/ASSETS.md`
  говорят «Quaternius CC0» обобщённо. Для этих двух паков действует QAL v1.0:
  коммерция разрешена, атрибуция не нужна, сырые ассеты перепродавать нельзя.
- **В тексте QAL v1.0 нет отдельного пункта про AI.** Формулировку `ART.md`
  «AI явно запрещён» этот файл не подтверждает; перед генерацией AI-контента
  проверять актуальную страницу лицензии, а не переносить утверждение.
- **`Ultimate Fantasy RTS` и `Ultimate Stylized Nature`**: файл `License.txt`
  называет пак «Ultimate Platformer Pack», но содержит явную CC0 1.0. Это
  несоответствие названия в файле; лицензию стоит сверить на странице пака.
- **`kenney_game-icons` и `kenney_smoke-particles`**: в файле написано «License (CC0)»
  без полной фразы «Creative Commons Zero»; это тот же CC0 1.0.
- **`kenney_voiceover-pack/Credits.txt`** называет голоса (Jeffrey M. Smith,
  Giselle), но лицензия пака — CC0; credit не обязателен.
- **Pirate Kit** не использовать до появления лицензии: low-poly стиль не
  заменяет подтверждённое право использования, а в файлах лицензии нет.

### 4.3. Где лежат файлы лицензий

| Пак | Файл |
|---|---|
| `Bestiary`, `Characters - Fantasy Races` | `<пак>/License_Standard.txt` — QAL v1.0 |
| `Universal Base Characters`, `Modular Character Outfits`, `Fantasy Props`, `Medieval Village MegaKit`, `Stylized Nature MegaKit` | `<пак>/License_Standard.txt` — CC0 1.0 |
| `Universal Animation Library`, `Universal Animation Library 2` | `<пак>/License.txt` — CC0 1.0 |
| `KayKit_*` (4 пака) | `<пак>/License.txt` — CC0 1.0 |
| `kenney_*` (29 паков) | `<пак>/License.txt`; у `kenney_game-icons` и `kenney_smoke-particles` — `license.txt` — CC0 |
| `kenney_voiceover-pack` | `License.txt` — CC0; `Credits.txt` — имена голосов |
| `Pirate Kit` | файла нет ни в папке, ни в zip (361 запись) |

## 5. Сопоставление с нуждами story-moba

Пути даны относительно `C:\Users\user\Desktop\assets\<пак>\...`.

### 5.1. Герои

| Нужда | Что брать | Почему |
|---|---|---|
| Тело-болванка | `Universal Base Characters[Standard]/Base Characters/Godot - UE/Superhero_Male_FullBody.gltf` (14 318 tri, 3 surfaces, 65 костей, 1,81 м), `Superhero_Female_FullBody.gltf` (15 060 tri) | чистая база под кастомный костюм; без одежды |
| Готовый герой | `Modular Character Outfits - Fantasy[Standard]/.../Exports/glTF (Godot-Unreal)/Outfits/Male_Ranger.gltf` (26 982 tri, 10 surfaces) или `Male_Peasant.gltf` (12 894 tri, 5 surfaces); женские аналоги | готовый костюм + открытые части тела (материал `MI_Regular_Male/Female`) и UV-атлас |
| Лёгкий герой | `Male_Peasant` / `Female_Peasant` | 12,9–13,6k tri, 4–5 surfaces — запас под 30k/10 draw |
| Кастомный костюм | `Universal Base Characters` + свои BBModel-детали | не дублировать тело, если взят Ranger/Peasant |
| Причёски | `UBC/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/Hair_*.gltf` (6 причёсок + 2 меша бровей) или `Origin at 0/glTF (Godot)/` | skinned-вариант — к кости Head, static — через `BoneAttachment3D` |
| Анимации | `UAL1_Standard.glb` (без root motion), `UAL1_Standard_RM.glb` (с root motion) | 43 клипа, 65 костей; проект двигает кодом → брать non-RM |
| Боевые клипы | UAL1: `Idle_Loop`, `Jog_Fwd_Loop`, `Sprint_Loop`, `Walk_Loop`, `Sword_Idle`, `Sword_Attack`, `Hit_Chest`, `Death01`, `Spell_Simple_Shoot`, `Roll` | проверены имена в GLB |
| Комбо/щит | UAL2: `Sword_Regular_A/B/C`, `Sword_Regular_Combo`, `Sword_Heavy_Combo`, `Sword_Block`, `Sword_Dash`, `Hit_Knockback`, `Zombie_*` | второй набор без ретаргета |
| NPC/элита | `Characters - Fantasy Races Kit[Standard]/.../Exports/GLB (Godot-Unreal)/Elf_Male.glb`, `Orc_Male.glb` (12,7–13,2k tri, 65 костей) | тот же риг; можно играть UAL напрямую |

Чего в UAL нет: клипов лука/арбалета и отдельного «recall». Для лука —
`OverhandThrow` из UAL2 или свои клипы; для возврата — `Walk_Loop`/`Interact`.

### 5.2. Крипы и боссы

| Нужда | Что брать | Почему |
|---|---|---|
| Массовые крипы (40+) | оставить процедурные меши проекта (300–600 tri, 1 материал) | дешевле и точно в стиле; Kenney/Quaternius крипы тяжелее |
| Крипы-прототипы | `kenney_graveyard-kit_5.0/Models/GLB format/character-skeleton.glb` (658 tri, 6 prims), `character-ghost.glb` (413 tri, 3 prims), `character-zombie.glb` (1 078 tri), `character-vampire.glb` (1 100 tri) | 32 клипа, 1 материал, но **3–6 prims = 3–6 draw**; node-анимация частей, merge ломает клипы. Только 5–10 элитных/декоративных, не 40 |
| Босс/элита | `Bestiary.../Exports/GLB (Godot-Unreal)/Puglin.glb` (7 528 tri, 3 surfaces) | 55 костей, клипов нет; статичный босс или ручной риг |
| Крупный босс | `Bestiary.../Imp.glb` (15 232 tri, 5 surfaces) | 15k — только босс/элита, не 40 юнитов; 55 костей, UAL не подходит напрямую |
| Элитный крип | Fantasy Races `Orc_Male/Orc_Female` (12,7–13,2k, 65 костей) | UAL совместим, но 13k × несколько = дорого |
| Арена босса | `kenney_graveyard-kit_5.0` (склепы, ограды, фонари) + `KayKit_Dungeon` (стены, факелы, сундуки) | готовый данж-кит; стиль свести тинтом |
| Манекен | `kenney_mini-arena/Models/GLB format/character-soldier.glb` (513 tri, 7 костей, 25 клипов) | дешёвый тестовый юнит |

### 5.3. Оружие

| Нужда | Что брать | Tris |
|---|---|---:|
| Мечи | `KayKit_FantasyWeaponsBits.../Assets/gltf/sword_A..E.gltf` | 292 (A) |
| Топоры | `axe_A..C.gltf` | — |
| Молоты | `hammer_A..C.gltf` | — |
| Древковое | `halberd.gltf`, `spear_A.gltf`, `staff_A/B.gltf` | 1 496 (halberd) |
| Луки | `bow_A_withString.gltf`, `bow_B_withString.gltf` | — |
| Кинжалы | `dagger_A/B.gltf` | — |
| Щиты | `shield_A..C.gltf` | 354 (A) |
| Кулачное | `fistweapon_A/B.gltf`, `*_stacked.gltf` | — |
| Стрелы | `arrow_A/B.gltf` | — |

Оружие KayKit — статические меши, 1 материал, атлас 1024². Крепить к
`BoneAttachment3D` на `hand_r`. Габариты крупные: `sword_A` 1,77 м,
`halberd` 2,75 м, `staff_A` 2,15 м — масштаб/пивот подгонять по руке
(в этой сессии не проверялось).

### 5.4. Пропы и окружение

| Нужда | Что брать | Почему |
|---|---|---|
| База/лейны/башни | `Ultimate Fantasy RTS.../glTF/`: `TownCenter_FirstAge_Level1.gltf` (772 tri), `Houses_FirstAge_1_Level1.gltf` (404), `Wall_FirstAge.gltf` (404), `WatchTower_*`, `Farm_*`, `Mine.gltf`, `Resource_Tree1.gltf` (552), `Resource_PineTree.gltf` (345), `Rock.gltf` (162) | самый дешёвый и цельный набор для MOBA-карты |
| Деревня/хаб | `Medieval Village MegaKit.../glTF/Wall_Plaster_Straight.gltf` (86 tri), `Roof_*`, `Door_*`, `Window_*`, `Stairs_*`, `Prop_Wagon`, `Prop_Vine*` | модульно; у проверенной стены 2 материала → мержить по атласу |
| Пропы лагеря | `Fantasy Props MegaKit.../Exports/glTF/`: `Barrel.gltf` (824 tri), `Crate_Wooden`, `Chest_Wood`, `Candle_*`, `Lantern_Wall`, `Banner_*`, `Table_*`, `Bookcase_*`, `Anvil`, `Workbench`, `WeaponStand`, `Dummy` | готовый быт; barrel дорогой, для масс — процедурная бочка |
| Руины | `Ultimate Modular Ruins.../FBX/`: `Arch_Gothic`, `Column_Round`, `Wall_ArchRound_Overgrown`, `Statue_Stag`, `Statue_Fox`, `Torch`, `Chest_Gold`, `Trapdoor`, `BearTrap` | только FBX/OBJ/Blend → конвертировать в glTF через Blender |
| Данж/босс-комната | `KayKit_Dungeon.../Assets/gltf/`: `wall_*`, `floor_*`, `stairs*`, `column`, `pillar`, `torch_lit`, `chest_gold`, `banner_*`, `barrel_*`, `table_*`, `shelf*` | 211 деталей, 1 атлас 1024² |
| Кладбище/склеп | `kenney_graveyard-kit_5.0/Models/GLB format/`: `crypt-*`, `gravestone-*`, `iron-fence-*`, `lightpost-*` | готовый сеттинг; стиль игрушечный |
| Арена | `kenney_mini-arena/Models/GLB format/`: `wall`, `wall-corner`, `column`, `statue`, `weapon-rack`, `floor` | быстро для теста, не финальный стиль |
| Природа массово | RTS `Resource_Tree1/PineTree`, `Rock`; `Ultimate Nature` только кусты/трава (`Bush` 400, `Grass_Large` 108, `Flower_1_Clump` 620) | деревья Quaternius 3,9–6,3k — дорого для десятков |
| Герой-дерево | `Stylized Nature/CommonTree_1` (6 265) или `Ultimate Nature/BirchTree_1` (4 596) — 1–2 шт. | только акцент, не массив |

Фильтр по жанру: в `KayKit_ResourceBits` не брать `Fuel_*` (современные
канистры/бочки), в `KayKit_RPGToolsBits` — `screwdriver_*`/`wrench_*`
(современный инструмент). Для кузницы/рудника/картографии годятся `anvil`,
`pickaxe`, `shovel`, `hammer`, `mallet`, `chisel`, `file`, `tongs`, `trowel`,
`rope_bundle_*`, `lantern`, `torch`, `map_*`, `journal_*`.

### 5.5. UI, иконки, ввод

| Нужда | Что брать | Ограничение |
|---|---|---|
| Системные иконки | `kenney_game-icons/PNG/White/2x/*.png` (105 иконок: стрелки, audio, back, кнопки) | это не иконки способностей; 64 painted-иконки проекта остаются |
| Геймпад/клавиатура | `kenney_input-prompts_1.5/Keyboard & Mouse`, `Xbox Series`, `Generic` — только нужные PNG | не импортировать все 3 056 PNG; 17 платформ избыточны |
| Мобильное управление | `mobile-controls-1/PNG`, `Spritesheets` | только если появится touch-порт |
| Паттерны/мазки | `kenney_pattern-pack`, `kenney_yellow-paint-pack` | фоновые текстуры UI, не 3D |
| Прицелы | `kenney_crosshair-pack` | MOBA не нужен; пропустить |
| Маски света | `kenney_light-masks-1.0` | 2D-свет, для 3D не применять |

### 5.6. Аудио

| Нужда | Что брать | Заметка |
|---|---|---|
| UI | `kenney_ui-audio/Audio/click1..5`, `rollover1..6`, `switch*` | 52 клипа, короткие |
| Бой | `kenney_impact-sounds/Audio/impactMetal_*`, `impactPlate_*`, `impactWood_*`, `impactPunch_*` | по 5 вариантов; pitch/random для вариативности |
| Шаги | `kenney_impact-sounds/Audio/footstep_grass/wood/concrete_*`; `kenney_rpg-audio/Audio/footstep00..09` | 2 набора |
| Инвентарь/быт | `kenney_rpg-audio/Audio/cloth*`, `handleCoins*`, `book*`, `doorOpen/Close*`, `metalLatch`, `knifeSlice*` | 51 клип |
| Стингеры | `kenney_music-jingles/Audio/Steel/jingles_STEEL00..16` | 17 вариантов; тон аркадный, у проекта есть свои стингеры |
| Голос | `kenney_voiceover-pack/Male` и `.../Female` (46+46) | английский arcade-announcer; для тёмного славянского фэнтези — только прототип |
| Sci-fi | `kenney_digital-audio/Audio/laser*`, `highUp/Down` | не по жанру |

### 5.7. VFX и 2D

| Нужда | Что брать | Заметка |
|---|---|---|
| Дым/взрыв | `kenney_smoke-particles/PNG/Black smoke` (25), `White puff` (25), `Explosion` (9), `Flash` (9) | PNG-кадры для flipbook/particle-текстур; готовых 3D-систем нет |
| Листва-карточки | `kenney_foliage-sprites/PNG` (102) | 2D-спрайты, не 3D-геометрия |
| Дым в 3D | оставить `scripts/core/fx.gd` + `cel`/`magic` шейдеры | ассеты Kenney — только источник текстур |

## 6. Пайплайн унификации стиля

«Cel_character» в терминах задачи — это `assets/shaders/cel.gdshader` +
`scripts/core/cel.gd` (`Cel.material`/`Cel.textured`), а не отдельный файл.

### 6.1. Бюджеты (жёсткие)

| Параметр | Значение | Комментарий |
|---|---:|---|
| Tris на героя | **≤ 30 000** | потолок; цель 15–20k, чтобы 2 героя + крипы влезли в 100k |
| Draw calls на героя | **≤ 10** | 1 surface = 1 draw в Compatibility; outline +1 на меш |
| Героев одновременно | **2** (co-op) | 2 × 30k = 60k tri; остаётся ~40k на крипы/окружение |
| Текстура героя | **512², максимум 1024²** | Ranger BaseColor — 4096² (6,5 МБ PNG); 2×4K ≈ 128 МБ только на albedo — почти весь бюджет VRAM |
| Материалов на героя | **1–2** | слить primitives по материалу |
| Костей | 65 (UE) | для 2 героев нормально; для 40 крипов — нет |

Для сравнения: `docs/ART.md` задаёт для процедурных героев 1,2–2k tri и 20–24
кости. Импортный 65-костный герой — другой класс; 30k/10 — потолок именно для
него, а не новый общий бюджет для крипов.

### 6.2. Почему UAL работает без ретаргета

`Male_Ranger`, `Superhero_Male/Female`, `Elf/Orc`, `UAL1_Standard.glb` и
`UAL2_Standard.glb` имеют **один и тот же список из 65 костей** (проверено
сравнением joints). Значит:

1. Импортировать UAL один раз.
2. Сохранить `AnimationLibrary` (43 + 43 клипа).
3. Назначить библиотеку `AnimationPlayer` героя.
4. Треки идут по именам костей; `BoneMap`/`SkeletonProfileHumanoid` не нужны.

Для Bestiary (55 костей) и UMM/UWM (62 кости) это не так — там нужен ретаргет
или отдельные клипы.

### 6.3. Порядок сборки героя

1. **База.** Взять `Male_Ranger`/`Male_Peasant` (готовый костюм + материал кожи
   `MI_Regular_Male`) **или** `Superhero_Male_FullBody` под полностью кастомный
   костюм. UBC-тело под Ranger не подкладывать без проверки: возможен дубль
   геометрии и z-fighting.
2. **Blender.** Применить трансформации, масштаб 1.0, triangulate, слить
   primitives по материалу, удалить Normal/ORM, оставить UV. Экспорт GLB:
   +Y up, только deforming bones, ≤4 влияния, без Draco.
3. **Текстура.** BaseColor уменьшить до 512² (Ranger — с 4096²), Normal/ORM не
   импортировать. Для палитры проекта — `Cel.textured(tex, tint, 0.35)`.
4. **Материал.** `Cel.textured(tex, tint, 0.35, false, 0.0, false)` — это
   `cel.gdshader` с UV и `cull_back`; `Cel.material("paint", tint, 0.35, 0.5)` —
   трипланарный вариант без UV. Оба unshaded, 3 полосы, rim 0.12–0.18.
   `Cel.textured()` по умолчанию `double_sided=true` → `cel_bb`/`cull_disabled`;
   для замкнутой одежды передавать `false`, иначе 2× fill rate.
5. **Анимации.** `AnimationLibrary` из UAL1 (non-RM) + UAL2; движение кодом.
   Для атаки — `Sword_Attack` (UAL1), комбо — `Sword_Regular_*` (UAL2).
6. **Оружие.** `BoneAttachment3D` на `hand_r`; `sword_A` масштаб ~0,75–0,85
   (длина 1,77 м), древковое — по руке; 1 материал.
7. **Детали.** Наши BBModel (маска, наплечник, оберег) — на кости, 1 draw каждая,
   не больше 2–3.
8. **Тинт.** Палитра `docs/STYLE.md`: базальт `#5a5c56`, тень `#3f4a54`,
   блик `#a9a58f`, мох `#4d5a35`, лишайник `#7a8152`, руна `#7fe0e0`/`#e8b45a`,
   кровь `#b34a3f`. Тинт — на материал, а не перекраска каждого меша.
9. **Проверка.** Скриншоты front/side/back/top; tris/draws через мониторы Godot;
   для 2 героев — 30-минутный тест из `ART.md`.

### 6.4. Примеры сборок

| Сборка | Tris | Draw (оценка, с outline) | Как получить |
|---|---:|---:|---|
| «Лёгкий герой» | ~13,5k | 6–8 | `Male_Peasant` (12 894/5) слить до 1–2 материалов + `sword_A` (292) + 1 BB-деталь + outline |
| «Детальный герой» | ~28k | 10 | `Male_Ranger` (26 982/10) слить до 2 материалов + `sword_A` + 2 BB-детали + outline на 5 мешей |
| «Кастом» | 16–20k | 8–9 | `Superhero_Male` (14 318/3) свести к 1–2 материалам + 2 BB-детали одежды + оружие + outline |
| «NPC/элита» | 12,7–13,2k | 5–6 | `Elf_Male`/`Orc_Male` + UAL, свести к 2 материалам, без BB-деталей |
| «Крип-прототип» | 0,4–1,1k | 3–6 | Kenney graveyard character как есть (node-анимация, merge ломает клипы); для масс — процедурный крип проекта |

Draw-оценка: 1 surface = 1 draw; `outline.gdshader` — ещё +1 на обведённый меш;
HP-бар, кольцо команды и декали в эти 10 не входят. Если outline включён на
всех 5 мешах, «детальный герой» упирается ровно в 10.

### 6.5. Комбинирование паков

- **Костюм + UAL + оружие + BB:** `Male_Ranger` (костюм + открытые части тела) +
  `UAL1/2` + `KayKit/sword_A` + 1–2 BB-детали. Это самый короткий путь, и он уже
  проверен на анимациях.
- **UBC + кастом:** `Superhero_Male` + свои BB-доспехи/плащ + UAL + KayKit.
  UBC даёт чистое тело, но без готовой фэнтези-одежды; костюм придётся собрать.
- **Fantasy Races как NPC:** Elf/Orc уже на 65-костном риге, UAL играет напрямую;
  использовать для элиты/торговцев, не для массовых крипов.
- **Kenney нельзя мешать с Quaternius без retint:** у Kenney 512-атлас и
  «игрушечные» пропорции, у Quaternius 1–4K PBR-текстуры. Единый cel-материал и
  тинт сближают, но silhouettes/масштаб всё равно разные.
- **KayKit — слой оружия и данжа**, не героев: у пака нет персонажей.
- **Painted-текстуры.** Два пути: (а) оставить BaseColor пака, но приглушить
  `texture_strength 0.3–0.4` и затить в палитру; (б) перекрасить атлас в
  Krita/`cel_paint` по UV. Трипланар для UV-атласа не использовать — швы
  «поплывут»; трипланар — только для бесшовных `cel_*` на процедурных мешах.

### 6.6. Ограничения и проверки

- Ориентация: проект ждёт +Z (`NEW_CHAT_PROMPT.md`). У glTF направление зависит
  от экспорта; выставить `rotation.y` визуального корня по скриншоту front/top.
- Масштаб: glTF уже в метрах; `BBModel` делит Blockbench-единицы на 16. Не
  применять масштаб 16 к glTF.
- Шейдер `cel.gdshader` — unshaded: сценовый свет его не освещает; свет
  фиксированный (`light_dir`), поэтому все паки выглядят одинаково только после
  одного материала/тинта.
- Тени: 65-костный герой — ок для 2 игроков; 40 скелетных крипов на GT 620M —
  нет. Крипы — процедурные/спрайты; Kenney graveyard — только элита/декор.

## 7. Что уже проверено в этой сессии

Это факты, на них можно опираться:

| Проверка | Результат |
|---|---|
| `Male_Ranger.gltf` | UE-риг, **65 костей** (`root`, `pelvis`, `spine_01..03`, `Head`, `hand_r`…), **26 982 tri**, **10 surfaces/primitives**, 2 материала, рост **1,865 м** |
| Анимации Male_Ranger | играет `Idle_Loop`, `Jog_Fwd_Loop`, `Sword_Attack` из UAL1 |
| Скриншоты | `%TEMP%\cc0_ranger`: `cc0_front.png`, `cc0_back.png`, `cc0_3q.png`, `cc0_right.png`, `cc0_top.png`, `cc0_detail.png`, `cc0_engine.png`, `cc0_hero.png`, `cc0_jog.png`, `cc0_sword.png` (10 файлов) |
| `Superhero_Male_FullBody.gltf` | **14 318 tri**, **3 surfaces**, 3 материала, 65 костей, рост **1,810 м**, без одежды; клипов в файле нет |
| Совместимость ригов | списки 65 костей у Male_Ranger, UBC M/F, Elf/Orc, UAL1, UAL2 **идентичны** — ретаргет не нужен |
| UAL1/2 | по **43 клипа**, 65 костей; `_RM`-варианты с root motion, обычные — без |
| Bestiary | Imp 15 232 tri/5 surfaces, Puglin 7 528/3; 55 костей; клипов в GLB нет |
| Fantasy Races | Elf 13 153/4, Orc 12 704/3; 65 костей; клипов нет |
| Kenney graveyard | 5 персонажей 413–1 141 tri, 1 материал, 32 клипа, node-анимация (не skin) |
| Текстуры | `T_Ranger_BaseColor.png` — 4096²; проверенные UBC Male, Bestiary Imp, Orc Male — 2048² |

Не проверялось (не выдавать за факт): ретаргет Bestiary 55→65, крепление
KayKit-оружия к `hand_r`, совместное использование одного AnimationLibrary
Kenney-персонажами, downscale текстур и реальный cel-вид после тинта.

## 8. Что не подходит и почему

| Пак/группа | Вердикт | Причина |
|---|---|---|
| `Pirate Kit` | **не использовать** | нет `License`/`Readme`, авторство не подтверждено |
| `kenney_isometric-miniature-*` | не для 3D | это 2D-спрайты в 4 ракурсах, не модели |
| `kenney_holiday-kit` | не брать | зима/подарки/ёлка, тон не тёмного славянского фэнтези |
| `kenney_crosshair-pack` | пропустить | прицелы не нужны MOBA |
| `kenney_light-masks`, `pattern-*`, `yellow-paint`, `development-essentials` | утилиты | фоновые текстуры/маски, не игровой контент |
| `kenney_digital-audio` | не брать | sci-fi laser/beeps, не по жанру |
| `kenney_voiceover-pack` | только прототип | английский аркадный announcer, ломает тон |
| `kenney_music-jingles` | низкий приоритет | 8-bit/sax/pizzicato; у проекта свои 9 тем и стингеры |
| `kenney_castle/fantasy-town/retro-fantasy` как основа | только blockout | «игрушечный» масштаб/палитра, конфликт с Quaternius |
| `Stylized Nature` как массовая листва | не брать | деревья 3,9–6,3k tri; для десятков — RTS-деревья 345–552 |
| `Bestiary` как массовый крип | не брать | Imp 15,2k/5 и 55 костей; только босс/элита |
| Kenney graveyard как массовые крипы | не брать | 3–6 node-анимированных prims = 3–6 draw; merge ломает клипы |
| `UMM/UWM` как герои | не брать | 62 кости, 24 клипа, 5–11 материалов / 9–18 surfaces; часть аутфитов modern/sci-fi (Suit, Swat, Spacesuit, Beach, Punk, SciFi) |
| `Fantasy Races`/`Bestiary` free | не строить ростер | free-версии — 4 из 12 и 2 из 7 моделей |

## 9. Пять главных рекомендаций

1. **Герой — `Male_Ranger` или `Male_Peasant` + UAL1/2, без ретаргета.**
   Ranger даёт 26 982 tri/10 surfaces, Peasant — 12 894/5. Слить primitives по
   материалу (2 → 2 draw), добавить KayKit-оружие и 1–2 BB-детали, уложиться в
   30k/10.
2. **Карта — `Ultimate Fantasy RTS`, не Stylized Nature.** Дома 404 tri, ратуша
   772, стены 404, деревья 345–552 — это реально для 40 юнитов и 100k бюджета.
3. **KayKit — единый слой оружия.** 30 моделей, 1 материал, меч 292 tri,
   алебарда 1 496; крепить к `hand_r`, масштаб подбирать.
4. **Kenney — UI/audio, не 3D-окружение.** `game-icons`, `input-prompts`,
   `rpg-audio`, `impact-sounds`, `ui-audio`; 3D-киты Kenney — только blockout.
   Исключение: graveyard-персонажи 413–1 141 tri — прототипы/элита (3–6 draw,
   node-анимация; merge ломает клипы), не массовые крипы.
5. **Bestiary — босс/элита, Pirate — вычеркнуть.** Imp 15,2k/55 костей не для
   масс; Pirate без лицензии. QAL-паки (Bestiary, Fantasy Races) коммерчески
   ок, но сырые ассеты перепродавать нельзя; в Credits — строка Quaternius.

## 10. Следующие шаги (когда будет решение об импорте)

1. Подтвердить лицензию Pirate Kit у источника или удалить пак из рассмотрения.
2. Сверить QAL v1.0 и CC0 на страницах Quaternius/KayKit/Kenney (файлы уже
   прочитаны; сайт — контрольная проверка).
3. Собрать один пилот: `Male_Peasant` + `sword_A` + UAL1/2 + cel-материал,
   замерить tris/draws/VRAM, скриншоты front/side/top.
4. Если пилот проходит 30k/10 — повторить на `Male_Ranger`; если нет — оставить
   Peasant/UBC и не тащить Ranger.
5. Крипов не переводить на Bestiary; проверить Kenney graveyard как элиту/декор
   (3–6 draw, node-анимация), массовые оставить процедурными.
6. Обновить `ATTRIBUTION.md` при фактическом импорте (сейчас ассеты не в проекте).
