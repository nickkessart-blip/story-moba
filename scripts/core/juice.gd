extends Node
## Микро-фидбек боя: цифры урона и короткий хитстоп.
## Автолоад: Juice.

var _last_number := 0
var _last_stop := 0
var _stopping := false


func damage_number(pos: Vector3, amount: float, crit: bool) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_number < 55:
		return
	_last_number = now
	var parent := get_tree().current_scene
	if parent == null:
		return
	var label := Label3D.new()
	label.text = ("%d!" if crit else "%d") % int(amount)
	label.font_size = 48
	label.outline_size = 12
	label.pixel_size = 0.0035
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.8, 0.25) if crit else Color(1.0, 1.0, 1.0)
	parent.add_child(label)
	label.global_position = pos

	var tween := parent.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 1.1, 0.55)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.55)
	tween.tween_callback(label.queue_free)


func hitstop() -> void:
	if _stopping:
		return
	var now := Time.get_ticks_msec()
	if now - _last_stop < 140:
		return
	_last_stop = now
	_stopping = true
	Engine.time_scale = 0.3
	await get_tree().create_timer(0.04, true, false, true).timeout
	Engine.time_scale = 1.0
	_stopping = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0
