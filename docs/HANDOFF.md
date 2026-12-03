# HANDOFF — состояние проекта

Сжатая точка входа. Если чат начат заново — прочитай этот файл, `git log`, и продолжай.
Репозиторий: `github.com/nickkessart-blip/story-moba` (private).

## Текущий фокус (01.12.2026)

Сделано в этой сессии:
1. **Уникальные наборы способностей** у 6 основных героев (Атлас/Кэнта/Рин/Мира/Гром/Тень):
   разные Q/W/E/R-поведения + пассивки, общий исполнитель в `hero.gd`, данные в
   `AbilityDef`; таблица — `docs/ABILITIES.md`. `qa_abilities` PASS, баланс не проверялся.
2. **CC0-герои с головами и масками.** 5 из 6 основных — Кэнта, Рин, Мира, Гром, Тень;
   добавлены головы/волосы/борода/маски, оружие в `hand_r`. 19.9–23.6k tri,
   4–5 surfaces; сборка 130–145 мс. Отчёт — `docs/models/HERO_CC0.md`,
   ростер — `docs/models/cc0_roster.png`.
3. **Новый поток:** меню (Продолжить/Новая игра/Настройки/Авторы/Выход) → обучение →
   лагерь → пилоны/карта миссий. Хаб: миссии, герой, кооп, магазин, меню.
   `docs/FLOW.md`, `scripts/ui/credits_ui.gd`. Параллели — `docs/DESIGN_PARALLELS.md`.
4. **Ресурсы:** 292 не-кодовых ресурса инвентаризированы; 23 SFX, 18 UI-иконок,
   курсор и 3 light mask заменены на Kenney CC0. `docs/RESOURCE_REPLACEMENT.md`.
   Окружение хаба/арены: дома/ратуша/башня/рынок/мельница/стена, деревья/камни,
   бочки/ящики/брёвна из Quaternius RTS/Nature; игровые башни — WatchTower asset.
   Небо — Kenney skybox. Процедурные земля/стены/костёр/пилоны и частицы пока остаются.
5. **P0:** башни по стадии TOWER, stage guard, Space-блик, net-касты с action_id
   и accept/reject (мана/КД откатываются). Тесты PASS.
6. **Скины 1/2** — палитровые варианты на CC0-геометрии + Blender-аксессуары
   (мемпо Кэнты, очки Рин, венец Миры, рогатый шлем Грома, воротник Тени);
   все 3 скина грузятся. Полностью скелетные костюмы — следующий Blender-проход.
7. **Альфа-прогон:** `alpha-check.ps1` + `QA_AUTO` — все 10 миссий доходят до
   `ENCOUNTER finished` без ошибок; финансовая/сюжетная часть не проверялась.
8. **Prime World deep study:** `docs/PRIME_WORLD_DEEP.md` (HUD, овертипы, статусы,
   эффект-лист, PvE-цели, ввод, топ-5 задач).
9. **«Затонувшие катакомбы»:** 10-я миссия, KayKit Dungeon + Kenney Graveyard,
   `NodeAvatar`/`DungeonMinion`, NPC-пленник, сундук с лутом, HUD-подсказки;
   скриншоты `docs/screenshots/dungeon_*.png`, `tests/dungeon_check.tscn` PASS.
10. **HUD-овертипы (P0 п.1 Prime World):** `scripts/ui/hud_model.gd` (снимки юнитов,
    `changed(unit_id)` только при изменении) и `scripts/ui/overtips.gd` (один `_draw`:
    HP+щит, имя/уровень героя/босса, 64 бара, pixel snap, отсечение за камерой).
    `Unit` прячет `HealthBar3D` при активных овертипах, `OVERTIPS_OFF=1` — fallback.
    HUD читает HP/ману из модели; овертипы в бою и лагере. `tests/overtips_check.tscn`
    PASS (40 юнитов, 19 баров), скриншоты `docs/screenshots/overtips_*.png`.
    Клавиши слотов — Kenney input-prompts капсы (`docs/screenshots/keycaps.png`).
11. **«Деревня под пеплом»:** 12-я миссия, `VillageBuilder` на Quaternius RTS/Nature +
    Kenney Graveyard, профиль `village`, 3 спасённых NPC, сундук и «Пепельный барон».
    Скриншоты `docs/screenshots/village_*.png`, `alpha-check` — 12/12.
12. **«Павшая цитадель»:** 13-я, финальная миссия. `CitadelBuilder` на Quaternius RTS
    (Temple/TownCenter/WallTowers/WatchTower/Wonder/Houses/Rock/Pine) — 4 ArrayMesh,
    зубчатые стены, ворота с башнями, жаровни; профиль `citadel` (фиолетово-бирюзовые
    сумерки). «Хранитель цитадели» (keeper tier 2.0), заряд-цель «Печати», дух у ворот,
    сундук за боссом. `alpha-check` — 13/13, скриншот `docs/screenshots/citadel_start.png`.

## 02.12.2026 — presentation pass (после плейтеста)

Пользователь: «графика пиксельная, нет анимаций скилов, анимации не плавные,
мало света, новая игра без пролога, UI сырой». Что сделано первым проходом:

