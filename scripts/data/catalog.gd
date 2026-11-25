class_name Catalog
extends RefCounted
## Каталог контента. Пока в коде; при 5+ героях — .tres в content/.

static func _ability(
	id: StringName,
	name: String,
	key: String,
	type: AbilityDef.CastType,
	cd: float,
	cost: float,
	dmg: float,
	rng: float,
	radius: float,
	color: Color,
	unlock := 1
) -> AbilityDef:
	var a := AbilityDef.new()
	a.id = id
	a.display_name = name
	a.key_hint = key
	a.cast_type = type
	a.cooldown = cd
	a.mana_cost = cost
	a.damage = dmg
	a.cast_range = rng
	a.radius = radius
	a.color = color
	a.unlock_level = unlock
	return a


## Атлас: танк, ближний бой, AoE-контроль.
static func atlas_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Сотрясение", "Q", AbilityDef.CastType.GROUND_AOE, 5.0, 30.0, 45.0, 6.0, 2.6, Color(0.55, 0.75, 1.0)))
	out.append(_ability(&"w", "Бастион", "W", AbilityDef.CastType.SELF, 12.0, 40.0, 80.0, 0.0, 0.0, Color(1.0, 0.85, 0.4)))
	out.append(_ability(&"e", "Разгон", "E", AbilityDef.CastType.DASH, 9.0, 25.0, 0.0, 5.0, 0.0, Color(0.9, 0.95, 1.0)))
	out.append(_ability(&"r", "Землетрясение", "R", AbilityDef.CastType.SELF, 24.0, 90.0, 90.0, 0.0, 4.5, Color(1.0, 0.6, 0.25), 6))
	return out


## Кэнта: убийца, мобильность и риск.
static func kenta_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Кунаи", "Q", AbilityDef.CastType.PROJECTILE, 3.5, 20.0, 60.0, 9.0, 0.5, Color(0.75, 0.55, 1.0)))
	out.append(_ability(&"w", "Шаг в тень", "W", AbilityDef.CastType.DASH, 10.0, 30.0, 0.0, 7.0, 0.0, Color(0.6, 0.4, 0.9)))
	out.append(_ability(&"e", "Веер клинков", "E", AbilityDef.CastType.GROUND_AOE, 8.0, 35.0, 55.0, 6.0, 2.4, Color(0.9, 0.4, 1.0)))
	out.append(_ability(&"r", "Танец теней", "R", AbilityDef.CastType.SELF, 22.0, 80.0, 80.0, 0.0, 3.5, Color(0.5, 0.2, 0.8), 6))
	return out


## Рин: стрелок, дальний урон.
static func rin_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Пронзающий выстрел", "Q", AbilityDef.CastType.PROJECTILE, 3.0, 20.0, 55.0, 10.0, 0.5, Color(0.5, 1.0, 0.7)))
	out.append(_ability(&"w", "Дождь стрел", "W", AbilityDef.CastType.GROUND_AOE, 9.0, 40.0, 50.0, 9.0, 2.8, Color(0.4, 0.9, 0.6)))
	out.append(_ability(&"e", "Отскок", "E", AbilityDef.CastType.DASH, 7.0, 20.0, 0.0, 5.0, 0.0, Color(0.85, 1.0, 0.9)))
	out.append(_ability(&"r", "Снайперский выстрел", "R", AbilityDef.CastType.PROJECTILE, 25.0, 70.0, 180.0, 14.0, 0.6, Color(0.3, 1.0, 0.5), 6))
	return out


static func atlas() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"atlas"
	h.display_name = "Атлас"
	h.max_hp = 800.0
	h.max_mana = 260.0
	h.move_speed = 4.9
	h.attack_range = 2.2
	h.attack_damage = 38.0
	h.attack_interval = 0.9
	h.ranged = false
	h.body_color = Color(0.42, 0.62, 0.95)
	h.abilities = atlas_kit()
	return h


static func kenta() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"kenta"
	h.display_name = "Кэнта"
	h.max_hp = 480.0
	h.max_mana = 220.0
	h.move_speed = 6.2
	h.attack_range = 2.0
	h.attack_damage = 62.0
	h.attack_interval = 0.75
	h.ranged = false
	h.body_color = Color(0.68, 0.45, 0.95)
	h.abilities = kenta_kit()
	return h


static func rin() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"rin"
	h.display_name = "Рин"
	h.max_hp = 520.0
	h.max_mana = 280.0
	h.move_speed = 5.4
	h.attack_range = 7.5
	h.attack_damage = 55.0
	h.attack_interval = 1.0
	h.ranged = true
	h.body_color = Color(0.4, 0.9, 0.6)
	h.abilities = rin_kit()
	return h


static func hero_list() -> Array[String]:
	return ["atlas", "kenta", "rin"]


static func hero_by_id(id: String) -> HeroDef:
	match id:
		"kenta":
			return kenta()
		"rin":
			return rin()
		_:
			return atlas()


## Совместимость: команда 0 — Атлас, команда 1 — Кэнта.
static func hero(team: int) -> HeroDef:
	return atlas() if team == 0 else kenta()


static func _spawn(kind: SpawnDef.Kind, count: int, at: Vector3, spread := 1.5, team := 1) -> SpawnDef:
	var s := SpawnDef.new()
	s.kind = kind
	s.count = count
	s.team = team
	s.at = at
	s.spread = spread
	return s


static func _stage(title: String, delay: float, spawns: Array[SpawnDef], tower := false) -> EncounterStage:
	var st := EncounterStage.new()
	st.title = title
	st.delay = delay
	st.spawns = spawns
	st.requires_tower_death = tower
	return st


## Демо-энкаунтер: волна → элита → босс → башня.
static func encounter_demo() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"prologue"
	e.display_name = "Пролог: прорыв"

	var s1: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.MINION, 4, Vector3(-9.0, 0.0, -1.0), 2.5),
		_spawn(SpawnDef.Kind.MINION, 3, Vector3(-13.0, 0.0, 0.9), 1.6, 0),
	]
	var s2: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.ELITE, 1, Vector3(-7.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-8.0, 0.0, 1.0), 1.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-12.0, 0.0, -0.9), 1.4, 0),
	]
	var s3: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.BOSS, 1, Vector3(-4.0, 0.0, 0.0), 0.0),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-10.0, 0.0, 0.9), 1.4, 0),
	]
	# Союзная волна на финале: без неё башня получает только 45% урона.
	var s4: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.MINION, 4, Vector3(-12.0, 0.0, 0.8), 1.6, 0),
	]

	var stages: Array[EncounterStage] = []
	stages.append(_stage("Передовой отряд", 2.0, s1))
	stages.append(_stage("Элита", 2.0, s2))
	stages.append(_stage("Страж", 2.0, s3))
	stages.append(_stage("Разрушь башню", 1.0, s4, true))
	e.stages = stages
	return e
