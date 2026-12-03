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


## Атлас: командир-танк. Q — ионная очередь с меткой, W — стойка-парирование,
## E — разгон с толчком, R — трансформация в грузовик + ремонтная турель.
## Фирменное: «решимость» от полученного урона.
static func atlas_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var q := _ability(&"q", "Ионный залп", "Q", AbilityDef.CastType.PROJECTILE, 5.5, 28.0, 42.0, 10.0, 2.2, Color(0.55, 0.78, 1.0))
	q.behavior = AbilityDef.Behavior.BURST
	q.shape = AbilityDef.Shape.LINE
	q.charges = 3
	q.mark_duration = 1.6
	q.mark_bonus = 0.10
	out.append(q)

	var w := _ability(&"w", "Стойка командира", "W", AbilityDef.CastType.SELF, 11.0, 35.0, 35.0, 0.0, 2.6, Color(1.0, 0.85, 0.4))
	w.behavior = AbilityDef.Behavior.PARRY
	w.shape = AbilityDef.Shape.CIRCLE
	w.duration = 1.0
	w.shield = 80.0
	out.append(w)

	var e := _ability(&"e", "Разгон", "E", AbilityDef.CastType.DASH, 9.0, 25.0, 30.0, 6.0, 2.4, Color(0.9, 0.95, 1.0))
	e.behavior = AbilityDef.Behavior.PUSH
	e.shape = AbilityDef.Shape.LINE
	e.push_force = 2.5
	out.append(e)

	var r := _ability(&"r", "Трансформация", "R", AbilityDef.CastType.SELF, 26.0, 90.0, 60.0, 12.0, 3.0, Color(1.0, 0.6, 0.25), 6)
	r.behavior = AbilityDef.Behavior.TRANSFORM
	r.shape = AbilityDef.Shape.CIRCLE
	r.duration = 0.7
	r.charge_time = 1.2
	r.run_speed = 14.0
	r.pull_radius = 3.0
	r.turret_lifetime = 8.0
	out.append(r)
	return out


static func _talent(id: String, hero_id: String, tier: int, title: String, description: String) -> TalentDef:
	var t := TalentDef.new()
	t.id = id
	t.hero_id = hero_id
	t.tier = tier
	t.title = title
	t.description = description
	return t


## Атлас: 3 ряда × 3. Уровни выбора — 3 / 6 / 9.
static func atlas_talents() -> Array[TalentDef]:
	var out: Array[TalentDef] = []
	out.append(_talent("atlas_ricochet", "atlas", 1, "Рикошет",
		"Q отскакивает в ближайшего врага; отскок может критовать."))
	out.append(_talent("atlas_energon_edge", "atlas", 1, "Энергонное лезвие",
		"Третий выстрел Q бьёт шире и сильнее."))
	out.append(_talent("atlas_jump", "atlas", 1, "Тяжёлый прыжок",
		"E меняется на прыжок-слэм со станом."))
	out.append(_talent("atlas_reflect", "atlas", 2, "Отражающая стойка",
		"W держится дольше и бьёт в ответ сильнее."))
	out.append(_talent("atlas_shield", "atlas", 2, "Командирский щит",
		"Заряды решимости дают щит."))
	out.append(_talent("atlas_repair", "atlas", 2, "Ремонтный отсек",
		"Турель R лечит Атласа, пока стоит."))
	out.append(_talent("atlas_turret_shield", "atlas", 3, "Турель-щит",
		"При появлении турели Атлас получает щит 20% HP."))
	out.append(_talent("atlas_steer", "atlas", 3, "Таран с подруливанием",
		"R дольше едет; за 3+ задетых врага возвращает 30% КД."))
	out.append(_talent("atlas_artillery", "atlas", 3, "Последний рубеж",
		"R вместо грузовика сразу ставит усиленную артиллерию на 6 с."))
	return out


static func talents_for(hero_id: String) -> Array[TalentDef]:
	if hero_id == "atlas":
		return atlas_talents()
	return []


static func talent_by_id(hero_id: String, id: String) -> TalentDef:
	for t in talents_for(hero_id):
		if t.id == id:
			return t
	return null


## Кэнта: синоби. Q — метка кунаем, W — блинк за спину, E — конус клинков,
## R — серия рывков-ударов по меткам и казнь помеченных.
static func kenta_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var q := _ability(&"q", "Кунай-метка", "Q", AbilityDef.CastType.PROJECTILE, 3.5, 20.0, 45.0, 9.0, 0.6, Color(0.75, 0.55, 1.0))
	q.behavior = AbilityDef.Behavior.MARK
	q.shape = AbilityDef.Shape.LINE
	q.mark_duration = 4.0
	q.mark_bonus = 0.25
	out.append(q)
	var w := _ability(&"w", "Шаг за спину", "W", AbilityDef.CastType.DASH, 10.0, 30.0, 15.0, 6.5, 1.4, Color(0.6, 0.4, 0.9))
	w.behavior = AbilityDef.Behavior.BLINK
	w.shape = AbilityDef.Shape.LINE
	w.behind_target = true
	out.append(w)
	var e := _ability(&"e", "Веер клинков", "E", AbilityDef.CastType.GROUND_AOE, 8.0, 35.0, 55.0, 6.0, 2.4, Color(0.9, 0.4, 1.0))
	e.behavior = AbilityDef.Behavior.CONE
	e.shape = AbilityDef.Shape.CONE
	e.angle = 100.0
	e.slow_amount = 0.2
	e.slow_duration = 1.2
	out.append(e)
	var r := _ability(&"r", "Танец теней", "R", AbilityDef.CastType.SELF, 22.0, 80.0, 70.0, 0.0, 5.0, Color(0.5, 0.2, 0.8), 6)
	r.behavior = AbilityDef.Behavior.EXECUTE
	r.shape = AbilityDef.Shape.CIRCLE
	r.charges = 3
	r.execute_threshold = 0.35
	r.execute_bonus = 180.0
	out.append(r)
	return out


## Рин: снайпер-пилот. Q — пробивающая линия, W — мина/зона контроля,
## E — реактивный отскок с замедлением, R — дальний выстрел по изолированной цели.
static func rin_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var q := _ability(&"q", "Пронзающий выстрел", "Q", AbilityDef.CastType.PROJECTILE, 3.0, 20.0, 55.0, 10.0, 0.7, Color(0.5, 1.0, 0.7))
	q.behavior = AbilityDef.Behavior.LINE
	q.shape = AbilityDef.Shape.LINE
	out.append(q)
	var w := _ability(&"w", "Мина-ловушка", "W", AbilityDef.CastType.GROUND_AOE, 9.0, 40.0, 90.0, 9.0, 2.6, Color(0.4, 0.9, 0.6))
	w.behavior = AbilityDef.Behavior.PLACE
	w.shape = AbilityDef.Shape.CIRCLE
	w.duration = 8.0
	w.slow_amount = 0.35
	w.slow_duration = 2.0
	out.append(w)
	var e := _ability(&"e", "Реактивный отскок", "E", AbilityDef.CastType.DASH, 7.0, 20.0, 20.0, 5.0, 2.2, Color(0.85, 1.0, 0.9))
	e.behavior = AbilityDef.Behavior.LEAP
	e.shape = AbilityDef.Shape.CIRCLE
	e.slow_amount = 0.3
	e.slow_duration = 1.5
	out.append(e)
	var r := _ability(&"r", "Снайперский выстрел", "R", AbilityDef.CastType.PROJECTILE, 25.0, 70.0, 180.0, 14.0, 0.9, Color(0.3, 1.0, 0.5), 6)
	r.behavior = AbilityDef.Behavior.LINE
	r.shape = AbilityDef.Shape.LINE
	r.isolated_bonus = 0.5
	out.append(r)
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


