class_name Catalog
extends RefCounted
## Временный код-каталог. Когда героев станет больше двух, заменить на .tres
## в content/heroes/ и загрузку через ResourceLoader.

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
	color: Color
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
	return a


## Базовый набор: скиллшот, зона, блинк, ульта-хил.
static func basic_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Shard Volley", "Q", AbilityDef.CastType.PROJECTILE, 4.0, 25.0, 55.0, 10.0, 0.6, Color(0.4, 0.85, 1.0)))
	out.append(_ability(&"w", "Frost Field", "W", AbilityDef.CastType.GROUND_AOE, 9.0, 45.0, 70.0, 8.0, 3.2, Color(0.5, 0.75, 1.0)))
	out.append(_ability(&"e", "Blink Step", "E", AbilityDef.CastType.DASH, 8.0, 30.0, 0.0, 6.0, 0.0, Color(0.9, 0.95, 1.0)))
	out.append(_ability(&"r", "Verdant Pulse", "R", AbilityDef.CastType.SELF, 20.0, 80.0, 60.0, 0.0, 4.0, Color(0.5, 1.0, 0.6)))
	return out


static func hero(team: int) -> HeroDef:
	var h := HeroDef.new()
	h.id = &"vanguard" if team == 0 else &"raider"
	h.display_name = "Vanguard" if team == 0 else "Raider"
	h.max_hp = 620.0
	h.max_mana = 320.0
	h.move_speed = 5.6
	h.attack_range = 5.0
	h.attack_damage = 26.0
	h.attack_interval = 0.85
	h.body_color = Color(0.32, 0.58, 1.0) if team == 0 else Color(1.0, 0.35, 0.3)
	h.abilities = basic_kit()
	return h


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
	var s4: Array[SpawnDef] = []

	var stages: Array[EncounterStage] = []
	stages.append(_stage("Передовой отряд", 2.0, s1))
	stages.append(_stage("Элита", 2.0, s2))
	stages.append(_stage("Страж", 2.0, s3))
	stages.append(_stage("Разрушь башню", 1.0, s4, true))
	e.stages = stages
	return e
