# Prime World: глубокий разбор механик для story-moba

Дата: 28.11.2026. Только чтение исходников и data-скриптов; игра не запускалась, ассеты не извлекались,
чужой код/тексты/данные не копировались. Всё ниже — «источник идеи», а не готовое решение.
Стек story-moba: Godot 4.7.2, GL Compatibility, 1280×720, GT 620M.

Легенда приоритетов: **P0** — без этого альфа не читается; **P1** — качество альфы; **P2** — после альфы.
Идеи сведены в таблицы по областям, формат один: **идея | где в Prime World | что сделать | P | риск**.

---

## 0. Что даёт максимум

1. **Их HUD — это не «окно», а контракт данных.** `AdventureFlashInterface` перечисляет ровно то, что нужно
   бою: параметры героя, выбор, отряд, слоты, таланты, баффы, миникарта, пинги, анонсы. Это готовый чек-лист
   для `HudModel`, а не набор виджетов.
2. **Овертипы — отдельный экранный слой с пулом.** Бары не живут в 3D: они проецируются, сортируются по глубине,
   масштабируются от зума и берутся из пула. Это одновременно читаемость и минус десятки draw calls.
3. **Способность — это список эффектов + селектор цели + dispatch, а не `match` по типу.** Их `Ability`/`BaseApplicator`
   позволяют собирать новые способности из данных, не добавляя ветку в героя.
4. **У статусов есть стек, сила, приоритет снятия и приоритет показа.** Одна таблица приоритетов контроля
   (стан 100 … блайнд 50) решает половину проблем «что вообще на мне висит».
5. **Их PvE — это не только волны.** Есть заряд «артефакта» от убийств, побочные цели, босс при заполнении,
   цепочки флагов с изменением карты природы и возрождение союзников. Это ближе к story-moba, чем их PvP.
6. **Ввод у них прощает ошибки.** Очередь нажатия способности 1.5 с, self-cast двойным нажатием/удержанием,
   smart cast на слот, Alt+ЛКМ — пинг. Нам нужны те же *правила*, но с меньшими таймингами.

Для **MOBA-ощущения** оттуда берём: телеграфы, буфер/очередь ввода, овертипы, состояния слотов, лиш крипов.
Для **Wayfinder-ощущения** — карточки миссий, побочные цели, «артефакт» как общая большая способность,
цепочки флагов с изменением карты и итог вылазки с наградой/титулом.

---

## 1. HUD и читаемость

> **Статус 01.12.2026:** п.1 топ-5 закрыт на альфа-уровне. `HudModel` хранит снимки
> `unit_id -> params` и шлёт `changed(unit_id)` только при реальном изменении; `Overtips`
> рисует HP+щит одним `_draw`, сортирует по глубине, отсекает за камерой, лимит 64 бара;
> у героев/боссов есть имя и уровень. `OVERTIPS_OFF=1` возвращает старые `HealthBar3D`.
> Осталось из п.1: насечки 100/1000, статус контроля на баре, hover-выбор.
>
> **Статус 01.12.2026, ввод (п.6):** сделаны очередь каста 0.45 с с отменой по стану/смерти,
> self-cast двойным нажатием Q/W/E/R и пинг Alt+ЛКМ на 3 с с репликацией в коопе.
> Индикатор очереди — «…» в слоте HUD. `tests/input_check.tscn` PASS.
> Осталось: smart cast, hold-to-charge, колесо пингов (4 типа).

### 1.1 Контракт данных: что HUD реально получает

| Блок | Поля, которые есть у них | Источник идеи |
|---|---|---|
| Свой герой | level, cur/max HP, cur/max мана или своя энергия, regen, ultimate CD, время респавна, channeling, видимость, pickable, camera locked | `HeroInfoParams`, `HeroInfoNew::Update` |
| Выбранная цель | имя, иконка, фракция, HP/мана, баффы, таланты, статы, тип урона | `SelectionInfo`, `CharInfoController` |
| Отряд | player id, портрет/аватар, фракция, бот, пати, флаг, force/rating, лига, account rank, своя энергия, mute, left/reconnect | `SetHeroIdentity`, `MarkPlayerLeft`, `TeamInfoNew` |
| Панель действий | иконка (в т.ч. второе состояние), состояние слота, текущий/макс. КД, глобальный КД, smart cast | `ActionBarController::GetTalentStatus`, `SetTalentIcon` |
| Таланты | сетка 6×6, иконка A/B, состояние, цена, редкость, upgrade level | `TalentPanelNew::SetHero` |
| Баффы | иконка, позитивный/негативный, остаток, стаки, тултип | `BuffsController::ApplyStatuses` |
| Миникарта | сигналы, рамка камеры, пинги, target zone, эффекты | `Minimap`, `DBMinimap` |
| Анонсы | два портрета, текст, время жизни, приоритет, звук с кулдауном | `AnnouncementController` |

Практический вывод: `HudModel` должен хранить **словарь `unit_id -> params`** и отдавать сигнал только при
реальном изменении. В `UnitInfoNew::Update` есть готовый приём: собрать параметры, сравнить с предыдущими,
выйти, если равны. Это дешевле, чем каждый кадр дергать геттеры и перестраивать лейблы.

### 1.2 Приоритет контроля на овертипе

В `ObjectsInfo2d.cpp` есть статическая таблица контролей и выбор «самого важного»:
чем выше приоритет, тем раньше показывается; при равенстве — тот, что длится дольше.