## Мира: целитель-певица. Q — игла света, W — лечебная зона-аура,
## E — щит/ускорение союзнику, R — хор: массовое лечение+очистка.
## Пассивка: избыточное лечение превращается в щит.
static func mira_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var q := _ability(&"q", "Игла света", "Q", AbilityDef.CastType.PROJECTILE, 3.5, 20.0, 50.0, 9.0, 0.5, Color(0.55, 1.0, 0.75))
	q.behavior = AbilityDef.Behavior.LINE
	q.shape = AbilityDef.Shape.LINE
	out.append(q)
	var w := _ability(&"w", "Песнь исцеления", "W", AbilityDef.CastType.GROUND_AOE, 10.0, 35.0, 0.0, 7.0, 3.4, Color(0.7, 1.0, 0.8))
	w.behavior = AbilityDef.Behavior.ZONE
	w.shape = AbilityDef.Shape.CIRCLE
	w.duration = 4.0
	w.tick_interval = 0.5
	w.heal = 45.0
	out.append(w)
	var e := _ability(&"e", "Оберег-аккорд", "E", AbilityDef.CastType.SELF, 10.0, 30.0, 0.0, 8.0, 0.0, Color(0.85, 1.0, 0.9))
	e.behavior = AbilityDef.Behavior.SHIELD
	e.shape = AbilityDef.Shape.RING
	e.ally_target = true
	e.shield = 100.0
	e.duration = 4.0
	e.speed_bonus = 0.25
	out.append(e)
	var r := _ability(&"r", "Хор", "R", AbilityDef.CastType.TEAM_HEAL, 24.0, 80.0, 90.0, 0.0, 5.5, Color(0.5, 1.0, 0.7), 6)
	r.behavior = AbilityDef.Behavior.CLEANSE
	r.shape = AbilityDef.Shape.CIRCLE
	r.heal = 160.0
	out.append(r)
	return out


## Гром: громовержец. Q — молот-бумеранг, W — прыжок-слэм,
## E — статическое поле-аура, R — цепная молния. Пассивка: заряды от атак.
static func grom_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var q := _ability(&"q", "Молот-бумеранг", "Q", AbilityDef.CastType.PROJECTILE, 4.0, 25.0, 55.0, 8.0, 2.0, Color(1.0, 0.7, 0.35))
	q.behavior = AbilityDef.Behavior.BOOMERANG
	q.shape = AbilityDef.Shape.LINE
	out.append(q)
	var w := _ability(&"w", "Прыжок-слэм", "W", AbilityDef.CastType.DASH, 9.0, 30.0, 70.0, 5.0, 2.8, Color(0.8, 0.75, 0.6))
	w.behavior = AbilityDef.Behavior.LEAP
	w.shape = AbilityDef.Shape.CIRCLE
	w.stun_duration = 0.45
	out.append(w)
	var e := _ability(&"e", "Статическое поле", "E", AbilityDef.CastType.SELF, 12.0, 35.0, 18.0, 0.0, 3.0, Color(1.0, 0.85, 0.7))
	e.behavior = AbilityDef.Behavior.ZONE
	e.shape = AbilityDef.Shape.RING
	e.duration = 5.0
	e.tick_interval = 0.7
	e.follow_self = true
	out.append(e)
	var r := _ability(&"r", "Цепная молния", "R", AbilityDef.CastType.PROJECTILE, 26.0, 90.0, 100.0, 9.0, 0.8, Color(1.0, 0.55, 0.25), 6)
	r.behavior = AbilityDef.Behavior.CHAIN
	r.shape = AbilityDef.Shape.LINE
	r.chain_count = 4
	r.chain_radius = 4.5
	out.append(r)
	return out


## Тень: дуэлянт. Q — тень-удар, W — финт/приманка, E — стойка-парирование,
## R — теневой домен/телепорт-удар. Пассивка: бонус со спины.
static func ten_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var q := _ability(&"q", "Тень-удар", "Q", AbilityDef.CastType.PROJECTILE, 3.0, 20.0, 60.0, 8.0, 0.6, Color(0.6, 0.7, 1.0))
	q.behavior = AbilityDef.Behavior.LINE
	q.shape = AbilityDef.Shape.LINE
	out.append(q)
	var w := _ability(&"w", "Финт", "W", AbilityDef.CastType.SELF, 9.0, 30.0, 0.0, 5.0, 1.8, Color(0.45, 0.55, 0.9))
	w.behavior = AbilityDef.Behavior.DECOY
	w.shape = AbilityDef.Shape.CIRCLE
	w.duration = 5.0
	out.append(w)
	var e := _ability(&"e", "Стойка-парирование", "E", AbilityDef.CastType.SELF, 11.0, 30.0, 70.0, 0.0, 2.2, Color(0.55, 0.65, 1.0))
	e.behavior = AbilityDef.Behavior.PARRY
	e.shape = AbilityDef.Shape.CIRCLE
	e.duration = 1.2
	out.append(e)
	var r := _ability(&"r", "Теневой домен", "R", AbilityDef.CastType.DASH, 22.0, 80.0, 90.0, 7.0, 3.0, Color(0.4, 0.45, 0.85), 6)
	r.behavior = AbilityDef.Behavior.BLINK
	r.shape = AbilityDef.Shape.CIRCLE
	out.append(r)
	return out


## Варг: берсерк с двуручным мечом, по мотивам Guts. Тяжёлый, но с рывком.
static func varg_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Разрубающий взмах", "Q", AbilityDef.CastType.GROUND_AOE, 5.0, 25.0, 70.0, 5.0, 3.0, Color(1.0, 0.42, 0.30)))
	out.append(_ability(&"w", "Стальная воля", "W", AbilityDef.CastType.SELF, 14.0, 40.0, 60.0, 0.0, 3.2, Color(0.85, 0.30, 0.28)))
	out.append(_ability(&"e", "Волчий рывок", "E", AbilityDef.CastType.DASH, 9.0, 25.0, 0.0, 6.5, 0.0, Color(0.95, 0.86, 0.70)))
	out.append(_ability(&"r", "Берсерк", "R", AbilityDef.CastType.SELF, 26.0, 90.0, 130.0, 0.0, 4.2, Color(0.95, 0.20, 0.16), 6))
	return out


static func varg() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"varg"
	h.display_name = "Варг"
	h.max_hp = 950.0
	h.max_mana = 200.0
	h.move_speed = 5.2
	h.attack_range = 2.4
	h.attack_damage = 52.0
	h.attack_interval = 1.0
	h.ranged = false
	h.body_color = Color(0.56, 0.48, 0.50)
	h.abilities = varg_kit()
	return h


## Ткач: паутинный мобильный убийца. Уникальное: метка паутины (+25% урона).
static func tkach_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Паутина", "Q", AbilityDef.CastType.GROUND_AOE, 4.0, 25.0, 40.0, 8.0, 2.2, Color(0.82, 0.92, 1.0)))
	out.append(_ability(&"w", "Веб-рывок", "W", AbilityDef.CastType.DASH, 8.0, 25.0, 0.0, 7.0, 0.0, Color(0.7, 0.9, 1.0)))
	out.append(_ability(&"e", "Паучье чутьё", "E", AbilityDef.CastType.SELF, 12.0, 35.0, 80.0, 0.0, 2.4, Color(0.9, 0.97, 1.0)))
	out.append(_ability(&"r", "Кокон", "R", AbilityDef.CastType.GROUND_AOE, 24.0, 80.0, 60.0, 7.0, 3.2, Color(0.75, 0.88, 1.0), 6))
	return out


## Багряный: вампир-аристократ. Уникальное: остановка времени и вампиризм.
static func bagram_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Кровавый шип", "Q", AbilityDef.CastType.PROJECTILE, 3.5, 20.0, 55.0, 9.0, 0.5, Color(0.95, 0.25, 0.35)))
	out.append(_ability(&"w", "Испить", "W", AbilityDef.CastType.SELF, 12.0, 35.0, 90.0, 0.0, 2.6, Color(0.85, 0.2, 0.3)))
	out.append(_ability(&"e", "Послеобраз", "E", AbilityDef.CastType.DASH, 8.0, 20.0, 0.0, 6.0, 0.0, Color(0.95, 0.55, 0.45)))
	out.append(_ability(&"r", "Остановка времени", "R", AbilityDef.CastType.SELF, 26.0, 90.0, 40.0, 0.0, 4.0, Color(1.0, 0.85, 0.45), 6))
	return out


## Звёздный: стенд-боец. Уникальное: эхо стенда повторяет атаки.
static func zvezdny_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "ОРА-ОРА", "Q", AbilityDef.CastType.GROUND_AOE, 4.5, 25.0, 65.0, 4.0, 2.2, Color(0.75, 0.55, 1.0)))
	out.append(_ability(&"w", "Звёздный палец", "W", AbilityDef.CastType.PROJECTILE, 6.0, 25.0, 60.0, 8.0, 0.5, Color(0.65, 0.45, 1.0)))
	out.append(_ability(&"e", "Стенд-рывок", "E", AbilityDef.CastType.DASH, 8.0, 20.0, 0.0, 6.0, 0.0, Color(0.85, 0.75, 1.0)))
	out.append(_ability(&"r", "Эхо стенда", "R", AbilityDef.CastType.SELF, 24.0, 80.0, 50.0, 0.0, 2.0, Color(0.7, 0.45, 1.0), 6))
	return out


