# Кэнта на CC0-базе: результат пилота

Дата: 30.11.2026. Проверено в движке, не «на глаз по рендеру»: `tests/hero_avatar_check.tscn`
и реальная миссия `prologue` (`CAPTURE`, 1280×720).

## Вердикт

**Лучше пилота.** CC0-вариант читается человеком: капюшон, куртка, ремни, браслеты, сапоги,
плащ-шарф, катана, скелетная анимация. Пилот `kenta_parts.bbmodel` — набор сегментов
с прямоугольными руками/ногами и «PS1-лицом».

Цена: **26 982 tri / 10 surfaces** против 4 400 tri / 14 draw у пилота и **−5 fps**
в стресс-тесте 51 юнит (42.3 против 47.5). Для 2 героев это приемлемо на текущем этапе,
но перед раскаткой на 6+ героев нужна оптимизация.

Скриншоты: `kenta_cc0_hero.png`, `kenta_cc0_sheet.png`, `kenta_cc0_game.png`,
сравнение `compare/kenta_cc0_vs_pilot.png`.

## Что взято

| Слой | Источник | Лицензия | Файл в проекте |
|---|---|---|---|
| Тело/одежда | Quaternius Modular Character Outfits — Male_Ranger | CC0 1.0 | `assets_src/thirdparty/quaternius/outfits/kenta_body.gltf` + `Male_Ranger.bin` |
| Риг | Quaternius Universal (UE-имена, 65 костей) | CC0 1.0 | внутри glTF |
| Анимации | Quaternius Universal Animation Library 1 | CC0 1.0 | `assets_src/thirdparty/quaternius/anim/ual1.glb` |
| Оружие | KayKit Fantasy Weapons Bits — sword_E | CC0 1.0 | `assets_src/thirdparty/kaykit/weapons/sword_E.gltf` |
| Палитра | наша перекраска атласа | — | `assets_src/textures/heroes/kenta_ranger_atlas.png` |
| Кожа | Quaternius Regular Male, downscale | CC0 1.0 | `assets_src/textures/heroes/kenta_skin.png` |
| Шарф, глаза | процедурные меши `hero_avatar.gd` | — | код |

Атрибуция: `docs/models/REFERENCES.md`, обзор паков — `docs/ASSET_LIBRARY.md`.

## Пайплайн

1. `tools/quaternius/strip_gltf_textures.py` — копия `Male_Ranger.gltf` без 4K normal/ORM/basecolor.
   Геометрия, скин и имена материалов сохраняются; текстуры заменяются нашими.
2. `tools/quaternius/repaint_ranger.py` — перекраска атласа: зелёная ткань → графит с
   фиолетовым оттенком, кожаные ремни → тёмно-коричневый, сталь → холодная; 1024×1024.
   Кожа — 512×512.
3. `HeroAvatar` (`scripts/units/hero_avatar.gd`):
   - инстанс glTF, масштаб по AABB до 1.8 м (локальный AABB, не мировой);
   - `AnimationPlayer` из UAL1 пересаживается в корень модели, `root_node = ".."`,
     имена клипов: `Idle`, `Walk`, `Jog_Fwd`, `Sword_Attack`, `Death01`;
   - материалы → `Cel.material(...)` + `Cel.outlined(...)`, альбедо из нашего атласа/кожи;
   - катана — `BoneAttachment3D` на `hand_r`, шарф — в пространстве модели, глаза — на кость `Head`;
   - состояние читается из `Unit`: скорость → Idle/Walk/Jog, `_attack_active` → Sword_Attack,
     смерть → Death01.
4. `unit_silhouette.build_hero` для `skin_index == 0` и героя из `HeroAvatar.OUTFITS`
   возвращает аватар; иначе работает старый parts/BB-пайплайн. `CC0_OFF=1` принудительно
   включает старый путь для сравнения.

## Замеры

| Метрика | Пилот parts | CC0 Kenta |
|---|---:|---:|
| Tris | 4 400 | 26 982 |
| Surfaces / draw | 14 | 10 (+10 outline, +1 шарф, +2 глаза) |
| Кости | Node3D-пивоты | 65 (UE-риг) |
| Рост | 1.84 м | 1.87 → 1.80 м (scale 0.963) |
| Холодная сборка | 0.55–0.73 с | 42 мс в тестовом процессе (stripped, 1K текстуры; `AVATAR_DEBUG=1`) |
| Анимации | процедурные пивоты | UAL1: 43 клипа, без ретаргета |
| 51 юнит, High, 1280×720 | 47.5 fps, DC 332, prim 107k | 42.3 fps, DC 356, prim 147k |

Стресс-тест: `BENCH_UNITS=40 BENCH_SECONDS=8 BENCH_WARMUP=3 HERO=kenta`, один и тот же
билд, разница только `CC0_OFF=1`. В обычной миссии (11 юнитов) — 63 fps, DC 142.

## Что ещё не готово

- **Трисы/дрова.** 27k на героя и 10 surfaces — много для 6 героев. Нужно слить меши по
  материалам (2 материала → ~2 draw) и/или decimate; цель ≤15k tri и ≤6 draw на героя.
- **Лицо.** Под капюшоном тёмное пятно и две жёлтые плашки-глаза; крупным планом это
  схематично. Для игры на 720p читается, для портретов — нет.
- **Шарф.** Процедурная плоская лента, без физики; в бою не реагирует на скорость.
- **Оружие.** Катана висит в `hand_r` в позе Idle остриём вперёд; для удара/бега нужен
  отдельный оффсет или клип с оружием.
- **Скины 1/2** Кэнты по-прежнему на старом пайплайне.
- **Портреты/UI** используют процедурную модель; для меню нужен рендер нового аватара.
- **Сеть/кооп**: аватар — визуальный слой, `Unit`/Net не менялись.

## Раскатка (предложение)

1. **Кэнта** — сделано (стандартный скин). Добить оффсет катаны и портрет.
2. **Рин** — Female_Ranger + лук KayKit (или будущая винтовка), палитра алый/графит.
3. **Мира** — Female_Peasant + посох/камертон, светлая палитра.
4. **Гром** — Male_Peasant + молот KayKit, тяжёлая фигура (scale X 1.1).
5. **Тень** — Male_Ranger без капюшона/с другим шарфом + шпага.
6. **Атлас** — остаётся големом; CC0 не нужен.

Перед раскаткой: слить меши по материалам и сделать общий `HeroAvatarConfig` (outfit,
atlas, weapon, palette, mask/scarf), чтобы 6 героев не копировали код.

## Воспроизведение

```powershell
$G='C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
& $G --headless --import --path .
& $G --audio-driver Dummy --path . res://tests/hero_avatar_check.tscn
$env:MISSION='prologue'; $env:HERO='kenta'; $env:NO_INTRO='1'; $env:CAPTURE='...png'
& $G --audio-driver Dummy --path . res://main.tscn
```

Исходные паки (CC0) лежат вне репозитория: `Downloads\Universal Base Characters[Standard].zip`,
`Modular Character Outfits - Fantasy[Standard].zip`, `Universal Animation Library[Standard].zip`,
`Desktop\assets\KayKit_FantasyWeaponsBits_1.0_FREE`. В репо — только нужные файлы.