| Приоритет | Контроль |
|---|---|
| 100 | стан |
| 95 | хекс, сон |
| 90 | ужас, страх, паника, таунт |
| 85 | прочие контроли из общего списка |
| 80 | сайленс |
| 70 | рут |
| 60 | обезоруживание (disarm) |
| 50 | блайнд |

Это дешевле и понятнее, чем рисовать все иконки сразу: на баре — один главный контроль + полоска его времени.

### 1.3 Идеи HUD

| Идея | Где в Prime World | Что конкретно сделать в story-moba | P | Риск |
|---|---|---|---|---|
| Овертипы одним экранным слоем | `ObjectsInfo2d.cpp`: `UpdateTooltipUI`, `WindowsPool`, `GetWindowPlacement`, `AdventureCameraController::GetOverlayScale` | Новый `scripts/ui/overtips.gd` — один `CanvasItem._draw` на все бары: `unproject_position`, отсечение за камерой, сортировка по `-depth`, пул по `unit_id`. Герои и главные призывы — всегда, остальные — выбранные/получившие урон/под курсором | P0 | Дрожание и «прыжки» при 720p; лечится pixel snap и обновлением 10–15 Гц для дальних |
| HP + щит + насечки + уровень | `UI/HealthBar.cpp::DoUpdate`, `UIHealthStripes` | Знаменатель `max(maxHP, HP+shield)`, второй quad под щит, насечки 100/1000 только героям/боссам, цифры с контуром, рамка уровня, полоска channeling | P0 | Щит «за максимумом» и оверхил; нужны тесты на 1 HP и 0 щита |
| Варианты овертипа по отношению | `UnitOvertipSettings` (ally/enemy/neutral/invulnerable/local hero/summon), `AdventureTooltipSettings` | `OvertipTheme` как ресурс: цвет, ширина, показывать ли имя/уровень, stretch mode. Не плодить отдельные сцены на каждый случай | P1 | Размножение тем; начать с 5–6 |
| HudModel вместо опроса | `AdventureFlashInterface.h`, `UnitInfoNew::Update` (early-out), `TeamInfoNew` | `scripts/ui/hud_model.gd`: `changed(unit_id)` + dirty-флаги; `hud.gd` только подписывается. Обновление HP/маны интерполировать, остальное — по событию | P0 | Устаревшие данные при смерти/респавне; чистить по `unit_died` |
| Панель отряда и «перелив» союзников | `TeamSidesLayout.h` (5 слотов, лишние союзники на противоположной стороне), `MarkPlayerLeft` | `scripts/ui/team_panel.gd`: 5 слотов на сторону, союзник №6+ уходит на сторону врага, статус left/reconnect, клик — камера на героя | P1 | 2–4 игрока в коопе; не тратить время на 10 слотов |
| Бар баффов со склейкой | `BuffsController::operator()`, `ApplyStatuses` | 8–12 слотов. Склейка по id способности, `stackableAcrossUnits`, `unstackableWith`, `power`, `statusPosition`; позитивные раньше; тултип с живыми числами | P1 | Сложная логика; для альфы хватит 6 статусов и 2 правил стека |
| Состояния слота + очередь нажатия | `ActionBarController::GetTalentStatus`, `AdventureScreen::QueueTalentPress` (1.5 с) | Enum: Active / ActiveSpecial / NotEnoughMana / NotEnoughLife / Disabled / Chosen. Очередь нажатия 0.3–0.5 с (не 1.5), отмена по смерти/стану, видимый тик «в очереди» | P0 | Скрытый input lag; очередь обязана быть видимой |
| Колесо пингов | `AdventureScreen::StartPing/UpdatePingWheel`, `s_pingTypes`, `AOERenderer CHANNEL_PING_*` | Удержание Alt+ЛКМ или СКМ 0.15 с открывает 4–8 секторов; быстрый клик — обычный пинг. 4 типа: иду/атакуем/осторожно/нужна помощь. Мировой ring + beam + иконка, время жизни 2–6 с | P1 | 720p и локализация; 4 типа достаточно |
| Миникарта одним батчем | `Minimap::BeginUpdate/EndUpdate/_AddRect/_AddCameraFrame`, `DBMinimap` | Один `_draw` по атласу иконок, pixel snap, рамка камеры, пульсирующий сигнал цели, клик — движение камеры. Не создавать ноду на иконку | P1 | Читаемость иконок 8–10 px; проверить на 720p |
| Урон, лента и лог боя | `FlyTexts::Update` (расталкивание текстов по юниту), `AnnouncementController`, `ChatController` | Пул экранных цифр, стек по юниту, crit-стиль, троттлинг; лента 5 строк (убийство, башня, цель, босс) + лог 20 событий по Tab. Анонс с приоритетом и кулдауном звука | P1 | Овердроу; лимит 24 цифры и 5 строк |
| Тултипы из шаблона | `PrecompiledTooltips.cpp` (теги `<value=…>`, `<if=…>`, `<else>`, `<join=…>`), `StatusApplicatorNameMap` | `tooltip_template` в `AbilityDef`/статусе; подстановка живых чисел и текущего уровня; кэш по сигнатуре (уровень + баффы), не пересборка каждый кадр | P1 | Сложный парсер; начать с 6–8 плейсхолдеров |

---

## 2. Способности и герои

### 2.1 Что у них есть (по типам, без данных)

- **Типы способностей:** simple, active, multiactive, passive, autocastable, switchable, channelling.
- **Формы AOE:** disk, cone, corridor, corridor max, unattached sector, wall, attached sector.
- **Фильтры цели:** 33 флага — герой, крип, осадный, нейтрал, башня, здание, магазин, дерево, пикап, флаг,
  босс, летающий, наземный, союзник, враг, self, line-of-sight, visible-only и т.д.
