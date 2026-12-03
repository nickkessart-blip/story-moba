# Story MOBA — состояние на 02.12.2026 (RPG-срез)

## Промт для нового чата

```
Продолжаешь story-moba в C:\Users\user\projects\story-moba.
Сначала прочитай: docs/HANDOFF.md, docs/NEW_CHAT_RPG.md, docs/CONTENT_SPRINT.md,
docs/PRIME_WORLD_DEEP.md, CHANGELOG.md. Затем git status, git log --oneline -5.

Текущее состояние: 13 миссий, 6 героев, 3 скина, интерактивная карта,
HUD-овертипы, 3D-лут, инвентарь с сеткой/сундуком/вендором, журнал квестов,
постоянная прогрессия героя (уровень/XP/очки/таланты 3×3), экран персонажа (C),
редкости/аффиксы, вендор-NPC и сундук в мире, маркеры квестов на карте и waypoint.
Presentation pass: render 1.0, свет, каст-анимации, пролог. HUD пересобран по
A+B (`docs/UI_DIRECTION.md`, `hud_v2.png`); остальные экраны ещё старые.
Киты v2 по оммажам — `docs/HERO_KITS.md`: пассивка + 3 навыка + ульта,
3×3 HotS-таланта. Прототипы: Атлас/Optimus, Рин/Asuka, Кэнта/Геральт,
Гром/Edward, Мира/Makima, Тень/Wolf. **Атлас уже в коде** (BURST/PARRY/PUSH/
TRANSFORM + турель) **и таланты 3×3** (`TalentUI`, `talent_picks`,
`talent_check`); следующий — Гром (Edward).
Godot 4.7.2, GDScript, GL Compatibility, GT 620M, 1280×720.
Релиз: 1.0, portable + installer. Контент: 6 героев/13 миссий полировать,
к 1.0 добавить 2 героя и 2 биома. Лут личный у каждого.

Не ломать alpha-check 13/13, coop-check, net-касты, скины и карту.
Следующий P0: выбрать UI-мокап (A/B/C), сделать UI-редизайн и классические
MOBA-киты; затем PvE-цели и release hardening: export presets, Windows
portable+installer, версия, RU/EN, контроллер, achievements/cloud, плейтест.
Отвечай по-русски, кратко и честно; не выдумывай проверки.
```

## Git

- Репозиторий: `github.com/nickkessart-blip/story-moba`, ветка `main`, private.
- Последний коммит с прогрессией/экраном персонажа — см. `git log -1`.
- Дерево должно быть чистым; CI `verify` на GitHub Actions.
- `VERSION` всё ещё `0.1.0` — перед релизом синхронизировать с документацией.

## Что уже работает

- 13 миссий: prologue, tutorial, defense, escort, siege, warden, oracle, ritual,
  colossus, catacombs, sunken_cave, ash_village, citadel.
- 6 основных героев: Атлас, Кэнта, Рин, Мира, Гром, Тень; уникальные Q/W/E/R.
- 3D-лут, заряды-цели, спасение жителей, интерактивная карта миссий.
- HUD-овертипы, тултипы способностей, цифры урона/лечения, авто-качество.
- Инвентарь: сумка 24, сундук 60, 3 слота экипировки, 3 расходника, вендор.
- Журнал квестов: 13 глав + 6 побочных, HUD-трекер.
- Постоянная прогрессия: `Progress` v3 (`heroes`), уровень 1–15 и таланты
  3×3 сохраняются; экран персонажа (C) со статами и экипировкой.
- Itemization: редкости 0–3, 0–3 аффикса, эффективные статы, цены по редкости;
  торговец и сундук отряда стоят в лагере/руинах.
- Квесты: маркеры `!`/`◆`/`+` на карте, waypoint над обелиском и у ворот.
- Кооп на 2, net-касты с accept/reject, личный лут.

## Управление

- `I` — инвентарь, `J` — журнал квестов, `Esc` — закрыть.
- `1/2/3` — расходники, `Q/W/E/R` — способности, `Space` — рывок.
- `Tab`/карта — карта миссий; `K` — скины в лагере, `M` — меню.

## Новые ключевые файлы

