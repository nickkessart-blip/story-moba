# Prime World Classic: разбор визуала

Дата: 28.11.2026. Только чтение; бинарники не запускались, ассеты не извлекались, код не копировался.
Идеи и выводы для story-moba (2.5D, cel, 1280×720, GT 620M, GL Compatibility).

Их «почерк»: сильный силуэт сверху, 1–2 направленных источника + запечённый ambient, painterly-текстуры
без тяжёлого PBR, крупные HP-полосы постоянного экранного размера, тёмный UI с золотом и контуром текста.
Тени, bloom и туман вынесены в отдельные проходы и умеют отключаться.

## Что перенять идеей

1. **Явный порядок проходов.** У них: сбор батчей → тени → opaque и декали → вода → полноэкранные тени →
   туман → прозрачные → дисторшн → пост → AOE → UI. Нам: зафиксировать тот же список в одном месте
   (`main.gd`/`FramePipeline`) и раскладывать объекты слоями/`render_priority`; это предсказуемый overdraw —
   наша главная проблема по `PERF.md`.

2. **Сортировка по материалу, инстансинг, LOD.** Их очередь группирует вызовы по состоянию и текстурам,
   прозрачное сортирует дальше→ближе; статика и эффекты идут через инстансинг. Меш-LOD по коду не видно —
   вместо него дистанции видимости и регионы. Нам: один материал на пару (shader, палитра), общий атлас, MultiMesh
   для травы/снарядов, visibility range вместо LOD-мешей; тинт — vertex color, а не `.duplicate()`. Критерий —
   draw calls до/после.

3. **Overtip-слой в экранных координатах.** У них бары проецируются из мира, масштабируются от камеры,
   сортируются по глубине и берутся из пула; бары героев видны всегда, остальных — по выбору/урону. Нам:
   один `CanvasItem` с `_draw` на все бары (3D-бары дают ~40 draw calls), `unproject_position`, отсечение
   за камерой, пул. Сразу и читаемость, и перф.

4. **HP-полосы с насечками 100/1000 и щитом.** У них знаменатель — `max(maxHP, HP+щит)`, щит выходит за
   максимум, цвета союзник/враг заданы материалом. Нам: шейдер с шагом насечек, второй quad под щит, цифры
   с контуром, без генерации текстуры на лету. Дешёвый индикатор «бурста».

5. **Текст с контуром, 9-slice, масштаб HUD.** У них стиль шрифта задаёт контур, вторичный цвет и кегль;
   панели — материал с 9-grid/тайлингом; выравнивание fixed margins/proportional + keep aspect. Иконки/слоты
   героев — 64–80 px, карточка магазина крупнее (иконка + цена + статус). Нам: тема с `font_outline_size` 2–3,
   кегли 12/14/18/24, `StyleBoxTexture` с 9-slice, коэффициент `viewport_height/720`. Текст мельче 11 px
   в бою не нужен.

6. **HUD как модель + сигналы.** Их интерфейс с игрой — узкие типизированные вызовы: параметры героя
   (HP/мана, респавн, КД ульты, реген), таланты по колонке/ряду, предметы по индексу, слоты действий. В данных
   героя — scene objects/скины, портрет, иконка миникарты, ширина overtip, size и recolor. Нам: `HudModel`
   с ключом unit id и сигналом `changed`, HUD подписывается; заодно появится панель союзника.

7. **Способность — данные с визуальным блоком.** У них в способности/таланте: иконка, тип AOE (диск, конус,
   коридор, стена, сектор), формула радиуса, материал зоны и зоны применения, цепочка dispatch → эффекты,
   звук; у таланта — уровень, очки, пререквизиты, редкость, «ультимейт». Нам: расширить `AbilityDef` полями
   `shape`, `radius/angle/length`, `ground_material`, `vfx_cast/hit/aura`, `anim`, `shake`, `icon`; формулы —
   кривые/expr, без байткода.

8. **AOE-каналы на общих примитивах.** У них один набор quad/fan/strip/curve и каналы «дальность», «зона»,
   «направление», «пинги», цвет primary/secondary. Нам: `AoeShapes` с ring/sector/corridor/wall/curve в одном
   материале и 2–3 каналах; переиспользовать для каста, телеграфов босса и пингов. Один draw call на канал
   вместо узла на каждый каст.

9. **Семантический реестр VFX.** У них общий пул с фиксированными слотами: выбор союзника/врага/героя, цель,
   level up, путь, свечение, баффы; скин может переопределить состояние. Нам: `VfxRegistry` (ключ → сцена/
   параметры), тинт команды в шейдере, точечные оверрайды у способности. Убирает «самодельные» вспышки и
   упрощает пул/лимиты.