- **Эффекты:** урон 5 типов (material/energy/mana/pure/native), лечение HP/энергии, статус со стеком и
  `dispellPriority`, модификатор стата (add/mult + верхний/нижний предел), поглощающий щит, bounce, chain lightning,
  отталкивание/притягивание/бросок, teleport/shift/ghost move, summon, taunt, marker, invisibility, damage reflect,
  on-damage, event processors (входящий/исходящий урон, last hit, смерть, цель, аура), dispel, сброс КД,
  воскрешение, создание глифа.
- **Dispatch:** immediate / linear / by time; наведение straight / homing / pursue; полёт parabolic / linear /
  fixed height; флаги evadable / aggressive / upgradable.
- **Селекторы:** area, sector, capsule, nearest, enumerators (unit/hero/summon), relative, point, first, weight,
  list, filter, condition, counting, comparing, wall, attackers, between units.
- **Талант:** `minLevel`, `devPoints`, `budget`, prerequisites, rarity (7 уровней), `naftaCost`, `vendorCost`,
  `isUltimateTalent`, `upgradeLevel`, условия активации, roll group (PvP/PvE/Training/Castle).
- **Роли:** отдельного enum ролей в `DBUnit.h` не нашёл; есть `Hero::classEfficiency` (веса по классам) и
  `BaseHero::recommendedStats`. Для story-moba роль — наше поле, их классификацию не выдумывать.

Источники: `PF_GameLogic/DBAbility.h` (`Ability`, `BaseApplicator`, `Dispatch`, `StatusApplicator`, `EAbilityAOEVisual`,
`ESpellTarget`), `DBTalent.h`, `PFApplInstant.h`, `PFApplMod.h`, `PFApplMove.h`, `PFApplSpecial.h`,
`PFTargetSelector.h`, `PFDispatch*.cpp`.

### 2.2 Что добавить в наши данные

**`AbilityDef`** (не копируя их числа):

- `ability_type`: active / passive / toggle / channelled / autocast;
- `flags`: instant, movable, self_cast, can_use_out_of_range, focus_target, requires_los;
- `resource`: mana / hp / custom;
- `target_filter`: битовая маска (hero/creep/structure/ally/enemy/self);
- `effects: Array[EffectDef]` — вместо `match behavior`;
- `dispatch`: instant / projectile / by_time, скорость, наведение, дуга;
- `telegraph`: форма, время, материал, канал (range/target/direction);
- `second_state` для toggle и `alternate_target` для «умной» цели;
- `passive_effects`, `tooltip_template`, `icon`, `is_ultimate`.

**`EffectDef`**: `type` (damage/heal/shield/status/stat_mod/summon/move/taunt/marker/dispel), `damage_type`,
`amount`/`scaling`, `duration`, `tick`, `status_id`, `max_stacks`, `stack_rule`, `dispel_priority`, `cc_priority`,
`heal_target`, `knockback`, `target_selector`.

**`HeroDef`**: `role`, `resource_kind` (+ max/regen), `portrait_a/b`, `avatar`, `minimap_icon`, `recommended_stats`,
`force`, `respawn/buyback`, `talent_grid` (строки/слоты, prerequisites, rarity, cost), `skins`.

Важно: их формулы — `ExecutableFloatString`, у нас должны быть кривые/expr, вычисляемые при загрузке, а не
байткод и не парсинг строки каждый кадр.

### 2.3 Идеи способностей

| Идея | Где в Prime World | Что конкретно сделать в story-moba | P | Риск |
|---|---|---|---|---|
| Список эффектов вместо ветвления | `Spell::applicators`, `Ability::passiveApplicators`, `PFBaseApplicator` | `AbilityDef.effects[]`; `ability_runtime.gd` — один исполнитель, который проходит список. `cast_ability` больше не разрастается | P0 | Миграция старых китов; оставить `Behavior.NONE` как совместимость |
| Селектор цели отдельно от эффекта | `PFTargetSelector.h` (area/sector/capsule/nearest/chain/filter) | `TargetSpec`: форма, радиус, угол, длина, фильтр, max targets, LOS. Один селектор переиспользуется эффектами | P0 | Комбинаторика; начать с circle/cone/line/nearest |
| Телеграф как данные | `Ability::aoeType/aoeSize/aoeMaterial/useRangeMaterial`, `AOERenderer` (5 форм: disk/sector/line/wall/curve; каналы range/target/direction/ping) | `TelegraphSpec`: форма, время, цвет/материал, канал. Один слой на каст, босса и пинг | P0 | Overdraw; один draw call на канал, не нода на каст |
| Статусы со стеком и приоритетом | `StatusApplicator` (`stackCount`, `stackableAcrossUnits`, `power`, `dispellPriority`, `unstackableWith`, `statusPosition`), `BuffsController` | `StatusDef` + `StatusBar`; склейка по id, предел стаков, «сильнейший побеждает», порядок в баре | P1 | 6–8 статусов на альфу, иначе UI превращается в свалку |
| Модификаторы статов и урон-пайплайн | `StatModApplicator` (`Modifier`, `constraint`), `DamageApplicator` (5 типов), event processors | `StatMod` (add/mult, cap), `DamageEvent` (incoming/outgoing, last hit), без изменения каждого юнита | P1 | Порядок применения; зафиксировать один конвейер |
| Toggle/passive/channelled | `EAbilityType`, `AbilityFlags`, `PFApplChannelling` | Тип в данных; для toggle — вторая иконка/второй КД; для passive — список эффектов на юните | P1 | Не смешивать с `Behavior`; типы — отдельно |
| Сетка талантов/реликвий | `TalentsSet` (6 уровней × 6 слотов), `TalentSlot`, `Talent` (prereq, rarity, ultimate) | Для альфы: 3 ветки × 3 ряда, 1 ульта, 2 редкости. Для реликвий после миссии — 1 из 3, без дерева | P1 | Скоуп; не тащить 6×6 и 7 редкостей |
| Своя энергия героя | `HeroResource` (formula value/max/regen, `uiManaBarColor`), `HasCustomEnergy` | `HeroDef.resource_kind`; у 1 героя — «ярость» вместо маны, другой цвет бара, тот же HUD-контракт | P1 | Не ломать `max_mana`; resource — надстройка |
| Респавн и выкуп | `HeroRespawnParams`, `PFBaseHero::RecalculateRedeemCost` (`baseRedeemCost + (level * perLevel) * delay / baseDelay`) | В PvE: время респавна от уровня; в соло — «выкуп» за угли с растущей ценой. Показывать на экране смерти | P2 | Экономика; не вводить до стабильных наград |
| Тултип с живыми числами | `PrecompiledTooltips`, `UnitNameMap`, `AdventureTooltip` | Шаблон + контекст (герой/способность/статус); показывать «сейчас/после уровня»; кэш | P1 | Не парсить каждый кадр |