## Ассасин: скрытые клинки. Уникальное: казнь цели с низким HP.
static func assassin_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Скрытый клинок", "Q", AbilityDef.CastType.PROJECTILE, 3.0, 20.0, 70.0, 4.5, 0.4, Color(0.92, 0.9, 0.82)))
	out.append(_ability(&"w", "Прыжок веры", "W", AbilityDef.CastType.DASH, 7.0, 20.0, 0.0, 6.5, 0.0, Color(0.88, 0.86, 0.8)))
	out.append(_ability(&"e", "Парирование", "E", AbilityDef.CastType.SELF, 11.0, 30.0, 70.0, 0.0, 2.2, Color(0.95, 0.7, 0.6)))
	out.append(_ability(&"r", "Приговор", "R", AbilityDef.CastType.SELF, 22.0, 70.0, 120.0, 0.0, 3.0, Color(0.9, 0.2, 0.2), 6))
	return out


## Лис: ниндзя с теневым клоном. Уникальное: следующая способность кастуется дважды.
static func lis_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Кунай", "Q", AbilityDef.CastType.PROJECTILE, 3.0, 18.0, 50.0, 9.0, 0.4, Color(0.95, 0.7, 0.25)))
	out.append(_ability(&"w", "Спираль", "W", AbilityDef.CastType.GROUND_AOE, 8.0, 35.0, 55.0, 7.0, 2.6, Color(1.0, 0.55, 0.2)))
	out.append(_ability(&"e", "Теневой клон", "E", AbilityDef.CastType.SELF, 14.0, 30.0, 0.0, 0.0, 0.0, Color(0.6, 0.8, 1.0)))
	out.append(_ability(&"r", "Расенган", "R", AbilityDef.CastType.SELF, 22.0, 80.0, 120.0, 0.0, 3.2, Color(0.5, 0.85, 1.0), 6))
	return out


static func tkach() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"tkach"
	h.display_name = "Ткач"
	h.max_hp = 560.0
	h.max_mana = 260.0
	h.move_speed = 6.1
	h.attack_range = 2.2
	h.attack_damage = 50.0
	h.attack_interval = 0.8
	h.ranged = false
	# Нейтральный тинт: красно-синие панели костюма заданы вершинными цветами и не сливаются с врагами.
	h.body_color = Color(0.86, 0.88, 0.96)
	h.abilities = tkach_kit()
	return h


static func bagram() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"bagram"
	h.display_name = "Багряный"
	h.max_hp = 620.0
	h.max_mana = 320.0
	h.move_speed = 5.4
	h.attack_range = 2.2
	h.attack_damage = 46.0
	h.attack_interval = 0.85
	h.ranged = false
	h.body_color = Color(0.85, 0.72, 0.48)
	h.abilities = bagram_kit()
	return h


static func zvezdny() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"zvezdny"
	h.display_name = "Звёздный"
	h.max_hp = 680.0
	h.max_mana = 280.0
	h.move_speed = 5.5
	h.attack_range = 2.3
	h.attack_damage = 52.0
	h.attack_interval = 0.85
	h.ranged = false
	h.body_color = Color(0.30, 0.34, 0.62)
	h.abilities = zvezdny_kit()
	return h


static func assassin() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"assassin"
	h.display_name = "Ассасин"
	h.max_hp = 520.0
	h.max_mana = 240.0
	h.move_speed = 6.3
	h.attack_range = 2.2
	h.attack_damage = 55.0
	h.attack_interval = 0.75
	h.ranged = false
	h.body_color = Color(0.88, 0.86, 0.80)
	h.abilities = assassin_kit()
	return h


static func lis() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"lis"
	h.display_name = "Лис"
	h.max_hp = 600.0
	h.max_mana = 260.0
	h.move_speed = 6.0
	h.attack_range = 2.2
	h.attack_damage = 48.0
	h.attack_interval = 0.8
	h.ranged = false
	h.body_color = Color(0.92, 0.52, 0.16)
	h.abilities = lis_kit()
	return h


## Жало: адский ниндзя с гарпуном. Уникальное: гарпун стягивает врагов, добивание.
static func zhalo_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Гарпун", "Q", AbilityDef.CastType.PROJECTILE, 6.0, 25.0, 60.0, 10.0, 0.5, Color(1.0, 0.72, 0.18)))
	out.append(_ability(&"w", "Огненное дыхание", "W", AbilityDef.CastType.GROUND_AOE, 9.0, 35.0, 55.0, 6.0, 2.6, Color(1.0, 0.42, 0.12)))
	out.append(_ability(&"e", "Тень преисподней", "E", AbilityDef.CastType.DASH, 8.0, 20.0, 0.0, 6.0, 0.0, Color(1.0, 0.82, 0.4)))
	out.append(_ability(&"r", "Фаталити", "R", AbilityDef.CastType.SELF, 22.0, 70.0, 130.0, 0.0, 3.0, Color(0.95, 0.2, 0.1), 6))
	return out


## Милосердие: ангел-хранитель. Уникальное: рывок к раненому союзнику и лечение.
static func milost_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Луч света", "Q", AbilityDef.CastType.PROJECTILE, 3.5, 20.0, 45.0, 9.0, 0.5, Color(0.85, 0.95, 1.0)))
	out.append(_ability(&"w", "Благодать", "W", AbilityDef.CastType.SELF, 11.0, 35.0, 85.0, 0.0, 3.0, Color(1.0, 0.88, 0.55)))
	out.append(_ability(&"e", "Ангел-хранитель", "E", AbilityDef.CastType.DASH, 12.0, 30.0, 0.0, 8.0, 0.0, Color(1.0, 0.95, 0.8)))
	out.append(_ability(&"r", "Хор небес", "R", AbilityDef.CastType.TEAM_HEAL, 24.0, 80.0, 100.0, 0.0, 5.5, Color(0.9, 1.0, 0.75), 6))
	return out


## Пепел: спартанский берсерк. Уникальное: вампиризм и ярость при низком HP.
static func pepel_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Клинки Хаоса", "Q", AbilityDef.CastType.GROUND_AOE, 4.5, 25.0, 65.0, 5.0, 2.8, Color(0.95, 0.38, 0.22)))
	out.append(_ability(&"w", "Ярость", "W", AbilityDef.CastType.SELF, 12.0, 40.0, 80.0, 0.0, 2.5, Color(1.0, 0.5, 0.3)))
	out.append(_ability(&"e", "Рывок спартанца", "E", AbilityDef.CastType.DASH, 9.0, 25.0, 0.0, 6.0, 0.0, Color(1.0, 0.75, 0.55)))
	out.append(_ability(&"r", "Пепел войны", "R", AbilityDef.CastType.SELF, 25.0, 85.0, 120.0, 0.0, 4.0, Color(0.9, 0.25, 0.15), 6))
	return out


## Клинок: разведчик с крюком. Уникальное: после рывка следующий удар усилен.
static func klinok_kit() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	out.append(_ability(&"q", "Двойной разрез", "Q", AbilityDef.CastType.PROJECTILE, 3.0, 20.0, 60.0, 4.5, 0.4, Color(0.82, 0.92, 0.78)))
	out.append(_ability(&"w", "Крюк-кошка", "W", AbilityDef.CastType.DASH, 7.0, 20.0, 0.0, 7.5, 0.0, Color(0.75, 0.9, 0.7)))
	out.append(_ability(&"e", "Вертушка", "E", AbilityDef.CastType.GROUND_AOE, 8.0, 35.0, 55.0, 4.0, 2.4, Color(0.7, 0.95, 0.6)))
	out.append(_ability(&"r", "Клинок свободы", "R", AbilityDef.CastType.SELF, 22.0, 80.0, 120.0, 0.0, 3.2, Color(0.55, 0.9, 0.5), 6))
	return out


static func zhalo() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"zhalo"
	h.display_name = "Жало"
	h.max_hp = 560.0
	h.max_mana = 240.0
	h.move_speed = 6.2
	h.attack_range = 2.2
	h.attack_damage = 54.0
	h.attack_interval = 0.8
	h.ranged = false
	h.body_color = Color(0.88, 0.70, 0.20)
	h.abilities = zhalo_kit()
	return h


