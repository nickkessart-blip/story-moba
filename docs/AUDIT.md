# Аудит GitHub

Разбор 19 репозиториев `nickkessart-blip` (read-only) на предмет переиспользования.
Клоны: `%TEMP%\opencode\repos\audit\`. Ничего не изменялось.

## Что где лежит

| Репозиторий | Язык | Что полезно |
|---|---|---|
| **AshVeil** | JS/Three | 8 героев в JSON, `balance.json`, AI-директор, кэш A*, телеметрия, экспорт профиля, 402 теста, сильные доки |
| **Triglav** | JS/Phaser | Сюжетный рогалик-MOBA: 5 героев, 4 биома, 40 даров, хаб, 20 комнат, оригинальный славянский лор |
| **GameDevkit** | JS | Offline-инструменты: smoke/visual/play-test, генераторы спрайтов/аудио/текстур |
| **Rubezh** | JS + GDScript | Godot `world_loader.gd`: JSON-террейн, коллизии из полигонов, дисциплина атрибуции |
| **Kontur** | GDScript | Рабочий Godot 4.7.2 baseline: GL Compatibility, input binding, FSM бота, респавн, HUD |
| **AGW-Desktop / sector-13** | GDScript | Godot-схемы героев/миссий, 35 доков, **реальный baseline GT 620M** |
| **Shpy** | TS/Phaser | Лучшие процесс-доки: миссии/локации, SaveService с миграциями, license-vetted ассеты |
| **Chernaya-Flyaga** | JS/Three | Диалоги JSON + DSL флагов сюжета |
| **OpencodeSkills** | MD | 10 workflow-скиллов (visual review, animation QA, assets, release) |
| **games-workspace** | JS | Заменён сплитом; `PROJECT_INDEX.md` — карта репозиториев |

## Что забрать

1. **`AshVeil/data/balance.json`** — числа в одном месте: башня 1900 HP, 9.5 радиус, 75 урон, 1.35 с; Нексус 8000; XP 18/100/180/500; лимит 20 мин.
2. **`AshVeil/data/heroes/*.json`** — схема `{template, params}` для способностей, 11 шаблонов. Наш `AbilityDef.CastType` уже близок; расширять по мере надобности.
3. **`AshVeil/game/js/ai/TeamDirector.js` + `Navigator.js`** — директор задач каждые 2 с и A* с кэшем на 512 маршрутов. Идеи, не код.
4. **`AshVeil/game/js/combat/{Buffs,Damage,Targeting}.js`** — контракт статусов: обновление вместо стека, щит/лечение считают реально поглощённое, overkill не считается.
5. **`AshVeil/game/js/systems/{MatchTelemetry,ClientSave}.js`** — событие-лог с лимитом, сейв `{format, version, values}`, откат при ошибке записи.
6. **`AGW-Desktop/.../data/heroes.json`, `missions.json`, `schemas/`** — лучшая Godot-образная схема миссий: `trigger` (`zone:`/`interact:`/`enemies_cleared`), `events`, `boss_hard_control`.
7. **`Kontur/scripts/*.gd`** и **`Rubezh/.../world_loader.gd`** — рабочие GDScript-паттерны под 4.7.2.
8. **`Shpy/src/persistence/SaveService.ts`** — миграции 1→7, нормализация, бэкап битого сейва.
9. **`Triglav/js/data.js`** — 5 героев, биомы, боссы, дары; источник лора, не баланса.
10. **`GameDevkit/_devkit/scripts`** — smoke/visual/play-test: падение на ошибке консоли, детект пустого кадра, «счётчики должны меняться».

## Числа AshVeil (для BALANCE.md)

- Уровень 15, ульт с 6, таланты 3/6/9/12/15.
- XP: база 100, ×1.25 за уровень, пассив 1.5/с; крип 18, герой 100, башня 180, Нексус 500.
- Башня 1900 HP, радиус 9.5, урон 75, кд 1.35; Нексус 8000.
- Внутренняя башня неуязвима, пока жива внешняя; Нексус — после обеих башен линии.
- Без союзной волны в 12 м герой бьёт строение на 45%.
- Волны каждые 25 с, лимит 24 юнита на линию.
- Босс 3000 HP на 180 с, +15% урона строениям на 60 с.
- Матч 1200 с, ничья при равенстве.

## Ассеты и лицензии

- **Можно**: `ash-drift.ogg` — оригинальная процедурная композиция AshVeil (генератор автора), уже скопирована.
- **Можно**: Quaternius `swat/soldier/scifi` (CC0), Kenney Blaster/Interface (CC0), оригинальная процедурная геометрия и UI-векторы AshVeil.
- **Нельзя**: Кит Каэля (Igni/Quen/Aard — Ведьмак), Bulwark/Striker/Flatline как реконструкции Shards of War. Схему и числа — можно, имена/образы — нет.
- **Осторожно**: AI-арт Triglav — проверить ToS модели; условие «промпты сохранены» соблюдать.
- **Атрибуция**: Rubezh OSM (ODbL) и Freesound CC0 — только если реально переносим ассеты.

## Процесс, который стоит перенять

- `AshVeil/DEVELOPMENT_PIPELINE.md` — реестр review-ID, «не сделано, пока нет доказательства».
- `AshVeil/docs/TEST_REPORT.md` — что именно проверено и что **не** доказывает.
- `Shpy/AI_HANDOFF.md`, `COMBAT_SPEC.md`, `ASSET_RESEARCH.md`.
- `OpencodeSkills` — 10 готовых воркфлоу, включая visual-review и animation QA.
- S13 `PERFORMANCE_BASELINE.md` — реальный замер GT 620M: 960×540 → 172.7 avg FPS, 1280×720 → 111.7, 21 draw call, 10–13 МБ видео.

## Что игнорировать

`ProjectsMisc` (262 МБ архивов), `Riftblade`/`Sector13-` (редиректы), `Volzkiy`/`Airpg`/`Vozvrat`/`-` (пусто), `games-workspace` (заменён), `archive/` внутри репозиториев, runtime-код NeoGrad/Shpy (другой жанр), браузерный Rubezh.

## studiaigor

Ни в одном репозитории и в поиске GitHub не встречается. Внешние референсы: `AshVeil/docs/REFERENCE_RESEARCH.md` (fraggi.de, f2pg.com, MobyGames по Shards of War) — только заметки, без скопированных изображений. Девлога не найдено.
