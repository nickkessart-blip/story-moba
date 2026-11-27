# Kenta authoring trail

Final artifact: `assets_src/models/heroes/kenta_parts.bbmodel` (source of truth).

## Canonical generator (beauty-pass)

`gen_kenta_parts.py` writes the whole `.bbmodel` directly — groups, 97 mesh
elements, embedded 512 atlas — so the model can be regenerated without
Blockbench/MCP. It builds:

- smooth 8–12-gon lofts for torso, head, sleeves, forearms, thighs and shins;
- continuous clothing shells (jacket + hem, full sleeves, full hakama,
  volumetric scarf collar, one-piece back cape);
- a curved 1+2 mask, eyes with sclera/iris, brows, nose bridge, 12 hair
  strands and a bun;
- katana + kunai, with flat shading only on metal/straps.

`gen_kenta_atlas.py` paints the 512 atlas: soft gradients, woven seams, worn
edges, graphite/khaki/leather/steel plus navy and rust accents.

Run from the project root:

```powershell
python tools/kenta_pipeline/gen_kenta_parts.py
python tools/bb_audit.py assets_src/models/heroes/kenta_parts.bbmodel
# -> ok, tris=4402, meshes=97

$env:CAPTURE_DIR="$env:TEMP\kenta_release"
godot --audio-driver Dummy --path . res://tests/hero_parts_check.tscn
# -> tris=4398, surfaces=14, hand_in_weapon=true

python tools/kenta_pipeline/compose_kenta_sheet.py "$env:TEMP\kenta_release" docs/models
powershell -ExecutionPolicy Bypass -File tools/kenta_pipeline/capture.ps1 -Delay 2.5
```

## Historical trail

`gen_kenta_ops.py`, `fix_kenta_parts.py` and `polish_kenta_parts.py` …
`polish8_face.py` are the original MCP-driven authoring trail. They document
how the pilot was built, but they are no longer needed to reproduce the final
asset; running them on the new file would overwrite it. The current model is
the output of `gen_kenta_parts.py` only.