static func milost() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"milost"
	h.display_name = "Милосердие"
	h.max_hp = 540.0
	h.max_mana = 380.0
	h.move_speed = 5.2
	h.attack_range = 7.0
	h.attack_damage = 38.0
	h.attack_interval = 1.0
	h.ranged = true
	h.body_color = Color(0.92, 0.90, 0.82)
	h.abilities = milost_kit()
	return h


static func pepel() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"pepel"
	h.display_name = "Пепел"
	h.max_hp = 900.0
	h.max_mana = 220.0
	h.move_speed = 5.3
	h.attack_range = 2.3
	h.attack_damage = 50.0
	h.attack_interval = 0.9
	h.ranged = false
	h.body_color = Color(0.74, 0.62, 0.56)
	h.abilities = pepel_kit()
	return h


static func klinok() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"klinok"
	h.display_name = "Клинок"
	h.max_hp = 540.0
	h.max_mana = 240.0
	h.move_speed = 6.4
	h.attack_range = 2.2
	h.attack_damage = 56.0
	h.attack_interval = 0.75
	h.ranged = false
	h.body_color = Color(0.42, 0.48, 0.36)
	h.abilities = klinok_kit()
	return h


static func mira() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"mira"
	h.display_name = "Мира"
	h.max_hp = 560.0
	h.max_mana = 340.0
	h.move_speed = 5.2
	h.attack_range = 6.5
	h.attack_damage = 45.0
	h.attack_interval = 1.0
	h.ranged = true
	h.body_color = Color(0.5, 0.9, 0.7)
	h.abilities = mira_kit()
	return h


static func grom() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"grom"
	h.display_name = "Гром"
	h.max_hp = 900.0
	h.max_mana = 240.0
	h.move_speed = 5.0
	h.attack_range = 2.3
	h.attack_damage = 45.0
	h.attack_interval = 0.95
	h.ranged = false
	h.body_color = Color(0.85, 0.55, 0.3)
	h.abilities = grom_kit()
	return h


static func ten() -> HeroDef:
	var h := HeroDef.new()
	h.id = &"ten"
	h.display_name = "Тень"
	h.max_hp = 500.0
	h.max_mana = 240.0
	h.move_speed = 6.4
	h.attack_range = 2.0
	h.attack_damage = 58.0
	h.attack_interval = 0.8
	h.ranged = false
	h.body_color = Color(0.42, 0.48, 0.8)
	h.abilities = ten_kit()
	return h


static func hero_list() -> Array[String]:
	return [
		"atlas", "kenta", "rin", "mira", "grom", "ten", "varg",
		"tkach", "bagram", "zvezdny", "assassin", "lis",
		"zhalo", "milost", "pepel", "klinok",
	]


static func hero_by_id(id: String) -> HeroDef:
	match id:
		"kenta":
			return kenta()
		"rin":
			return rin()
		"mira":
			return mira()
		"grom":
			return grom()
		"ten":
			return ten()
		"varg":
			return varg()
		"tkach":
			return tkach()
		"bagram":
			return bagram()
		"zvezdny":
			return zvezdny()
		"assassin":
			return assassin()
		"lis":
			return lis()
		"zhalo":
			return zhalo()
		"milost":
			return milost()
		"pepel":
			return pepel()
		"klinok":
			return klinok()
		_:
			return atlas()


static func skin_count() -> int:
	return 3


const SKIN_NAMES := {
	"atlas": ["Стальной", "Пепельный"],
	"kenta": ["Школа Волка", "Лунный клинок"],
	"rin": ["Алый пилот", "Ночной прицел"],
	"mira": ["Тёплый свет", "Холодный хор"],
	"grom": ["Золотой кузнец", "Угольный молот"],
	"ten": ["Тень разлома", "Багровый шёпот"],
	"varg": ["Чёрный меч", "Волчья ярость"],
	"tkach": ["Алый ткач", "Ночная паутина"],
	"bagram": ["Золотой вампир", "Кровавая луна"],
	"zvezdny": ["Звёздный стенд", "Фиолетовое эхо"],
	"assassin": ["Белое братство", "Призрак Венеции"],
	"lis": ["Оранжевый лис", "Лунный клон"],
	"zhalo": ["Адское пламя", "Жёлтый демон"],
	"milost": ["Небесная", "Золотой хор"],
	"pepel": ["Пепел Спарты", "Багровый пепел"],
	"klinok": ["Разведкорпус", "Ночной клинок"],
}


static func skin_name(id: String, index: int) -> String:
	if index <= 0:
		return "Стандарт"
	var names: Array = SKIN_NAMES.get(id, ["Светлый", "Тёмный"])
	return str(names[(index - 1) % maxi(names.size(), 1)])


## 2 скина + стандарт. Меняют тело, свечение и цвет VFX, а не только оттенок.
static func skin_palette(id: String, index: int) -> Dictionary:
	var base: Color = hero_by_id(id).body_color
	var body := base
	var accent := Color(0.66, 0.86, 1.0)
	var vfx := Color(0.70, 0.86, 1.0)
	match index % 3:
		1:
			body = base.lightened(0.22).lerp(Color(0.92, 0.86, 0.70), 0.18)
			accent = Color(1.0, 0.78, 0.38)
			vfx = Color(1.0, 0.70, 0.30)
		2:
			body = base.darkened(0.28).lerp(Color(0.46, 0.30, 0.68), 0.22)
			accent = Color(0.62, 0.96, 0.92)
			vfx = Color(0.45, 0.90, 1.0)
	return {"body": body, "accent": accent, "vfx": vfx, "name": skin_name(id, index)}


static func _relic(id: String, title: String, description: String, kind: RelicDef.Kind, value: float) -> RelicDef:
	var r := RelicDef.new()
	r.id = id
	r.title = title
	r.description = description
	r.kind = kind
	r.value = value
	return r


static func relic_pool() -> Array[RelicDef]:
	var out: Array[RelicDef] = []
	out.append(_relic("damage", "Осколок ярости", "+15% урона способностей", RelicDef.Kind.DAMAGE, 0.15))
	out.append(_relic("damage2", "Клинок разлома", "+10% урона способностей", RelicDef.Kind.DAMAGE, 0.10))
	out.append(_relic("cooldown", "Песочные часы", "−12% кулдаунов", RelicDef.Kind.COOLDOWN, 0.12))
	out.append(_relic("heal", "Тёплый уголь", "+25% лечения", RelicDef.Kind.HEAL, 0.25))
	out.append(_relic("heal2", "Сердце очага", "+15% лечения", RelicDef.Kind.HEAL, 0.15))
	out.append(_relic("dash", "Шипастый шаг", "Блинк бьёт врагов вокруг точки", RelicDef.Kind.DASH_DAMAGE, 40.0))
	out.append(_relic("dash2", "Тяжёлый шаг", "Блинк бьёт сильнее", RelicDef.Kind.DASH_DAMAGE, 25.0))
	return out


static func random_modifier() -> Dictionary:
	var pool := modifier_pool()
	return pool[Game.rng.randi_range(0, pool.size() - 1)]


static func modifier_pool() -> Array[Dictionary]:
	return [
		{"id": "normal", "title": "Обычная вылазка", "damage": 1.0, "hp": 1.0, "speed": 1.0},
		{"id": "rage", "title": "Ярость разлома: +25% урона, −15% HP", "damage": 1.25, "hp": 0.85, "speed": 1.0},
		{"id": "tough", "title": "Стойкость: +25% HP, −10% урона", "damage": 0.90, "hp": 1.25, "speed": 1.0},
		{"id": "swift", "title": "Быстрый шаг: +15% скорости, −10% HP", "damage": 1.0, "hp": 0.90, "speed": 1.15},
		{"id": "glass", "title": "Стеклянный клинок: +40% урона, −25% HP", "damage": 1.40, "hp": 0.75, "speed": 1.0},
	]


static func random_item() -> ItemDef:
	var pool := item_pool()
	var item: ItemDef = pool[Game.rng.randi_range(0, pool.size() - 1)]
	if Game.rng.randf() < 0.65:
		item = _with_affix(item)
	return item


