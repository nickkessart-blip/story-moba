class_name Targeting
extends RefCounted


static func nearest_enemy(from: Unit, team: int, max_range: float) -> Unit:
	var best: Unit = null
	var best_d := max_range
	for n in from.get_tree().get_nodes_in_group("units"):
		if not (n is Unit):
			continue
		var u := n as Unit
		if u == from or not u.alive or u.team == team or u.invulnerable:
			continue
		var d := from.global_position.distance_to(u.global_position)
		if d <= best_d:
			best_d = d
			best = u
	return best
