# CONTENT SPRINT — подземелье, враги, NPC, лут (01.12.2026)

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
