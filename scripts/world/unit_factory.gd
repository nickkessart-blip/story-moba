class_name UnitFactory
extends RefCounted
## Единая фабрика юнитов для хоста и клиента. Клиент создаёт те же типы,
## но ID приходит от хоста.

static func make(kind: String, team: int, tier := 1.0) -> Unit:
	match kind:
		"elite":
			var e := Minion.new()
			e.team = team
			e.tier = 4.0
			e.body_color = Color(1.0, 0.55, 0.18)
			e.path = _march(team)
			return e
		"boss":
			var b := Boss.new()
			b.team = team
			b.body_color = Color(0.78, 0.22, 0.28)
			return b
		"oracle":
			var o := Oracle.new()
			o.team = team
			o.body_color = Color(0.7, 0.35, 0.9)
			return o
		"colossus":
			var c := Colossus.new()
			c.team = team
			return c
		"dummy":
			var d := Dummy.new()
			d.team = team
			return d
		"escort":
			var es := EscortUnit.new()
			es.team = team
			return es
		"skeleton", "zombie", "vampire", "keeper", "ghost":
			var d := DungeonMinion.new()
			d.team = team
			d.kind = kind
			d.tier = maxf(tier, 1.0)
			d.body_color = Color.WHITE
			d.path = _march(team)
			return d
		_:
			var m := Minion.new()
			m.team = team
			m.tier = tier
			m.body_color = Color(0.35, 0.58, 1.0) if team == 0 else Color(1.0, 0.4, 0.33)
			m.path = _march(team)
			return m


static func _march(team: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	out.append(Vector3(-15.0, 0.0, 0.0) if team == 1 else Vector3(15.0, 0.0, 0.0))
	return out
