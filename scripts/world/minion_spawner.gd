class_name MinionSpawner
extends Node3D
## Спавн волн крипов. Пока одна линия — этого достаточно для вертикального среза.

const FIRST_DELAY := 4.0
const WAVE_INTERVAL := 18.0
const PER_WAVE := 3

var lane: Array[Vector3] = []
var time_left := FIRST_DELAY


func _process(delta: float) -> void:
	if Game.state != Game.State.RUNNING:
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = WAVE_INTERVAL
		_spawn_wave()


func _spawn_wave() -> void:
	_spawn_side(0)
	_spawn_side(1)


func _spawn_side(team: int) -> void:
	var points := _path_for(team)
	for i in PER_WAVE:
		var m := Minion.new()
		m.team = team
		m.body_color = Color(0.35, 0.58, 1.0) if team == 0 else Color(1.0, 0.4, 0.33)
		m.path = points
		add_child(m)
		var jitter := Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9))
		m.global_position = points[0] + jitter
		m.path_index = 0


func _path_for(team: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if team == 0:
		for p in lane:
			out.append(p)
	else:
		for i in range(lane.size() - 1, -1, -1):
			out.append(lane[i])
	return out
