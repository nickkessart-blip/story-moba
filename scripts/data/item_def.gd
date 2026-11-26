class_name ItemDef
extends Resource

enum Slot { WEAPON, ARMOR, TRINKET }

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var slot: Slot = Slot.WEAPON
@export var damage: float = 1.0
@export var hp: float = 0.0
@export var cooldown: float = 1.0
@export var heal: float = 1.0