- **Чёткость:** `Settings` v3, `render_scale 1.0`, `auto_scale` выключен по
  умолчанию. Замер 40 юнитов на GT 620M: 1.0 — 34.1 fps, 0.9 — 35.7, 0.8 — 37.8;
  разница мала, выбран 1.0. Авто-пол поднят до 0.85, миграция старых настроек
  ставит 1.0/off.
- **Свет:** +2 Omni у жаровен арены, подсветка торговца/сундука в лагере,
  `ambient_energy` и солнце подняты для arena/camp/ruins. Замер не просел
  (34.1 fps в стрессе).
- **Каст-анимации:** `Unit.play_cast_pose` (подъём/выброс, наклон для рывка) +
  `HeroAvatar.play_cast` (`Spell_Simple_Shoot`/attack). Q/W/E/R больше не
  запускают только автоатаку; вспышка у руки в цвет способности.
- **Плавность:** UAL-локомоция со сглаженной скоростью, гистерезисом
  Walk/Jog и плавным `speed_scale`.
- **Пролог:** «Новая игра» → `scenes/intro.tscn`: титры Aethermoor, 5 реплик
  предыстории, медленный key art, Esc/клик — пропуск, затем `tutorial`.
  `docs/screenshots/intro_prologue.png`.
- **UI-мокапы:** `tests/ui_mockup.tscn` (`MOCKUP=dark|wayfinder|moba`) →
  `docs/screenshots/ui_mockup_*.png`. Это концепты компоновки, не финальный UI.
- Проверки после прохода: `qa_abilities`, `inventory`, `quest`, `progression`,
  `itemization`, `juice` PASS; `alpha-check` 13/13; `coop-check 10` PASS.

**UI A+B:** HUD уже пересобран — портрет/HP/мана сверху слева, цель сверху,
крупные карточки Q/W/E/R, квест-панель справа, миникарта снизу справа.
Скриншот `docs/screenshots/hud_v2.png`. Остальные экраны (меню, инвентарь,
карта, персонаж) ещё по старому стилю. После HUD: `alpha-check` 13/13,
`coop-check 10` PASS (заодно починен freed-instance в `HudModel`/`Overtips`).

**Киты v2:** `docs/HERO_KITS.md` переписан под оммажи — Атлас (Optimus Prime),
Рин (Asuka/Eva), Кэнта (Геральт), Гром (Edward Elric), Мира (Makima),
Тень (Wolf/Sekiro). В полном списке 16: Багряный — Violet Evergarden,
Милосердие — Toji Fushiguro, Пепел — Maki Zenin; Дио/Мерси/Кратос убраны.
**Атлас уже в коде:** BURST (3 выстрела), PARRY, PUSH и TRANSFORM с
`AtlasTurret`; пассивка-решимость. **Таланты 3×3 тоже в коде**:
`TalentDef`, `Catalog.atlas_talents`, `TalentUI`, `talent_picks` в профиле,
`tests/talent_check` PASS; T в миссии/лагере. Скриншот `talents_atlas.png`.
Следующий — Гром (Edward): круги, стена, автомейл-клинок, великая
трансмутация. Остальные пять — проект, код старый.
У каждого пассивка + Q/W/E + ульта, самодостаточность и 3×3 HotS-таланта с
изменением механики. **Это проект, код китов/талантов ещё не менялся.**
До утверждения источников Миры/Тени и системы талантов PvE-цели не трогать.

## 02.12.2026 — маркеры квестов и waypoint в мире (P0)

- **`Quests.mission_quest_state(mission)`** — сводка по миссии: `claimable`,
  `active`, `available` (побочные), `tracked`.
- **Карта:** на узлах значки `!` (награда к сдаче, золото), `◆` (активный квест,
  циан), `+` (доступная побочная цель, зелень); tooltip и строка «Квесты: …»
  в панели деталей. `MapNode.set_marker`.
- **Лагерь/руины:** над обелиском отслеживаемого/готового квеста — луч и значок
  `!`/`◆` (`Label3D`, `no_depth_test`); если квест в другом регионе — `◆` над
  воротами. `_refresh_quest` подписан на `Quests.changed`.
- **Проверки:** `mission_map_check` расширен маркерами (`!`, `◆`, `+`);
  `tests/quest_waypoint_check.tscn` PASS (лагерь, оба значка, скрытые ворота);
  `quest_check`, `progression`, `itemization` PASS.
- Скриншоты: `docs/screenshots/quest_markers.png`, `quest_waypoints.png`.

## 02.12.2026 — itemization, вендор и сундук в мире (P0)

- **Аффиксы:** экземпляр предмета хранит `rarity` и `affixes`; редкость 0–3 даёт
  0/1/2/3 аффикса (`+урон`, `+HP`, `−КД`, `+лечение`). `Catalog.item_stats()` +
  `Inventory.gear_totals()` считают эффективные статы; `Hero.apply_equipment()`
  применяет их к урону/HP/КД/лечению. Старые сейвы и предметы без аффиксов читаются.
