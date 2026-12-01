class_name ItemDef
extends Resource

enum Slot { WEAPON, ARMOR, TRINKET }
enum Rarity { COMMON, MAGIC, RARE, EPIC }
enum Kind { GEAR, CONSUMABLE, MATERIAL }

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var slot: Slot = Slot.WEAPON
@export var kind: Kind = Kind.GEAR
@export var rarity: Rarity = Rarity.COMMON
@export var damage: float = 1.0
@export var hp: float = 0.0
@export var cooldown: float = 1.0
@export var heal: float = 1.0
@export var icon_path: String = ""
@export var price: int = 25
@export var stackable := false
@export var max_stack := 1
@export var heal_percent := 0.0
@export var mana_restore := 0.0
@export var area_damage := 0.0
@export var area_radius := 0.0
