# Технический документ

## Движок и почему

- **Godot 4.7.2**, GDScript, рендерер **GL Compatibility**.
- Fermi (GT 620M) не поддерживает Vulkan, Forward+ недоступен. Compatibility держит 70–90 fps
  на примитивах при 50 юнитах; реальный арт-бюджет — 45–60 fps.
- Целевая платформа: Windows x86_64, 1280×720, 30–60 fps. Linux/Steam Deck — после альфы.

## Структура

```
main.tscn          Node3D + main.gd, инстанс Arena
scenes/arena.tscn  environment, свет, пол, стены, укрытия, разметка
menu.tscn          главное меню
scripts/
  core/            event_bus, game, save_game, settings, mat_lib, camera_rig, fx, env_kit, prop_flicker, music, ambience
  data/            AbilityDef, HeroDef, SpawnDef, EncounterStage, EncounterDef, Catalog
  units/           Unit, Hero, Minion, Boss, Tower, HealthBar3D, UnitSilhouette
  combat/          Projectile, Targeting
  abilities/       AbilityRuntime
  world/           EncounterRunner, MinionSpawner
  ui/              Hud, DebugOverlay, MainMenu, CastPreview
```

Автолоады: `EventBus`, `Game`, `SaveGame`.

## Поток симуляции

```
_physics_process(delta)
  Unit: attack_cd -= delta → _tick_ai(delta)
    Hero: mana regen, abilities.tick, ввод или бот
    Minion: retarget 4 Гц → погоня/атака → waypoint
    Boss: retarget 3.3 Гц → атака → слэм с телеграфом 1 с
    Tower: retarget 3.3 Гц → самонаводящийся снаряд
```

`_process` — HUD (10 Гц), камера, предпросмотр каста, кольцо цели. Игровая логика только в физике.

## Ввод

- ПКМ по врагу — захват цели и автоатака; ПКМ по земле — движение; ЛКМ — выбор цели.
- Удержание Q/W/E/R — `CastPreview` (линия + круг), отпускание — каст.
- Ввод изолирован в `Hero._unhandled_input`; для коопа выносится в `InputFrame` (см. `COOP.md`).

## Данные

- `HeroDef`, `AbilityDef`, `SpawnDef`, `EncounterStage`, `EncounterDef` — `Resource`.
- Сейчас каталог в `Catalog` (два героя быстрее описать кодом).
- При 5+ героях — `.tres` в `content/heroes/`, `content/encounters/`.
- Валидация ссылок (ability id, encounter id) — обязательна в CI.

## Сохранения

Файл `user://save.json` (`%APPDATA%\Godot\app_userdata\Story MOBA\`), версия схемы в поле `version`.

```json
{
  "version": 1,
  "stage": 3,
  "player_pos": [-15.0, 0.0],
  "hp": 620.0,
  "mana": 320.0,
  "title": "Разрушь башню"
}
```

- Атомарная запись: `save.json.tmp` → `save.json`, предыдущий в `save.json.bak`.
- `_migrate()` при несовпадении версии; неизвестная/битая версия → новая игра, без краша.
- Чекпоинт на старте этапа; финал чистит сейв.
- В CI: фикстуры v1..vN, load → migrate → resave → diff.

## Производительность

| Бюджет | Значение |
|---|---|
| Экран | 1280×720, 30–60 fps |
| Трис на экране | ≤100k |
| Draw calls | ≤250 |
| VRAM | ≤200 МБ |
| Юниты | ≤40–50 одновременно |
| Свет | 1 directional, тени выключены |
| Постобработка | нет (без SSAO/Glow/MSAA) |

Замеры: 70–90 fps при 50 примитивных юнитах; первые ~1.5 с — компиляция шейдеров (прогрев в `main._warmup`).
Правила ассетов — `ART.md`.

## Сборка и запуск

```powershell
.\run.bat                 # игра
.\editor.bat              # редактор
.\verify.bat              # импорт + 30 с headless
```

Godot ищется в `C:\Users\user\tools\godot` и на рабочем столе. Другой путь — переменная `GODOT` в `.bat`.

Экспорт (после настройки пресетов):

```powershell
godot --headless --path . --export-release "Windows Desktop" build/win/StoryMoba.exe
```

Версия: `VERSION` + build number; отображается в меню и пишется в шапку лога.

## Тесты

| Проверка | Команда | Статус |
|---|---|---|
| Импорт/парсинг | `--headless --import` | PASS |
| Smoke 30 с | `--headless res://main.tscn --fixed-fps 60 --quit-after 1800` | PASS |
| Окно/рендер | `--path . --quit-after 240` | PASS (OpenGL 3.3, GT 620M) |
| Контент/сейвы/юниты | GUT + валидатор | NOT RUN — добавить в M1 |
| CI | `ci/github-actions-verify.yml` — шаблон; скопировать в `.github/workflows/` после выдачи scope `workflow` | NOT RUN |

## Известные ограничения

- Нет навмеша: юниты идут по прямой к точке.
- Визуал юнитов — префабы `scenes/units/*.tscn`; размеры коллизии задаются статами, цвет команды — metadata `tint`.
- Проверка кадра: `CAPTURE=путь` в окружении делает PNG и выходит (визуальный QA).
- HUD строится кодом; следующий шаг — `Theme` ресурс.
- Нет диалогов, квестов, инвентаря, опыта.
- Сети нет; кооп — после альфы по `COOP.md`.

## Ссылки

- `ARCHITECTURE.md` — модули и тик.
- `ART.md` — бюджеты и Blender.
- `COOP.md` — сетевой слой.
- `QA.md` — матрица и релизные ворота.
