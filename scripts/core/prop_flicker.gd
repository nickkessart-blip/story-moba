class_name PropFlicker
extends Node3D
## Мерцание факела/костра: свет + эмиссивные сферы пламени.
## Один узел на огонь, расчёт дешёвый и детерминированный (без физики).

var light: OmniLight3D
var flames: Array[Node3D] = []
var base_energy := 1.0
var base_scales: Array[Vector3] = []
var phase := 0.0
var speed := 1.0
var amplitude := 0.16


func _ready() -> void:
	phase = fmod(float(get_instance_id() % 1000) * 0.617, TAU)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 * speed + phase
	var n := sin(t * 6.7) * 0.5 + sin(t * 11.3 + 1.7) * 0.3 + sin(t * 2.9 + 0.4) * 0.2
	if light != null and is_instance_valid(light):
		light.light_energy = base_energy * (1.0 + n * amplitude)
	for i in flames.size():
		var f := flames[i]
		if f == null or not is_instance_valid(f):
			continue
		var base: Vector3 = base_scales[i]
		var s := 1.0 + n * 0.12
		f.scale = Vector3(base.x * s, base.y * (1.0 + n * 0.22), base.z * s)
