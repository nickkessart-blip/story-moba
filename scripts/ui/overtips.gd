class_name Overtips
extends Control
## Один экранный слой на все овертипы: HP + щит, уровень/имя у героев и боссов.
## Бары не живут в 3D: юнит даёт только мировую точку, данные — HudModel.
## Нод на юнит нет, лимит 64 бара, координаты прибиты к пикселям.

const MAX_BARS := 64
const ACTIVE_META := "overtips_active"

const COL_BACK := Color(0.015, 0.02, 0.028, 0.86)
const COL_BORDER := Color(0.02, 0.03, 0.045, 0.95)
const COL_ALLY := Color(0.30, 0.78, 0.54, 0.96)
const COL_ENEMY := Color(0.92, 0.30, 0.24, 0.96)
const COL_BOSS := Color(0.96, 0.55, 0.20, 0.98)
const COL_SHIELD := Color(0.52, 0.86, 1.0, 0.96)
const COL_TEXT := Color(0.94, 0.95, 0.97, 1.0)
const COL_TEXT_OUT := Color(0.01, 0.015, 0.025, 0.95)
const COL_SELECT := Color(1.0, 0.80, 0.30, 0.98)
const COL_MAX_TICK := Color(0.95, 0.97, 1.0, 0.60)

var model: HudModel
var player: Unit
var max_bars := MAX_BARS

## Для QA/скриншотов: сколько баров реально нарисовано в последнем расчёте.
var last_bar_count := 0
var last_candidate_count := 0
var last_culled_behind := 0
var last_visible_ids: Dictionary = {}

var _bars: Array = []
var _local_team := 0
var _cache_frame := -1
var _font: Font


static func is_enabled() -> bool:
	return OS.get_environment("OVERTIPS_OFF") != "1"


static func is_active() -> bool:
	return bool(Engine.get_meta(ACTIVE_META, false))


static func set_active(value: bool) -> void:
	Engine.set_meta(ACTIVE_META, value)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font

	if model == null:
		model = HudModel.new()
		model.name = "HudModel"
		add_child(model)
	if not model.changed.is_connected(_on_model_changed):
		model.changed.connect(_on_model_changed)

	if not is_enabled():
		visible = false
		return

	set_active(true)
	_hide_3d_bars()
	queue_redraw()


func _exit_tree() -> void:
	if is_active():
		set_active(false)
		_restore_3d_bars()


func _process(_delta: float) -> void:
	if not visible or not is_enabled():
		return
	_refresh_bars()
	# Камера/юниты двигаются каждый кадр — перерисовка нужна, данные уже из модели.
	queue_redraw()


func _draw() -> void:
	if not is_enabled() or model == null:
		return
	if _cache_frame != Engine.get_process_frames():
		_refresh_bars()
	for bar in _bars:
		_draw_bar(bar, _local_team)


func _on_model_changed(_unit_id: int) -> void:
	_cache_frame = -1


func _hide_3d_bars() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("units"):
		if n.has_method("set_3d_bar_hidden"):
			n.set_3d_bar_hidden(true)


func _restore_3d_bars() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("units"):
		if n.has_method("set_3d_bar_hidden"):
			n.set_3d_bar_hidden(false)


