# Инвентаризация ресурсов и замена на CC0 (Kenney)

Дата: 01.12.2026. Границы: `assets/`, `assets_src/models/`, `assets_src/textures/`,
`assets_src/thirdparty/`. Не считаются контентом: `.import`, `.uid`, `docs/screenshots/`,
`LICENSE*`, `README*`, `Credits*`.

Метод: листинг файлов, чтение `License*` в паках, проверка ссылок из `scripts/**/*.gd`.
Ничего не выдумано: если в паках нет аналога, это прямо отмечено.

> Лицензия всех предлагаемых Kenney-файлов — **CC0 1.0** (проверено по
> `License.txt` внутри паков). Строка «нет аналога» означает, что в 49 паках
> нет подходящего файла, а не отказ по лицензии.

## 0. Итог

| Показатель | Значение |
|---|---:|
| Не-кодовых ресурсов всего | **292** |
| Заменено файлов на месте | **0** (оригиналы сохранены в git) |
| Заменено логических слотов | **5** type-fallback иконок + **7** SFX (23 файла; `roar` оставлен) |
| Подключено новых ассетов | **22 файла** (18 UI-иконок, 1 курсор, 3 light mask) |
| Удалено процедурных файлов | **7** WAV + 7 `.import` |
| Оставлено без замены | 64 иконки героев, 5 легаси type-иконок, 5 SVG-навыков, 22 музыкальных файла, 2 эмбиента, 15 UI-текстур, 8 шейдеров, 35 моделей, 26 src-текстур, 34 thirdparty |
| Лицензия всех новых ассетов | **CC0 1.0** (атрибуция не обязательна, зафиксирована) |

Новые ассеты скопированы из `C:\Users\user\Desktop\assets`; исходные паки в проект
не добавлены. Лицензии лежат рядом с копиями: `assets/audio/sfx/LICENSE.txt`,
`assets/ui/kenney/LICENSE.txt`, `assets/ui/cursors/LICENSE.txt`,
`assets/textures/light_masks/LICENSE.txt`.

## 1. UI: `assets/ui/` — 124 файла

### 1.1. Системные иконки Kenney — 18 файлов (добавлено)

Все — `kenney_game-icons/PNG/White/2x/*.png`, CC0, тонируются через `modulate`.

| Файл | Назначение | Источник | Приоритет | Статус |
|---|---|---|---|---|
| `kenney/ability_projectile.png` | fallback типа PROJECTILE | `arrowRight.png` | P2 | заменено |
| `kenney/ability_ground_aoe.png` | fallback типа GROUND_AOE | `target.png` | P2 | заменено |
| `kenney/ability_dash.png` | fallback типа DASH | `fastForward.png` | P2 | заменено |
| `kenney/ability_self.png` | fallback типа SELF | `power.png` | P2 | заменено |
| `kenney/ability_team_heal.png` | fallback типа TEAM_HEAL | `plus.png` | P2 | заменено |
| `kenney/relic_damage.png` | иконка реликвии DAMAGE | `target.png` | P1 | заменено |
| `kenney/relic_cooldown.png` | иконка реликвии COOLDOWN | `rewind.png` | P1 | заменено |
| `kenney/relic_heal.png` | иконка реликвии HEAL | `plus.png` | P1 | заменено |
| `kenney/relic_dash_damage.png` | иконка реликвии DASH_DAMAGE | `fastForward.png` | P1 | заменено |
| `kenney/relic_fallback.png` | fallback реликвии | `star.png` | P2 | заменено |
| `kenney/ui_resume.png` | «Продолжить» в паузе | `checkmark.png` | P2 | заменено |
| `kenney/ui_hub.png` | «В лагерь» | `home.png` | P2 | заменено |
| `kenney/ui_menu.png` | «В меню» | `exitLeft.png` | P2 | заменено |
| `kenney/ui_settings.png` | «Настройки» | `gear.png` | P2 | заменено |
| `kenney/ui_quit.png` | «Выход» | `power.png` | P2 | заменено |
| `kenney/ui_audio.png` | ряд «Звуки» в настройках | `audioOn.png` | P2 | заменено |
| `kenney/ui_music.png` | ряд «Музыка» | `musicOn.png` | P2 | заменено |
| `kenney/ui_ambience.png` | ряд «Окружение» | `signal2.png` | P2 | заменено |

