class_name DebugOverlay
extends CanvasLayer
## Отладочный оверлей + режим бенчмарка.
## F3 — скрыть/показать.
##
## BENCH_SECONDS=12 BENCH_UNITS=40 — раз в 0.25 с печатает FPS/DC/prim/VRAM,
## после BENCH_WARMUP секунд считает отдельную «прогретую» статистику.

var _label: Label
var _panel: Panel
var _timer := 0.0

var _bench_left := -1.0
var _bench_total := 0.0
var _bench_elapsed := 0.0
var _bench_warmup := 4.0
var _samples := 0
var _sum_fps := 0.0
var _min_fps := 999.0
var _sum_dc := 0.0
var _max_dc := 0
var _sum_prim := 0.0
var _max_prim := 0
var _warm_samples := 0
var _warm_sum_fps := 0.0
var _warm_min_fps := 999.0
var _warm_sum_dc := 0.0
var _warm_max_dc := 0


func _ready() -> void:
	layer = 20
	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.position = Vector2(930, 648)
	_panel.size = Vector2(260, 40)
	_panel.add_theme_stylebox_override("panel", UiStyle.panel("debug"))
	add_child(_panel)

	_label = Label.new()
	_label.position = Vector2(7, 4)
	_label.add_theme_font_size_override("font_size", 11)
	UiStyle.apply_label(_label, "caption")
	_panel.add_child(_label)
	_fit_panel()
	if OS.get_environment("HIDE_DEBUG") == "1":
		_label.visible = false
		_panel.visible = false

	var seconds := OS.get_environment("BENCH_SECONDS")
	if seconds != "":
		_bench_total = float(seconds)
		_bench_left = _bench_total
	var warm := OS.get_environment("BENCH_WARMUP")
	if warm != "":
		_bench_warmup = maxf(float(warm), 0.0)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25

	var units := get_tree().get_nodes_in_group("units").size()
	var projectiles := get_tree().get_nodes_in_group("projectiles").size()
	var fps := Engine.get_frames_per_second()
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prim := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	var text := "FPS %d | DC %d | prim %d\nunits %d | proj %d | VRAM %d MB" % [
		fps, dc, prim, units, projectiles, vram
	]
	if Game.net_mode == "client":
		var avg := Net.correction_sum / maxf(float(Net.local_corrections), 1.0)
		text += "\nNET ping %dms snaps %d/s corr %.2f max %.2f" % [
			Net.ping_ms, Net.snapshots_per_sec, avg, Net.correction_max
		]
	elif Game.net_mode == "host":
		text += "\nNET host peers %d snaps %d/s" % [Net.peer_count(), Net.snapshots_sent]
	_label.text = text
	_fit_panel()

	if _bench_left > 0.0:
		_bench_left -= 0.25
		_bench_elapsed += 0.25
		_samples += 1
		_sum_fps += fps
		_sum_dc += dc
		_max_dc = maxi(_max_dc, dc)
		_sum_prim += prim
		_max_prim = maxi(_max_prim, prim)
		_min_fps = minf(_min_fps, float(fps))
		if _bench_elapsed > _bench_warmup:
			_warm_samples += 1
			_warm_sum_fps += fps
			_warm_sum_dc += dc
			_warm_max_dc = maxi(_warm_max_dc, dc)
			_warm_min_fps = minf(_warm_min_fps, float(fps))
		print("BENCH fps=%d dc=%d prim=%d units=%d proj=%d vram=%d" % [
			fps, dc, prim, units, projectiles, vram
		])
		if _bench_left <= 0.0:
			print("BENCH_END samples=%d avg=%.1f min=%d dc_avg=%.1f dc_max=%d prim_avg=%.0f prim_max=%d" % [
				_samples,
				_sum_fps / maxf(float(_samples), 1.0),
				int(_min_fps),
				_sum_dc / maxf(float(_samples), 1.0),
				_max_dc,
				_sum_prim / maxf(float(_samples), 1.0),
				_max_prim,
			])
			var warm_n := maxf(float(_warm_samples), 1.0)
			print("BENCH_WARM samples=%d avg=%.1f min=%d dc_avg=%.1f dc_max=%d" % [
				_warm_samples,
				_warm_sum_fps / warm_n,
				int(_warm_min_fps),
				_warm_sum_dc / warm_n,
				_warm_max_dc,
			])
			get_tree().quit()


func _fit_panel() -> void:
	if _label == null or _panel == null:
		return
	var wanted := _label.get_minimum_size()
	_label.size = wanted
	_panel.size = Vector2(maxf(wanted.x + 14.0, 150.0), maxf(wanted.y + 8.0, 44.0))
	_panel.position = Vector2(1280.0 - 8.0 - _panel.size.x, 720.0 - 8.0 - _panel.size.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		_label.visible = not _label.visible
		_panel.visible = _label.visible
