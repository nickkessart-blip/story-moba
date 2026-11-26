class_name AbilityIcons
extends RefCounted

const PATHS := {
	AbilityDef.CastType.PROJECTILE: "res://assets/ui/skills/projectile.svg",
	AbilityDef.CastType.GROUND_AOE: "res://assets/ui/skills/aoe.svg",
	AbilityDef.CastType.DASH: "res://assets/ui/skills/dash.svg",
	AbilityDef.CastType.SELF: "res://assets/ui/skills/self.svg",
	AbilityDef.CastType.TEAM_HEAL: "res://assets/ui/skills/heal.svg",
}


static func for_type(type: int) -> Texture2D:
	var path: String = PATHS.get(type, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var res = load(path)
	return res if res is Texture2D else null