func _refresh_bars() -> void:
	_cache_frame = Engine.get_process_frames()
	_bars.clear()
	last_bar_count = 0
	last_candidate_count = 0
	last_culled_behind = 0
	last_visible_ids.clear()
	if model == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var view := size
	if view.x <= 0.0 or view.y <= 0.0:
		view = get_viewport_rect().size

	_local_team = 0
	var selected: Unit = null
	if player != null and is_instance_valid(player):
		_local_team = player.team
		var target = player.target
		if target != null and is_instance_valid(target) and target is Unit:
			selected = target as Unit

	var candidates: Array = []
	for id in model.units:
		var info: Dictionary = model.units[id]
		if not bool(info.get("alive", false)):
			continue
		var u := model.unit_ref(id)
		if u == null or not u.is_visible_in_tree() or u.is_queued_for_deletion():
			continue

		var is_hero := bool(info.get("is_hero", false))
		var is_boss := bool(info.get("is_boss", false))
		var is_structure := bool(info.get("is_structure", false))
		var is_selected := selected != null and selected == u
		var hp := float(info.get("hp", 0.0))
		var max_hp := float(info.get("max_hp", 1.0))
		var shield := float(info.get("shield", 0.0))
		var damaged := hp + shield < max_hp - 0.01
		if not (is_hero or is_boss or is_structure or is_selected or damaged):
			continue

		var world := u.global_position + Vector3(0.0, u.body_height + u.hover_height + 0.55, 0.0)
		if cam.is_position_behind(world):
			last_culled_behind += 1
			continue

		var screen := cam.unproject_position(world)
		var compact := not (is_hero or is_boss or is_structure)
		var w := 32.0
		var h := 4.0
		if is_hero:
			w = 74.0
			h = 7.0
		elif is_boss:
			w = 102.0
			h = 9.0
		elif is_structure:
			w = 60.0
			h = 6.0
		var sx := roundf(screen.x - w * 0.5)
		var sy := roundf(screen.y)
		if sx < -w - 8.0 or sx > view.x + 8.0 or sy < -12.0 or sy > view.y + 12.0:
			continue

		var ratio := hp / maxf(max_hp, 1.0)
		var priority := 100.0 + (1.0 - clampf(ratio, 0.0, 1.0)) * 50.0
		if is_hero:
			priority += 600.0
		if is_boss:
			priority += 700.0
		if is_structure:
			priority += 300.0
		if is_selected:
			priority += 1000.0
		if int(info.get("team", 0)) != _local_team:
			priority += 10.0

		candidates.append({
			"id": id,
			"info": info,
			"pos": Vector2(sx, sy),
			"w": w,
			"h": h,
			"compact": compact,
			"selected": is_selected,
			"priority": priority,
			"depth": cam.global_position.distance_squared_to(world),
		})

	last_candidate_count = candidates.size()
	if candidates.size() > max_bars:
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["priority"]) > float(b["priority"])
		)
		candidates.resize(max_bars)
	# Ближние рисуются последними — они перекрывают дальние.
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["depth"]) > float(b["depth"])
	)
	_bars = candidates
	for bar in _bars:
		last_visible_ids[int(bar["id"])] = true
	last_bar_count = _bars.size()


func _draw_bar(bar: Dictionary, local_team: int) -> void:
	var info: Dictionary = bar["info"]
	var pos: Vector2 = bar["pos"]
	var w: float = bar["w"]
	var h: float = bar["h"]
	var sx := int(pos.x)
	var sy := int(pos.y)
	var is_hero := bool(info.get("is_hero", false))
	var is_boss := bool(info.get("is_boss", false))
	var is_structure := bool(info.get("is_structure", false))
	var is_selected := bool(bar.get("selected", false))
	var hp := maxf(float(info.get("hp", 0.0)), 0.0)
	var max_hp := maxf(float(info.get("max_hp", 1.0)), 1.0)
	var shield := maxf(float(info.get("shield", 0.0)), 0.0)
	var total := maxf(max_hp, hp + shield)
	if total <= 0.0:
		return

	var team := int(info.get("team", 0))
	var fill_col := COL_ALLY
	if is_boss:
		fill_col = COL_BOSS
	elif team != local_team:
		fill_col = COL_ENEMY

	draw_rect(Rect2(sx, sy, w, h), COL_BACK, true)
	if is_selected:
		draw_rect(Rect2(sx - 2, sy - 2, w + 4, h + 4), COL_SELECT, false, 2.0)
	draw_rect(Rect2(sx, sy, w, h), COL_BORDER, false, 1.0)

	var inner_w := maxf(w - 2.0, 1.0)
	var inner_h := maxf(h - 2.0, 1.0)
	var hp_px := int(roundf(inner_w * hp / total))
	var shield_px := int(roundf(inner_w * shield / total))
	if hp_px > 0:
		draw_rect(Rect2(sx + 1, sy + 1, hp_px, inner_h), fill_col, true)
	if shield_px > 0:
		draw_rect(Rect2(sx + 1 + hp_px, sy + 1, shield_px, inner_h), COL_SHIELD, true)
	# Щит «за максимумом»: тонкая риска на границе обычного HP.
	if hp + shield > max_hp + 0.01:
		var mark_x := sx + 1 + int(roundf(inner_w * max_hp / total))
		draw_rect(Rect2(mark_x, sy + 1, 1, inner_h), COL_MAX_TICK, true)

	if bar["compact"]:
		return
	if sy < 14:
		return
	var text := ""
	var font_size := 10
	if is_boss:
		text = str(info.get("display_name", "")).to_upper()
		if text == "":
			text = "БОСС"
		font_size = 11
	elif is_hero:
		var name := str(info.get("display_name", ""))
		text = "Lv%d" % int(info.get("level", 1))
		if name != "":
			text += " " + name
		font_size = 10
	elif is_structure:
		text = ""
	if text == "":
		return
	var baseline := float(sy - 4)
	var text_col := COL_TEXT
	if is_selected:
		text_col = COL_SELECT
	draw_string_outline(_font, Vector2(sx, baseline), text, HORIZONTAL_ALIGNMENT_CENTER,
		w, font_size, 3, COL_TEXT_OUT)
	draw_string(_font, Vector2(sx, baseline), text, HORIZONTAL_ALIGNMENT_CENTER,
		w, font_size, text_col)
