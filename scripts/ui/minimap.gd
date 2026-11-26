class_name Minimap
extends Control
## Лёгкая схема арены: без второго вьюпорта и рендер-таргета.
## Точки юнитов, квадраты башен, золотое кольцо своего героя. Обновляется HUD'ом 10 Гц.

const ARENA := Vector2(40.0, 24.0)
const PAD := 5.0
const ALLY := Color(0.45, 0.72, 1.0)
const ENEMY := Color(1.0, 0.42, 0.32)
const GOLD := Color(0.98, 0.82, 0.38)

var local_hero: Hero


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(164, 110)


func _draw() -> void:
	var w := maxf(size.x - PAD * 2.0, 1.0)
	var h := maxf(size.y - PAD * 2.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.028, 0.04, 0.82), true)
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color(0.85, 0.7, 0.3, 0.45), false, 1.0)

	# Центральная площадь и боковые линии.
	var mid := _map(Vector3.ZERO)
	draw_circle(mid, 6.0, Color(0.3, 0.55, 0.5, 0.16))
	var lane := Color(0.3, 0.4, 0.36, 0.18)
	for z in [-6.2, 6.2]:
		var a := _map(Vector3(-19.0, 0.0, z))
		var b := _map(Vector3(19.0, 0.0, z))
		draw_line(a, b, lane, 2.0)

	for n in get_tree().get_nodes_in_group("units"):
		if not (n is Unit):
			continue
		var u := n as Unit
		if not u.alive:
			continue
		var p := _map(u.global_position)
		if u is Tower:
			draw_rect(Rect2(p - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), _team_color(u.team, 0.9))
		elif u is Boss or u is Colossus or u is Oracle:
			draw_circle(p, 4.2, Color(1.0, 0.5, 0.2, 0.9))
			draw_circle(p, 5.6, Color(1.0, 0.35, 0.2, 0.35))
		elif u is Hero:
			var color := _team_color(u.team, 0.95)
			draw_circle(p, 3.2, color)
			if u == local_hero:
				draw_arc(p, 5.2, 0.0, TAU, 16, GOLD, 1.5)
		else:
			var r := 1.8 if (u is Minion and (u as Minion).tier >= 4.0) else 1.25
			draw_circle(p, r, _team_color(u.team, 0.72))

	draw_circle(_map(Vector3.ZERO), 1.6, Color(1.0, 0.9, 0.5, 0.8))


func _team_color(team: int, alpha: float) -> Color:
	var c := ALLY if team == 0 else ENEMY
	return Color(c.r, c.g, c.b, alpha)


func _map(pos: Vector3) -> Vector2:
	var w := maxf(size.x - PAD * 2.0, 1.0)
	var h := maxf(size.y - PAD * 2.0, 1.0)
	var x := clampf((pos.x + ARENA.x * 0.5) / ARENA.x, 0.0, 1.0)
	var z := clampf((pos.z + ARENA.y * 0.5) / ARENA.y, 0.0, 1.0)
	return Vector2(PAD + x * w, PAD + z * h)
