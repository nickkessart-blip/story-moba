class_name HeroDef
extends Resource
## Описание героя. Один .tres на героя — это и есть весь контент-пайплайн.

@export var id: StringName = &"hero"
@export var display_name: String = "Hero"
@export var max_hp: float = 600.0
@export var max_mana: float = 300.0
@export var move_speed: float = 5.5
@export var attack_range: float = 5.0
@export var attack_damage: float = 22.0
@export var attack_interval: float = 0.9
@export var body_color: Color = Color(0.3, 0.6, 1.0)
@export var ranged: bool = true
@export var abilities: Array[AbilityDef] = []
