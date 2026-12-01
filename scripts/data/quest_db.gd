class_name QuestDB
extends RefCounted
## Определения квестов: 13 сюжетных глав + побочные цели на существующих локациях.

static func defs() -> Array[QuestDef]:
	var out: Array[QuestDef] = []
	for mission in Catalog.mission_list():
		var q := QuestDef.new()
		q.id = "main_%s" % mission
		q.title = Catalog.mission_title(mission)
		q.summary = Catalog.mission_description(mission)
		q.category = QuestDef.Category.MAIN
		q.objective = QuestDef.Objective.MISSION
		q.mission_id = mission
		q.target = 1
		q.reward_embers = Catalog.mission_ember_reward(mission, 1)
		out.append(q)

	out.append(_side("side_save_villagers", "Спасти жителей",
		"Поговорите с тремя жителями деревни под пеплом.",
		QuestDef.Objective.TALK, "ash_village", 3, 20, "potion_hp"))
	out.append(_side("side_artifact", "Зарядить артефакт",
		"Соберите 100 заряда артефакта в катакомбах и откройте тайник.",
		QuestDef.Objective.CHARGE, "catacombs", 100, 15, "relic_dust"))
	out.append(_side("side_souls", "Собрать души",
		"Соберите 100 душ в затопленной пещере.",
		QuestDef.Objective.CHARGE, "sunken_cave", 100, 15, "scroll_fire"))
	out.append(_side("side_ashes", "Собрать пепел",
		"Соберите 100 пепла в деревне под пеплом.",
		QuestDef.Objective.CHARGE, "ash_village", 100, 15, "potion_mana"))
	out.append(_side("side_seals", "Снять печати",
		"Соберите 100 печатей в павшей цитадели.",
		QuestDef.Objective.CHARGE, "citadel", 100, 20, "relic_dust"))
	out.append(_side("side_hunter", "Охотник на нежить",
		"Убейте 20 врагов в любых миссиях.",
		QuestDef.Objective.KILL, "", 20, 30, "potion_hp"))
	return out


static func by_id(id: String) -> QuestDef:
	for q in defs():
		if q.id == id:
			return q
	return null


static func _side(id: String, title: String, summary: String, objective: QuestDef.Objective, mission: String, target: int, embers: int, item: String) -> QuestDef:
	var q := QuestDef.new()
	q.id = id
	q.title = title
	q.summary = summary
	q.category = QuestDef.Category.SIDE
	q.objective = objective
	q.mission_id = mission
	q.target = target
	q.reward_embers = embers
	q.reward_item = item
	return q
