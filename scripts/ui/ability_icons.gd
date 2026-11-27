class_name AbilityIcons
extends RefCounted
## Handpainted-иконки: у каждого героя свой рисунок на слот (16×4), плюс fallback по типу.
## Белый символ с тёмным контуром тонируется в HUD цветом способности.

const SLOTS := ["q", "w", "e", "r"]
const TYPE_FALLBACKS := {
	AbilityDef.CastType.PROJECTILE: "res://assets/ui/icons/_type_projectile.png",
	AbilityDef.CastType.GROUND_AOE: "res://assets/ui/icons/_type_ground_aoe.png",
	AbilityDef.CastType.DASH: "res://assets/ui/icons/_type_dash.png",
	AbilityDef.CastType.SELF: "res://assets/ui/icons/_type_self.png",
	AbilityDef.CastType.TEAM_HEAL: "res://assets/ui/icons/_type_team_heal.png",
}

static var _cache: Dictionary = {}


static func for_type(type: int) -> Texture2D:
	var path: String = TYPE_FALLBACKS.get(type, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var res = load(path)
	return res if res is Texture2D else null


static func for_ability(hero_id: String, index: int, type: int) -> Texture2D:
	var key := "%s:%d" % [hero_id, index]
	if _cache.has(key):
		return _cache[key]
	var slot := ""
	if index >= 0 and index < SLOTS.size():
		slot = SLOTS[index]
	var path := "res://assets/ui/icons/%s_%s.png" % [hero_id, slot]
	if slot != "" and ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			_cache[key] = res
			return res
	var fallback := for_type(type)
	_cache[key] = fallback
	return fallback
