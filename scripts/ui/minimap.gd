class_name Minimap
extends Control
## Лёгкая схема арены: одна текстура, обновляется 10 Гц. Без второго вьюпорта.
## Раньше каждая точка была отдельной draw-командой; теперь один draw на кадр.

const W := 164
const H := 110
const PAD := 5
const ARENA := Vector2(40.0, 24.0)
const ALLY := Color(0.42, 0.68, 0.92)
const ENEMY := Color(0.90, 0.42, 0.34)
const GOLD := Color(0.86, 0.71, 0.40)
const BG := Color(0.030, 0.038, 0.046)
const BORDER := Color(0.20, 0.26, 0.29)
const EDGE_HI := Color(0.14, 0.18, 0.20)
const LANE := Color(0.10, 0.14, 0.13)
const CENTER := Color(0.12, 0.19, 0.18)

var local_hero: Hero

var _image: Image
var _texture: ImageTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	_image = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	refresh()


func refresh() -> void:
	if _image == null:
		return
	_image.fill(BG)
	# Рамка и холодный верхний блик.
	_image.fill_rect(Rect2i(0, 0, W, 1), BORDER)
	_image.fill_rect(Rect2i(0, H - 1, W, 1), BORDER)
	_image.fill_rect(Rect2i(0, 0, 1, H), BORDER)
	_image.fill_rect(Rect2i(W - 1, 0, 1, H), BORDER)
	_image.fill_rect(Rect2i(1, 1, W - 2, 1), EDGE_HI)
	# Боковые линии и центральная площадь.
	for z in [-6.2, 6.2]:
		var y := int(_map(Vector3(0.0, 0.0, z)).y)
		_image.fill_rect(Rect2i(PAD, y, W - PAD * 2, 1), LANE)
	var mid := _map(Vector3.ZERO)
	_image.fill_rect(Rect2i(int(mid.x) - 4, int(mid.y) - 4, 9, 9), CENTER)

	for n in get_tree().get_nodes_in_group("units"):
		if not (n is Unit):
			continue
		var u := n as Unit
		if not u.alive:
			continue
		var p := _map(u.global_position)
		var px := int(p.x)
		var py := int(p.y)
		if u is Tower:
			_image.fill_rect(Rect2i(px - 2, py - 2, 5, 5), _team_color(u.team, false))
		elif u is Boss or u is Colossus or u is Oracle:
			_image.fill_rect(Rect2i(px - 3, py - 3, 7, 7), Color(0.95, 0.5, 0.2))
		elif u is Hero:
			var color := GOLD if u == local_hero else _team_color(u.team, false)
			_image.fill_rect(Rect2i(px - 2, py - 2, 5, 5), color)
		else:
			var elite := u is Minion and (u as Minion).tier >= 4.0
			var r := 2 if elite else 1
			_image.fill_rect(Rect2i(px - r, py - r, 2 * r + 1, 2 * r + 1), _team_color(u.team, true))
	# Пинг команды виден на миникарте 3 секунды, пока живёт PingMarker.
	for n in get_tree().get_nodes_in_group("ping"):
		if n != null and is_instance_valid(n) and n is Node3D:
			var pp := _map((n as Node3D).global_position)
			var px := clampi(int(pp.x), PAD + 2, W - PAD - 3)
			var py := clampi(int(pp.y), PAD + 2, H - PAD - 3)
			_image.fill_rect(Rect2i(px - 2, py - 2, 5, 5), GOLD)
			_image.fill_rect(Rect2i(px - 1, py - 1, 3, 3), Color(1.0, 0.95, 0.7))
	_texture.update(_image)
	queue_redraw()


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, size), false)


func _team_color(team: int, faded: bool) -> Color:
	var c := ALLY if team == 0 else ENEMY
	if faded:
		c = c.darkened(0.18)
	return c


func _map(pos: Vector3) -> Vector2:
	var w := float(W - PAD * 2)
	var h := float(H - PAD * 2)
	var x := clampf((pos.x + ARENA.x * 0.5) / ARENA.x, 0.0, 1.0)
	var z := clampf((pos.z + ARENA.y * 0.5) / ARENA.y, 0.0, 1.0)
	return Vector2(PAD + x * w, PAD + z * h)
