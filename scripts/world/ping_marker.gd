class_name PingMarker
extends Node3D
## Пинг на земле (Alt+ЛКМ): кольцо + столб + «!» на 3 секунды.
## Виден всем в коопе: создаётся локально и реплицируется через Net action "ping".

const LIFE := 3.0
const ALLY_COLOR := Color(1.0, 0.82, 0.34)
const ENEMY_COLOR := Color(0.55, 0.78, 1.0)

var team := 0
var _t := 0.0
var _ring: MeshInstance3D
var _ring2: MeshInstance3D
var _beam: MeshInstance3D
var _label: Label3D
var _mat: StandardMaterial3D
var _mat2: StandardMaterial3D


static func spawn(parent: Node, point: Vector3, ping_team := 0) -> PingMarker:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var p := PingMarker.new()
	p.team = ping_team
	p.name = "PingMarker"
	parent.add_child(p)
	if parent is Node3D:
		p.global_position = point + Vector3(0.0, 0.04, 0.0)
	return p


func _ready() -> void:
	add_to_group("ping")
	var tint := ALLY_COLOR if team == 0 else ENEMY_COLOR
	_ring = Fx.ring_node(1.05, tint)
	_ring.material_override = Fx.ring_material(tint, true)
	_mat = _ring.material_override as StandardMaterial3D
	add_child(_ring)

	_ring2 = Fx.ring_node(0.65, tint)
	_ring2.material_override = Fx.ring_material(Color(tint.r, tint.g, tint.b, 0.5), true)
	_mat2 = _ring2.material_override as StandardMaterial3D
	_ring2.position.y = 0.02
	add_child(_ring2)

	_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.16
	cyl.height = 3.4
	cyl.radial_segments = 8
	_beam.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(tint.r, tint.g, tint.b, 0.55)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam.material_override = bm
	_beam.position.y = 1.7
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)

	_label = Label3D.new()
	_label.text = "!"
	_label.font_size = 96
	_label.pixel_size = 0.006
	_label.modulate = tint
	_label.outline_size = 14
	_label.outline_modulate = Color(0.05, 0.04, 0.06, 0.9)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 3.7
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	var fade := clampf(1.0 - maxf(_t - LIFE * 0.55, 0.0) / (LIFE * 0.45), 0.0, 1.0)
	var pulse := 1.0 + 0.14 * sin(_t * 7.0)
	_ring.scale = Vector3(1.05 * pulse, 0.03, 1.05 * pulse)
	_ring2.scale = Vector3(0.65 * (2.0 - pulse), 0.03, 0.65 * (2.0 - pulse))
	if _mat != null:
		_mat.albedo_color.a = 0.95 * fade
	if _mat2 != null:
		_mat2.albedo_color.a = 0.45 * fade
	if _beam != null:
		(_beam.material_override as StandardMaterial3D).albedo_color.a = 0.45 * fade
	if _label != null:
		_label.modulate.a = fade
		_label.position.y = 3.7 + 0.12 * sin(_t * 4.0)