static func _with_affix(base: ItemDef) -> ItemDef:
	var item := base.duplicate() as ItemDef
	match Game.rng.randi_range(0, 3):
		0:
			item.damage += 0.05
			item.title += " +5% урона"
		1:
			item.hp += 25.0
			item.title += " +25 HP"
		2:
			item.cooldown *= 0.95
			item.title += " −5% кд"
		_:
			item.heal += 0.05
			item.title += " +5% лечения"
	return item


static func item_pool() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	out.append(_gear("blade", "Клинок разлома", "Оружие: +12% урона", ItemDef.Slot.WEAPON, 1.12, 0.0, 1.0, 1.0, ItemDef.Rarity.COMMON, 25, ""))
	out.append(_gear("hammer", "Тяжёлый молот", "Оружие: +20% урона", ItemDef.Slot.WEAPON, 1.20, 0.0, 1.0, 1.0, ItemDef.Rarity.MAGIC, 60, ""))
	out.append(_gear("plate", "Панцирь стража", "Броня: +150 HP", ItemDef.Slot.ARMOR, 1.0, 150.0, 1.0, 1.0, ItemDef.Rarity.RARE, 75, "res://assets/ui/kenney/relic_heal.png"))
	out.append(_gear("cloak", "Мантия ветра", "Броня: +80 HP", ItemDef.Slot.ARMOR, 1.0, 80.0, 1.0, 1.0, ItemDef.Rarity.COMMON, 30, "res://assets/ui/kenney/relic_heal.png"))
	out.append(_gear("hourglass", "Часы Оракула", "Талисман: −10% кулдаунов", ItemDef.Slot.TRINKET, 1.0, 0.0, 0.90, 1.0, ItemDef.Rarity.MAGIC, 55, "res://assets/ui/kenney/relic_cooldown.png"))
	out.append(_gear("ember", "Сердце очага", "Талисман: +20% лечения", ItemDef.Slot.TRINKET, 1.0, 0.0, 1.0, 1.20, ItemDef.Rarity.RARE, 70, "res://assets/ui/kenney/relic_heal.png"))
	return out


static func consumable_pool() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	var hp := _consumable("potion_hp", "Зелье жизни", "Восстанавливает 40% здоровья.", 18, "res://assets/ui/kenney/ability_team_heal.png")
	hp.heal_percent = 0.40
	out.append(hp)
	var mana := _consumable("potion_mana", "Эликсир маны", "Восстанавливает 60 маны.", 18, "res://assets/ui/kenney/ability_self.png")
	mana.mana_restore = 60.0
	out.append(mana)
	var fire := _consumable("scroll_fire", "Свиток огня", "Урон 120 по площади вокруг героя.", 45, "res://assets/ui/kenney/ability_ground_aoe.png")
	fire.area_damage = 120.0
	fire.area_radius = 3.5
	fire.max_stack = 3
	out.append(fire)
	return out


static func material_pool() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	var dust := ItemDef.new()
	dust.id = "relic_dust"
	dust.title = "Реликтовая пыль"
	dust.description = "Материал для улучшений."
	dust.kind = ItemDef.Kind.MATERIAL
	dust.rarity = ItemDef.Rarity.COMMON
	dust.icon_path = "res://assets/ui/items/relic_dust.png"
	dust.price = 5
	dust.stackable = true
	dust.max_stack = 99
	out.append(dust)
	return out


static func item_by_id(id: String) -> ItemDef:
	for pool in [item_pool(), consumable_pool(), material_pool()]:
		for it in pool:
			if it.id == id:
				return it
	return null


static func vendor_ids() -> Array[String]:
	return ["blade", "hammer", "plate", "cloak", "hourglass", "ember", "potion_hp", "potion_mana", "scroll_fire"]


static func vendor_consumable_ids() -> Array[String]:
	return ["potion_hp", "potion_mana", "scroll_fire"]


# --- Аффиксы предметов -------------------------------------------------------

const AFFIXES := [
	{"id": "dmg", "stat": "damage", "min": 4, "max": 10},
	{"id": "hp", "stat": "hp", "min": 15, "max": 45},
	{"id": "cd", "stat": "cooldown", "min": 3, "max": 7},
	{"id": "heal", "stat": "heal", "min": 4, "max": 10},
]


static func rarity_name(rarity: int) -> String:
	return ["Обычный", "Магический", "Редкий", "Эпический"][clampi(rarity, 0, 3)]


static func affix_count(rarity: int) -> int:
	return clampi(rarity, 0, 3)


## Редкость дропа: обычный 50%, магический 32%, редкий 15%, эпический 3%.
## luck сдвигает шкалу в сторону старших редкостей (элиты/боссы).
static func roll_rarity(luck := 0.0) -> int:
	var roll := Game.rng.randf() * 100.0 - luck
	if roll < 3.0:
		return ItemDef.Rarity.EPIC
	if roll < 18.0:
		return ItemDef.Rarity.RARE
	if roll < 50.0:
		return ItemDef.Rarity.MAGIC
	return ItemDef.Rarity.COMMON


static func roll_affixes(rarity: int, rng: RandomNumberGenerator = null) -> Array:
	var random := rng if rng != null else Game.rng
	var count := affix_count(rarity)
	var out: Array = []
	var used: Array[String] = []
	while out.size() < count:
		var spec: Dictionary = AFFIXES[random.randi_range(0, AFFIXES.size() - 1)]
		var id := String(spec["id"])
		if used.has(id):
			continue
		used.append(id)
		var value := random.randi_range(int(spec["min"]), int(spec["max"]))
		out.append({"id": id, "stat": String(spec["stat"]), "value": value})
	return out


static func affix_text(affix: Dictionary) -> String:
	var value := int(affix.get("value", 0))
	match String(affix.get("id", "")):
		"dmg":
			return "+%d%% урона" % value
		"hp":
			return "+%d HP" % value
		"cd":
			return "−%d%% КД" % value
		"heal":
			return "+%d%% лечения" % value
	return ""


## Эффективные статы экземпляра: база ItemDef + аффиксы.
static func item_stats(def: ItemDef, affixes: Array) -> Dictionary:
	var out := {
		"damage": def.damage, "hp": def.hp,
		"cooldown": def.cooldown, "heal": def.heal,
	}
	for raw in affixes:
		if raw == null or not raw is Dictionary:
			continue
		var affix: Dictionary = raw
		var value := int(affix.get("value", 0))
		match String(affix.get("stat", "")):
			"damage":
				out["damage"] = float(out["damage"]) + float(value) / 100.0
			"hp":
				out["hp"] = float(out["hp"]) + float(value)
			"cooldown":
				out["cooldown"] = maxf(0.5, float(out["cooldown"]) * (1.0 - float(value) / 100.0))
			"heal":
				out["heal"] = float(out["heal"]) + float(value) / 100.0
	return out


## Экземпляр случайного снаряжения для дропа. luck — сдвиг к редким.
static func random_gear_instance(luck := 0.0) -> Dictionary:
	var pool := item_pool()
	var def: ItemDef = pool[Game.rng.randi_range(0, pool.size() - 1)]
	var rarity := roll_rarity(luck)
	return {
		"id": def.id, "qty": 1, "rarity": rarity,
		"affixes": roll_affixes(rarity),
	}


## Витрина торговца: без обычных предметов, 1–3 аффикса.
static func random_vendor_offer() -> Dictionary:
	var pool := item_pool()
	var def: ItemDef = pool[Game.rng.randi_range(0, pool.size() - 1)]
	var rarity := ItemDef.Rarity.MAGIC
	var roll := Game.rng.randf()
	if roll < 0.18:
		rarity = ItemDef.Rarity.EPIC
	elif roll < 0.55:
		rarity = ItemDef.Rarity.RARE
	return {
		"id": def.id, "qty": 1, "rarity": rarity,
		"affixes": roll_affixes(rarity),
	}


static func _gear(id: String, title: String, description: String, slot: ItemDef.Slot, damage: float, hp: float, cooldown: float, heal: float, rarity: ItemDef.Rarity, price: int, icon: String) -> ItemDef:
	var it := _item(id, title, description, slot, damage, hp, cooldown, heal)
	it.rarity = rarity
	it.price = price
	it.icon_path = "res://assets/ui/items/%s.png" % id
	return it


static func _consumable(id: String, title: String, description: String, price: int, icon: String) -> ItemDef:
	var it := ItemDef.new()
	it.id = id
	it.title = title
	it.description = description
	it.kind = ItemDef.Kind.CONSUMABLE
	it.slot = ItemDef.Slot.TRINKET
	it.price = price
	it.icon_path = "res://assets/ui/items/%s.png" % id
	it.stackable = true
	it.max_stack = 5
	return it


