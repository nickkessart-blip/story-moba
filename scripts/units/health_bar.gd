class_name HealthBar3D
extends Node3D
## Полоска HP в мире: два билборд-квада, без спрайтов и текстур.

const WIDTH := 1.25
const HEIGHT := 0.1

var _fill: MeshInstance3D
var _fill_mesh: QuadMesh
var _fill_mat: StandardMaterial3D
var _ratio := 1.0
var _team_color := Color(0.35, 1.0, 0.45)


func set_team_color(team: int) -> void:
	_team_color = Color(0.45, 0.75, 1.0) if team == 0 else Color(1.0, 0.45, 0.35)
	_apply()


func _ready() -> void:
	var bg := MeshInstance3D.new()
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(WIDTH + 0.06, HEIGHT + 0.06)
	bg.mesh = bg_mesh
	bg.material_override = MatLib.billboard(Color(0.04, 0.05, 0.06))
	bg.position.z = -0.01
	add_child(bg)

	_fill_mesh = QuadMesh.new()
	_fill_mesh.size = Vector2(WIDTH, HEIGHT)
	_fill = MeshInstance3D.new()
	_fill.mesh = _fill_mesh
	_fill_mat = MatLib.billboard(Color(0.35, 1.0, 0.45))
	_fill.material_override = _fill_mat
	add_child(_fill)
	_apply()


func set_ratio(v: float) -> void:
	_ratio = clampf(v, 0.0, 1.0)
	_apply()


func _apply() -> void:
	if _fill_mesh == null:
		return
	var w := maxf(WIDTH * _ratio, 0.001)
	_fill_mesh.size = Vector2(w, HEIGHT)
	_fill.position.x = -(WIDTH - w) * 0.5
	if _fill_mat:
		var col := _team_color
		if _ratio < 0.3:
			col = Color(0.95, 0.25, 0.2)
		_fill_mat.albedo_color = col
