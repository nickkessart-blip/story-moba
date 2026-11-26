class_name DebugOverlay
extends CanvasLayer
## Отладочный оверлей + режим бенчмарка.
## F3 — скрыть/показать.
##
## BENCH_SECONDS=12 BENCH_UNITS=40 — печатает FPS раз в 0.25 с и выходит.

var _label: Label
var _timer := 0.0

var _bench_left := -1.0
var _samples := 0
var _sum_fps := 0.0
var _min_fps := 999.0


func _ready() -> void:
	layer = 20
	_label = Label.new()
	_label.position = Vector2(1058, 694)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color(0.45, 0.47, 0.5))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_label)
	if OS.get_environment("HIDE_DEBUG") == "1":
		_label.visible = false

	var seconds := OS.get_environment("BENCH_SECONDS")
	if seconds != "":
		_bench_left = float(seconds)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25

	var units := get_tree().get_nodes_in_group("units").size()
	var projectiles := get_tree().get_nodes_in_group("projectiles").size()
	var fps := Engine.get_frames_per_second()
	var text := "FPS %d | units %d | proj %d" % [fps, units, projectiles]
	if Game.net_mode == "client":
		var avg := Net.correction_sum / maxf(float(Net.local_corrections), 1.0)
		text += "\nNET %s ping %dms snaps %d/s corr %.2f max %.2f" % [
			Game.net_mode, Net.ping_ms, Net.snapshots_per_sec, avg, Net.correction_max
		]
	elif Game.net_mode == "host":
		text += "\nNET host peers %d snaps %d/s" % [Net.peer_count(), Net.snapshots_sent]
	_label.text = text

	if _bench_left > 0.0:
		_bench_left -= 0.25
		_samples += 1
		_sum_fps += fps
		_min_fps = minf(_min_fps, float(fps))
		print("BENCH fps=%d units=%d proj=%d" % [fps, units, projectiles])
		if _bench_left <= 0.0:
			print("BENCH_END samples=%d avg=%.1f min=%d" % [
				_samples, _sum_fps / maxf(float(_samples), 1.0), int(_min_fps)
			])
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		_label.visible = not _label.visible