- **Дроп:** `Unit._die` для боссов/элит бросает `ItemPickup` с экземпляром
  (luck 10–18), сундук — 55% шанс на снаряжение рядом. Редкости: 50/32/15/3%.
  `ItemPickup` сохраняет аффиксы, показывает первую строку в подписи.
  В коопе дроп с босса/элиты реплицируется (`Net.gear_dropped`, RPC authority,
  валидация id/редкости/аффиксов): у каждого игрока своя копия предмета.
  Живой сценарий проверен двумя headless-процессами: хост бросил `plate`
  (эпик, 3 аффикса), клиент получил свою копию (`GEAR_TEST`).
- **Цены:** покупка и продажа масштабируются редкостью (×1 / ×1.6 / ×2.3 / ×3.4).
- **Вендор и сундук в мире:** в лагере/руинах стоят «Торговец» и «Сундук отряда»;
  Пробел открывает вкладку «Лавка» / «Сундук». Ассортимент — 3 расходника +
  4 предмета с аффиксами, хранится в `Progress.data["vendor"]`, обновляется после
  победы; `SHOW_UI=vendor/stash` для скриншотов. `InventoryUI.start_tab`.
- **Проверки:** `tests/itemization_check.tscn` PASS (аффиксы, статы, цены, лавка,
  UI, подбор); `inventory_check`, `progression_check`, `quest_check`, `qa_abilities`
  PASS; `alpha-check` 13/13; `coop-check.ps1 10` PASS.
- Скриншоты: `docs/screenshots/vendor_ui.png`, `stash_ui.png`, обновлён `hub.png`.

## 02.12.2026 — постоянная прогрессия и экран персонажа (P0)

- **`Progress` v3:** секция `heroes[id] = {level, xp, points, talents}`; миграция
  v2→v3 без потери скинов/миссий/углей/инвентаря/квестов.
- **`Hero`:** локальный герой (`is_local`) читает уровень/XP/очки/таланты из профиля
  при спавне и пишет обратно на уровне, этапе, в конце матча и при выходе. XP-порог
  `60 + 20 × (уровень−1)`, максимум 15. Старт миссии — с сохранённого уровня.
- **`CharacterUI` (C):** статы, XP-бар, 3 слота экипировки, таланты 3×3
  (Сила/Стойкость/Мастерство). В лагере — кнопка «Персонаж (C)», в миссии — C (solo).
  Старое T-дерево осталось и тратит те же постоянные очки.
- **Фикс:** при спавне с талантами/бронёй на HP герой теперь появляется с полным HP.
- **Проверки:** `tests/progression_check.tscn` PASS; `inventory_check`, `quest_check`,
  `qa_abilities`, `juice_check` PASS; `alpha-check` 13/13; `coop-check.ps1 10` PASS.
- Скриншот: `docs/screenshots/character_screen.png`.

Дальше: маркеры квестов на карте и waypoint в мире, затем PvE-цели,
террейн/дороги, 64 иконки, Windows-билд альфы.

**Текущий контент-спринт:** 10-я миссия `catacombs` готова: KayKit Dungeon +
Kenney Graveyard, `NodeAvatar`, `DungeonMinion`, `DungeonBuilder`, `LootChest`,
NPC, mission `catacombs`; `alpha-check` проходит все 10 миссий.
Сделано: HUD-овертипы/`HudModel` по Prime World (`tests/overtips_check` PASS,
`docs/screenshots/overtips_*.png`). Добавлен заряд артефакта в катакомбах:
0–100 за убийства, на 100 второй тайник с лутом (`ARTIFACT_CACHE spawned`).
Сделан ввод: очередь каста 0.45 с, self-cast двойным нажатием, пинг Alt+ЛКМ
(`tests/input_check` PASS). Кооп-сундуки: открытие синхронизировано
(`Net.chest_opened`), лут начисляется каждому лично. Готовы 11-я миссия
`sunken_cave` (пещера призраков) и 12-я `ash_village` (деревня под пеплом:
Ultimate Fantasy RTS + Kenney Graveyard + природа, 3 спасённых жителя).
Дальше — больше контента: NPC/лут/враги, PvE-цели в других миссиях; затем
полные Blender-костюмы, террейн/крипы/босс, 64 иконки.
Освещение/тени (01.12.2026): lit-toon `cel_lit*` + реальные солнечные тени на
улице (арена/лагерь/руины/деревня), `SHADOWS_OFF=1` и тумблер «Тени» в
настройках; ground/road/plaza освещаются, юниты остаются painted. Солнце:
1 split, 1024, max 30 м. Деревня: повозка/фонтан заменены CC0-моделями Kenney
Fantasy Town; цель «спасти 3 жителей» (`RescueQuest`) даёт HUD-счётчик и
дополнительный тайник. Ориентир FPS: пролог ~83, деревня ~58–68, пещера ~54,
катакомбы ~63, цитадель ~55 при render_scale 0.9.
Текстуры (01.12.2026): мипмапы включены у всех 3D-текстур, анизотропия 4x;
листва/кора деревьев разведены по surface index, земля не даёт self-shadow
полос. Если правишь импорт текстур — не выключай мипмапы обратно.
Жители (01.12.2026): `NpcAvatar` на Quaternius-крестьянах + UAL1 Idle вместо
трёх одинаковых keeper'ов; конфиги `villager_m/f` в `HeroAvatar.CONFIGS`.
Заряд-цель есть в трёх локациях: «Артефакт» (катакомбы), «Души» (пещера),
«Пепел» (деревня); на 100 — свой тайник, в HUD своё название.
Боевой фидбек: цифры урона (входящий красный, крит золотой), зелёное лечение,
лёгкая тряска камеры от ударов по герою; `tests/juice_check` PASS.
Лут: сундуки/элиты роняют 3D-предметы (KayKit Resource/RPG Tools + Fantasy Props),
автоподбор при подходе, `tests/loot_check` PASS, `docs/screenshots/loot_models.png`.
Карта миссий (01.12.2026): интерактивная карта вместо сетки — континент,
дороги, 13 узлов с иконками, hover-детали и запуск; `tests/mission_map_check`
PASS, `docs/screenshots/missions_map.png`. Старый грид удалён.
Полировка (01.12.2026): авто-качество (render scale 0.65–потолок, держит ~60 fps,
тумблер в настройках), тултипы способностей в HUD (КД/мана/тип),
`docs/screenshots/hud_polish.png`.
Инвентарь (01.12.2026): `Inventory` + `InventoryUI` — сетка 24, сундук 60,
3 слота экипировки, 3 расходника, вендор, сравнение статов, иконки из 3D,
лут в сумку, `Progress` v2. `tests/inventory_check` PASS; I — открыть,
1/2/3 — расходники, скриншоты `inventory.png`, `hud_consumables.png`.
Квесты (01.12.2026): `Quests` + `QuestJournalUI` (J) — 13 глав + 6 побочных,
HUD-трекер сверху справа, награды в инвентарь/угли; `tests/quest_check` PASS,
скриншоты `quest_journal.png`, `hud_quest_tracker.png`.
Если чат сжался — сначала прочитать `docs/CONTENT_SPRINT.md`, `docs/HANDOFF.md`,
`docs/PRIME_WORLD_DEEP.md`, затем `git status`/`git log`.

