# Blockbench-модели: пайплайн

Пропсы и оружие делаются в Blockbench (headless MCP `bbmodel`) и лежат в
`assets_src/models/**/*.bbmodel`. В игру они попадают без glTF: загрузчик
`scripts/core/bbmodel.gd` читает `.bbmodel` напрямую (кубы, меши, группы,
UV, встроенные PNG), собирает один `ArrayMesh` с сабмешами по текстурам и
вешает cel-материалы `Cel.textured()` (шейдер `cel_bb.gdshader`, двусторонний —
меши Blockbench часто бывают незамкнутыми оболочками).

Актуальный список моделей и статусов — `docs/models/INVENTORY.md`.
Сравнение «код vs Blockbench» — `docs/models/PIPELINE.md`.

## Правила модели

- 16 units = 1 m, origin внизу, смотрит в −Z (Godot forward).
- Формат `free`, разрешение проекта 128×128, `box_uv: true`.
- Формы: `beveled_cuboid`, `cylinder` (12–24 стороны), `sphere`, `torus`
  вместо голых кубов; фаски 0.4–1.2 u.
- Текстуры CC0 из `assets_src/textures/cc0/`, `wrap_mode: repeat`,
  emissive-детали — `render_mode: emissive`.
- Бюджет: пропс 3–8k tris, оружие 2–4k tris.

## Проверка

```
# структура и валидация
node tools/bbmcp.mjs call bbmodel_info '{"file":"props/shrine_lantern.bbmodel"}'
node tools/bbmcp.mjs call bbmodel_validate '{"file":"props/shrine_lantern.bbmodel"}'

# рендеры Blockbench
# bbmodel_contact_sheet + bbmodel_render → docs/models/*_sheet.png, *_hero.png

# загрузка в Godot
godot --headless --path . res://tests/bbmodel_check.tscn

# QA геометрии: открытые оболочки, вывернутые грани, отключённые лица
python tools/bb_audit.py
python tools/bb_audit.py props/shrine_lantern.bbmodel --allow-open

# витрина в движке (cel-шейдер, камера игры)
$env:BB_SHOWCASE="res://assets_src/models/props/shrine_lantern.bbmodel,res://assets_src/models/props/escort_cart.bbmodel"
$env:BB_VIEW="three_quarter"   # three_quarter | top | side | front
$env:BB_LABELS="1"             # подписи над моделями
$env:CAPTURE="$env:TEMP\showcase.png"
godot --path . res://tests/model_showcase.tscn
```

Псевдо-пути для сравнения с кодом: `code:barrel`, `code:crate`, `code:tent`,
`code:hero`, `code:caretaker`.

## Герои из частей (`load_parts`)

`BBModel.load_parts(path)` сохраняет иерархию групп: каждая группа — `Node3D`
с её origin/rotation, геометрия — `MeshInstance3D` внутри. Если группы названы
как пивоты рига (`BodyPivot`, `ArmL`, `ArmR`, `ElbowL`, `LegL`, `KneeL`, `FootL`,
`CloakPivot`, `WeaponR`), модель можно анимировать существующим кодом без скинов.
Конвенции и координаты — `docs/models/HERO_REFS.md`. Пилот: `heroes/kenta_parts.bbmodel`.

## Где используется

| Модель | В игре |
|---|---|
| `props/shrine_lantern.bbmodel` | лагерь, `EnvKit._bb_prop` |
| `props/escort_cart.bbmodel` | миссия «Эскорт», `EscortUnit` |
| `weapons/atlas_greatsword.bbmodel` | Атлас, скин 1 |
| `weapons/atlas_maul.bbmodel` | Атлас, скин 2 |

Референсы и лицензии — `docs/models/REFERENCES.md`.
