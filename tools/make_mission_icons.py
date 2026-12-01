"""Compose 13 mission-card icons from Kenney isometric miniatures (CC0)."""
import os

from PIL import Image

HOME = os.path.expanduser("~")
ASSETS = os.path.join(HOME, "Desktop", "assets")
BASE = os.path.join(ASSETS, "kenney_isometric-miniature-bases", "Isometric")
DUNGEON = os.path.join(ASSETS, "kenney_isometric-miniature-dungeon", "Isometric")
FARM = os.path.join(ASSETS, "kenney_isometric-miniature-farm", "Isometric")
LIBRARY = os.path.join(ASSETS, "kenney_isometric-miniature-library", "Isometric")
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "missions")

# id -> (base sprite, object folder, object sprite)
MAP = {
    "prologue": ("base_stone_flat", DUNGEON, "barrel"),
    "tutorial": ("base_grass_flat", DUNGEON, "tableRoundItemsChairs"),
    "defense": ("base_stone_flat", DUNGEON, "barrelsStacked"),
    "escort": ("base_wood_flat", DUNGEON, "woodenCrates"),
    "siege": ("base_grass_flat", DUNGEON, "woodenCrate"),
    "warden": ("base_stone_flat", DUNGEON, "stoneColumn"),
    "oracle": ("base_wood_flat", LIBRARY, "bookcaseBooks"),
    "ritual": ("base_wood_flat", LIBRARY, "bookcaseDestroyed"),
    "colossus": ("base_snow_flat", DUNGEON, "stoneTile"),
    "catacombs": ("base_stone_flat", DUNGEON, "chestClosed"),
    "sunken_cave": ("base_stone_flat", DUNGEON, "stoneUneven"),
    "ash_village": ("base_grass_flat", FARM, "hayBales"),
    "citadel": ("base_stone_flat", DUNGEON, "stoneWallWindow"),
}


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for mission, (base_name, folder, obj_name) in MAP.items():
        base = Image.open(os.path.join(BASE, base_name + "_S.png")).convert("RGBA")
        obj = Image.open(os.path.join(folder, obj_name + "_S.png")).convert("RGBA")
        base.alpha_composite(obj)
        # Нижняя часть спрайта: плитка + объект.
        icon = base.crop((0, 240, 256, 512))
        bbox = icon.getbbox()
        if bbox:
            icon = icon.crop(bbox)
        side = max(icon.width, icon.height) + 12
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.alpha_composite(icon, ((side - icon.width) // 2, (side - icon.height) // 2))
        canvas.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT, mission + ".png"))
        print("mission icon", mission)


if __name__ == "__main__":
    main()