## Стек и цель

- Godot 4.7.2, GDScript, рендерер **GL Compatibility** (GT 620M, без Vulkan).
- 2.5D top-down MOBA с авторскими миссиями, сюжетом и RPG-слоем.
- Цель — публичная альфа: 10 миссий, 6 героев, 3 босса, кооп 2 игрока, Windows-билд.

## Что работает

- **13 миссий:** Прорыв, Обучение, Оборона, Эскорт, Осада, Страж, Оракул, Ритуал, Колосс,
  Затонувшие катакомбы, Затопленная пещера, Деревня под пеплом, Павшая цитадель.
- **16 героев** по мотивам популярных аниме/игр (свои имена и силуэты): Атлас, Кэнта, Рин,
  Мира, Гром, Тень, Варг, Ткач, Багряный, Звёздный, Ассасин, Лис, Жало, Милосердие, Пепел,
  Клинок; 6 основных (Атлас, Кэнта, Рин, Мира, Гром, Тень) имеют разные механические
  наборы Q/W/E/R, остальные 10 пока на старых архетипах с личными пассивками; у всех
  2 скина + стандарт с отдельными моделями оружия/брони и материалами.
- **Уровни 1–15**, ульта с 6, +5% урона за уровень.
- **RPG:** реликвии после этапа (7 шт., выбор 1 из 3), снаряжение (3 слота, 6 предметов + аффиксы), ветка навыков 3×3 (T), модификаторы миссий (5).
- **Бой:** криты 12%, цифры урона, хитстоп, телеграфы, кольца команд.
- **Графика:** единый cel-стиль «каменный голем» — handpainted-текстуры камня/дерева/ткани/
  металла/кожи/рун, 2–3 полосы света, rim, мох и emissive-трещины; колосс с плитами и
  суставами, обычный босс с каменными пластинами. Toon-вода с каменной кромкой, трава/листва
  с ветром, магические кольца, новые пропы (деревья, ящики, бочки, знамёна, палатки, арки).
  Силуэты героев, боссов и пропов — фасочные призмы (суставы, кисти, ботинки, плащи),
  крипы/башни; idle/walk/attack/hurt/
  смерть/спавн, тени-блобы, плавные HP-бары; арена и лагерь с небом, туманом и частицами.
- **Blockbench-модели:** фонарь-алтарь в лагере, повозка в «Эскорте», двуручник и молот Атласа
  (скины 1/2), Смотритель в лагере — `.bbmodel` с CC0-текстурами, грузятся в игру напрямую через `BBModel`
  (кубы, меши, UV, emissive), без glTF; материалы на двустороннем cel-шейдере.
  Пайплайн — `docs/models/README.md`, список моделей — `docs/models/INVENTORY.md`,
  сравнение код/BB — `docs/models/PIPELINE.md`, анимации — `docs/models/ANIMATION.md`.

## Переделка героев (в работе)

