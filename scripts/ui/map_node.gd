class_name MapNode
extends Button
## Узел интерактивной карты миссий: иконка, подпись, кольцо состояния.

signal chosen(mission_id: String)
signal focused(mission_id: String)

const RING := 27.0
const ICON_SIZE := 40.0
const NODE_SIZE := Vector2(108, 86)
const SHORT := {
	"prologue": "Прорыв", "tutorial": "Обучение", "defense": "Оборона",
	"escort": "Эскорт", "siege": "Осада", "warden": "Страж",
	"oracle": "Оракул", "ritual": "Ритуал", "colossus": "Колосс",
	"catacombs": "Катакомбы", "sunken_cave": "Пещера",
	"ash_village": "Деревня", "citadel": "Цитадель",
}

var mission_id := ""
var completed := false
var is_selected := false
var marker := ""
var marker_color := Color.WHITE
var _base_tip := ""
var _hover := false
var _icon: TextureRect
var _name: Label
var _check: Label
var _pulse := 0.0


func setup(id: String, icon: Texture2D, done: bool, selected: bool) -> void:
	mission_id = id
	completed = done
	is_selected = selected
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = NODE_SIZE
	size = NODE_SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_STOP

	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture = icon
	_icon.position = Vector2(NODE_SIZE.x * 0.5 - ICON_SIZE * 0.5, 36.0 - ICON_SIZE * 0.5)
	_icon.size = Vector2(ICON_SIZE, ICON_SIZE)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_name = Label.new()
	_name.text = String(SHORT.get(id, Catalog.mission_title(id)))
	_name.position = Vector2(-14, 64)
	_name.size = Vector2(NODE_SIZE.x + 28, 20)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 11)
	_name.add_theme_color_override("font_color", Color(0.94, 0.90, 0.80, 0.95))
	_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_name.add_theme_constant_override("shadow_offset_x", 1)
	_name.add_theme_constant_override("shadow_offset_y", 1)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)

	_check = Label.new()
	_check.text = "✓"
	_check.position = Vector2(NODE_SIZE.x * 0.5 + 10, 10)
	_check.add_theme_font_size_override("font_size", 16)
	_check.add_theme_color_override("font_color", Color(0.55, 0.92, 0.58))
	_check.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_check.visible = completed
	_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_check)

	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw()
		focused.emit(mission_id)
	)
	mouse_exited.connect(func() -> void:
		_hover = false
		queue_redraw()
	)
	pressed.connect(func() -> void: chosen.emit(mission_id))
	_base_tip = "%s — %s" % [Catalog.mission_title(id), Catalog.mission_tags(id)]
	tooltip_text = _base_tip


func set_selected(on: bool) -> void:
	is_selected = on
	queue_redraw()


## Значок квеста на узле: "!" — можно сдать, "◆" — активен, "+" — доступен.
func set_marker(glyph: String, color: Color, hint := "") -> void:
	marker = glyph
	marker_color = color
	tooltip_text = _base_tip if hint == "" else "%s\n%s" % [_base_tip, hint]
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta
	if is_selected:
		queue_redraw()


func _draw() -> void:
	var c := Vector2(NODE_SIZE.x * 0.5, 36.0)
	var ring := Color(0.30, 0.31, 0.30, 0.85)
	if completed:
		ring = Color(0.52, 0.66, 0.48, 0.9)
	if _hover:
		ring = Color(0.90, 0.76, 0.42, 0.95)
	if is_selected:
		var pulse := 0.5 + 0.5 * sin(_pulse * 3.2)
		draw_circle(c, RING + 5.0 + pulse * 2.0, Color(0.88, 0.70, 0.32, 0.16))
		ring = Color(1.0, 0.82, 0.40, 1.0)
	draw_circle(c, RING, Color(0.035, 0.045, 0.050, 0.94))
	draw_arc(c, RING, 0.0, TAU, 40, ring, 2.0, true)
	draw_arc(c, RING - 4.0, 0.0, TAU, 32, Color(ring.r, ring.g, ring.b, 0.30), 1.0, true)
	if marker != "":
		var bc := Vector2(15.0, 15.0)
		draw_circle(bc, 10.0, Color(0.030, 0.040, 0.050, 0.96))
		draw_arc(bc, 10.0, 0.0, TAU, 24, marker_color, 2.0, true)
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, bc + Vector2(-tw * 0.5, 5.0), marker,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, marker_color)