---

## 3. Поток игры и мета

### 3.1 Как у них устроен вход в бой

- **Описание карты** (`AdvMapDescription`) плюс настройки (`AdvMapSettings`): title, description, image,
  loading backgrounds, `mapType`, `mapWithBots`, `teamSize/minTeamSize`, `force` и допустимый диапазон силы,
  `victoryPoint`, first-win визуал, `canUseSkins`, `botsUseSkins`, script, quests/dialogs/hints,
  override minimap/tooltip/glyph, enable portal/statistics.
- **Выбор героя** (`SelectHeroScreenLogic`): `SelectHero(heroId)`, `PlayerReady()`, смена команды/фракции, таймер,
  список игроков. Готовность — отдельное состояние, а не «нажал и сразу в бой».
- **Загрузка** (`LoadingHeroes`, `MapStartup`): карточка на каждого игрока (аватар, класс-иконка, фракция, пати,
  флаг, лига), прогресс загрузки по игроку, боты показывают прогресс хоста; этапы загрузки с весами
  (environment, terrain, pathfinding, scene, map objects, heroes, heightmap).
- **Возврат** (`AdventureScreen::ExitGame`): выход не «куда-то», а с кодом `RETURN_TO_CASTLE` / `QUIT_CASTLE`;
  хаб и награды живут вне боевого кода. У нас эта роль уже есть у хаба — не дублировать.

### 3.2 Что делает их PvE (по data-скриптам, не по коду)

`Data/Maps/PvE/Series/Coop1/script.lua` + `PvECommon.lua` + `Superability.lua` + `Objective_*.lua`:

- старт после паузы 60 с; волны с растущим числом и интервалом; периодические побочные цели;
- **заряд артефакта**: 1 очко за обычное убийство, 3 за нейтрального чемпиона; счётчик виден как квест; при 100 открываются
  4 кнопки-направления; игрок жмёт одну — «взрыв» убивает вражеских крипов, поднимает флаги,
  сбрасывает счётчик и воскрешает ожидающих; направление задаёт кнопку/эффект/зону; после 3 использований — финальный босс;
- **босс** приходит, когда артефакт почти полон; у босса постоянные-add'ы (солдаты каждые ~15 с, группы элиты
  каждые ~40 с) и путь по направлению;
- **побочные цели**: убить N, собрать N предметов, сопроводить NPC (умирает — провал), не дать цели убежать;
  у каждой — таймер и прогресс в квесте;
- **флаги**: цепочка точек, при поднятии флага меняется область на карте природы; колбэки на поднятие/потерю;
- **смерть**: отдельный `DeathManager` с флагами «может воскрешать» / «может быть воскрешён», порогами HP.

Это не «Dota с крипами», а **PvE-миссия с общей большой способностью и побочными задачами**. Для story-moba
это самый близкий референс, но реализовывать надо на GDScript-ресурсах, не тащить их Lua-API.

### 3.3 Идеи потока и меты

