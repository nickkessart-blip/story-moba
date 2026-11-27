# Kenta authoring trail

Final artifact: `assets_src/models/heroes/kenta_parts.bbmodel` (the source of truth).
These scripts are the authoring trail, not runtime code. Run from the project root.

1. `gen_kenta_atlas.py assets_src/models/_tmp_kenta/kenta_atlas.png` — painted
   512 atlas from CC0 `leather_008` / `wood_wood099`, gradients and brushwork.
2. `gen_kenta_ops.py` — writes loft/ops JSON for the base body, clothing, head,
   scarf cape, katana and kunai (`assets_src/models/_tmp_kenta/`).
3. The ops were applied through the Blockbench MCP (`bbmodel_create`,
   `bbmodel_add_texture`, `bbmodel_edit` in three batches). The atlas is embedded,
   so the PNG and the temp folder are not needed by the runtime.
4. `fix_kenta_parts.py` — repairs the five thin plates whose side faces the
   generic auto-orient had flipped; rebuilds the kunai blades as closed prisms.
5. `polish_kenta_parts.py` ... `polish8_face.py` — engine-render-driven polish:
   katana rig rotation, mask/eye/brow scale, cape width/material, chest cleanup,
   rounded arms, short sleeves, face fringe. Apply in numbered order.

Final checks:

```powershell
python tools/bb_audit.py assets_src/models/heroes/kenta_parts.bbmodel
$env:CAPTURE_DIR="$env:TEMP\kenta_shots"
godot --audio-driver Dummy --path . res://tests/hero_parts_check.tscn
```

`bb_audit` must print `ok` at 3174 tris. `hero_parts_check` prints the 14 pivots
and `hand_in_weapon=true` for the A/B/C poses, then saves the render frames.
