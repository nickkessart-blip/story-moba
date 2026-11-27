extends Node3D
## Лёгкое «дыхание» NPC: покачивание и микро-подъём. Без анимаций и скелета.

@export var sway := 0.055
@export var speed := 0.55
@export var bob := 0.012

var _t := 0.0
var _base_y := 0.0


func _ready() -> void:
	_base_y = position.y
	_t = fmod(float(get_instance_id() % 1000) * 0.31, TAU)


func _process(delta: float) -> void:
	_t += delta * speed
	rotation.y = sin(_t) * sway
	position.y = _base_y + sin(_t * 2.1) * bob
