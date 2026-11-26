class_name CameraRig
extends Camera3D
## Фиксированный MOBA-угол, камера плавно следует за целью.

var target: Node3D
var offset := Vector3(0.0, 10.0, 7.0)


func _ready() -> void:
	current = true
	projection = Camera3D.PROJECTION_PERSPECTIVE
	fov = 40.0
	rotation_degrees = Vector3(-52.0, 0.0, 0.0)
	if target:
		global_position = target.global_position + offset


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var want := target.global_position + offset
	global_position = global_position.lerp(want, clampf(delta * 8.0, 0.0, 1.0))