| Идея | Где в Prime World | Что конкретно сделать в story-moba | P | Риск |
|---|---|---|---|---|
| Карточка миссии с «силой» и пати | `AdvMapDescription` | В `mission_select.gd`: рекомендуемая сила, 1–4 игрока, модификаторы, first-win, картинка, статус завершения. Полный контракт — в `MissionDef` | P1 | Не раздувать карточку; 6 полей максимум |
| Выбор героя как экран, а не цикл | `SelectHeroScreenLogic`, `LoadingHeroes` | `hero_select.gd`: карточки 3 героев, роль, сложность, 4 иконки способностей, скин, кнопка «Готов». В коопе — список и готовность других | P1 | 2–4 игрока; не делать лобби на 10 |
| Загрузка с этапами и прогрессом игроков | `MapStartup.cpp` (`LoadingProgress` weights), `LoadingHeroes` | Если загрузка миссии станет заметной: этапы «сцена/террейн/юниты/герои» + прогресс по игрокам. Иначе пропустить | P2 | На 1280×720 и малых картах экран может мигать; не делать ради галочки |
| Цели миссии: primary/critical/counter | `SessionQuest` (`id`, `text`, `counter`, `primary`), `DialogController::AddSessionQuest/UpdateSessionQuestCounter` | `ObjectiveDef`: primary/critical, счётчик, текст, сигнал на миникарте, fail-условие. HUD показывает 1 главную + 2 побочных | P0 | Не смешивать с `EncounterStage`; цель — отдельная сущность |
| Волны + побочные цели + босс по заряду | `Coop1/script.lua`, `Superability.lua` | В `EncounterDef`: фазы `WAVES`, `SIDE`, `BOSS`; общий счётчик `artifact_charge`; при 100 — босс; после 3 зарядов — финал. Не копировать 60 с и 100 очков — подобрать под 10–15 мин | P1 | Тайминг; сначала один энкаунтер, потом кривая |
| «Артефакт» как командная ульта | `Superability.lua` | Заряд от убийств/целей; при полном — выбор направления/зоны; эффект на всю зону; сброс. В соло — просто мощная ульта с зарядом | P1 | Баланс; в коопе может стать «нажми и выиграл» |
| Цепочка флагов + маска порчи | `scriptFlags.lua` (`ControlFlagChain`), `LuaChangeNatureMapPolyArea` | Точки A→B→C; при захвате меняется цвет/маска региона (наш `EnvKit`), при потере — обратно. Это Wayfinder-ощущение прогресса на карте | P2 | Дорого по арту; начать с одной цепочки из 2 точек |
| Кооп-возрождение | `revive.lua` (`DeathManager`, canRevive/canBeRevived) | «Павший» союзник ползёт/ждёт; союзник поднимает за 2 с; в соло — обычный респавн. Не обязательно для альфы | P2 | Сеть и UI; после стабилизации коопа |
| Итог миссии с наградами и титулом | `AwardsController`, `HeroTitleCalculator`, `FinalStatisticsController`, `RollTypes.h` | Один экран: время, цели, 1–3 награды, «первая победа», титул за feat (убийца/танк/спасатель). Без 20 валют | P1 | Награды должны быть понятны; 2 валюты максимум |
| Реликвии как выбор, не крафт | `DBTalent` (rarity/prereq/naftaCost/vendorCost), `TalentPack`, roll service | После миссии — 3 карточки, 1 выбор; редкость важна, но без дерева и крафта. Крафт в исходниках не найден | P1 | Не тащить лутбоксы и 7 редкостей |
| Прогрессия за миссию | `HeroesLevelUps::developmentPoints`, `Talent::minLevel/devPoints/naftaCost`, `HeroRanks` | XP/угли за миссию → уровень героя → 1 очко таланта; показать следующий unlock и «силу» отряда. Без аккаунт-уровня на альфу | P1 | Снежный ком; ограничить 1 очко за миссию |
| Возврат в хаб с результатом | `ExitGame(RETURN_TO_CASTLE)`, `SPostGameData` | `Game` хранит payload: mission, time, objectives, rewards, best; хаб показывает «новая лучшая», «первая победа», разблокировку | P1 | Сейвы; версионировать payload |

---

## 4. Камера, управление, бой

### 4.1 Камера

`AdventureCameraController` — это rig с ограничениями, а не «камера за героем». В `AdventureCameraSettings`:
`movementSpeed`, `vertAngleBottom/Top`, `vertLengthBottom/Top`, `vertTime`, `horCenterAngle`, `horAngle`,
`horTime`, `limitRadiusHor/Vert`, `fov`, `fovCorrectionAngle`, `smoothRadius/Discrete/Density`,
`pitchRMax/Const/Discrete`, `minCameraHeight`, `centerOffset`, `zoomSpeed`, `maxZoomFactor`, lock-множители.

В коде также есть: damp smoothing, anchor shift, отдельные zoom factor для движения/наблюдения, FOV-коррекция
от зума, сглаживание высоты, защита от прохода под террейн и границы карты, `GetOverlayScale()` — бары за
пределами боевого зума не растут относительно юнитов. Наш `camera_rig.gd` пока умеет только follow + shake.

### 4.2 Бой

- **Башня** (`PFBattleBuilding`, `PFTower`): поворот с `turretAngleSpeed`, ускорением, допуском
  `turretRotaionTolerance`, задержкой возврата; огонь — когда довернулась. Это готовый телеграф: луч/конус
  наведения до выстрела. При уроне башня «кричит» союзникам с кулдауном (`heroScreamDelay`).
- **Крипы** (`PFEvadeCreepBehaviour`): лимит ухода от спавнера (`limitWalkDistance`), при выходе — evade,
  ожидание, восстановление HP, возврат; выбор цели ограничен `walkLimit + attackRange`; спавнеры бывают
  normal/large/mega.
- **Приказы** (`HeroActions`): move, combat move, stop, hold, attack target, follow, pickup, raise flag, use talent,
  use consumable; есть attack-evade action (атаковать снова / остановиться как завершено / как провал).
- **Ввод** (`AdventureScreen`): очередь нажатия способности 1.5 с, self-cast двойным нажатием (0.3 с) или
  удержанием (0.5 с), smart cast на слот с сохранением, Alt+ЛКМ — пинг, Alt+клик по способности — статус в чат.
  Hold-to-charge: подготовка, диапазон от min к max, «прыжок к курсору» с превью.

### 4.3 Идеи камеры и боя