10. **Свет: 1 directional + ambient + 2–4 точечных.** У них 2 направленных, SH-сетка и до 4 ближайших
    точечных на объект. Нам: один DirectionalLight3D, ambient из environment или vertex color/градиента;
    динамический свет — только для способностей (unshaded спрайты без теней), максимум 2–4. Никаких ламп
    на каждом юните.

11. **Тень как художественный параметр.** У них цвет, длина, дальность и затухание задаются средой, карта
    одна, применение — полноэкранным проходом; отдельный silhouette-проход (z always) даёт контур выбранного
    сквозь толпу. Нам: ортографическая карта 1024 (не 2048), 25 м, blur 1–2, цвет через свет/ambient;
    миньонам — контактный blob, длинные тени — героям/боссам; для выбора — inverted hull с `no_depth_test`.
    Тень должна читать силуэт, а не имитировать физику.

12. **Пост: один дешёвый проход цветокора.** У них fullscreen FX: вход/выход уровней, гамма, color cast,
    sharpen, saturation, туман войны, bloom в 1/4. Нам: один `ColorRect`-шейдер на биом (градиент/виньетка/
    теплая тень), только по замеру; bloom — лишь для ульты через маленький SubViewport; в Low пост выключен.

13. **Террейн: 4 слоя, маска «порчи», трава регионами.** У них максимум 4 слоя, A/B-наборы, гексагональная
    nature map с размытой маской и регионами травы. Нам: 4-слойный splat или vertex-color блендинг, маска
    64–128 px по событиям линии, трава — MultiMesh 5–8 тыс. с двумя дистанциями и ветром. Маска даёт
    состояние линии без перекраски всего террейна.

14. **Анимация: blend-space, маски, маркеры.** У них граф с весами клипов, виртуальным параметром скорости,
    маской костей, переходами и маркерами; пайплайн — 64 кости, 4 влияния, 30 fps. Нам: `AnimationTree`
    StateMachine + BlendSpace1D (idle/walk/run), верхняя маска для каста/атаки, method tracks на кадр удара.
    Меньше твинов — стабильнее тайминг.

15. **Камера как rig, а не offset.** У них ограничения rod/pitch/yaw, демпфирование, зум-факторы, защита от
    прохода под террейн, сглаживание высоты, поправка FOV, масштаб оверлеев от зума, контроллер тряски. Нам:
    к `CameraRig` добавить зум-rod, yaw-орбиту, clamp pitch, raycast под камеру, look-ahead и масштаб
    overtip’ов от зума; тряску раздать профилями событий.

## Что не трогать

- **Лицензия.** Использование некоммерческое; защищены код, дизайн и нарратив. Нельзя переносить `.dds`,
  `.anim`, `.skin`, `.part`, `.xdb`, `.swf`, тексты, имена и лор, вытаскивать ассеты или декомпилировать
  бинарники. Допустимы только самостоятельно переписанные идеи/алгоритмы.
- **D3D9 и SM2/SM3.** Фиксированные стадии, регистры констант, MRT color+depth, stencil-биты, half-texel-
  хакеры и `D3DRS_*` к GL Compatibility не переносятся; это объяснение «зачем проход», а не код для переноса.
- **Flash/Tamarin.** HUD — 18 МБ SWF со своим плеером и Lua-обвязкой. Повторять стек бессмысленно; берём
  только модель данных и правила читаемости.
- **XDB + редактор + pile-паки.** XML-база, кодогенерация и упаковка завязаны на их редактор; у нас
  `.tres`/JSON и ресурсы Godot.
- **Maya 2008, TGA, specular/normal, 64 кости/4 веса/30 fps.** Наш пайплайн — glTF/Blockbench и cel-текстуры;
  их требования к ассетам не копировать.
- **LSPM/ESM-тени, 2 directional + SH-запекание, texture cache, полный bloom.** Дорого и/или требует их
  тулинга; на GT 620M хватает одной тени и точечного bloom.
- **Их незавершённый переход на NVRHI/Vulkan.** В коде есть шов и заготовки, но это не готовая архитектура;
  не тащить миграцию в Godot.
- **Их числа как наши бюджеты.** 30 тыс. билбордов, 64 кости и 2048-тень рассчитаны на другой GPU; наши
  лимиты — из `PERF.md` и `ART.md`.

## Задачи для story-moba