Код: `scripts/ui/ui_style.gd` (`UiStyle.icon()`), `scripts/ui/relic_choice.gd`,
`scripts/ui/pause_menu.gd`, `scripts/ui/settings_ui.gd`.

### 1.2. Иконки способностей: 64 hero + 5 type

`assets/ui/icons/<hero>_{q,w,e,r}.png` — по 4 на героя, 16 героев. Это авторские
painted-иконки под конкретные способности; в `kenney_game-icons` нет аналогов
(пак — системные стрелки/кнопки/audio, не способности). **Оставлены все 64.**
`AbilityIcons` продолжает искать `res://assets/ui/icons/%s_%s.png`.

| Файлы | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `icons/assassin_{q,w,e,r}.png` | способности Ассасина в HUD | нет аналога (painted) | P2 | не подходит |
| `icons/atlas_{q,w,e,r}.png` | способности Атласа | нет аналога | P2 | не подходит |
| `icons/bagram_{q,w,e,r}.png` | способности Баграма | нет аналога | P2 | не подходит |
| `icons/grom_{q,w,e,r}.png` | способности Грома | нет аналога | P2 | не подходит |
| `icons/kenta_{q,w,e,r}.png` | способности Кенты | нет аналога | P2 | не подходит |
| `icons/klinok_{q,w,e,r}.png` | способности Клинка | нет аналога | P2 | не подходит |
| `icons/lis_{q,w,e,r}.png` | способности Лис | нет аналога | P2 | не подходит |
| `icons/milost_{q,w,e,r}.png` | способности Милости | нет аналога | P2 | не подходит |
| `icons/mira_{q,w,e,r}.png` | способности Миры | нет аналога | P2 | не подходит |
| `icons/pepel_{q,w,e,r}.png` | способности Пепела | нет аналога | P2 | не подходит |
| `icons/rin_{q,w,e,r}.png` | способности Рин | нет аналога | P2 | не подходит |
| `icons/ten_{q,w,e,r}.png` | способности Теня | нет аналога | P2 | не подходит |
| `icons/tkach_{q,w,e,r}.png` | способности Ткача | нет аналога | P2 | не подходит |
| `icons/varg_{q,w,e,r}.png` | способности Варга | нет аналога | P2 | не подходит |
| `icons/zhalo_{q,w,e,r}.png` | способности Жала | нет аналога | P2 | не подходит |
| `icons/zvezdny_{q,w,e,r}.png` | способности Звездного | нет аналога | P2 | не подходит |

Fallback-иконки по типу (используются, только если для героя нет своего файла;
в обычной игре не видны). `AbilityIcons` переключён на белые Kenney-иконки, а
старые `_type_*.png` оставлены в репозитории как легаси, чтобы ничего не потерять.

| Слот | Было | Стало (Kenney) | Приоритет | Статус |
|---|---|---|---|---|
| PROJECTILE | `icons/_type_projectile.png` | `kenney/ability_projectile.png` (`arrowRight.png`) | P2 | заменено |
| GROUND_AOE | `icons/_type_ground_aoe.png` | `kenney/ability_ground_aoe.png` (`target.png`) | P2 | заменено |
| DASH | `icons/_type_dash.png` | `kenney/ability_dash.png` (`fastForward.png`) | P2 | заменено |
| SELF | `icons/_type_self.png` | `kenney/ability_self.png` (`power.png`) | P2 | заменено |
| TEAM_HEAL | `icons/_type_team_heal.png` | `kenney/ability_team_heal.png` (`plus.png`) | P2 | заменено |

| Легаси-файл | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `icons/_type_projectile.png` | старый painted-fallback | больше не загружается | P2 | план |
| `icons/_type_ground_aoe.png` | старый painted-fallback | больше не загружается | P2 | план |
| `icons/_type_dash.png` | старый painted-fallback | больше не загружается | P2 | план |
| `icons/_type_self.png` | старый painted-fallback | больше не загружается | P2 | план |
| `icons/_type_team_heal.png` | старый painted-fallback | больше не загружается | P2 | план |

### 1.3. Портреты — 16 SVG

