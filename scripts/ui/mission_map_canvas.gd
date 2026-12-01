class_name MissionMapCanvas
extends Control
## Интерактивная карта: рисованный континент, дороги и узлы миссий.
## Узлы — MapNode (Button), поэтому hover/click работают штатно.

signal node_chosen(mission_id: String)
signal node_focused(mission_id: String)

const POS := {
	"prologue": Vector2(0.075, 0.72),
	"tutorial": Vector2(0.165, 0.63),
	"defense": Vector2(0.255, 0.72),
	"escort": Vector2(0.340, 0.60),
	"siege": Vector2(0.430, 0.69),
	"warden": Vector2(0.515, 0.56),
	"oracle": Vector2(0.600, 0.63),
	"ritual": Vector2(0.680, 0.52),
	"colossus": Vector2(0.765, 0.42),
	"citadel": Vector2(0.865, 0.255),
	"catacombs": Vector2(0.455, 0.83),
	"sunken_cave": Vector2(0.640, 0.84),
	"ash_village": Vector2(0.775, 0.69),
}

const LINKS := [
	["prologue", "tutorial"], ["tutorial", "defense"], ["defense", "escort"],
	["escort", "siege"], ["siege", "warden"], ["warden", "oracle"],
	["oracle", "ritual"], ["ritual", "colossus"], ["colossus", "citadel"],
	["warden", "catacombs"], ["oracle", "sunken_cave"], ["ritual", "ash_village"],
]

const LAND := [
	Vector2(0.02, 0.50), Vector2(0.07, 0.33), Vector2(0.16, 0.26),
	Vector2(0.24, 0.34), Vector2(0.33, 0.26), Vector2(0.42, 0.33),
	Vector2(0.51, 0.25), Vector2(0.60, 0.29), Vector2(0.69, 0.20),
	Vector2(0.80, 0.16), Vector2(0.92, 0.21), Vector2(0.975, 0.37),
	Vector2(0.955, 0.53), Vector2(0.90, 0.67), Vector2(0.80, 0.79),
	Vector2(0.68, 0.88), Vector2(0.55, 0.92), Vector2(0.43, 0.88),
	Vector2(0.31, 0.91), Vector2(0.19, 0.85), Vector2(0.08, 0.76),
	Vector2(0.03, 0.64),
]

const REGIONS := [
	{"name": "ДОЛИНА", "pos": Vector2(0.10, 0.45), "color": Color(0.42, 0.62, 0.40, 0.10)},
	{"name": "РУИНЫ", "pos": Vector2(0.48, 0.38), "color": Color(0.52, 0.46, 0.70, 0.10)},
	{"name": "ГЛУБИНЫ", "pos": Vector2(0.30, 0.90), "color": Color(0.30, 0.58, 0.62, 0.10)},
	{"name": "ЦИТАДЕЛЬ", "pos": Vector2(0.83, 0.10), "color": Color(0.70, 0.34, 0.34, 0.10)},
]

const WATER := Color(0.018, 0.032, 0.042)
const LAND_FILL := Color(0.095, 0.120, 0.100)
const COAST := Color(0.34, 0.30, 0.21, 0.9)
const PATH_DONE := Color(0.86, 0.70, 0.36, 0.92)
const PATH_TODO := Color(0.42, 0.40, 0.33, 0.55)

var _nodes: Dictionary = {}
var _selected := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place)
	clip_contents = true


func build(selected_id: String) -> void:
	for c in get_children():
		c.queue_free()
	_nodes.clear()
	_selected = selected_id
	for id in POS.keys():
		var node := MapNode.new()
		var icon: Texture2D = null
		var icon_path := "res://assets/ui/missions/%s.png" % id
		if ResourceLoader.exists(icon_path):
			icon = load(icon_path)
		node.setup(String(id), icon, Progress.completed(String(id)), String(id) == selected_id)
		var qs := Quests.mission_quest_state(String(id))
		if int(qs["claimable"]) > 0:
			node.set_marker("!", Color(1.0, 0.80, 0.34), "Награды к сдаче: %d (J)" % int(qs["claimable"]))
		elif int(qs["active"]) > 0:
			node.set_marker("◆", Color(0.42, 0.80, 0.84), "Активных квестов: %d" % int(qs["active"]))
		elif int(qs["available"]) > 0:
			node.set_marker("+", Color(0.52, 0.82, 0.50), "Доступных побочных целей: %d" % int(qs["available"]))
		node.chosen.connect(_on_chosen)
		node.focused.connect(_on_focused)
		add_child(node)
		_nodes[String(id)] = node
	_place()
	queue_redraw()


func set_selected(id: String) -> void:
	_selected = id
	for key in _nodes.keys():
		(_nodes[key] as MapNode).set_selected(key == id)


func _place() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	for id in _nodes.keys():
		var node := _nodes[id] as MapNode
		var p: Vector2 = POS[id]
		node.position = Vector2(p.x * size.x - node.size.x * 0.5, p.y * size.y - node.size.y * 0.5)
	queue_redraw()