Герои — люди (кроме Атласа), сейчас переделываются с «брони из коробок» на человеческие
low-poly тела. Референсы и конвенции — `docs/models/HERO_REFS.md`. Пилот: Кэнта, Лис,
Клинок, Ассасин; два пайплайна сравнены на Кэнте — `docs/models/HERO_PIPELINE.md`
(выбран «части + Node3D-риг», скелет оставлен как R&D). Кэнта и Лис собраны
(`heroes/*_parts.bbmodel`), Кэнта стандартного скина уже грузится в игре через
`BBModel.load_parts`. Дальше — beauty-pass (сглаженные нормали, одежда, лица) и
Клинок/Ассасин.

## Пилот героев: итог и развилка

Сделаны два варианта Кэнты и один Лиса (см. `docs/models/HERO_PIPELINE.md`):
- части + Node3D-риг: Кэнта 4.4k tri / 14 draw / ~0.65 с; Лис 4.4k tri / 14 draw;
  оба проходят `bb_audit`, Кэнта и Лис грузятся в игре (`build_hero` подхватывает
  `heroes/<id>_parts.bbmodel` для стандартного скина);
- скелет + авто-веса: 2.8k tri, 1 draw, ~0.22 с, силуэт слитнее, но веса/одежда/рантайм-Skin
  не готовы к продакшену;
- beauty-pass: сглаженные нормали, больше колец, одежда/лица/волосы — заметно лучше,
  но до стилизованного low-poly из референса не дотягивает.

Решение: базовых людей делать на **CC0-болванке Quaternius Universal Base Characters**
(CC0, glTF, humanoid-риг, ~13k tri, Standard-версия 122 МБ бесплатно:
https://quaternius.itch.io/universal-base-characters — скачать вручную и положить в
`assets_src/thirdparty/quaternius/`). Наши костюмы/текстуры/оружие — поверх; анимации —
CC0 Universal Animation Library. Пайплайн героев станет skinned glTF + AnimationPlayer.
До загрузки пака массовую переделку 16 героев не начинать.

## Следующая сессия: Prime World Classic (визуальный разбор)

Исходники: `C:\Games\PrimeWorld\pw\branches\r1117\Src` (+ `Data`, `Tools`, `docs`,
`ARCHITECTURE.md`, `BUILD_CLIENT_X64.md`). Лицензия запрещает копировать код/ассеты/данные —
только чтение и идеи; в отчёт писать «идея», не вставлять чужой код.

План разбора: `Src\Render` + `Src\Scene` (кадр, свет, материалы, батчинг, LOD),
`Src\UI` (Flash-UI, сетки, рамки, иконки), `Src\PF_GameLogic` (описание героев/способностей
как источник идей), `Src\Samples`. Итог — `docs/models/PRIME_WORLD.md`: что перенять
(идея), что не трогать (лицензия), конкретные задачи для story-moba.

## Ограничения окружения

- Headless MCP `bbmodel` пропал после рестарта; модели собираются Python-генераторами
  (`.bbmodel` пишется напрямую), проверка — `tools/bb_audit.py`, рендеры — Godot.
- Месячную квоту OpenCode Go из среды не видно; при приближении контекста к пределу
  готовить перенос в новый чат по этому HANDOFF.
- **UI:** минималистичный тёмный стиль, общий `UiStyle`, все экраны/HUD переведены.
- **Музыка:** 9 контекстных тем (меню, лагерь, руины, 4 боевые, босс, ритуал), кроссфейд 1.2 с,
  стингеры победы/поражения, авто-переключение на боссе и в финале; шаги героев и рёв босса;
  тихий эмбиент ветра/костра с зацикливанием и кроссфейдом.
- **Открытый мир:** лагерь + руины, обелиски миссий, Смотритель, ворота после 4 миссий, костёр, пропы.
- **Мета:** угли за победы, магазин скинов (K в лагере), 3 скина на героя.
- **UI:** меню, выбор миссий с карточками и лучшим временем, HUD с полосой босса,
  виньеткой низкого HP и миникартой, экранные овертипы HP+щит (герой/босс/раненые,
  `OVERTIPS_OFF=1` — старые 3D-бары), пауза, настройки (громкость/тряска), диалоги с печатью
  текста, экран итога миссии, гимназия босса.
- **Кооп:** host-authoritative, второй герой, ID/спавн/этапы/эпохи, снапшоты 20 Гц,
  предсказание своего героя и интерполяция чужих юнитов (100 мс), пинг, автопроверка петли;
  два окна на одной машине проверены (хост видит Рин, клиент — свою Рин и врагов).
- **CI:** GitHub Actions, импорт + 30-секундный smoke + петлевой кооп-тест.

## Команды

```powershell
.\run.bat                         # игра (меню)
.\run.bat res://scenes/world/hub.tscn
.\run.bat res://scenes/gyms/boss_gym.tscn
.\editor.bat                      # редактор
.\verify.bat                      # импорт + 30 с headless
.\coop-check.bat 12               # хост+клиент на 127.0.0.1, 12 с статистики
$env:COOP_GEAR_TEST='1'; .\coop-check.ps1 20   # + проверка личного дропа с босса
.\alpha-check.ps1 -Frames 1200    # все 10 миссий headless до ENCOUNTER finished
.\boss-gym.bat                    # гимназия босса
.\run.bat res://tests/qa_abilities.tscn   # проверка уникальных механик
.\run.bat res://tests/progression_check.tscn  # профиль героя, таланты, экран C
.\run.bat res://tests/itemization_check.tscn  # редкости, аффиксы, лавка, дроп
.\run.bat res://tests/quest_waypoint_check.tscn  # маркеры квестов в лагере
.\run.bat res://tests/talent_check.tscn          # таланты Атласа 3×3
$env:MOCKUP='mix'; .\run.bat res://tests/ui_mockup.tscn       # UI-мокап A+B
$env:HERO='rin'; .\run.bat res://tests/cast_show.tscn          # поза каста
```