- `scripts/core/inventory_store.gd` — autoload `Inventory`.
- `scripts/ui/inventory_ui.gd` — экран инвентаря/сундука/лавки.
- `scripts/core/quest_service.gd` — autoload `Quests`.
- `scripts/data/quest_def.gd`, `scripts/data/quest_db.gd`.
- `scripts/ui/quest_journal_ui.gd` — журнал `J`.
- `scripts/ui/mission_map_canvas.gd`, `map_node.gd` — интерактивная карта.
- `scripts/combat/loot_drop.gd` — 3D-лут.
- `scripts/core/progress.gd` — profile v3 (inventory + quests + heroes в одном JSON).
- `scripts/ui/character_ui.gd` — экран персонажа C (статы/экипировка/таланты).
- `scripts/core/inventory_store.gd` — аффиксы, эффективные статы, лавка.
- `scenes/intro.tscn`, `scripts/ui/intro_cinematic.gd` — пролог новой игры.
- `tests/ui_mockup.tscn` — UI-мокапы (`MOCKUP=dark|wayfinder|moba|mix`).
- `docs/UI_DIRECTION.md` — выбранное направление A+B и порядок экранов.
- `docs/HERO_KITS.md` — таблица ролей и способностей 6 героев (проект).
- `tests/inventory_check.tscn`, `tests/quest_check.tscn`,
  `tests/progression_check.tscn`, `tests/itemization_check.tscn`,
  `tests/quest_waypoint_check.tscn`.
- `assets/ui/items/*.png` — иконки предметов (рендер 3D-моделей).
- `docs/screenshots/inventory.png`, `hud_consumables.png`,
  `quest_journal.png`, `hud_quest_tracker.png`, `missions_map.png`.

## Проверки (базовый прогон)

```powershell
$G='C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
& $G --headless --import --path .
& $G --headless --path . res://tests/inventory_check.tscn --fixed-fps 60 --quit-after 1500
& $G --headless --path . res://tests/quest_check.tscn --fixed-fps 60 --quit-after 1500
& $G --headless --path . res://tests/progression_check.tscn --fixed-fps 60 --quit-after 1500
& $G --headless --path . res://tests/itemization_check.tscn --fixed-fps 60 --quit-after 1200
& $G --headless --path . res://tests/qa_abilities.tscn --fixed-fps 60 --quit-after 1500
& $G --headless --path . res://tests/dungeon_check.tscn --fixed-fps 60 --quit-after 1500
& $G --headless --path . res://tests/mission_map_check.tscn --fixed-fps 60 --quit-after 1500
& $G --headless --path . res://tests/quest_waypoint_check.tscn --fixed-fps 60 --quit-after 600
.\alpha-check.ps1 -Frames 1800
.\coop-check.ps1 10
```

Последний прогон: inventory/quest/progression/itemization/map/waypoint/qa/juice
PASS; alpha 13/13; coop PASS (+ живой тест дропа). Presentation pass: 40 юнитов
1.0 = 34.1 fps; HUD A+B собран; киты v2 по оммажам — проект, ждёт утверждения.
Перед релизом обязательно повторить вручную.

## Следующие задачи по приоритету

1. **Презентация:** чёткость/свет/каст-анимации/пролог — первый проход сделан.
   Выбрать UI-мокап A/B/C, затем UI-редизайн и классические MOBA-киты.
2. ~~Постоянная прогрессия~~ — сделано: `Progress` v3, экран C, таланты 3×3.
3. ~~Itemization~~ — сделано: редкости/аффиксы, цены, вендор-NPC и сундук в мире.
   Осталось: сеты, лут-таблицы по источникам, крафт/улучшение (после EA).
4. ~~Квесты~~ — маркеры и waypoint сделаны. Осталось: побочные NPC, награды XP.
5. **PvE-цели и побочные задачи**, затем **релиз 1.0:** export presets,
   portable ZIP + installer, версия, иконка, cloud saves/achievements, RU/EN,
   контроллер, QA-матрица, плейтест, store/legal.
6. **Контент:** 2 героя и 2 биома к 1.0; новые враги/боссы; mutators.

## Известные ограничения

- Инвентарь/квесты/прогрессия личные; торговли и сетевой синхронизации предметов нет.
- Уровень/таланты в коопе не синхронизируются: каждый видит свой профиль.
- Вендор и сундук уже NPC/объекты в лагере и руинах; торговли между игроками нет.
- `VERSION` 0.1.0; Windows portable/installer ещё не собраны.
- Ручной плейтест и баланс новых систем не проводились.
- Prime World: `C:\Games\PrimeWorld` — только референс, код/ассеты не копировать.
