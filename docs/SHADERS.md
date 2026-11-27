# Шейдеры и эффекты

Все шейдеры оригинальные, написаны под **GL Compatibility** и GT 620M: без
depth-текстуры, screen-space эффектов, SSAO/SSR и тяжёлой постобработки.
Референсы — только для приёмов и настроения, код не копировался.

## Базовый cel

`assets/shaders/cel.gdshader` + `Cel.material(...)`:

- unshaded, 2–3 жёсткие полосы света, холодная тень / тёплый блик;
- трипланарная текстура в **object-space** для юнитов (не «плывёт» при движении)
  и в world-space для статичного окружения;
- UV-режим с `uv_tiles` для земли/дорог/площади — 1 выборка вместо 3;
- rim, ручной туман, точечный свет костра/алтаря.

## Вода

`assets/shaders/water.gdshader`, `Cel.water(...)`, `WaterBody.create(...)`.

- три несинхронные волны → 4 toon-полосы глубины;
- handpainted мазки из `cel_stone.png`, медленно плывущие по UV;
- пена на гребнях и по UV-кромке (работает для диска и плоскости);
- прозрачность, без отражений и depth-текстуры.
- Стоимость: 1 draw call на водоём, 1 прозрачный слой fill rate.

Идеи: [Stylized Toon Water](https://godotshaders.com/shader/stylized-toon-water/),
[Stylized Water (Compatibility)](https://gameidea.org/assets/godot-stylized-water-shader/).

## Трава и листва

`assets/shaders/foliage.gdshader`, `Cel.foliage(...)`.

- ветер в вершинном шейдере: фаза от `NODE_POSITION_WORLD`, порывы, наклон;
- UV.y = 0 у корня, 1 у кончика; MULTIMESH-цвет инстанса через `COLOR`;
- те же 3 полосы света, что и в cel; нормаль мягко тянется к небу;
- опциональная alpha-scissor текстура для листовых карточек.
- Стоимость: весь газон/листва — 1 draw call на MultiMesh.

Идеи: [Stylized Multimesh Grass](https://godotshaders.com/shader/stylized-multimesh-grass-shader/),
[Full-Geometry Grass in Godot](https://hexaquo.at/pages/grass-rendering-series-part-2-full-geometry-grass-in-godot/).

## Контур

`assets/shaders/outline.gdshader` — inverted hull (`cull_front`, рост по нормали).
Применяется к героям (13–15 мешей) и боссам/Колоссу; даёт тёмный «тушевой» край.
Стоимость: +1 draw call на обведённый меш; крипы/башни не обводятся, чтобы не
раздувать стресс-тест.

## Растворение смерти

`assets/shaders/dissolve.gdshader` — шумовая маска + тлеющая кромка, `discard`.
Заменил плоский alpha-материал смерти: юнит рассыпается пеплом, без сортировки
прозрачности.

## UI-арт

`assets/shaders/ui_paint.gdshader` — мягкая постеризация по яркости, холодные тени/
тёплые блики и бумажное зерно для key art меню и выбора миссий. Текст и иконки не
затрагиваются.

## Магия и энергия

`assets/shaders/magic.gdshader`, `Cel.magic(...)`.

- две встречные волны по UV, квантование в 5 полос, пульс;
- аддитивный блендинг, без глубины;
- `ring > 0` превращает заливку в кольцо (порталы, рунные круги, алтари);
- 1 draw call на эффект, без частиц.

## Где что используется

| Шейдер | Объекты |
|---|---|
| `cel.gdshader` | герои, крипы, боссы, башни, окружение, снаряды, сундуки/сферы |
| `water.gdshader` | пруды в лагере/руинах/арене |
| `foliage.gdshader` | трава, кусты, кроны деревьев |
| `magic.gdshader` | портал/алтарь/рунный круг, кольца энергии, руны сундуков |
| `outline.gdshader` | герои, боссы, Колосс |
| `dissolve.gdshader` | смерть всех юнитов |
| `ui_paint.gdshader` | key art меню/выбора миссий |

## Бюджеты

- ≤250 draw calls, ≤100k трис, VRAM 22–25 МБ на стресс-тесте.
- Вода и магия — прозрачные: включать точечно, не заливать пол-экрана.
- На Low-пресете вода остаётся (это 1–2 draw call), частицы уже режутся
  настройкой `Settings.particles`.