Авторская векторная графика для диалогов, магазина скинов и HUD. Аналогов в
Kenney нет; замена сломала бы стиль. **Оставлены все.**

| Файлы | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `portraits/{assassin,atlas,bagram,grom,kenta,klinok,lis,milost,mira,pepel,rin,ten,tkach,varg,zhalo,zvezdny}.svg` | портреты 16 героев | нет аналога | P2 | не подходит |

### 1.4. Векторные иконки навыков — 5 SVG (не используются кодом)

`assets/ui/skills/{aoe,dash,heal,projectile,self}.svg` — старые простые глифы.
Ни один скрипт их не загружает: HUD берёт `AbilityIcons`, дерево навыков рисует
Unicode-глифы. Аналог уже применён в `kenney/ability_*.png` через `AbilityIcons`.

| Файл | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `skills/aoe.svg` | не используется | `kenney_game-icons/target.png` (уже в `_type_ground_aoe`) | P2 | план |
| `skills/dash.svg` | не используется | `fastForward.png` (уже в `_type_dash`) | P2 | план |
| `skills/heal.svg` | не используется | `plus.png` (уже в `_type_team_heal`) | P2 | план |
| `skills/projectile.svg` | не используется | `arrowRight.png` (уже в `_type_projectile`) | P2 | план |
| `skills/self.svg` | не используется | `power.png` (уже в `_type_self`) | P2 | план |

Предложение: удалить при следующей чистке ассетов; сейчас не трогали, чтобы не
ломать чужой пайплайн.

### 1.5. Курсор — 1 файл (добавлено)

| Файл | Назначение | Источник | Приоритет | Статус |
|---|---|---|---|---|
| `cursors/crosshair_aim.png` | прицел при удержании Q/W/E/R | `kenney_crosshair-pack/PNG/Outline/crosshair-050.png` | P2 | заменено |

Код: `scripts/core/aim_cursor.gd` + `scripts/ui/cast_preview.gd`.
`Input.set_custom_mouse_cursor()` меняет только `CURSOR_ARROW`; кнопки с
`CURSOR_POINTING_HAND` сохраняют системную руку. В headless — no-op.

### 1.6. Текстуры UI — 15 файлов

9-slice/панели/баннеры. В наборе паков нет UI-кита (только иконки, паттерны,
мазки), поэтому замена не предлагается. Используемые помечены «используется»,
остальные — легаси, которое можно удалить отдельной задачей.

| Файл | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `panel_dark.png` | лёгкая текстура тёмной панели (используется) | нет UI-кита в паках | P2 | не подходит |
| `panel_parchment.png` | пергамент диалога (используется) | нет аналога | P2 | не подходит |
| `bar_bg.png` | фон полос HP/маны (используется) | нет аналога | P2 | не подходит |
| `bar_fill.png` | заливка полос (используется) | нет аналога | P2 | не подходит |
| `slider_grabber.png` | ползунок настроек (используется) | нет аналога | P2 | не подходит |
| `menu_keyart.jpg` | фон меню/миссий (Triglav) | нет аналога | P2 | не подходит |
| `banner.png` | легаси-баннер (не используется) | — | P2 | план |
| `border_gold.png` | легаси-рамка (не используется) | — | P2 | план |
| `button_hover.png` | легаси-кнопка (не используется) | — | P2 | план |
| `button_normal.png` | легаси-кнопка (не используется) | — | P2 | план |
| `button_pressed.png` | легаси-кнопка (не используется) | — | P2 | план |
| `minimap_frame.png` | легаси-рамка миникарты (не используется) | — | P2 | план |
| `panel_hud.png` | легаси-панель HUD (не используется) | — | P2 | план |
| `panel_stone.png` | легаси-панель (не используется) | — | P2 | план |
| `slot.png` | легаси-слот (не используется) | — | P2 | план |

## 2. Аудио: `assets/audio/` — 48 файлов

### 2.1. SFX — 24 файла (7 слотов заменено, `roar` оставлен)

API `Sfx.play(key)` не менялся. Для ударных/шагов/кликов теперь массивы
вариантов: `sfx.gd` выбирает случайный файл на вызов, кэш — по пути.