static func _item(id: String, title: String, description: String, slot: ItemDef.Slot, damage: float, hp: float, cooldown: float, heal: float) -> ItemDef:
	var it := ItemDef.new()
	it.id = id
	it.title = title
	it.description = description
	it.slot = slot
	it.damage = damage
	it.hp = hp
	it.cooldown = cooldown
	it.heal = heal
	return it


static func skin_color(id: String, index: int) -> Color:
	return skin_palette(id, index)["body"]


## Совместимость: команда 0 — Атлас, команда 1 — Кэнта.
static func hero(team: int) -> HeroDef:
	return atlas() if team == 0 else kenta()


static func _spawn(kind: SpawnDef.Kind, count: int, at: Vector3, spread := 1.5, team := 1, tier := 1.0) -> SpawnDef:
	var s := SpawnDef.new()
	s.kind = kind
	s.count = count
	s.team = team
	s.at = at
	s.spread = spread
	s.tier = tier
	return s


static func _stage(
	title: String,
	delay: float,
	spawns: Array[SpawnDef],
	kind := EncounterStage.Kind.SPAWNS,
	hold_seconds := 45.0,
	wave_interval := 9.0
) -> EncounterStage:
	var st := EncounterStage.new()
	st.title = title
	st.delay = delay
	st.spawns = spawns
	st.kind = kind
	st.hold_seconds = hold_seconds
	st.wave_interval = wave_interval
	return st


static func _hinted(stage: EncounterStage, hint: String) -> EncounterStage:
	stage.hint = hint
	return stage


## Демо-энкаунтер: волна → элита → босс → башня.
static func encounter_demo() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"prologue"
	e.display_name = "Пролог: прорыв"
	e.mission_id = "prologue"
	e.title = "Прорыв"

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
	stages.append(_hinted(_stage("Передовой отряд", 2.0, s1), "ПКМ по врагу — автоатака. Удерживайте Q, чтобы прицелиться."))
	stages.append(_hinted(_stage("Элита", 2.0, s2), "Элита толще обычных. Не стойте в её ударах."))
	stages.append(_hinted(_stage("Страж", 2.0, s3), "Красное кольцо — удар по площади. Выйдите из него до вспышки."))
	stages.append(_hinted(_stage("Разрушь башни", 1.0, s4, EncounterStage.Kind.TOWER), "Внутренняя башня откроется после внешней."))
	e.stages = stages
	return e


## Миссия 2: удержать ядро 45 секунд, затем убить стража.
static func mission_defense() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"defense"
	e.display_name = "Оборона ядра"
	e.mission_id = "defense"
	e.title = "Оборона"

	var hold: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.MINION, 3, Vector3(-6.0, 0.0, 0.0), 2.6),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-12.0, 0.0, 1.0), 1.5, 0),
	]
	var boss: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.BOSS, 1, Vector3(-4.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-8.0, 0.0, 1.0), 1.5),
	]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(_stage("Держи ядро", 1.0, hold, EncounterStage.Kind.HOLD, 45.0, 9.0), "Держитесь 45 секунд. Волны идут постоянно."))
	stages.append(_hinted(_stage("Страж ядра", 2.0, boss), "Страж бьёт по площади. Двигайтесь после метки."))
	e.stages = stages
	return e


## Миссия 3: только босс и свита, без башни.
static func mission_warden() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"warden"
	e.display_name = "Страж"
	e.mission_id = "warden"
	e.title = "Страж"

	var spawns: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.BOSS, 1, Vector3(-4.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.MINION, 3, Vector3(-9.0, 0.0, 1.2), 1.8),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-11.0, 0.0, -0.8), 1.5, 0),
	]
	var stages: Array[EncounterStage] = []
	stages.append(_hinted(_stage("Убей стража", 1.0, spawns), "Босс бьёт по площади. Бейте и уходите из телеграфа."))
	e.stages = stages
	return e


## Миссия-обучение: манекены, способности, мини-босс.
static func mission_tutorial() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"tutorial"
	e.display_name = "Обучение"
	e.mission_id = "tutorial"
	e.title = "Обучение"

	var s1: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.DUMMY, 1, Vector3(-10.9, 0.0, -1.2), 0.15),
		_spawn(SpawnDef.Kind.DUMMY, 1, Vector3(-10.4, 0.0, 0.0), 0.15),
		_spawn(SpawnDef.Kind.DUMMY, 1, Vector3(-10.9, 0.0, 1.2), 0.15),
	]
	var s2: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.DUMMY, 1, Vector3(-10.2, 0.0, -0.9), 0.15),
		_spawn(SpawnDef.Kind.DUMMY, 1, Vector3(-10.2, 0.0, 0.9), 0.15),
	]
	var s3: Array[SpawnDef] = [_spawn(SpawnDef.Kind.BOSS, 1, Vector3(-6.0, 0.0, 0.0), 0.5)]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(_stage("Проверка оружия", 1.0, s1), "ПКМ по манекену — автоатака. Цель подсвечивается кольцом."))
	stages.append(_hinted(_stage("Способности", 1.5, s2), "Удерживайте Q/W/E/R — радиус и линия. Отпустите — каст. Двойное нажатие — каст в себя. I — инвентарь, 1/2/3 — расходники."))
	stages.append(_hinted(_stage("Мини-босс", 1.5, s3), "Красное кольцо — удар по площади. Выйдите из него. Alt+ЛКМ — пинг команде."))
	e.stages = stages
	return e


## Миссия-эскорт: провести ядро через засады.
static func mission_escort() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"escort"
	e.display_name = "Эскорт ядра"
	e.mission_id = "escort"
	e.title = "Эскорт"

	var ambush: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.MINION, 3, Vector3(-4.0, 0.0, 3.0), 2.0),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(4.0, 0.0, -3.0), 2.0),
	]
	var st := _stage("Проведи ядро", 1.0, ambush, EncounterStage.Kind.ESCORT)
	var path: Array[Vector3] = [Vector3(-12.0, 0.0, 0.0), Vector3(14.0, 0.0, 0.0)]
	st.escort_path = path
	st.ambush_interval = 9.0
	st.hint = "Ядро идёт само. Прикрывайте его: враги нападают волнами."
	var stages: Array[EncounterStage] = [st]
	e.stages = stages
	return e


## Миссия-охота: второй босс, дальний бой и метки.
static func mission_oracle() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"oracle"
	e.display_name = "Оракул"
	e.mission_id = "oracle"
	e.title = "Оракул"

	var spawns: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.ORACLE, 1, Vector3(-2.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.MINION, 4, Vector3(-7.0, 0.0, 1.2), 2.0),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-9.0, 0.0, -0.8), 1.5, 0),
	]
	var stages: Array[EncounterStage] = []
	stages.append(_hinted(_stage("Убей Оракула", 1.0, spawns), "Оракул бьёт по площади. После метки сразу уходите."))
	e.stages = stages
	return e


## Осада: две волны, элита, затем башни.
static func mission_siege() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"siege"
	e.display_name = "Осада"
	e.mission_id = "siege"
	e.title = "Осада"

	var s1: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.MINION, 4, Vector3(-9.0, 0.0, -1.0), 2.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-13.0, 0.0, 0.9), 1.5, 0),
	]
	var s2: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.ELITE, 1, Vector3(-6.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-8.0, 0.0, 1.0), 1.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-12.0, 0.0, -0.9), 1.4, 0),
	]
	var s3: Array[SpawnDef] = [_spawn(SpawnDef.Kind.MINION, 4, Vector3(-12.0, 0.0, 0.8), 1.6, 0)]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(_stage("Внешний двор", 1.5, s1), "Пробейтесь через двор, не теряя союзную волну."))
	stages.append(_hinted(_stage("Ворота", 2.0, s2), "Элита держит ворота. Снимите её."))
	stages.append(_hinted(_stage("Разрушь башни", 1.0, s3, EncounterStage.Kind.TOWER), "Без волны башня получает только 45% урона."))
	e.stages = stages
	return e


