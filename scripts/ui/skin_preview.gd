class_name SkinPreview
extends SubViewportContainer
## 3D-превью скина для магазина: отдельный SubViewport со своей сценой,
## нейтральным фоном и медленным вращением силуэта.
##
## Рендер намеренно экономный (GL Compatibility / слабые GPU):
## вращение ~30 Гц через UPDATE_ONCE, а после открытия/смены скина —
## короткий UPDATE_ALWAYS, чтобы шейдеры и первый кадр не «моргали».

const VIEW_SIZE := Vector2i(260, 320)
const SPIN_SPEED := 0.32
const PREVIEW_FPS := 30.0
const HOLD_AFTER_BUILD := 0.5
const CAMERA_POS := Vector3(0.30, 1.35, 4.60)
const CAMERA_LOOK := Vector3(0.0, 1.02, 0.0)

var _hero_id := ""
var _skin_index := -1

var _viewport: SubViewport
var _spin: Node3D
var _silhouette: Node3D
var _glow_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D

var _render_hold := HOLD_AFTER_BUILD
var _render_accum := 0.0


func _ready() -> void:
	stretch = false
	custom_minimum_size = Vector2(VIEW_SIZE)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

	_build_scene()
	if _skin_index >= 0:
		_rebuild()


## Задать героя и стартовый скин. Можно вызывать до _ready().
func setup(hero_id: String, skin_index: int) -> void:
	_hero_id = hero_id
	_skin_index = -1
	if is_node_ready():
		set_skin(skin_index)
	else:
		_skin_index = skin_index


## Пересобрать силуэт под скин. Повторный вызов с тем же индексом — no-op.
func set_skin(index: int) -> void:
	if index == _skin_index:
		return
	_skin_index = index
	if is_node_ready():
		_rebuild()


func _process(delta: float) -> void:
	if _viewport == null or not is_visible_in_tree():
		return
	if _spin != null:
		_spin.rotation.y += SPIN_SPEED * delta
	_update_render(delta)


# ---------------------------------------------------------------- сцена

func _build_scene() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "PreviewViewport"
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

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.014, 0.020, 0.030)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.68, 0.82)
	env.ambient_light_energy = 0.65
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	stage.add_child(we)

	_add_backdrop(stage)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_energy = 1.15
	key.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	key.shadow_enabled = false
	stage.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.58, 0.70, 0.98)
	fill.light_energy = 0.42
	fill.rotation_degrees = Vector3(-8.0, 150.0, 0.0)
	fill.shadow_enabled = false
	stage.add_child(fill)

	_add_pedestal(stage)

	_spin = Node3D.new()
	_spin.name = "Spin"
	_spin.rotation.y = -0.5
	stage.add_child(_spin)

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 20.0
	cam.position = CAMERA_POS
	stage.add_child(cam)
	cam.current = true
	cam.look_at(CAMERA_LOOK, Vector3.UP)


## Тёмный градиент + мягкое свечение акцента скина за силуэтом.
func _add_backdrop(stage: Node3D) -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.075, 0.105, 0.150))
	grad.set_color(1, Color(0.010, 0.014, 0.022))
	grad.add_point(0.55, Color(0.034, 0.048, 0.072))

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 8
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.repeat = GradientTexture2D.REPEAT_NONE

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.disable_receive_shadows = true

	var quad := QuadMesh.new()
	quad.size = Vector2(8.0, 6.0)
	var bg := MeshInstance3D.new()
	bg.name = "Backdrop"
	bg.mesh = quad
	bg.material_override = mat
	bg.position = Vector3(0.0, 1.2, -3.0)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(bg)

	var glow_grad := Gradient.new()
	glow_grad.set_color(0, Color(1.0, 1.0, 1.0, 0.55))
	glow_grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var glow_tex := GradientTexture2D.new()
	glow_tex.gradient = glow_grad
	glow_tex.width = 128
	glow_tex.height = 128
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.repeat = GradientTexture2D.REPEAT_NONE

	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.albedo_texture = glow_tex
	_glow_mat.albedo_color = Color(0.66, 0.86, 1.0, 0.45)
	_glow_mat.disable_receive_shadows = true

	var glow_quad := QuadMesh.new()
	glow_quad.size = Vector2(3.0, 3.0)
	var glow := MeshInstance3D.new()
	glow.name = "AccentGlow"
	glow.mesh = glow_quad
	glow.material_override = _glow_mat
	glow.position = Vector3(0.0, 1.15, -2.8)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(glow)


## Тонкий каменный подиум и кольцо цвета акцента — чтобы силуэт «стоял».
func _add_pedestal(stage: Node3D) -> void:
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.95
	dm.bottom_radius = 1.06
	dm.height = 0.09
	dm.radial_segments = 32
	dm.rings = 1
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.050, 0.062, 0.080)
	dmat.roughness = 1.0
	dmat.metallic_specular = 0.15
	disc.mesh = dm
	disc.material_override = dmat
	disc.position = Vector3(0.0, -0.055, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(disc)

	var ring := Fx.ring_node(0.92, Color(0.66, 0.86, 1.0, 0.35))
	ring.position = Vector3(0.0, 0.015, 0.0)
	stage.add_child(ring)
	_ring_mat = ring.material_override as StandardMaterial3D


# ---------------------------------------------------------------- скины

func _rebuild() -> void:
	if _spin == null:
		return
	if _silhouette != null:
		# Прячем сразу, чтобы на один кадр не рисовались две модели;
		# queue_free уберёт ноду в конце кадра.
		_silhouette.visible = false
		_silhouette.queue_free()
		_silhouette = null

	var palette := Catalog.skin_palette(_hero_id, _skin_index)
	var body: Color = palette["body"]
	var accent: Color = palette.get("accent", Color.WHITE)
	_silhouette = UnitSilhouette.build_hero(_spin, body, _hero_id, _skin_index)
	if _silhouette != null:
		# Как в hero.gd: доводим материал тела и свечение до палитры скина.
		UnitSilhouette.apply_skin(_silhouette, body, accent, _skin_index)
		UnitSilhouette.apply_outline(_silhouette, 0.013)

	if _glow_mat != null:
		_glow_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.45)
	if _ring_mat != null:
		_ring_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.35)

	# Дать шейдерам/первому кадру «прогреться» без рывка вращения.
	_render_hold = HOLD_AFTER_BUILD
	_render_accum = 0.0


# ---------------------------------------------------------------- рендер

func _update_render(delta: float) -> void:
	if _render_hold > 0.0:
		_render_hold -= delta
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		return
	_render_accum += delta
	if _render_accum >= 1.0 / PREVIEW_FPS:
		_render_accum = 0.0
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