Переменные окружения:

| Переменная | Смысл |
|---|---|
| `MISSION=siege` | стартовая миссия |
| `HERO=mira` | герой |
| `NO_INTRO=1` | без вступительного диалога |
| `CAPTURE=path.png` | скриншот и выход |
| `CAPTURE_DELAY=8` | задержка перед скриншотом, с |
| `CAPTURE_KEEP=1` | скриншот без выхода (для двухоконного коопа) |
| `HIDE_DEBUG=1` | скрыть F3-оверлей на скриншотах |
| `CONTINUE=1` | загрузка сейва |
| `COOP=host` / `COOP=join` | кооп-хост/клиент |
| `COOP_IP=192.168.1.50` | адрес хоста для клиента (по умолчанию 127.0.0.1) |
| `COOP_SECONDS=20` | длительность headless-сегмента кооп-проверки |
| `NET_DEBUG=1` | лог NETDBG: задержка буфера, спейсинг, тонкие буферы |
| `FORCE_END=6` | QA: завершить матч победой через N секунд (скриншот итога) |
| `SHOW_UI=skills` / `shop` / `pause` / `settings` | QA: открыть экран для скриншота |
| `QA_READONLY=1` | не писать progress/save/telemetry во время QA-прогонов |
| `BENCH_UNITS=40`, `BENCH_SECONDS=12` | замер FPS |
| `BB_SHOWCASE='res://...a.bbmodel,res://...b.bbmodel'` | витрина Blockbench-моделей (`tests/model_showcase.tscn`) |

## Архитектура

```
menu.tscn → hub.tscn (лагерь/руины) → main.tscn (миссия) → hub
scripts/core   event_bus, game, progress, save_game, telemetry, sfx, music, juice, mat_lib, cel, fx, env_kit, prop_flicker
scripts/data   HeroDef, AbilityDef, ItemDef, RelicDef, SpawnDef, EncounterStage/Def, Catalog
scripts/units  Unit, Hero, Minion, Boss, Oracle, Tower, Dummy, EscortUnit, UnitSilhouette
scripts/world  EncounterRunner, UnitFactory, MinionSpawner, hub
scripts/net    Net, InputFrame
scripts/ui     Hud, MainMenu, MissionSelect, DialogueUI, PauseMenu, SkillTree, SkinShop, RelicChoice
scenes/        arena, hub, hub_ruins, gyms/boss_gym, units/*_body
docs/          GDD, ROADMAP, ALPHA_PLAN, TECH, ART, STYLE, AUDIO, PERF, SOURCES, COOP, QA, BALANCE, AUDIT, LORE, OPEN_WORLD, BUILD, REFERENCES, GAMEPLAY_IDEAS
```

## Известные ограничения

- Кооп: LAN на двух ПК не проверялся; нет реконсиляции кулдаунов/маны (отклонённый хостом
  каст оставляет локальный откат); в коопе нет реликвий/модификаторов/выбора навыков.
  Смерть/респавн удалённых юнитов анимируются по снапшоту, деспавн приходит после анимации.
- Экспорт Windows: шаблоны 4.7.2 не установлены, билд не собирался.
- Ассеты: 3D — процедурные примитивы; внешние CC0-модели не подключены. Фон меню и музыка —
  авторские материалы из личных репозиториев (см. `docs/SOURCES.md`).
- Cel-шейдер `unshaded`: динамические Omni/Sun его не освещают (только встроенные полосы,
  rim и точечный свет костра/алтаря). Это осознанная цена совместимости с GL Compatibility.
  Трипланарные материалы делают 3 выборки текстуры; земля/дороги/площадь — на UV-тайлинге.
- Скины используют отдельные модели оружия/брони/головы и материалы
  `gold/obsidian/ivory/ember/jade/frost`; 3D-превью в магазине. Некоторые тёмные скины
  (obsidian/ember) всё ещё могут требовать ручной настройки яркости после плейтеста.
- Герои — «по мотивам» популярных персонажей: имена и силуэты оригинальные, чужие ассеты
  не используются; сходство ограничено архетипом и цветами.
- Аудио: в headless/CI не проверяется; при занятом WASAPI-устройстве (браузер/видео) запуск
  может подвиснуть до первого кадра. Для тестов/скриншотов использовать `--audio-driver Dummy`.
- `godot --headless --import` иногда подвисает на этой машине; повторный запуск обычно проходит.

## Следующая очередь