## Ритуал: удержать алтарь 30 секунд, затем Оракул.
static func mission_ritual() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"ritual"
	e.display_name = "Ритуал"
	e.mission_id = "ritual"
	e.title = "Ритуал"

	var hold: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.MINION, 3, Vector3(-6.0, 0.0, 0.0), 2.6),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-12.0, 0.0, 1.0), 1.5, 0),
	]
	var boss: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.ORACLE, 1, Vector3(-3.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-7.0, 0.0, 1.0), 1.5),
	]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(_stage("Держи алтарь", 1.0, hold, EncounterStage.Kind.HOLD, 30.0, 7.0), "Продержитесь 30 секунд. Волны идут чаще."))
	stages.append(_hinted(_stage("Оракул", 2.0, boss), "Оракул бьёт по площади. Уходите с метки."))
	e.stages = stages
	return e


## Колосс: третий босс с телеграфируемым рывком.
static func mission_colossus() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"colossus"
	e.display_name = "Колосс"
	e.mission_id = "colossus"
	e.title = "Колосс"

	var spawns: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.COLOSSUS, 1, Vector3(-3.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-7.0, 0.0, 1.0), 1.5),
		_spawn(SpawnDef.Kind.MINION, 2, Vector3(-10.0, 0.0, -0.8), 1.5, 0),
	]
	var stages: Array[EncounterStage] = []
	stages.append(_hinted(_stage("Убей Колосса", 1.0, spawns), "Синий круг — рывок. Выйдите из него до удара."))
	e.stages = stages
	return e


## Миссия 10: подземелье. Волны нежити → элита-вампир → хранитель и сундук.
static func catacombs_mission() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"catacombs"
	e.display_name = "Затонувшие катакомбы"
	e.mission_id = "catacombs"
	e.title = "Затонувшие катакомбы"

	var s1: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.SKELETON, 4, Vector3(-7.5, 0.0, -1.4), 2.0),
		_spawn(SpawnDef.Kind.ZOMBIE, 2, Vector3(-9.0, 0.0, 2.0), 1.6),
	]
	var s2: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.VAMPIRE, 1, Vector3(-5.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.SKELETON, 2, Vector3(-8.0, 0.0, 1.2), 1.5),
		_spawn(SpawnDef.Kind.ZOMBIE, 1, Vector3(-9.0, 0.0, -1.4), 1.2),
	]
	var s3: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.KEEPER, 1, Vector3(-3.0, 0.0, 0.0), 0.5),
		_spawn(SpawnDef.Kind.SKELETON, 2, Vector3(-7.0, 0.0, 1.4), 1.5),
	]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(
		_stage("Затопленный придел", 1.5, s1),
		"Нежить поднимается из воды. Бейте по одному, не стойте в толпе."
	))
	stages.append(_hinted(
		_stage("Кровавый вампир", 1.5, s2),
		"Вампир — элита. Скелеты прикрывают его с флангов."
	))
	stages.append(_hinted(
		_stage("Хранитель катакомб", 2.0, s3),
		"Красный круг — удар по площади. После хранителя откройте сундук (F)."
	))
	e.stages = stages
	return e


## Миссия 11: затопленная пещера. Призраки → элита-плакальщица → патриарх и сундук.
static func sunken_cave_mission() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"sunken_cave"
	e.display_name = "Затопленная пещера"
	e.mission_id = "sunken_cave"
	e.title = "Затопленная пещера"

	var s1: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.GHOST, 4, Vector3(-7.0, 0.0, -1.2), 2.2),
	]
	var s2: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.GHOST, 1, Vector3(-4.0, 0.0, 0.0), 0.4, 1, 1.6),
		_spawn(SpawnDef.Kind.GHOST, 2, Vector3(-8.0, 0.0, 1.6), 1.6),
	]
	var s3: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.GHOST, 1, Vector3(2.0, 0.0, 0.0), 0.4, 1, 3.2),
		_spawn(SpawnDef.Kind.GHOST, 2, Vector3(-3.0, 0.0, 1.8), 1.6),
	]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(
		_stage("Затопленный грот", 1.5, s1),
		"Призраки выходят из воды. Их касание тянет к земле — не стойте в толпе."
	))
	stages.append(_hinted(
		_stage("Плакальщица", 1.5, s2),
		"Элита-призрак крепче обычных. Сначала снимите сопровождающих."
	))
	stages.append(_hinted(
		_stage("Утопленный патриарх", 2.0, s3),
		"Синий круг — погребальный вой. После патриарха откройте сундук (F)."
	))
	e.stages = stages
	return e


## Миссия 12: деревня под пеплом. Нежить → вампир-элита → Пепельный барон и сундук.
static func ash_village_mission() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"ash_village"
	e.display_name = "Деревня под пеплом"
	e.mission_id = "ash_village"
	e.title = "Деревня под пеплом"

	var s1: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.SKELETON, 5, Vector3(-4.0, 0.0, -1.6), 2.4),
		_spawn(SpawnDef.Kind.ZOMBIE, 2, Vector3(-5.5, 0.0, 2.4), 1.6),
	]
	var s2: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.VAMPIRE, 1, Vector3(0.0, 0.0, 0.0), 0.5, 1, 1.5),
		_spawn(SpawnDef.Kind.VAMPIRE, 2, Vector3(-3.5, 0.0, 1.8), 1.6, 1, 1.2),
	]
	var s3: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.VAMPIRE, 1, Vector3(11.0, 0.0, 0.0), 0.5, 1, 1.9),
		_spawn(SpawnDef.Kind.SKELETON, 2, Vector3(8.5, 0.0, 1.4), 1.5),
	]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(
		_stage("Пепельный двор", 1.5, s1),
		"Нежить поднялась из могильника. Скелеты хрупкие, зомби медленные — не дайте себя окружить."
	))
	stages.append(_hinted(
		_stage("Кровавый вампир", 1.5, s2),
		"Вампир-элита крепче обычных. Держитесь у домов и снимите свиту по одному."
	))
	stages.append(_hinted(
		_stage("Пепельный барон", 2.0, s3),
		"Красный круг — удар по площади. После барона откройте сундук у фермы (F)."
	))
	e.stages = stages
	return e


## Миссия 13: павшая цитадель. Двор нежити → кровавые стражи → Хранитель цитадели.
static func citadel_mission() -> EncounterDef:
	var e := EncounterDef.new()
	e.id = &"citadel"
	e.display_name = "Павшая цитадель"
	e.mission_id = "citadel"
	e.title = "Павшая цитадель"

	var s1: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.SKELETON, 4, Vector3(-8.0, 0.0, -0.8), 2.0),
		_spawn(SpawnDef.Kind.ZOMBIE, 2, Vector3(-9.5, 0.0, 2.6), 1.6),
	]
	var s2: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.VAMPIRE, 1, Vector3(-4.0, 0.0, -0.4), 0.5, 1, 1.3),
		_spawn(SpawnDef.Kind.VAMPIRE, 1, Vector3(-5.2, 0.0, 2.2), 1.2, 1, 1.3),
		_spawn(SpawnDef.Kind.KEEPER, 1, Vector3(-7.5, 0.0, -2.6), 0.5, 1, 1.2),
	]
	var s3: Array[SpawnDef] = [
		_spawn(SpawnDef.Kind.KEEPER, 1, Vector3(3.0, 0.0, 0.0), 0.5, 1, 2.0),
		_spawn(SpawnDef.Kind.SKELETON, 2, Vector3(1.0, 0.0, 1.8), 1.2),
	]

	var stages: Array[EncounterStage] = []
	stages.append(_hinted(
		_stage("Мёртвый двор", 1.5, s1),
		"Кости поднимаются у ворот. Сначала снимите скелетов, зомби медленные."
	))
	stages.append(_hinted(
		_stage("Кровавые стражи", 1.5, s2),
		"Два вампира-элиты и хранитель. Не стойте в красном круге — это удар по площади."
	))
	stages.append(_hinted(
		_stage("Хранитель цитадели", 2.0, s3),
		"Фиолетовый круг — удар хранителя. После босса откройте сундук за ним (F)."
	))
	e.stages = stages
	return e


static func mission_list() -> Array[String]:
	return [
		"prologue", "tutorial", "defense", "escort", "siege", "warden",
		"oracle", "ritual", "colossus", "catacombs", "sunken_cave",
		"ash_village", "citadel",
	]


## Награда за победу: базовая + бонус подземелья + уровень героя.
static func mission_ember_reward(id: String, level: int) -> int:
	var base := 5 if id == "catacombs" else 2
	if id == "sunken_cave":
		base = 8
	elif id == "ash_village":
		base = 6
	elif id == "citadel":
		base = 7
	return base + int(level / 3.0)