| Идея | Где в Prime World | Что конкретно сделать в story-moba | P | Риск |
|---|---|---|---|---|
| Camera rig v2 | `AdventureCameraController.hpp/.cpp`, `AdventureCameraSettings` | В `camera_rig.gd`: zoom rod, yaw-орбита, clamp pitch, ограничение радиуса карты, raycast под камеру, сглаживание высоты, FOV-поправка, `overlay_scale` для овертипов | P1 | Не сломать текущий follow; вводить флагом |
| Look-ahead и демпфирование | `CalculateXYAnchorPosition`, `inputWaitTime`, `anchorShift`, `firstJumpTime` | Смещение фокуса по скорости героя, но с «мертвой зоной» и возвратом; не дергать камеру на каждом шаге | P1 | Укачивание; ограничить 1–2 м и скоростью |
| Телеграф башни/босса | `PFBattleBuilding::Step`, `TurretParams` | Башня/босс доворачивают голову/туррель к цели; огонь только после допуска; в это время — тонкий луч/конус. Игрок успевает выйти | P1 | Читаемость на фоне VFX; цвет — вражеский |
| Лиш/эвейп крипов | `PFCommonCreep.cpp`, `EvadeData`, `AdvMapCreepSpawner::limitWalkDistance` | У миньонов точка привязки и радиус; за радиусом — возврат и хил; цель вне радиуса не выбирается. Боссам — нет | P1 | Застревания; рисовать границу только в дебаге |
| Attack-move / hold / stop / follow | `HeroActions.h`, `AdventureScreen::Command` | Добавить `A` (attack-move), `S` (stop), `H` (hold), контекстный follow по союзнику; на UI — иконка режима у курсора | P1 | Мышь/клавиатура; не перегрузить подсказками |
| Замах атаки и буфер следующей | `PFBaseAttackInstance` (`attackDelay`, `rawAttackDelay`, `IsAttackFinished`), `EAttackTargetEvadeAction` | Разделить wind-up и кадр удара; отмена до кадра удара; буфер следующей атаки 0.15–0.25 с; уворот не должен «съедать» замах без следа | P1 | Тайминг анимаций; тест на 30 fps |
| Dodge / blink / evade | `PFApplShift`, `PFApplTeleport`, `PFApplGhostMove`, `STAT_EVASION`, `EvadeData` | Три разных механики: (1) dodge-рывок с i-frames, (2) blink с clamp по дальности, (3) шансовый miss/evade. Не смешивать в один «dash» | P1 | Баланс; dodge только у героя, не у миньонов |
| Буфер ввода и очередь каста | `QueueTalentPress`, `UpdateTalentQueue` | Буфер 0.15–0.2 с на приказ; очередь способности 0.3–0.5 с, только если КД ≤ порога и хватает ресурса; отмена по смерти/стану; тик на слоте | P0 | Скрытая задержка; обязательно показывать очередь |
| Self-cast и smart cast | `g_dblClickSelfCast` 0.3 с, `g_holdSelfCast` 0.5 с, `IsTalentSmartCast` | Двойной клик/двойное нажатие — на себя; удержание — на себя; smart cast на слот сохраняется. Для 3 героев — 2–3 правила, не 8×8 | P1 | Случайные касты; отдельный тест |
| Hold-to-charge и прыжок к курсору | `UpdateHoldCharge`, `JumpToCursor` | Для одной способности: удержание копит радиус/урон, отпускание — каст; превью кольца/стрелки. Не для всех | P2 | Сложно балансить; одна способность |
| Смерть/наблюдение | `SetObservedObject`, `LockObserve`, `CancelObservingObject` | Клик по портрету союзника — камера на него; смерть — камера на убийцу/точку; возврат по кнопке | P2 | В соло не критично |

---

## 5. Арт и техника (совместимо с GL Compatibility / GT 620M)

| Идея | Где в Prime World | Что конкретно сделать в story-moba | P | Риск |
|---|---|---|---|---|
| Явные приоритеты материалов | `DBRender.h` (`MATERIALPRIORITY_*`, 15 корзин: opaque, late opaque, silhouette, terrain 0/1, roads, terrain objects, decals, water decals, transparent special, transparent, distortion, height fog, sky), `batch.h` (`GetSortId`) | Зафиксировать `render_priority` для слоёв: opaque → decals → transparent → AOE → UI. Один материал на пару (shader, палитра), общий атлас | P1 | Godot сортирует сам; ручные приоритеты нужны только для прозрачного/AOE |
| Инстансинг вместо нод | `Render/InstancedMesh*`, `SmartRenderer::EnableHardwareInstancing` | MultiMesh для травы, камней, снарядов одного типа, декалей; не `MeshInstance3D` на каждый. Трава — 5–8 тыс., две дистанции | P1 | GL Compatibility и MultiMesh; замерить draw calls |
| Свет: 1 directional + ambient | `LightEnvironment` (2 directional + SH), `LightsManager` (`POINTLIGHTSCOUNT 4`) | Один DirectionalLight3D, ambient из environment/vertex color; динамические unshaded-вспышки только у способностей, максимум 2–4. Никаких Omni на юнитах | P1 | Пересвет; профилировать Low |
| Тень как один проход | `ShadowManager` (tight ortho, PCF/ESM, fullscreen apply, blur, shadow color/length/far) | Одна ortho-тень 1024, 25 м, blur 1–2, цвет через ambient; миньонам — blob, героям/боссам — карта. Без ESM/LSPM | P1 | GT 620M; тень первая под нож в Low |
| LOD: его нет, есть дистанции | В `Src/Scene` LOD-мешей не нашёл; только трава (`SpeedGrass.h`, `c_fDefaultGrassFarLod = 200`) | Не строить LOD-цепочки. `visibility_range` для пропов, регионы/комнаты, скрытие за стенами, меньше кастеров | P1 | Поп-ин; порог 30–40 м |
| UI-атлас и 9-slice | `UITextureAtlasItem`, `UITextureCache`, `ImageLabel`, `UIFontStyle::drawContour` | Все иконки в один атлас, `StyleBoxTexture` 9-slice, контур текста 2–3 px, кегли 12/14/18/24. Не грузить PNG на каждый слот | P1 | Атлас обновлять пачкой, не в бою |
| Порядок прозрачного и AOE | `AOERenderer` (5 форм, каналы range/target/direction/ping), `smartrenderer` | Один слой AOE/телеграфов на канал; прозрачное — дальше→ближе; эффекты — пул с лимитом. Не создавать материал на каст | P1 | Overdraw; лимит 8 эффектов на юнита |
| Не тащить runtime-атлас Flash | `UITextureCache` | Нам нужен только один статический атлас UI; динамическая упаковка SWF-градиентов не нужна | P2 | none |