1. Сборка Windows: установить шаблоны, пресет, `.exe`, проверить на GT 620M.
2. LAN-тест коопа на двух машинах (ручной, нужны 2 ПК) — чек-лист в `docs/COOP.md`.
3. CC0-герои: уникальные головы/плечи (шлем Грома, маска Рин, венец Миры, плащ Тени),
   скины 1/2 и портреты; Атлас остаётся големом.
4. Net cast accept/reject + action_id/реконсиляция; интеграционные тесты миссий
   (полный проход, смерть на этапе, поздняя смерть, сейв/лоад, повтор, награды, дисконнект).
5. Контент: ещё 2–4 миссии, третий босс, баффы/дебаффы — после P0/героев.

## Как продолжить в новом чате

1. Открыть `C:\Users\user\projects\story-moba`.
2. Прочитать `docs/HANDOFF.md` и `docs/ROADMAP.md`.
3. `git log --oneline -10`, `.\verify.bat`, `.\coop-check.bat 12`.
4. Взять первый пункт из «Следующая очередь».

## Проверки

- CI: зелёный до этих изменений; добавлен петлевой кооп-шаг — прогнать `gh run list` после пуша.
- Локально: `verify.ps1` PASS; `coop-check.ps1 10` PASS (loopback, ping 7 мс, avg_corr 0.04–0.41 м,
  big 0–2); `MISSION=warden` headless 60 с без ошибок; окно на GT 620M — OpenGL 3.3.
- Производительность: стресс 51 юнит (1280×720) — High 16–68 fps в зависимости от фоновой
  нагрузки Chrome; Low-пресет (60% масштаб, без тумана, ½ частиц) — **55 fps, min 53**;
  draw calls **~230** (было ~320), prim ~66k, VRAM ~22 МБ. После cel + новое окружение
  (50 юнитов, High): ~33.5 fps, DC avg 247 / max 283 (транзиентный VFX), prim ~91k, VRAM 28 МБ.
  Узкое место — fill rate: при 640×360 те же юниты дают ~80 fps. Подробно — `docs/PERF.md`.
- Cel-стиль: `verify.ps1` PASS (импорт + 20 с headless), окно на GT 620M — шейдер
  компилируется, арена/лагерь/колосс сняты и просмотрены; скриншоты в `docs/screenshots/`
  (`prologue.png`, `hub.png`, `colossus.png`) обновлены.
- 16 героев × 3 скина: headless-прогон всех вариантов без ошибок; `tests/qa_abilities.tscn`
  PASS — метка Ткача, стоп-время Багряного, эхо Звёздного, казнь Ассасина, клон Лиса,
  гарпун Жала, лечение Милосердия, вампиризм Пепла, бафф Клинка, rig/колени, 3D-превью.
- UI: экраны меню/миссии/пауза/навыки/магазин/настройки сняты после редизайна и просмотрены.
- Полировка графики: контур героев/боссов, растворение смерти, cel-фильтр key art,
  кольцо стана, cel-арена в boss gym, новые сундуки/кристаллы, манекен и алтарь эскорта,
  3D-портрет в меню и 64 уникальные иконки способностей; всё проверено в окне,
  `verify`/`qa_abilities` PASS.
- Музыка v2: 9 WAV-треков сгенерированы, RMS/пик/шов проверены численно; на слух — при
  следующем плейтесте.
- Настройки производительности: лимит FPS, 3D-масштаб 60–100%, туман, частицы, миникарта,
  пресеты; всё проверено в живом окне, QA-записи не пишутся (`QA_READONLY=1`).
- Скриншоты `docs/screenshots/*.png` перегенерированы через `CAPTURE` + `HIDE_DEBUG=1`.
- Аудио: окно с реальным WASAPI (миссия «Страж», 12 с) — без ошибок; MP3-плейлист,
  шаги и рёв проверены на загрузку/переключение, на слух — при следующем плейтесте.
- UI: экраны паузы, навыков, магазина и настроек сняты через `SHOW_UI=...` и просмотрены;
  миникарта видна в бою и в новых скриншотах.
- Настройки: шины `Music`/`SFX`/`Ambience`, громкости и тряска сохраняются в `user://settings.json`.
- QA-прогоны (`verify`, `coop-check`) идут с `QA_READONLY=1` и не пишут `user://progress/save/telemetry`.
- LAN на двух ПК: NOT RUN (нужно железо). Два окна на одной машине: PASS,
  хост ~44 fps / клиент ~29 fps при 940×540 (один GPU на два экземпляра).
- Плейтест человеком: NOT RUN.
- CC0-герои (`tests/hero_avatar_check.tscn`, `AVATAR_HERO=...`): Кэнта/Тень 23 626 tri /
  5 surfaces, Рин 22 170 / 4, Мира 21 792 / 4, Гром 19 908 / 5; 65 костей,
  сборка 130–145 мс. Добавлены головы/волосы/борода/маски, оружие в `hand_r`.
  UAL1 Idle/Walk/Jog/Sword/Spell. `prologue` — 61 fps / DC 148 / prim 147k / VRAM 57 МБ.
  Стресс 51 юнит: CC0 36.8 fps / DC 334 / prim 197k против пилота 25.6 / 333 / 127k
  (`CC0_OFF=1`). Ростер — `docs/models/cc0_roster.png`, отчёт — `HERO_CC0.md`.