func _on_chosen(id: String) -> void:
	node_chosen.emit(id)


func _on_focused(id: String) -> void:
	node_focused.emit(id)


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Море и лёгкая глубина.
	draw_rect(Rect2(Vector2.ZERO, size), WATER)
	for i in 6:
		var y := h * (0.15 + 0.14 * i)
		draw_line(Vector2(0, y), Vector2(w, y + 18), Color(0.05, 0.09, 0.11, 0.25), 10.0)
	# Континент.
	var land := PackedVector2Array()
	for p in LAND:
		land.append(Vector2(p.x * w, p.y * h))
	draw_colored_polygon(land, LAND_FILL)
	draw_polyline(land, COAST, 2.0, true)
	var inner := PackedVector2Array()
	for p in LAND:
		inner.append(Vector2((p.x - 0.5) * 0.985 + 0.5, (p.y - 0.5) * 0.985 + 0.5) * Vector2(w, h))
	draw_polyline(inner, Color(0.24, 0.25, 0.18, 0.45), 1.0, true)

	# Области-биомы.
	for r in REGIONS:
		var c: Vector2 = r["pos"] * Vector2(w, h)
		draw_circle(c, h * 0.18, r["color"])
	# Реки.
	_river(w, h, 0.365, 0.26, 0.30, 0.88)
	_river(w, h, 0.625, 0.30, 0.66, 0.90)
	# Горы и лес.
	_mountains(w, h)
	_forest(w, h)
	# Дороги.
	for link in LINKS:
		var a: Vector2 = POS[link[0]] * Vector2(w, h)
		var b: Vector2 = POS[link[1]] * Vector2(w, h)
		var done := Progress.completed(String(link[0])) and Progress.completed(String(link[1]))
		_dashed_curve(a, b, PATH_DONE if done else PATH_TODO, 2.0, 8.0, 6.0)
	# Подписи регионов.
	var font := ThemeDB.fallback_font
	for r in REGIONS:
		var p: Vector2 = r["pos"] * Vector2(w, h)
		var text := String(r["name"])
		draw_string(font, p + Vector2(10, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(0.72, 0.67, 0.52, 0.55))


func _river(w: float, h: float, x0: float, y0: float, x1: float, y1: float) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		var x := lerpf(x0, x1, t) * w + sin(t * 8.0) * 10.0
		pts.append(Vector2(x, lerpf(y0, y1, t) * h))
	draw_polyline(pts, Color(0.16, 0.29, 0.34, 0.55), 4.0, true)
	draw_polyline(pts, Color(0.22, 0.40, 0.44, 0.45), 1.5, true)


func _mountains(w: float, h: float) -> void:
	var spots := [Vector2(0.14, 0.34), Vector2(0.20, 0.31), Vector2(0.30, 0.29),
		Vector2(0.57, 0.24), Vector2(0.63, 0.26), Vector2(0.73, 0.20), Vector2(0.87, 0.18)]
	for s in spots:
		var p: Vector2 = s * Vector2(w, h)
		var sz := 10.0 + float(int(p.x) % 5)
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(-sz, 0), p + Vector2(0, -sz * 1.25), p + Vector2(sz, 0)
		]), Color(0.24, 0.25, 0.21, 0.85))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -sz * 1.25), p + Vector2(sz * 0.35, -sz * 0.45), p + Vector2(-sz * 0.1, -sz * 0.55)
		]), Color(0.42, 0.43, 0.37, 0.8))


func _forest(w: float, h: float) -> void:
	for i in 26:
		var x := fmod(0.12 + float(i) * 0.029, 0.86)
		var y := 0.40 + sin(float(i) * 2.1) * 0.05 + (0.10 if i % 3 == 0 else 0.0)
		var p := Vector2(x * w, y * h)
		draw_circle(p, 3.2, Color(0.20, 0.33, 0.21, 0.8))
		draw_circle(p + Vector2(0, -2), 2.4, Color(0.27, 0.41, 0.25, 0.75))


func _dashed_curve(a: Vector2, b: Vector2, color: Color, width: float, dash: float, gap: float) -> void:
	var mid := (a + b) * 0.5
	var n := (b - a).normalized().orthogonal() * minf(a.distance_to(b) * 0.12, 42.0)
	var ctrl := mid + n
	var prev := a
	var total := 0.0
	var pts: Array[Vector2] = []
	for i in 25:
		var t := float(i) / 24.0
		var p := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		if i > 0:
			total += prev.distance_to(p)
		pts.append(p)
		prev = p
	var step := 0.0
	for i in range(1, pts.size()):
		var p0 := pts[i - 1]
		var p1 := pts[i]
		step += p0.distance_to(p1)
		if fmod(step, dash + gap) < dash:
			draw_line(p0, p1, color, width, true)