---

## 6. Топ-5 задач на этот альфа-спринт

Порядок важен: 1 — читаемость HUD, 2 — бой и способности, 3 — поток выбора, 4 — контент миссии, 5 — ощущение
управления. Если время сжато, делать 1→2→3.

| # | Задача | Дни | Файлы | Проверяемый результат |
|---|---|---|---|---|
| 1 | **HUD-каркас: `HudModel` + овертипы + HP/щит/статус** ✅ | 2–3 | `scripts/ui/hud_model.gd` (новый), `scripts/ui/overtips.gd` (новый), `scripts/ui/hud.gd`, `scripts/units/unit.gd`, `scripts/units/health_bar.gd` | 40 юнитов: один `_draw` на все бары и подписи; герой всегда, остальные — выбран/ранен; щит и уровень читаются на 720p; нет дрожания; бары за камерой скрыты; HUD читает HP/ману из `HudModel`; `tests/overtips_check.tscn` PASS, `OVERTIPS_OFF=1` — fallback на 3D |
| 2 | **Способность как данные: эффект-лист + телеграф + тултип** | 2–3 | `scripts/data/ability_def.gd`, `scripts/abilities/ability_runtime.gd`, `scripts/units/hero.gd`, `scripts/ui/cast_preview.gd`, `scripts/ui/hud.gd` | 3 способности (линия, конус, зона) описаны `.tres`; превью совпадает с зоной попадания; тултип показывает живые числа; новая способность не требует новой ветки в герое |
| 3 | **Выбор героя и подготовка к миссии** | 2 | `scripts/ui/hero_select.gd` (новый), `scripts/world/hub.gd`, `scripts/data/hero_def.gd`, `scripts/ui/mission_select.gd` | Экран 3 героев: роль, сложность, 4 иконки, скин, «Готов»; в коопе видна готовность других; карточка миссии показывает силу/пати/модификатор/first-win; выбор доводит до `main.tscn` |
| 4 | **PvE-цель, заряд «артефакта», босс и итог** | 2–3 | `scripts/data/encounter_def.gd`, `scripts/data/encounter_stage.gd`, `scripts/world/encounter_runner.gd`, `scripts/main.gd`, `scripts/ui/hud.gd`, `scripts/core/progress.gd` | Одна миссия: 3 волны → побочная цель → заряд 0…100 от убийств/цели → босс при 100 → победа/поражение; HUD показывает 1 главную + 2 побочных; итог с временем, целями, наградой и «первой победой»; чекпоинт сохраняется |
| 5 | **Ввод и связь: буфер, очередь каста, self-cast, быстрый пинг** | 2 | `scripts/units/hero.gd`, `scripts/core/input_buffer.gd` (новый), `scripts/ui/hud.gd`, `scripts/ui/minimap.gd`, `scripts/core/event_bus.gd` | Нажатие за 0.2 с до готовности не теряется; очередь 0.5 с видна на слоте и отменяется по смерти/стану; двойной клик/удержание кастует на себя; Alt+ЛКМ ставит пинг на 3 с; нет двойных кастов |

**Если остаётся день:** колесо пингов (4 сектора) и батч миникарты — это P1, но не блокер альфы.

---

## 7. Что не переносить

1. **D3D9, SM2/SM3, фиксированные стадии, регистры констант, MRT color+depth, stencil-биты, half-texel-хаки.**
   Это объясняет, *зачем* проход, но в GL Compatibility не переносится.
2. **Flash/Tamarin HUD и SWF-плеер.** Крупный `main.swf`, свой рендерер, Lua-обвязка. Берём только контракт
   данных и правила читаемости.
3. **XDB + редактор + кодогенерация + `.pile`.** У нас `.tres`/JSON и ресурсы Godot; их схему не копировать.
4. **Их скелетный пайплайн.** В шейдере жёсткий `MAX_BONES 70`; их ассетный пайплайн — Maya/TGA/DDS и
   64 кости / 4 веса / 30 fps (по их Art Tech Specs). Наши модели — glTF/Blockbench, ≤40 костей, 30–60 fps.
5. **Серверный стек.** `UniServerApp`, hybrid server, lobby, roll service, Python-синхронизатор. У нас
   host-authoritative ENet; не тащить их сетевую архитектуру.
6. **StarForce и `Protection::HiddenVar`.** Античит/обфускация памяти не нужна и мешает отладке.
7. **Полный свет и тени: 2 directional + SH-запекание + LSPM/ESM/summed-area + 2048-тень + 4 point lights
   на объект.** Дорого для GT 620M; нам хватает 1 directional + ambient + 1 тень 1024.
8. **War fog, nature map и полноэкранные эффекты как обязательные.** Дорого и не нужно на альфе; маска порчи —
   только как деколь/шейдер по событию.
