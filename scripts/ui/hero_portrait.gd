class_name HeroPortrait
extends SubViewportContainer
## 3D-портрет героя для меню: голова/торс, текущий скин, лёгкое дыхание.
## Один SubViewport 180×180, без теней/MSAA — GL Compatibility-friendly.

const VIEW_SIZE := Vector2i(180, 180)
const CAM_POS := Vector3(0.55, 1.56, 2.55)
const CAM_LOOK := Vector3(0.0, 1.48, 0.0)

var _hero_id := ""
var _skin := -1
var _viewport: SubViewport
var _spin: Node3D
var _silhouette: Node3D
var _glow_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(96, 96)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

	_viewport = SubViewport.new()
	_viewport.name = "PortraitViewport"
	_viewport.size = VIEW_SIZE
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.use_debanding = false
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	var stage := Node3D.new()
	stage.name = "Stage"
	_viewport.add_child(stage)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.022, 0.030)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.30, 0.38)
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var glow := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.4, 2.4)
	glow.mesh = quad
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.albedo_texture = EnvKit.radial_texture(128, Color(0.55, 0.75, 1.0, 0.42))
	_glow_mat.albedo_color = Color(1, 1, 1, 0.55)
	glow.material_override = _glow_mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = Vector3(0.0, 1.55, -0.75)
	stage.add_child(glow)

	var cam := Camera3D.new()
	cam.fov = 29.0
	cam.position = CAM_POS
	cam.current = true
	stage.add_child(cam)
	cam.look_at(CAM_LOOK)

	_spin = Node3D.new()
	_spin.name = "Spin"
	stage.add_child(_spin)

	if _skin >= 0:
		_rebuild()


func setup(hero_id: String, skin_index: int) -> void:
	_hero_id = hero_id
	_skin = -2
	set_skin(skin_index)


func set_skin(skin_index: int) -> void:
	if skin_index == _skin:
		return
	_skin = skin_index
	if is_node_ready():
		_rebuild()


func _process(delta: float) -> void:
	_t += delta
	if _spin != null:
		_spin.rotation.y = -0.28 + sin(_t * 0.55) * 0.14


func _rebuild() -> void:
	if _hero_id == "" or _skin < 0 or _spin == null:
		return
	if _silhouette != null and is_instance_valid(_silhouette):
		_spin.remove_child(_silhouette)
		_silhouette.queue_free()
	_silhouette = null
	var pal := Catalog.skin_palette(_hero_id, _skin)
	_silhouette = UnitSilhouette.build_hero(_spin, pal["body"], _hero_id, _skin)
	if _silhouette != null:
		UnitSilhouette.apply_skin(_silhouette, pal["body"], pal["accent"], _skin)
		UnitSilhouette.apply_outline(_silhouette, 0.013)
	if _glow_mat != null:
		_glow_mat.albedo_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.55)
