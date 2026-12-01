# CONTENT SPRINT — подземелье, враги, NPC, лут (01.12.2026)

**Статус: сделано.** Миссия `catacombs` проходится (`QA_AUTO` → `ENCOUNTER finished`,
`alpha-check.ps1` на 10 миссиях), сундук/NPC/лут работают, скриншоты —
`docs/screenshots/dungeon_*.png`, тест — `tests/dungeon_check.tscn`.

Цель: нарастить играбельный контент из уже скачанных ассетов, не дожидаясь Blender/интернета.
Ограничение: GL Compatibility, GT 620M, 40+ юнитов, лимит чата близко.

## Что уже есть в проекте

- 9 миссий, 6 основных героев (5 на CC0), кооп, хаб, скины 0/1/2 с Blender-аксессуарами.
- `alpha-check.ps1` — все 9 миссий доходят до `ENCOUNTER finished` (QA_AUTO).
- Net-касты: `action_id`, accept/reject, откат маны/КД; `net_cast_check` PASS.
- Окружение: `AssetDecor` (Quaternius RTS/Nature), WatchTower-башни, Kenney skybox.
- Prime World deep study: `docs/PRIME_WORLD_DEEP.md`; топ-5 — HUD/овертипы, эффект-лист,
  выбор героя, PvE-цель/артефакт, ввод.

## Ассеты для контента (Desktop\assets)

- `KayKit_Dungeon_Pack_1.1_FREE` — модульные полы/стены/двери/факелы/сундуки, ~211 моделей, CC0.
- `kenney_modular-dungeon-kit_1.0`, `kenney_modular-cave-kit_1.0`, `kenney_graveyard-kit_5.0`,
  `kenney_castle-kit`, `kenney_fantasy-town-kit_2.0`, `kenney_mini-arena` — CC0.
- `kenney_graveyard-kit_5.0` — `character-{ghost,keeper,skeleton,vampire,zombie}.glb`,
  низкий tri-бюджет; проверить анимации/кости.
- `Ultimate Fantasy RTS` / `Medieval Village` — дома, стены, башни, рынок, мельница.
- `Ultimate Stylized Nature` — деревья/камни.
- `Characters - Fantasy Races Kit` / `Bestiary` — QAL v1.0, коммерция можно, сырые ассеты не перепродавать.
- `Kenney light-masks` — уже используются как ground-cookie.
- `kenney_skyboxes` — утро/ночь, уже подключены.

## Карта применения паков (не «всё в игру», а куда именно)

| Пак | Применение |
|---|---|
| KayKit Dungeon | катакомбы: полы/стены/арки/колонны/факелы/сундуки/решётки; альтернативные комнаты |
| Kenney Graveyard | враги skeleton/zombie/vampire/keeper/ghost, NPC-дух, гробы/алтари/надгробия в катакомбах |
| Kenney Modular Dungeon/Cave | вторая подземная локация/пещеры, переходы, двери |
| Kenney Castle / Fantasy Town | расширение лагеря, ворота, дома, рынок; фоновые здания |
| Quaternius RTS | дома/ратуша/башня/рынок/мельница/стены, игровые башни |
| Quaternius Nature | деревья/кусты/камни в лагере и на арене |
| Quaternius Bestiary (QAL) | элиты/боссы подземелья, если tri/риг проходят бюджет |
| Fantasy Races (QAL) | NPC/стражи/торговцы в будущих зонах, не массовые крипы |
| UMM/UWM | гражданские NPC, одежда/головы для будущих скинов |
| KayKit Weapons | лут-оружие, скины оружия, награды сундуков |
| KayKit Resource/RPG Tools | лут-пропы, ресурсы, сундуки, crafting-декор |
| Kenney Game Icons / Input Prompts | HUD-иконки, подсказки клавиш, тултипы |
| Kenney Patterns / Light Masks | 9-slice панели, световые куки, фоновые паттерны |
| Kenney Audio (RPG/UI/impact/music) | SFX, стингеры, шаги/удары/клики |
| Kenney Foliage/Smoke | 2D-листва, дым/искры/туман как дешёвые VFX |
| Kenney Miniature sets | изометрические иконки миссий/кодекс/карта (2D) |
| Kenney Crosshair | прицел удержания способности |
| Kenney Skyboxes | небо лагеря/арены/подземелья |
| Kenney Yellow Paint | декали/метки пути/акценты |
| Quaternius Animations (UAL1/2) | герои, стражи, NPC; для Kenney-моделей не подходит (нет скелета) |

Правило: каждый пак должен дать минимум один слот контента; если пак не подходит по
стилю/лицензии/бюджету — это фиксируется, а не «лежит на диске».

## Спринт: «Затонувшие катакомбы» (10-я миссия)

1. **Уровень.** Отдельная арена-подземелье из KayKit Dungeon: пол 12×12, стены по периметру,
   арки/колонны, факелы, сундуки; освещение тёмное, свет — факелы/кристаллы.
   Не ломать существующую арену: новый `DungeonBuilder`/ветка в `AssetDecor` по `mission_id`.
2. **Враги.** 2–3 типа из Kenney graveyard (skeleton/zombie/vampire) или Bestiary, если tri/риг
   позволяют; элита — vampire, босс — keeper/кастомный. Проверить бюджет 40 юнитов.