9. **20+ типов наград и 25+ титулов.** У них `RollTypes` содержит Talent/Silver/Hero/Rating/Reliability/Energy/
   Fame/Pearl/Shard/CustomCurrency и т.д. Нам — 2 валюты, 1–2 награды, 1 титул.
10. **Их числа как бюджеты.** 30 тыс. билбордов, 100 очков артефакта, 60 с старта, 1.5 с очередь — это их
    контекст. Наши числа — из `PERF.md`, `BALANCE.md` и плейтестов.
11. **Их Lua-скрипты карт целиком.** Это и лицензия, и чужой runtime. Идеи (волны, побочные цели, флаг-цепочки)
    переписываются на GDScript-ресурсах.

---

## 8. Что не нашёл / что проверить отдельно

- **Отдельного кода замка/хаба в `Src` не нашёл.** Есть выбор героя, загрузка, лобби-клиент и выход с кодом
  `RETURN_TO_CASTLE`. Устройство их «замка» по исходникам не восстановить — не выдумывать.
- **Крафта в `PF_GameLogic` не нашёл.** Есть talent roll/forge, vendor cost, `TalentPack`; крафт-верстака и
  рецептов в прочитанном коде нет.
- **LOD-мешей нет.** В прочитанном коде `Src/Scene` и `Render` не нашёл per-mesh LOD; есть только LOD травы
  (`SpeedGrass.h`, `c_fDefaultGrassFarLod = 200`).
- **Общей очереди приказов нет (по крайней мере, не подтвердил).** Есть `bAddToQueue` в
  `AdventureScreen::ExecuteCommand`, но он прокидывается в параметр `issuedByScript` у `CreateCmdMoveHero`;
  это не выглядит рабочим механизмом. Точно есть очередь нажатия способности (`QueueTalentPress`, 1.5 с).
- **Бинарники не запускались, данные не извлекались.** Всё выше — чтение `.h/.cpp/.lua`; поведение в игре
  может отличаться от кода (мёртвые ветки, правки в данных).
- **Их балансные числа не проверялись на нашей игре.** 100 очков, 60 с, 15/40 с у босса — ориентиры, не истина.

---

## 9. Как читал

- HUD: `PF_GameLogic/ObjectsInfo2d.cpp/.h`, `UnitInfoNew.cpp`, `TeamInfoNew.cpp`, `TeamSidesLayout.h`,
  `BuffsController.cpp`, `ActionBarController.cpp`, `TalentPanelNew.cpp`, `CharInfoController.h`,
  `FlyTexts.cpp`, `AnnouncementController.cpp`, `PrecompiledTooltips.cpp`, `AdventureFlashInterface.h`,
  `Minimap.cpp/.h`, `DBMinimap`/`MinimapImages`/`UnitOvertipSettings`/`UIHealthStripes` в `DBStats.h` и `UI/DBUI.h`,
  `UI/HealthBar.cpp/.h`, `UI/ImageLabel.h`, `UI/UIFontStyle`.
- Способности: `DBAbility.h` (`Ability`, `Spell`, `BaseApplicator`, `BuffApplicator`, `StatusApplicator`,
  `StatModApplicator`, `DamageApplicator`, `AbsorbShieldApplicator`, `Dispatch*`, `EventProcessor*`, enums),
  `DBTalent.h`, `DBUnit.h` (`Unit`, `BaseHero`, `HeroSkin`, `HeroResource`, `AoeVisual`, `EvadeData`),
  `DBStats.h` (`EStat`, `EDerivativeStat`), `PFApplInstant.h`, `PFApplMod.h`, `PFApplMove.h`, `PFApplSpecial.h`,
  `PFApplicator.h`, `PFTargetSelector.h`, `PFDispatch*.cpp`.
- Поток: `DBAdvMap.h` (`AdvMapDescription`, `AdvMapSettings`), `MapStartup.cpp`, `MapCollection.cpp`,
  `SelectHeroScreenLogic.cpp`, `LoadingHeroes.cpp`, `AdventureScreen.cpp` (`ExitGame`, `StartPing`,
  `QueueTalentPress`, smart cast), `AwardsController.h`, `HeroTitleCalculator.h`, `FinalStatisticsController.h`,
  `Game/PF/Server/Roll/RollTypes.h`; data-скрипты `Data/Maps/PvE/Series/PvECommon.lua`, `Coop1/script.lua`,
  `Coop1/Superability.lua`, `Coop1/Gorynych.lua`, `Coop1/Objective_EscortDude.lua`, `revive.lua`, `scriptFlags.lua`.
- Камера/бой: `AdventureCameraController.hpp/.cpp`, `AdventureCameraSettings` и `TurretParams` в `DBGameLogic.h`,
  `PFHero.cpp` (`RecalculateRedeemCost`), `PFBattleBuilding.*`, `PFTower.*`, `PFCommonCreep.*`, `HeroActions.h/.cpp`.
- Арт/тех: `Render/DBRender.h` (`MATERIALPRIORITY_*`, `LightEnvironment`), `Render/batch.h`,
  `Render/LightsManager.*`, `Render/GlobalMasks.h` (`POINTLIGHTSCOUNT 4`, `MAX_BONES 70`), `Render/ShadowManager.*`,
  `Render/AOERenderer.h`, `Render/UITextureCache.h`, `Render/UITextureAtlasItem.h`, `Terrain/SpeedGrass.h`.
- Ранее: `docs/models/PRIME_WORLD.md` — визуальный разбор; здесь не дублирую его выводы, только углубляю
  механику и данные.