static func mission_title(id: String) -> String:
	match id:
		"tutorial":
			return "Обучение"
		"defense":
			return "Оборона"
		"escort":
			return "Эскорт"
		"warden":
			return "Страж"
		"oracle":
			return "Оракул"
		"siege":
			return "Осада"
		"ritual":
			return "Ритуал"
		"colossus":
			return "Колосс"
		"catacombs":
			return "Затонувшие катакомбы"
		"sunken_cave":
			return "Затопленная пещера"
		"ash_village":
			return "Деревня под пеплом"
		"citadel":
			return "Павшая цитадель"
		_:
			return "Прорыв"


static func mission_description(id: String) -> String:
	match id:
		"tutorial":
			return "Манекены и приёмы"
		"defense":
			return "Удержите ядро 45 секунд"
		"escort":
			return "Проведите ядро через засады"
		"warden":
			return "Босс со слэмом по площади"
		"oracle":
			return "Дальний босс с метками"
		"siege":
			return "Две волны и башни"
		"ritual":
			return "Удержать алтарь, затем Оракул"
		"colossus":
			return "Третий босс с рывком"
		"catacombs":
			return "Подземелье: нежить, вампир, хранитель и сундук"
		"sunken_cave":
			return "Логово призраков: элита, патриарх и сундук"
		"ash_village":
			return "Спасите деревню: нежить, вампир-элита и Пепельный барон"
		"citadel":
			return "Финал: двор нежити, кровавые стражи и Хранитель цитадели"
		_:
			return "Волны, элита, босс и башни"


static func mission_tags(id: String) -> String:
	match id:
		"tutorial":
			return "обучение · манекены"
		"defense":
			return "удержание · волны · босс"
		"escort":
			return "эскорт · засады"
		"warden":
			return "босс · телеграф"
		"oracle":
			return "босс · дальний бой"
		"siege":
			return "волны · элита · башни"
		"ritual":
			return "удержание · босс"
		"colossus":
			return "босс · рывок"
		"catacombs":
			return "подземелье · волны · элита · босс · сундук"
		"sunken_cave":
			return "пещера · призраки · элита · босс · сундук"
		"ash_village":
			return "деревня · нежить · элита · босс · сундук"
		"citadel":
			return "цитадель · нежить · элита · босс · сундук"
		_:
			return "волны · элита · босс · башни"


static func mission_by_id(id: String) -> EncounterDef:
	match id:
		"tutorial":
			return mission_tutorial()
		"defense":
			return mission_defense()
		"escort":
			return mission_escort()
		"warden":
			return mission_warden()
		"oracle":
			return mission_oracle()
		"siege":
			return mission_siege()
		"ritual":
			return mission_ritual()
		"colossus":
			return mission_colossus()
		"catacombs":
			return catacombs_mission()
		"sunken_cave":
			return sunken_cave_mission()
		"ash_village":
			return ash_village_mission()
		"citadel":
			return citadel_mission()
		_:
			return encounter_demo()


static func dialogue_npc(mission_id: String) -> Array[DialogueLine]:
	var out: Array[DialogueLine] = []
	out.append(_line("Смотритель", "Разлом не ждёт. Следующая цель — «%s»." % mission_title(mission_id)))
	out.append(_line("Смотритель", "Обелиск рядом. Подойди и нажми Пробел, когда будешь готов."))
	out.append(_line("Смотритель", "И не забывай: скины — палитра, а не броня. F4."))
	return out


static func _line(speaker: String, text: String) -> DialogueLine:
	var l := DialogueLine.new()
	l.speaker = speaker
	l.text = text
	return l


## Интро-диалог миссии. Мир — Aethermoor / Эмпайр-Сити, ядра Нексусов, разломы.
static func dialogue_intro(mission_id: String) -> Array[DialogueLine]:
	var out: Array[DialogueLine] = []
	match mission_id:
		"tutorial":
			out.append(_line("Рин", "Сначала манекены. Проверь автоатаку и не бойся подходить ближе."))
			out.append(_line("Атлас", "Потом способности. Удерживай кнопку — увидишь радиус, отпустишь — ударишь."))
			out.append(_line("Рин", "И запомни: красное кольцо на земле — это не подарок. Выходи."))
		"escort":
			out.append(_line("Атлас", "Ядро поедет само. Наша работа — не дать его разобрать по дороге."))
			out.append(_line("Рин", "Засады будут по пути. Держись рядом с ядром, а не впереди."))
			out.append(_line("Кэнта", "Я встречу их на фланге. Не отставайте."))
		"oracle":
			out.append(_line("Кэнта", "Оракул видит нас. И бьёт туда, где мы стоим."))
			out.append(_line("Рин", "Метки на земле. Увидел — ушёл, потом бей."))
			out.append(_line("Атлас", "Держим дистанцию и не собираемся в одну точку."))
		"siege":
			out.append(_line("Атлас", "Двор, ворота, башни. Классика, только без зрителей."))
			out.append(_line("Гром", "Я снесу ворота. Прикройте от элиты."))
			out.append(_line("Рин", "Волна идёт с нами. Без неё башни почти не пробить."))
		"ritual":
			out.append(_line("Мира", "Алтарь держится на нашем дыхании. Тридцать секунд."))
			out.append(_line("Тень", "Оракул придёт, когда круг замкнётся. Я встречу."))
			out.append(_line("Атлас", "Стоим плотно, но не в одной точке."))
		"colossus":
			out.append(_line("Гром", "Этот точно не пройдёт через ворота. Снесём его."))
			out.append(_line("Рин", "Он бьёт рывком по метке. Синий круг — уходи."))
			out.append(_line("Атлас", "Держим дистанцию и бьём после рывка."))
		"catacombs":
			out.append(_line("Рин", "Затонувшие катакомбы. Держись сухого камня — вода тянет вниз."))
			out.append(_line("Атлас", "Сначала кости, потом вампир. Хранитель ждёт у сундука."))
		"sunken_cave":
			out.append(_line("Мира", "Слышите? Это не эхо. Пещера поёт голосами тех, кто не вернулся."))
			out.append(_line("Атлас", "Призраки цепляются за тепло. Их касание замедляет — не подпускайте к себе."))
			out.append(_line("Рин", "Патриарх ждёт в глубине. За ним — сундук, который они стерегут."))
		"ash_village":
			out.append(_line("Мира", "Небо багровое третий день. Деревня ещё держится — там кто-то жив."))
			out.append(_line("Атлас", "Нежить вылезла из могильника. Сначала кости, потом их хозяин."))
			out.append(_line("Рин", "Пепельный барон ждёт у восточной фермы. За ним — сундук и выжившие."))
		"citadel":
			out.append(_line("Мира", "Вот она. Павшая цитадель нежити — последний оплот разлома."))
			out.append(_line("Атлас", "Храм в центре держит печати. Чем больше нежити падёт, тем ближе тайник."))
			out.append(_line("Рин", "Хранитель цитадели ждёт за двором. За ним — сундук, а в стенах — выход."))
		"defense":
			out.append(_line("Атлас", "Ядро под нами. Если оно треснет — квартал уйдёт в разлом."))
			out.append(_line("Рин", "Волны идут каждые несколько секунд. Держим сорок пять."))
			out.append(_line("Кэнта", "Страж проснётся, как только стихнет последняя волна. Не расслабляйтесь."))
		"warden":
			out.append(_line("Кэнта", "Страж ядра не спит. Он ждал нас у самого разлома."))
			out.append(_line("Атлас", "Тогда не дадим ему дожить до второй фазы."))
			out.append(_line("Рин", "Бейте по трещинам на броне. Я прикрою."))
		_:
			out.append(_line("Рин", "В разломе снова видели чужаков. Попаданцы — из миров, которых здесь нет."))
			out.append(_line("Атлас", "Их эхо дерётся вместе с ними. Не спрашивай, откуда мы это знаем."))
			out.append(_line("Рин", "Разлом снова открылся к северу от Эмпайр-Сити. Ядро Нексуса ещё тёплое."))
			out.append(_line("Атлас", "Значит, успеваем. Держим линию, не пускаем дронов к ядру."))
			out.append(_line("Кэнта", "Я обойду с фланга. Не жди меня у башни."))
			out.append(_line("Атлас", "Вперёд. Башня откроется после стража."))
	return out