| # | Приоритет | Задача | Файлы | Приёмка |
|---|---|---|---|---|
| 1 | P0 | Overtip-слой: проекция, пул, масштаб от зума, бары героев всегда | `scripts/ui/overtips.gd`, `scripts/units/unit.gd` | ≤2 draw calls на 50 баров, нет дрожания, скрытие за камерой |
| 2 | P0 | HP/щит с насечками 100/1000, контурный текст, 9-slice HUD | `assets/shaders/ui_bar.gdshader`, `scripts/ui/ui_style.gd`, `scripts/ui/hud.gd` | кегль ≥12 px, читаемо на 720p, без per-frame duplicate |
| 3 | P0 | `HudModel` + сигналы, панель союзника (HP/мана/респавн/КД ульты) | `scripts/ui/hud_model.gd`, `scripts/ui/hud.gd` | нет опроса в `_process`, обновление событиями |
| 4 | P1 | Визуальная схема способности + AOE ring/sector/corridor | `scripts/data/ability_def.gd`, `scripts/ui/cast_preview.gd` | дизайнер меняет `.tres`, 1 draw call на канал |
| 5 | P1 | `VfxRegistry` + пул и лимит эффектов, тинт команды | `scripts/core/fx.gd`, `scripts/core/vfx_registry.gd` | ≤8 эффектов на юнита, 30+ fps в бенче |
| 6 | P1 | Camera rig v2: зум, yaw, pitch clamp, защита от террейна, look-ahead | `scripts/core/camera_rig.gd` | камера не проваливается, фокус стабилен, зум связан с overtip |
| 7 | P2 | Свет/тень/силуэт: тень 1024, цветные тени, 2 unshaded-света, outline выбранного, без кастеров у миньонов | `scripts/core/mat_lib.gd`, `scripts/core/env_kit.gd`, `assets/shaders/outline.gdshader` | ≤250 draw calls, 40+ fps в Low, выбор читается в толпе |
| 8 | P2 | Маска «порчи» линий + MultiMesh-трава с двумя дистанциями | `scripts/core/env_kit.gd`, новый mask-ресурс | 6–8 тыс. билбордов, обновление маски <2 мс |

## Как читал

- Общее: `C:\Games\PrimeWorld\ARCHITECTURE.md`, `BUILD_CLIENT_X64.md`, `LICENSE.md`, `MODDING_GUIDE.md`;
  `docs\Prime World Art Tech Specs` (ассеты/анимации).
- Render: `Src\Render\renderer.h`, `smartrenderer.h`, `batch.h/.cpp`, `material.h`, `MaterialSpec.h`,
  `sceneconstants.h`, `ShadowManager.h/.cpp`, `ShadowMap.h`, `LightsManager.h/.cpp`, `light.h`,
  `FullScreenFX.h/.cpp`, `Bloom.h/.cpp`, `DBRender.h`, `DBRenderResources.h`,
  `Shaders\BasicMaterial.hlsl` (формулы света).
- Scene: `Src\Scene\DBScene.h`, `DBSceneBase.h`, `AnimatedSceneComponent.h`, `StaticSceneComponent.h`,
  `AnimGraphController.h`, `AnimGraphBlender.h`, `AnimGraphApplicator.hpp`, `Camera.h`.
- Terrain: `Src\Terrain\Terrain.h`, `TerrainLayerManager.h`, `NatureMapVisual.h`, `DBTerrain.h`,
  `SpeedGrass.h`, `GrassLayersManager.h`.
- GameLogic: `Src\PF_GameLogic\PFRenderInterface.cpp` (RenderMainScene, Render, RenderMainPass*),
  `ObjectsInfo2d.h/.cpp`, `AdventureCameraController.hpp`, `AdventureFlashInterface.h/.cpp`, `DBUnit.h`,
  `DBAbility.h`, `DBTalent.h`, `PFPostFXParams.h`.
- UI: `Src\UI\DBUI.h`, `HealthBar.h/.cpp`, `Window.cpp`, `ImageLabel.cpp`; `Src\UI\Flash` — только
  структура, без разбора плеера.
- Данные (описания, не ассеты): `Data\Heroes\Alchemist\*.xdb`,
  `Data\Items\Talents\Class\Alchemist\Ability_A1.TALENT.xdb`, `Data\UI\Screens\Combat\Combat.xdb`,
  `ObjectsInfo2d\*.xdb`, `Data\UI\FontStyles\A_Wregular.IFNT.xdb`, `Data\UI\Styles\*.MTRL.xdb`,
  `Data\Terrain\Tiles\Bank.TRTI.xdb`, `Data\Effects\_.EFPL.xdb`, `Data\Effects\Shots\Arrow\_A.EFFT.xdb`.
- Samples: `Src\Samples\SimpleGame`, `ResourceSystem` — визуально полезного мало (сеть/ресурсы).
  Дальше: `Render\Shaders\*.hlsl`, `Terrain\TerrainTextureCache.cpp`, `Scene\DiAnGr*`,
  `PF_GameLogic\PFRenderWater.cpp`, `Data\Maps\Multiplayer\MOBA`.
