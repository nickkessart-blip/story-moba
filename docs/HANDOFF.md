# HANDOFF — состояние проекта

Сжатая точка входа. Если чат начат заново — прочитай этот файл, `git log`, и продолжай.
Репозиторий: `github.com/nickkessart-blip/story-moba` (private).

## Стек и цель

- Godot 4.7.2, GDScript, рендерер **GL Compatibility** (GT 620M, без Vulkan).
- 2.5D top-down MOBA с авторскими миссиями, сюжетом и RPG-слоем.
- Цель — публичная альфа: 9 миссий, 6 героев, 3 босса, кооп 2 игрока, Windows-билд.

## Что работает

- **9 миссий:** Прорыв, Обучение, Оборона, Эскорт, Осада, Страж, Оракул, Ритуал, Колосс.
- **6 героев:** Атлас, Кэнта, Рин, Мира, Гром, Тень; у каждого 4 способности.
- **Уровни 1–15**, ульта с 6, +5% урона за уровень.
- **RPG:** реликвии после этапа (7 шт., выбор 1 из 3), снаряжение (3 слота, 6 предметов + аффиксы), ветка навыков 3×3 (T), модификаторы миссий (5).
- **Бой:** криты 12%, цифры урона, хитстоп, телеграфы, кольца команд.
- **Открытый мир:** лагерь + руины, обелиски миссий, Смотритель, ворота после 4 миссий, костёр, пропы.
- **Мета:** угли за победы, магазин скинов (K в лагере), 3 скина на героя.
- **UI:** меню, выбор миссий с лучшим временем, HUD, пауза, диалоги с портретами, гимназия босса.
- **Кооп:** host-authoritative, второй герой, ID/спавн/этапы/эпохи, снапшоты 20 Гц,
  предсказание своего героя и интерполяция чужих юнитов (100 мс), пинг, автопроверка петли.
- **CI:** GitHub Actions, импорт + 30-секундный smoke + петлевой кооп-тест.

## Команды

```powershell
.\run.bat                         # игра (меню)
.\run.bat res://scenes/world/hub.tscn
.\run.bat res://scenes/gyms/boss_gym.tscn
.\editor.bat                      # редактор
.\verify.bat                      # импорт + 30 с headless
.\coop-check.bat 12               # хост+клиент на 127.0.0.1, 12 с статистики
.\boss-gym.bat                    # гимназия босса
```

Переменные окружения:

| Переменная | Смысл |
|---|---|
| `MISSION=siege` | стартовая миссия |
| `HERO=mira` | герой |
| `NO_INTRO=1` | без вступительного диалога |
| `CAPTURE=path.png` | скриншот и выход |
| `CONTINUE=1` | загрузка сейва |
| `COOP=host` / `COOP=join` | кооп-хост/клиент |
| `COOP_IP=192.168.1.50` | адрес хоста для клиента (по умолчанию 127.0.0.1) |
| `COOP_SECONDS=20` | длительность headless-сегмента кооп-проверки |
| `NET_DEBUG=1` | лог NETDBG: задержка буфера, спейсинг, тонкие буферы |
| `BENCH_UNITS=40`, `BENCH_SECONDS=12` | замер FPS |

## Архитектура

```
menu.tscn → hub.tscn (лагерь/руины) → main.tscn (миссия) → hub
scripts/core   event_bus, game, progress, save_game, telemetry, sfx, music, juice, mat_lib, fx
scripts/data   HeroDef, AbilityDef, ItemDef, RelicDef, SpawnDef, EncounterStage/Def, Catalog
scripts/units  Unit, Hero, Minion, Boss, Oracle, Tower, Dummy, EscortUnit
scripts/world  EncounterRunner, UnitFactory, MinionSpawner, hub
scripts/net    Net, InputFrame
scripts/ui     Hud, MainMenu, MissionSelect, DialogueUI, PauseMenu, SkillTree, SkinShop, RelicChoice
scenes/        arena, hub, hub_ruins, gyms/boss_gym, units/*_body
docs/          GDD, ROADMAP, ALPHA_PLAN, TECH, ART, AUDIO, SOURCES, COOP, QA, BALANCE, AUDIT, LORE, OPEN_WORLD, BUILD, REFERENCES, GAMEPLAY_IDEAS
```

## Известные ограничения

- Кооп: LAN на двух ПК не проверялся; нет реконсиляции кулдаунов/маны (отклонённый хостом
  каст оставляет локальный откат); в коопе нет реликвий/модификаторов/выбора навыков.
- Экспорт Windows: шаблоны 4.7.2 не установлены, билд не собирался.
- Ассеты: примитивы + векторные SVG; внешние CC0-модели не подключены (сеть).
- `godot --headless --import` иногда подвисает на этой машине; повторный запуск обычно проходит.

## Следующая очередь

1. Сборка Windows: установить шаблоны, пресет, `.exe`, проверить на GT 620M.
2. LAN-тест коопа на двух машинах (ручной, нужны 2 ПК) — чек-лист в `docs/COOP.md`.
3. Внешние CC0-модели/пропы вместо части примитивов.
4. Контент: ещё 2–4 миссии, третий босс, баффы/дебаффы.
5. Полировка: иконки способностей (SVG уже есть), звук боссов, экран итога.

## Как продолжить в новом чате

1. Открыть `C:\Users\user\projects\story-moba`.
2. Прочитать `docs/HANDOFF.md` и `docs/ROADMAP.md`.
3. `git log --oneline -10`, `.\verify.bat`, `.\coop-check.bat 12`.
4. Взять первый пункт из «Следующая очередь».

## Проверки

- CI: зелёный до этих изменений; добавлен петлевой кооп-шаг — прогнать `gh run list` после пуша.
- Локально: `verify.bat` PASS; `coop-check.bat` PASS (loopback, ping ~7–330 мс в headless,
  avg_corr 0.07–1.1 м под нагрузкой, big corrections 0–4 за 8–12 с); окно на GT 620M — OpenGL 3.3.
- LAN на двух ПК: NOT RUN (нужно железо).
- Плейтест человеком: NOT RUN.
