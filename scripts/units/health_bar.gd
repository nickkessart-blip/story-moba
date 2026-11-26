class_name HealthBar3D
extends Node3D
## Полоска HP в мире: два билборд-квада без спрайтов и текстур.
## Заполнение плавное, белая полоса «запаздывает» после урона.
## Материалы создаются один раз на бар, в _process ничего не аллоцируется.

const WIDTH := 1.25
const HEIGHT := 0.1
const FILL_DOWN := 2.8
const FILL_UP := 1.1
const LAG_HOLD := 0.24
const LAG_RATE := 0.75

var _fill: MeshInstance3D
var _lag: MeshInstance3D
var _fill_mat: StandardMaterial3D
var _lag_mat: StandardMaterial3D
var _team_color := Color(0.35, 1.0, 0.45)
var _target := 1.0
var _shown := 1.0
var _lag_ratio := 1.0
var _hold := 0.0
var _last_color := Color(0.0, 0.0, 0.0, 0.0)
var _compact := false


func set_compact(value := true) -> void:
	_compact = value
	if _lag != null:
		_lag.visible = not value


func set_team_color(team: int) -> void:
	_team_color = Color(0.45, 0.75, 1.0) if team == 0 else Color(1.0, 0.45, 0.35)
	_apply_color()


func _ready() -> void:
	var lag_mesh := QuadMesh.new()
	lag_mesh.size = Vector2(WIDTH, HEIGHT)
	_lag = MeshInstance3D.new()
	_lag.mesh = lag_mesh
	_lag_mat = MatLib.billboard(Color(1.0, 1.0, 1.0, 0.85))
	_lag.material_override = _lag_mat
	_lag.position.z = -0.004
	_lag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lag)

	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(WIDTH, HEIGHT)
	_fill = MeshInstance3D.new()
	_fill.mesh = fill_mesh
	_fill_mat = MatLib.billboard(_team_color)
	_fill.material_override = _fill_mat
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fill)
	_apply_widths()
	_apply_color()


func set_ratio(v: float) -> void:
	var next := clampf(v, 0.0, 1.0)
	if next < _target - 0.0001:
		_hold = LAG_HOLD
	_target = next


func _process(delta: float) -> void:
	if is_equal_approx(_shown, _target) and is_equal_approx(_lag_ratio, _shown):
		return
	if _shown < _target:
		_shown = minf(_target, _shown + delta * FILL_UP)
	elif _shown > _target:
		_shown = maxf(_target, _shown - delta * FILL_DOWN)

	if _lag_ratio < _shown:
		_lag_ratio = _shown
	elif _target < _lag_ratio:
		if _hold > 0.0:
			_hold -= delta
		else:
			_lag_ratio = maxf(maxf(_target, _shown), _lag_ratio - delta * LAG_RATE)
	else:
		_lag_ratio = _shown

	_apply_widths()
	_apply_color()


func _apply_widths() -> void:
	if _fill == null or _lag == null:
		return
	var fw := maxf(_shown, 0.001)
	_fill.scale.x = fw
	_fill.position.x = -(WIDTH - WIDTH * fw) * 0.5
	var lw := maxf(_lag_ratio, 0.001)
	if not _compact:
		_lag.scale.x = lw
		_lag.position.x = -(WIDTH - WIDTH * lw) * 0.5


func _apply_color() -> void:
	if _fill_mat == null:
		return
	var col := _team_color
	if _target < 0.3:
		col = Color(0.95, 0.25, 0.2)
	if col != _last_color:
		_last_color = col
		_fill_mat.albedo_color = col
