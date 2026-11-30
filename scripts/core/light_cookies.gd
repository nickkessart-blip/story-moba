class_name LightCookies
extends RefCounted
## Маски света Kenney (CC0, kenney_light-masks-1.0) для костра/фонаря/алтаря.
##
## Важно про Godot 4.7: Light3D.light_projector (настоящая световая кука)
## поддерживается только в Forward+ и Mobile. Проект работает на
## GL Compatibility, поэтому apply_projector() там честно возвращает false
## и ничего не меняет. Рабочий во всех рендерерах путь — add_ground_cookie():
## аддитивный плоский quad с той же маской на земле, поверх реального OmniLight3D.

const DIR := "res://assets/textures/light_masks/"
const MASKS := {
	"campfire": "campfire.png",   # circle_a_noise
	"shrine": "shrine.png",       # circle_rings_b
	"lantern": "lantern.png",     # shape_b
}

static var _cache: Dictionary = {}


## true только для Forward+/Mobile: в Compatibility projector игнорируется движком.
static func supports_projector() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"


static func mask(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id] as Texture2D
	var file: String = MASKS.get(id, "")
	if file == "":
		return null
	var path := DIR + file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			tex = res
	_cache[id] = tex
	return tex


## Настоящая световая кука. shadow_enabled обязателен: без теней projector
## не работает. Возвращает true, только если рендерер это поддерживает.
static func apply_projector(light: Light3D, id: String, shadow := true) -> bool:
	if light == null or not (light is OmniLight3D or light is SpotLight3D):
		return false
	if not supports_projector():
		return false
	var tex := mask(id)
	if tex == null:
		return false
	light.light_projector = tex
	light.shadow_enabled = shadow
	return true


## Кросс-рендерерный fallback: световое пятно-маска лежит на земле и складывается
## с OmniLight3D аддитивно. radius — радиус пятна в метрах.
static func add_ground_cookie(
	parent: Node3D,
	pos: Vector3,
	radius: float,
	id: String,
	tint := Color.WHITE,
	alpha := 0.55
) -> MeshInstance3D:
	if parent == null or radius <= 0.01:
		return null
	var tex := mask(id)
	if tex == null:
		return null

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = tex
	mat.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.disable_receive_shadows = true

	var mi := MeshInstance3D.new()
	mi.name = "LightCookie"
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.rotation.x = -PI * 0.5
	mi.scale = Vector3(radius, radius, 1.0)
	parent.add_child(mi)
	mi.position = pos + Vector3(0.0, 0.055, 0.0)
	return mi