3. **NPC.** Смотритель/торговец в лагере уже есть; в подземелье — пленник/дух с диалогом
   и наградой (Quaternius/Medieval модель или Kenney keeper).
4. **Лут.** Сундук KayKit: interact → embers/реликвия/предмет; один сундук за зачистку,
   один секретный. Данные — в `Catalog`/`Progress`; не ломать сейвы.
5. **Миссия.** `Catalog` + `MissionSelect` + пилон в хабе; 3 этапа: волны → элита → босс/сундук.
6. **HUD.** Из топ-5 Prime World: экранный овертип/HP-бар для босса и сундука — минимально.

## Порядок и проверки

- Сначала `docs/CONTENT_SPRINT.md` + HANDOFF (этот файл), commit/push.
- Каждый шаг: `--headless --import`, `main.tscn` 300, `qa_abilities`, `alpha-check`.
- Скриншоты: `docs/screenshots/dungeon_*.png`.
- Не трогать работающие 9 миссий, баланс героев и Net без необходимости.


## Обновление 01.12.2026: 11-я миссия `sunken_cave`

- Сделана «Затопленная пещера»: 3 этапа (4 ghost → элита ghost tier 1.6 + 2 ghost → босс ghost
  tier 3.2 + сундук), NPC «Затопленный дух», награда +8 углей.
- `CaveBuilder` собрал Kenney Modular Cave Kit в 3 ArrayMesh; профиль `cave` (тёмно-сине-зелёный
  туман, кристаллы, точечный свет). `catacombs` и старые арены не менялись.
- `ghost` добавлен в конец `SpawnDef.Kind`; `SpawnDef.tier` позволяет делать элиту/босса без нового kind.
- QA: `dungeon_check` PASS, `alpha-check` 11/11 `finish=True errors=0`, `coop-check 10` PASS,
  скриншот `docs/screenshots/cave_start.png`.
- Дальше: звук/вой босса, больше вариаций пещерных пропов, баланс на 2 игрока.


## Обновление 01.12.2026: 12-я миссия `ash_village`

- **«Деревня под пеплом»:** спасение деревни от нежити. 3 этапа: 5 skeleton + 2 zombie →
  vampire tier 1.5 + 2 vampire tier 1.2 → босс «Пепельный барон» (vampire tier 1.9) + 2 skeleton.
- **Локация:** `VillageBuilder` — Quaternius Ultimate Fantasy RTS (6 домов, рынок, амбар,
  мельница, ферма, частокол, бочки/ящики/брёвна, колодец, повозка), Kenney Graveyard
  (надгробия/кресты/гроб/ограда) и Quaternius Nature (деревья/кусты). 3 ArrayMesh +
  collision-боксы; профиль `village` — багровый горизонт, низкое солнце, туман, пепел.
- **NPC/лут:** 3 спасённых жителя у домов (+2–3 угля и подсказка каждому, разово),
  `LootChest` за бароном, награда миссии +6 углей. Новый kind не добавлялся — только `tier`.
- **QA:** `--headless --import` чисто, `dungeon_check` PASS, `alpha-check` 12/12
  `finish=True errors=0`, `coop-check 10` PASS, `qa_abilities` PASS;
  скриншоты `docs/screenshots/village_start.png`, `village_fight.png`, `village_missions.png`.
- **Дальше:** больше вариаций дворовых пропов, звук жителей, ручная подстройка света.


## Обновление 01.12.2026: 13-я миссия `citadel` (финал)

- **«Павшая цитадель»:** 3 этапа — 4 skeleton + 2 zombie → 2 vampire tier 1.3 +
  keeper tier 1.2 → «Хранитель цитадели» (keeper tier 2.0) + 2 skeleton.
- **Локация:** `CitadelBuilder` — Temple/TownCenter/WallTowers/WatchTower/Wonder/
  Houses/Rock_Group/Resource_PineTree_Group из Ultimate Fantasy RTS, плюс бочки/ящики
  и Kenney-камни. Зубчатый периметр, ворота с двумя башнями, две сторожевые башни,
  пять разрушенных домов, жаровни. Статика — 4 ArrayMesh (`CitadelStone/Wood/Nature/Rubble`),
  коллизии зданий и стен — отдельный `CitadelCollision`.
- **Профиль `citadel`:** холодная луна, фиолетово-бирюзовый туман, тёмно-синие тени;
  камера чуть выше (`offset y=14.5`, `pitch -43`). Остальные 12 миссий не менялись.
- **Цели и лут:** заряд-цель «Печати» (100 заряда → `ArtifactCache` у юго-западной
  стены, вне геометрии), дух «Страж ворот» (`DungeonNpc`, variant `citadel`) и
  `CitadelLootChest` за боссом. Награда миссии +7 углей, музыка `BATTLE_ICE`.
- **QA:** `--headless --import` чисто; `dungeon_check` PASS (каталог, 4 меша, NPC/сундук,
  заряд-цель `ARTIFACT_CACHE`); `MISSION=citadel QA_AUTO=1` — `ENCOUNTER finished`,
  errors=0; `alpha-check 13/13 finish=True errors=0`; `coop-check 10` PASS;
  `qa_abilities` PASS. Скриншот `docs/screenshots/citadel_start.png`.
- **Дальше:** уникальный эффект печатей, второй проход по балансу финального босса,
  больше вариаций руин и звук для жаровен.