- Stage guard/towers: `tests/encounter_guard_check.tscn` PASS (поздняя смерть игнорируется,
  текущая закрывает этап, башни уязвимы и победа по живым). Space-блик:
  `tests/blink_check.tscn` PASS.
- Кооп-касты: `tests/net_cast_check.tscn` PASS (accept/reject, откат маны/КД).
  `alpha-check.ps1` — все 10 миссий `finish=True errors=0`.


## 11-я миссия: `sunken_cave` (01.12.2026)

- **Контент:** `Catalog.sunken_cave_mission()` — 3 этапа: 4 ghost → элита ghost tier 1.6 + 2 ghost →
  босс ghost tier 3.2 + сундук. Добавлено в `mission_list`, `mission_by_id`, RUINS_MISSIONS, HUD и
  награду (`mission_ember_reward` = 8).
- **Враг:** `DungeonMinion.kind = "ghost"` (Kenney `character-ghost.glb`), HP 110, скорость 3.0,
  урон 12, полупрозрачный материал; удар накладывает короткое замедление. Элита/босс — тот же kind
  через `SpawnDef.tier` (enum не сдвигался). Босс входит в группу `boss`, сундук снимает печать.
- **Пещера:** `CaveBuilder` (`scripts/world/cave_builder.gd`) — Kenney Modular Cave Kit, 3 зала/коридора,
  арка/ворота/решётка, камни; слито в 3 ArrayMesh (`CaveShell`, `CaveRocks`, `CaveCrystals`).
  Профиль `cave` в `EnvKit`, тёмно-сине-зелёный туман, кристаллы и точечный свет. Ветка вызывается
  только для `sunken_cave`; `catacombs` и старые арены не затронуты.
- **NPC/лут:** `DungeonNpc` с `variant = "cave"` и ghost-моделью («Затопленный дух»);
  `LootChest` за боссом, F-подсказка, кооп-синхронизация через `Net.chest_opened`.
- **Проверки:** `--headless --import` без SCRIPT ERROR; `tests/dungeon_check.tscn` PASS;
  `MISSION=sunken_cave QA_AUTO=1` → `ENCOUNTER finished`; `alpha-check.ps1` — 11/11
  `finish=True errors=0`; `coop-check.ps1 10` PASS. Скриншот: `docs/screenshots/cave_start.png`.
- **Ассеты:** `assets_src/thirdparty/cave/` (`kit/`, `graveyard/`, лицензии и README).
- **Осталось:** при желании — отдельная анимация «воя» босса, звук призрака и ручная подстройка
  освещения под конкретный монитор; логика и QA уже закрыты.


## 12-я миссия: `ash_village` (01.12.2026)

- **Контент:** `Catalog.ash_village_mission()` — 3 этапа: 5 skeleton + 2 zombie →
  vampire tier 1.5 + 2 vampire tier 1.2 → босс vampire tier 1.9 «Пепельный барон» + 2 skeleton.
  Добавлено в `mission_list`, `mission_by_id`, `RUINS_MISSIONS`, `dialogue_intro`;
  награда `mission_ember_reward` = 6.
- **Локация:** `VillageBuilder` (`scripts/world/village_builder.gd`) — Quaternius Ultimate Fantasy RTS
  (6 домов L1–L3, рынок, амбар, мельница, фермерские грядки, частокол, бочки/ящики/брёвна,
  колодец и повозка из примитивов), Kenney Graveyard (надгробия/кресты/гроб/ограда) и
  Quaternius Nature (берёзы/сухие деревья/кусты). Статика слита в 3 ArrayMesh по категориям
  материалов, плюс `VillageCollision` из простых боксов. Ветка только для `ash_village`;
  профиль `village` (багровый процедурный горизонт, низкое солнце, туман, пепел), камера
  миссии чуть выше и дальше.
- **NPC/лут:** `DungeonNpc.variant = "village"` — 3 жителя у домов, разовые +2–3 угля и
  подсказка (реплики задаются полями `line_a/line_b/hint_text/reward_embers`; катакомбы и
  пещера не изменены). `LootChest` за бароном, кооп-синхронизация через `Net.chest_opened`.
  `DungeonMinion.kind = "vampire"` масштабируется через `tier`; tier ≥ 1.85 даёт босс-режим,
  группу `boss`, имя и слэм — новый kind не добавлен.
- **Проверки:** `--headless --import` без SCRIPT ERROR; `tests/dungeon_check.tscn` PASS;
  `MISSION=ash_village QA_AUTO=1` → `ENCOUNTER finished`, errors=0; `alpha-check.ps1` — 12/12
  `finish=True errors=0`; `coop-check.ps1 10` PASS; `qa_abilities` PASS.
  Скриншоты: `docs/screenshots/village_start.png`, `village_fight.png`, `village_missions.png`.
- **Ассеты:** `assets_src/thirdparty/village/` (`*.gltf`, `graveyard/`, лицензии).
- **Осталось:** ручная подстройка яркости домов под монитор, звук для жителей (сейчас штатные
  Sfx/Fx), больше вариаций домов; логика и QA закрыты.