| Ключ | Файлы | Источник | Приоритет | Статус |
|---|---|---|---|---|
| `click` | `sfx/click_1..3.ogg` | `kenney_ui-audio/Audio/click1..3.ogg` | P0 | заменено |
| `hit` | `sfx/hit_1..5.ogg` | `kenney_impact-sounds/Audio/impactPlate_medium_000..004.ogg` | P0 | заменено |
| `step` | `sfx/step_1..5.ogg` | `kenney_impact-sounds/Audio/footstep_concrete_000..004.ogg` | P0 | заменено |
| `cast` | `sfx/cast_1..3.ogg` | `kenney_rpg-audio/Audio/cloth1..3.ogg` (шорох ткани как whoosh) | P1 | заменено |
| `death` | `sfx/death_1..2.ogg` | `kenney_impact-sounds/Audio/impactSoft_heavy_003..004.ogg` | P1 | заменено |
| `heal` | `sfx/heal_1..3.ogg` | `kenney_impact-sounds/Audio/impactBell_heavy_000..002.ogg` | P1 | заменено |
| `level` | `sfx/level_1..2.ogg` | `kenney_music-jingles/Audio/Pizzicato jingles/jingles_PIZZI00..01.ogg` | P1 | заменено |
| `roar` | `sfx/roar.wav` | нет рёва в Kenney-паках; процедурный | P1 | не подходит |

Удалены процедурные `click/hit/cast/heal/death/level/step.wav` и их `.import`
(14 файлов). `roar.wav` оставлен, потому что замена «рычанием» из impact/UI
звучала бы как удар, а не голос босса.

### 2.2. Эмбиент — 2 файла

| Файл | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `ambience/wind.wav` | ветер в меню/арене/руинах, 12 с, петля | в паках нет лупов ветра | P1 | не подходит |
| `ambience/fire.wav` | костёр в лагере, 12 с, петля | в паках нет лупов огня | P1 | не подходит |

`kenney_rpg-audio` содержит только короткие one-shot (0.1–0.8 с), петля из них
даёт слышимый ритм. Оставлены авторские 12-секундные лупы.

### 2.3. Музыка — 22 файла

Используются 11: 9 треков `music_v2/*.wav` + 2 стингера `music/victory.wav`,
`music/defeat.wav`. Остальные 11 — архив/легаси, кодом не загружаются.

| Файлы | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `music_v2/{menu,camp,ruins,battle_forest,battle_stone,battle_swamp,battle_ice,boss,ritual}.wav` | контекстная музыка, 19–27 с, петли | Kenney jingles — 0.28–0.93 с, не треки; аналога нет | P2 | не подходит |
| `music/victory.wav` | стингер победы, 4.2 с | Kenney jingles короче и аркаднее; тон не тот | P1 | не подходит |
| `music/defeat.wav` | стингер поражения, 4.6 с | то же | P1 | не подходит |
| `music/{battle_forest,battle_ice,battle_stone,battle_swamp,boss,camp,menu,ritual,ruins}.mp3` | архив Triglav | не используется; заменять нечем | P2 | план |
| `music/ash-drift.ogg` | исторический трек AshVeil | не используется | P2 | план |
| `music/battle.wav` | старый 8-секундный трек с разрывом петли | не используется | P2 | план |

`kenney_music-jingles` применён только как стингер уровня (`level_1..2.ogg`),
где короткая фраза уместна. Полноценные треки не заменялись.

## 3. Текстуры мира: `assets/textures/` — 17 файлов

### 3.1. Материалы мира — 8 PNG (используются)

`cel_wood/bark/cloth/metal/leather/rune/stone/paint.png` — процедурные/CC0-производные
текстуры cel-шейдеров. В Kenney нет tileable-материалов под этот стиль.

| Файлы | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `cel_{wood,bark,cloth,metal,leather,rune,stone,paint}.png` | albedo cel-материалов окружения | `kenney_pattern-pack` — 2D-паттерны, не tileable PBR | P2 | не подходит |

### 3.2. Скины — 6 PNG (используются)

`skins/skin_{gold,obsidian,ivory,ember,jade,frost}.png` — палитры скинов героев
(`scripts/core/cel.gd`, `unit_silhouette.gd`). Аналога нет, оставлены.

