class_name AbilityDef
extends Resource
## Данные способности. Никакой логики — только описание.
## Создавать в редакторе как .tres или кодом через Catalog.

enum CastType { PROJECTILE, GROUND_AOE, DASH, SELF, TEAM_HEAL }

@export var id: StringName = &"ability"
@export var display_name: String = "Ability"
@export var key_hint: String = "Q"
@export var cast_type: CastType = CastType.PROJECTILE
@export var cooldown: float = 6.0
@export var mana_cost: float = 25.0
@export var cast_range: float = 9.0
@export var damage: float = 40.0
@export var radius: float = 2.5
@export var projectile_speed: float = 18.0
@export var color: Color = Color(0.4, 0.8, 1.0)
@export var unlock_level: int = 1