### 3.3. Light masks — 3 PNG (добавлено)

Источник: `kenney_light-masks-1.0/Default/*.png`, CC0.

| Файл | Назначение | Источник | Приоритет | Статус |
|---|---|---|---|---|
| `light_masks/campfire.png` | пятно/кука костра | `circle_a_noise.png` | P2 | заменено |
| `light_masks/shrine.png` | кольца алтаря-фонаря | `circle_rings_b.png` | P2 | заменено |
| `light_masks/lantern.png` | мягкое пятно фонаря | `shape_b.png` | P2 | заменено |

Код: `scripts/core/light_cookies.gd`.

- `LightCookies.apply_projector(light, id)` ставит настоящий `Light3D.light_projector`
  **только в Forward+/Mobile**; в GL Compatibility возвращает `false`
  (документация Godot 4.7: projector не поддерживается в Compatibility).
- `LightCookies.add_ground_cookie(...)` — кросс-рендерерный fallback: аддитивный
  плоский quad с той же маской на земле. Именно он виден в игре.
- Подключено через `EnvKit`: `add_campfire()` (костёр), `add_lantern(with_light=true)`
  (фонари арены/лагеря), `bb_glow(..., cookie="shrine")` (алтарь-фонарь в лагере).
  Если позже проект перейдёт на Forward+, те же вызовы автоматически включат
  настоящие световые куки без правок сцен.

## 4. Шейдеры: `assets/shaders/` — 8 файлов

`cel`, `cel_bb`, `dissolve`, `foliage`, `magic`, `outline`, `ui_paint`, `water`
(`.gdshader`). Это код шейдеров, не заменяемые картинки; Kenney-аналогов нет.
Оставлены все, приоритет P2, статус «не подходит».

## 5. Модели: `assets_src/models/` — 35 файлов

| Файлы | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `heroes/*` — 19 файлов (`*_body.res`, `*_rig.res`, `*_skin.res`, `kenta/lis` bbmodel/atlas) | запечённые тела/риги героев | запрещено трогать (Quaternius-пайплайн) | — | не подходит |
| `props/caretaker.bbmodel` | NPC смотрителя в лагере | оригинальный Blockbench, аналога нет | P2 | не подходит |
| `props/escort_cart.bbmodel` | телега сопровождения | оригинальный Blockbench | P2 | не подходит |
| `props/shrine_lantern.bbmodel` | алтарь-фонарь в лагере | оригинальный Blockbench | P2 | не подходит |
| `props/barrel.bbmodel` | тест пайплайна, кодом не используется | можно заменить пропом Kenney, но это не нужно | P2 | план |
| `weapons/atlas_greatsword.bbmodel` | меч Атласа (скин 1) | оригинальный Blockbench | P2 | не подходит |
| `weapons/atlas_maul.bbmodel` | молот Атласа (скин 2) | оригинальный Blockbench | P2 | не подходит |
| `weapons/atlas_weapons.bbmodel` | исходник оружия, кодом не используется | архив | P2 | план |
| `_compare/anim_*.png`, `_compare/wood.png`, `_compare/anim_test.bbmodel` — 8 файлов | dev-сравнение анимаций | не игровой контент | P2 | план |
| `_tmp_kenta/kenta_atlas.png` | временный атлас | не игровой контент | P2 | план |

## 6. Исходные текстуры: `assets_src/textures/` — 26 файлов

| Файлы | Назначение | Замена | Приоритет | Статус |
|---|---|---|---|---|
| `cc0/{leather_008,metal_plates006,moss_ground037,stone_rock030,wood_wood099}.png` | исходники ambientCG для cel-текстур | уже CC0; Kenney не нужен | P2 | не подходит |
| `derived/{brass_worn,cloth_olive,cloth_olive_dark,hair_ash,leather_worn,moss_dark,shadow_void,wood_dark}.png` | производные палитры | собственные производные | P2 | не подходит |
| `heroes/{eye_brown,female_skin,kenta_skin,grom_peasant_atlas,grom_ranger_atlas,kenta_peasant_atlas,kenta_ranger_atlas,mira_peasant_atlas,mira_ranger_atlas,rin_peasant_atlas,rin_ranger_atlas,ten_peasant_atlas,ten_ranger_atlas}.png` | атласы/кожа героев | Quaternius-производные, заменять нельзя | — | не подходит |

## 7. Thirdparty: `assets_src/thirdparty/` — 34 файла

| Файлы | Назначение | Замена | Лицензия | Приоритет | Статус |
|---|---|---|---|---|---|
| `kaykit/weapons/{bow_A_withString,hammer_A,staff_A,sword_B,sword_E}.{gltf,bin}` + `weapons_bits_texture.png` | оружие героев в `hero_avatar.gd` | уже CC0-набор, замена не нужна | CC0 1.0 | P2 | не подходит |
| `quaternius/anim/ual1.glb` | 43 клипа анимаций | запрещено трогать | CC0 1.0 | — | не подходит |
| `quaternius/base/*` — 13 файлов | базовые тела/волосы/глаза | запрещено трогать | CC0 1.0 | — | не подходит |
| `quaternius/outfits/*` — 9 файлов | одежда/готовые тела | запрещено трогать | CC0 1.0 | — | не подходит |

## 8. Что не заменено и почему (кратко)

1. **64 иконки способностей** — Kenney game-icons не содержит иконок способностей,
   только системные. Замена на `target/plus` обезличила бы 16 героев.
2. **Музыка и эмбиент** — в паках нет 20-секундных лупов и 4-секундных стингеров;
   Kenney jingles 0.28–0.93 с и аркадные по тону. Стингер уровня — исключение.
3. **`roar`** — в impact/rpg/ui нет голоса существа; удар вместо рёва хуже.
4. **UI-текстуры** — в 49 паках нет UI-кита (9-slice/панели), только иконки,
   input prompts, паттерны и мазки.
5. **Мир, шейдеры, модели, текстуры героев** — авторские/Quaternius-производные;
   замена сломала бы пайплайн и стиль.

## 8.1. Окружение (01.12.2026)

| Что | Источник | Файлы | Статус |
|---|---|---|---|
| Дома, ратуша, WatchTower, рынок, мельница, стена | Quaternius Ultimate Fantasy RTS, CC0 | `assets_src/thirdparty/environment/rts/` | заменено, `AssetDecor` |
| Бочки, ящики, брёвна, камни | Quaternius Ultimate Fantasy RTS, CC0 | там же | заменено |
| Берёза, клён, сухие деревья, кусты | Quaternius Ultimate Stylized Nature, CC0 | `.../nature/` | заменено, MultiMesh |
| Игровые башни | Quaternius WatchTower, CC0 | `scripts/units/tower.gd` | ассетная база + кристалл |
| Земля, дороги, площадь, стены/мерлоны, обелиски, костёр, ворота, пилоны, частицы | процедурное | `EnvKit` | **остаётся** (геймплей/архитектура) |

Скриншоты: `docs/screenshots/env_assets_hub.png`, `env_assets_arena.png`,
`tower_asset.png`. Замеры: обычная миссия 61 fps / DC 148; стресс 40 юнитов
36.8 fps / DC 334 / prim 197k (CC0-герой), A/B без `AssetDecor` — 41.2 fps.

## 9. Проверка

| Команда | Результат |
|---|---|
| `godot --headless --import` | успешно, класс `LightCookies` зарегистрирован |
| `godot --headless res://main.tscn --quit-after 300` | без ошибок; `TOWERS ... spawned=2`, `ENCOUNTER 1/4` |
| `godot --headless res://tests/qa_abilities.tscn` | `QA_ABILITIES PASS fails=0` |
| `SHOW_UI=settings` + `CAPTURE` | иконки музыки/звука/окружения на месте |
| `SHOW_UI=pause` + `CAPTURE` | 5 иконок кнопок паузы на месте |
| `res://scenes/world/hub.tscn` + `CAPTURE` | видны пятно костра и кольца алтаря |
| временный SFX-прогон `Sfx.play()` по 8 ключам | `cache=8 keys=8`, все OGG загрузились |

Примечание: при `CAPTURE` Godot пишет `Texture with GL ID ... leaked` на выходе —
это поведение скриншот-хука (viewport texture), не ошибка наших ресурсов;
headless-прогоны чисты.
