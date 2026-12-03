class_name Hero
extends Unit
## Герой: клик-ту-мув, ПКМ по врагу = атака, удержание Q/W/E/R = прицел,
## отпускание = каст. Показывает радиус атаки, кольцо цели и предпросмотр.

var hero_def: HeroDef
var abilities: Array[AbilityRuntime] = []
var is_player := false
var spawn_point := Vector3.ZERO

var move_target := Vector3.ZERO
var has_move_target := false
var net_owner := ""
var is_local := false

var _retarget := 0.0
var _bot_cast_cd := 0.0
var _preview: CastPreview
var _preview_index := -1
var _range_ring: MeshInstance3D
var _target_ring: MeshInstance3D
var _echo_t := 0.0
var _clone_t := 0.0
var _dash_buff_t := 0.0
var blink_cd := 0.0
var _next_action_id := 0
var _pending_casts: Dictionary = {}
# Ввод: очередь каста, self-cast по двойному нажатию, пинг по Alt+ЛКМ.
const CAST_QUEUE_WINDOW := 0.45
const DOUBLE_TAP_WINDOW := 0.3
const PING_CD := 1.0
var queued_index := -1
var _queue_left := 0.0
var _last_press_index := -1
var _last_press_time := -100.0
var _ping_cd := 0.0
var _skin_accent := Color.WHITE
var _skin_vfx := Color.WHITE
var _skin_ring: MeshInstance3D

# --- Общий исполнитель поведений способностей ---------------------------------
var _base_move_speed := 4.0
var _behavior_time := 0.0
var _shield := 0.0
var _shield_t := 0.0
var _parry_t := 0.0
var _parry_damage := 0.0
var _parry_radius := 2.2
var _speed_buff_t := 0.0
var _speed_buff_mult := 1.0
var _rage := 0.0
var _max_rage := 100.0
var _rage_idle := 0.0
var _base_attack_interval := 1.0
var _base_damage_taken := 1.0
var _transform_phase := 0
var _transform_t := 0.0
var _transform_dir := Vector3.ZERO
var _transform_def: AbilityDef
var _transform_power := 0.0
var _transform_tick := 0.0
var _transform_hits: Dictionary = {}
var _grom_charges := 0
var _active_zones: Array = []
var _places: Array = []
var _boomerangs: Array = []
var _decoys: Array = []
var _taunts: Array = []
var _slows: Array = []

var level := 1
var xp := 0.0
var xp_to_next := 60.0
var damage_mult := 1.0
var cooldown_scale := 1.0
var heal_mult := 1.0
var dash_damage := 0.0
var equipment: Dictionary = {}
var item_damage := 1.0
var item_hp := 0.0
var item_cooldown := 1.0
var item_heal := 1.0
var modifier_hp := 1.0
var skill_points := 0
var skill_counts: Dictionary = {"power": 0, "guard": 0, "focus": 0}
var talent_picks: Dictionary = {}
var skill_damage := 1.0
var skill_hp := 1.0
var skill_cooldown := 1.0

const MANA_REGEN := 10.0
const MAX_LEVEL := 15
const BLINK_CD := 8.0
const BLINK_RANGE := 4.5
const VISUAL := preload("res://scenes/units/hero_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")
const ARENA_LIMIT := Vector3(19.0, 0.0, 11.0)


func _ready() -> void:
	if hero_def:
		max_hp = hero_def.max_hp
		max_mana = hero_def.max_mana
		move_speed = hero_def.move_speed
		attack_range = hero_def.attack_range
		attack_damage = hero_def.attack_damage
		attack_interval = hero_def.attack_interval
		var pal := Catalog.skin_palette(hero_def.id, Game.skin_index)
		body_color = pal["body"]
		_skin_accent = pal["accent"]
		_skin_vfx = pal["vfx"]
		# Пассивная защита танков: уникальный характер, а не только цифры.
		match String(hero_def.id):
			"atlas":
				damage_taken_mult = 0.90
			"grom":
				damage_taken_mult = 0.88
		_base_damage_taken = damage_taken_mult
		for a in hero_def.abilities:
			abilities.append(AbilityRuntime.new(a))
	visual_scene = VISUAL
	super._ready()
	xp_reward = 100.0
	_base_move_speed = move_speed
	_base_attack_interval = attack_interval
	_load_meta()
	_update_atlas_passive()

	var hero_id := "atlas"
	if hero_def != null:
		hero_id = String(hero_def.id)
		_attack_style = 1 if hero_def.ranged else 0
		_dual_attack = hero_def.id == &"kenta" or hero_def.id == &"ten" or hero_def.id == &"assassin"
	Silhouette.build_hero(visual_root, body_color, hero_id, Game.skin_index)
	Silhouette.apply_skin(visual_root, body_color, _skin_accent, Game.skin_index)
	Silhouette.apply_outline(visual_root, 0.013)
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()
	_update_skin_ring()

	_build_range_ring()
	_build_target_ring()
	_preview = CastPreview.new()
	add_child(_preview)
	if Game.net_mode == "client" and is_local:
		Net.cast_result.connect(_on_cast_result)


func _build_collision() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = maxf(body_height, body_radius * 2.0)
	shape.shape = cap
	shape.position.y = body_height * 0.5
	add_child(shape)


func _build_visuals() -> void:
	_torso = MeshInstance3D.new()
	_torso.name = "Torso"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.85, 0.42)
	_torso.mesh = bm
	_torso.position.y = 0.85
	_torso.material_override = MatLib.solid(body_color)
	_pose_root.add_child(_torso)

	var head := MeshInstance3D.new()
	head.name = "Head"
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.52
	head.mesh = sm
	head.position.y = 1.5
	head.material_override = MatLib.solid(body_color.lightened(0.25))
	_pose_root.add_child(head)

	var cloak := MeshInstance3D.new()
	cloak.name = "Cloak"
	var cm := BoxMesh.new()
	cm.size = Vector3(0.92, 0.16, 0.56)
	cloak.mesh = cm
	cloak.position.y = 1.24
	cloak.material_override = MatLib.solid(body_color.darkened(0.4))
	_pose_root.add_child(cloak)


func _build_range_ring() -> void:
	_range_ring = Fx.ring_node(attack_range, Color(0.45, 0.7, 1.0, 0.14))
	_range_ring.position = Vector3(0.0, 0.03, 0.0)
	add_child(_range_ring)


func _build_target_ring() -> void:
	_target_ring = Fx.ring_node(1.0, Color(1.0, 0.35, 0.25, 0.4))
	_target_ring.position = Vector3(0.0, 0.035, 0.0)
	_target_ring.visible = false
	add_child(_target_ring)


func _process(delta: float) -> void:
	super._process(delta)
	if not alive:
		return
	if not is_player:
		return

	if _preview_index >= 0:
		_update_preview()

	if _target_ring:
		if target != null and is_instance_valid(target) and target.alive:
			var r := target.body_radius * 1.4 + 0.25
			_target_ring.visible = true
			_target_ring.global_position = target.global_position + Vector3(0.0, 0.035, 0.0)
			_target_ring.scale = Vector3(r, 0.03, r)
		else:
			_target_ring.visible = false


func _tick_ai(delta: float) -> void:
	_ping_cd = maxf(_ping_cd - delta, 0.0)
	_tick_cast_queue(delta)
	_echo_t = maxf(_echo_t - delta, 0.0)
	_clone_t = maxf(_clone_t - delta, 0.0)
	_dash_buff_t = maxf(_dash_buff_t - delta, 0.0)
	blink_cd = maxf(blink_cd - delta, 0.0)
	_tick_behavior_state(delta)
	if hero_def != null and hero_def.id == &"atlas" and alive:
		_rage_idle += delta
		if _rage_idle > 5.0 and _rage > 0.0:
			_rage = maxf(_rage - 8.0 * delta, 0.0)
			_update_atlas_passive()
	mana = minf(mana + MANA_REGEN * delta, max_mana)
	for a in abilities:
		a.tick(delta)
	if _transform_phase > 0:
		_tick_transform(delta)
		return
	if is_player:
		_player_tick()
	else:
		_bot_tick(delta)


## Уровень и таланты — постоянные: локальный герой читает их из Progress.
func _load_meta() -> void:
	if not is_local or hero_def == null:
		return
	var st := Progress.hero_state(String(hero_def.id))
	level = clampi(int(st.get("level", 1)), 1, MAX_LEVEL)
	xp = maxf(float(st.get("xp", 0.0)), 0.0)
	xp_to_next = _xp_for_level(level)
	skill_points = maxi(int(st.get("points", 0)), 0)
	var talents: Dictionary = st.get("talents", {})
	for branch in skill_counts.keys():
		skill_counts[branch] = clampi(int(talents.get(branch, 0)), 0, 3)
	talent_picks = {}
	var raw_picks = st.get("talent_picks", {})
	if raw_picks is Dictionary:
		for tier in raw_picks.keys():
			var tid := String(raw_picks[tier])
			if Catalog.talent_by_id(String(hero_def.id), tid) != null:
				talent_picks[int(tier)] = tid
	if level >= MAX_LEVEL:
		xp = 0.0
	_recalc_skills()
	hp = max_hp


func _xp_for_level(lvl: int) -> float:
	return 60.0 + float(maxi(lvl, 1) - 1) * 20.0


## Записать текущий уровень/XP/очки/таланты в профиль (только локальный герой).
func save_meta() -> void:
	if not is_local or hero_def == null:
		return
	Progress.save_hero_state(String(hero_def.id), level, xp, skill_points, skill_counts, talent_picks)


func gain_xp(amount: float) -> void:
	if level >= MAX_LEVEL or amount <= 0.0:
		return
	xp += amount
	var leveled := false
	while xp >= xp_to_next and level < MAX_LEVEL:
		xp -= xp_to_next
		level += 1
		xp_to_next = _xp_for_level(level)
		skill_points += 1
		leveled = true
		EventBus.hero_leveled.emit(self, level)
		Sfx.play("level")
		if hero_def:
			print("LEVEL %d %s" % [level, hero_def.display_name])
	if level >= MAX_LEVEL:
		xp = 0.0
	if leveled:
		save_meta()


## Каждый уровень — +5% к урону автоатак и способностей.
func ability_power() -> float:
	return (1.0 + 0.05 * float(level - 1)) * damage_mult * item_damage * skill_damage


func apply_relic(relic: RelicDef) -> void:
	match relic.kind:
		RelicDef.Kind.DAMAGE:
			damage_mult += relic.value
		RelicDef.Kind.COOLDOWN:
			cooldown_scale = maxf(0.4, cooldown_scale * (1.0 - relic.value))
		RelicDef.Kind.HEAL:
			heal_mult += relic.value
		RelicDef.Kind.DASH_DAMAGE:
			dash_damage += relic.value


func apply_skill(branch: String) -> bool:
	if skill_points <= 0:
		return false
	var count := int(skill_counts.get(branch, 0))
	if count >= 3:
		return false
	skill_points -= 1
	skill_counts[branch] = count + 1
	_recalc_skills()
	save_meta()
	return true


func talent_tier_unlocked() -> int:
	if level >= 9:
		return 3
	if level >= 6:
		return 2
	if level >= 3:
		return 1
	return 0


func has_talent(id: String) -> bool:
	for value in talent_picks.values():
		if String(value) == id:
			return true
	return false


func talent_choices_for(tier: int) -> Array[TalentDef]:
	var out: Array[TalentDef] = []
	if hero_def == null:
		return out
	for t in Catalog.talents_for(String(hero_def.id)):
		if t.tier == tier:
			out.append(t)
	return out


func pick_talent(tier: int, id: String) -> bool:
	if hero_def == null or tier > talent_tier_unlocked() or tier < 1:
		return false
	var def := Catalog.talent_by_id(String(hero_def.id), id)
	if def == null or def.tier != tier:
		return false
	if talent_picks.has(tier):
		return false
	talent_picks[tier] = id
	_update_atlas_passive()
	save_meta()
	return true


func _recalc_skills() -> void:
	var was_full := hp >= max_hp - 0.5
	skill_damage = 1.0 + 0.08 * float(skill_counts.get("power", 0))
	skill_hp = 1.0 + 0.08 * float(skill_counts.get("guard", 0))
	skill_cooldown = maxf(0.7, 1.0 - 0.06 * float(skill_counts.get("focus", 0)))
	if hero_def != null:
		max_hp = hero_def.max_hp * modifier_hp * skill_hp + item_hp
		hp = max_hp if was_full else minf(hp, max_hp)
		if _bar:
			_bar.set_ratio(hp / maxf(max_hp, 1.0))


func apply_modifier(modifier: Dictionary) -> void:
	if modifier.is_empty():
		return
	damage_mult *= float(modifier.get("damage", 1.0))
	heal_mult *= 1.0
	move_speed *= float(modifier.get("speed", 1.0))
	modifier_hp = float(modifier.get("hp", 1.0))
	if hero_def != null:
		max_hp = hero_def.max_hp * modifier_hp * skill_hp + item_hp
		hp = max_hp
		if _bar:
			_bar.set_ratio(1.0)


## Суммарные бонусы снаряжения (с аффиксами) считает Inventory.
func apply_equipment(stats: Dictionary) -> void:
	var was_full := hp >= max_hp - 0.5
	item_damage = float(stats.get("damage", 1.0))
	item_hp = float(stats.get("hp", 0.0))
	item_cooldown = float(stats.get("cooldown", 1.0))
	item_heal = float(stats.get("heal", 1.0))
	if hero_def != null:
		max_hp = hero_def.max_hp * modifier_hp * skill_hp + item_hp
		hp = max_hp if was_full else minf(hp, max_hp)
		if _bar:
			_bar.set_ratio(hp / maxf(max_hp, 1.0))


func apply_item(item: ItemDef) -> void:
	var was_full := hp >= max_hp - 0.5
	equipment[item.slot] = item
	item_damage = 1.0
	item_hp = 0.0
	item_cooldown = 1.0
	item_heal = 1.0
	for value in equipment.values():
		var it := value as ItemDef
		item_damage *= it.damage
		item_hp += it.hp
		item_cooldown *= it.cooldown
		item_heal *= it.heal
	if hero_def != null:
		max_hp = hero_def.max_hp * modifier_hp * skill_hp + item_hp
		hp = max_hp if was_full else minf(hp, max_hp)
		if _bar:
			_bar.set_ratio(hp / maxf(max_hp, 1.0))


func is_ability_unlocked(index: int) -> bool:
	if index < 0 or index >= abilities.size():
		return false
	return level >= abilities[index].def.unlock_level


func _player_tick() -> void:
	if has_move_target:
		if global_position.distance_to(move_target) <= 0.3:
			has_move_target = false
			velocity = Vector3.ZERO
		else:
			_move_toward(move_target)
			return

	if target == null or not is_instance_valid(target) or not target.alive:
		target = Targeting.nearest_enemy(self, team, attack_range)

	if target != null and is_instance_valid(target) and target.alive:
		if global_position.distance_to(target.global_position) > attack_range:
			_move_toward(target.global_position)
		else:
			velocity = Vector3.ZERO
			do_attack()
	else:
		velocity = Vector3.ZERO


func _bot_tick(delta: float) -> void:
	_retarget -= delta
	_bot_cast_cd -= delta
	if _retarget <= 0.0:
		_retarget = 0.3
		target = Targeting.nearest_enemy(self, team, 11.0)

	if target != null and is_instance_valid(target) and target.alive:
		if global_position.distance_to(target.global_position) > attack_range:
			_move_toward(target.global_position)
		else:
			velocity = Vector3.ZERO
			do_attack()
			if abilities.size() > 0 and abilities[0].is_ready() and _bot_cast_cd <= 0.0:
				cast_ability(0, target.global_position)
				_bot_cast_cd = 2.5
	else:
		_move_toward(Vector3.ZERO)


func _unhandled_input(event: InputEvent) -> void:
	if not is_player or not is_local or not alive:
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_right_click(event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			# Alt+ЛКМ — пинг для команды, обычный ЛКМ — выбор цели.
			if event.alt_pressed:
				_ping(_screen_to_ground(event.position))
			else:
				_pick_target(event.position)
		return

	if event is InputEventKey and not event.echo:
		if event.pressed:
			match event.physical_keycode:
				KEY_1:
					Inventory.use_consumable(0, self)
					return
				KEY_2:
					Inventory.use_consumable(1, self)
					return
				KEY_3:
					Inventory.use_consumable(2, self)
					return
		var index := -1
		match event.physical_keycode:
			KEY_Q:
				index = 0
			KEY_W:
				index = 1
			KEY_E:
				index = 2
			KEY_R:
				index = 3
			KEY_S:
				if event.pressed:
					has_move_target = false
					velocity = Vector3.ZERO
					Net.broadcast_action("stop", [])
				return
			KEY_SPACE:
				if event.pressed:
					var bpoint := _clamp_point(_aim_point(), BLINK_RANGE)
					if _try_blink(bpoint):
						Net.broadcast_action("blink", [bpoint])
				return
			KEY_F4:
				if event.pressed:
					_cycle_skin()
				return

		if index < 0:
			return

		if event.pressed:
			if index >= abilities.size() or not is_ability_unlocked(index):
				return
			var now := Time.get_ticks_msec() / 1000.0
			# Двойное нажатие той же клавиши — каст в себя (щит/лечение/очищение).
			if _last_press_index == index and now - _last_press_time <= DOUBLE_TAP_WINDOW:
				_last_press_index = -1
				_preview_index = -1
				if _preview:
					_preview.clear_shapes()
				if _cast_with_net(index, global_position):
					queued_index = -1
					_queue_left = 0.0
					Fx.ring(get_parent(), global_position, 1.1, _vfx_color(Color(0.85, 0.95, 1.0)), 0.3)
					var hud := get_tree().get_first_node_in_group("hud")
					if hud != null and hud.has_method("toast"):
						hud.toast("Каст в себя", 1.0)
				return
			_last_press_index = index
			_last_press_time = now
			if abilities[index].is_ready() and mana >= abilities[index].def.mana_cost:
				queued_index = -1
				_queue_left = 0.0
				_preview_index = index
				_update_preview()
			else:
				# Не готово — короткая очередь, каст сам сработает по КД.
				queued_index = index
				_queue_left = CAST_QUEUE_WINDOW
				_preview_index = index
				_update_preview()
		elif _preview_index == index:
			_cast_with_net(index, _aim_point())
			queued_index = -1
			_queue_left = 0.0
			_preview_index = -1
			if _preview:
				_preview.clear_shapes()


## Единая точка каста: локально + подтверждение/бродкаст в коопе.
func _cast_with_net(index: int, aim: Vector3) -> bool:
	if index < 0 or index >= abilities.size():
		return false
	var before_mana := mana
	var before_cd: float = abilities[index].cooldown_left
	if not cast_ability(index, aim):
		return false
	if Game.net_mode == "client" and is_local:
		_next_action_id += 1
		var aid := _next_action_id
		_pending_casts[aid] = {"index": index, "mana": before_mana, "cd": before_cd}
		Net.broadcast_action("cast", [index, aim, aid])
	else:
		Net.broadcast_action("cast", [index, aim, 0])
	return true


## Очередь каста: ждёт конца КД/маны не дольше CAST_QUEUE_WINDOW, отменяется станом/смертью.
func _tick_cast_queue(delta: float) -> void:
	if queued_index < 0:
		return
	if not alive or stun_t > 0.0:
		queued_index = -1
		_queue_left = 0.0
		return
	_queue_left -= delta
	if _queue_left <= 0.0:
		queued_index = -1
		return
	if queued_index >= abilities.size() or not is_ability_unlocked(queued_index):
		queued_index = -1
		return
	var ab := abilities[queued_index]
	if ab.is_ready() and mana >= ab.def.mana_cost:
		var idx := queued_index
		queued_index = -1
		_preview_index = -1
		if _preview:
			_preview.clear_shapes()
		_cast_with_net(idx, _aim_point())


## Пинг для команды: Alt+ЛКМ, живёт 3 секунды, реплицируется.
func _ping(point) -> void:
	if not alive or _ping_cd > 0.0:
		return
	if point == null:
		return
	_ping_cd = PING_CD
	var p: Vector3 = _clamp_point(point, 60.0)
	PingMarker.spawn(get_parent(), p, team)
	Sfx.play("cast")
	Net.broadcast_action("ping", [p])


func _try_blink(point: Vector3) -> bool:
	if not alive or stun_t > 0.0 or blink_cd > 0.0:
		return false
	var from := global_position
	global_position = _clamp_point(point, BLINK_RANGE)
	blink_cd = BLINK_CD
	velocity = Vector3.ZERO
	has_move_target = false
	Fx.ring(get_parent(), from, 0.7, _vfx_color(Color(0.65, 0.8, 1.0)), 0.25)
	Fx.ring(get_parent(), global_position, 0.9, _vfx_color(Color(0.8, 0.65, 1.0)), 0.3)
	Sfx.play("cast")
	return true


func _right_click(screen_pos: Vector2) -> void:
	var enemy_unit := _raycast_unit(screen_pos)
	if enemy_unit != null and enemy_unit.team != team and enemy_unit.alive:
		target = enemy_unit
		has_move_target = false
		Net.broadcast_action("attack", [enemy_unit.net_id])
		return

	var p = _screen_to_ground(screen_pos)
	if p != null:
		move_target = p
		has_move_target = true
		target = null
		Net.broadcast_action("move", [p])
		Fx.ring(get_parent(), p, 0.5, Color(0.4, 0.85, 1.0), 0.3)


func _raycast_unit(screen_pos: Vector2) -> Unit:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	var body = hit.get("collider")
	if body is Unit:
		return body
	return null


func _pick_target(screen_pos: Vector2) -> void:
	var hit := _raycast_unit(screen_pos)
	if hit != null and hit.team != team and hit.alive:
		target = hit
		has_move_target = false
		Net.broadcast_action("attack", [hit.net_id])


func _aim_point() -> Vector3:
	var p = _screen_to_ground(get_viewport().get_mouse_position())
	if p == null:
		return global_position + Vector3(1.0, 0.0, 0.0)
	return p


func _screen_to_ground(screen_pos: Vector2):
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)


func _clamp_point(aim: Vector3, cast_range: float) -> Vector3:
	var point := aim
	var offset := point - global_position
	offset.y = 0.0
	if cast_range > 0.01 and offset.length() > cast_range:
		point = global_position + offset.normalized() * cast_range
	point.y = 0.0
	point.x = clampf(point.x, -ARENA_LIMIT.x, ARENA_LIMIT.x)
	point.z = clampf(point.z, -ARENA_LIMIT.z, ARENA_LIMIT.z)
	return point


func _update_preview() -> void:
	if _preview == null or _preview_index < 0 or _preview_index >= abilities.size():
		return
	var def := abilities[_preview_index].def
	var point := _clamp_point(_aim_point(), def.cast_range)
	_preview.clear_shapes()

	# Новые поведения: прицел рисуем по геометрии, а не только по cast_type.
	match def.behavior:
		AbilityDef.Behavior.ZONE, AbilityDef.Behavior.PLACE:
			var center := global_position if def.cast_type == AbilityDef.CastType.SELF else point
			_preview.set_circle(center, maxf(def.radius, 0.5), def.color)
			return
		AbilityDef.Behavior.SHIELD, AbilityDef.Behavior.PARRY, AbilityDef.Behavior.DECOY, AbilityDef.Behavior.CLEANSE, AbilityDef.Behavior.TAUNT:
			_preview.set_circle(global_position, maxf(def.radius, 1.2), def.color)
			return
		AbilityDef.Behavior.LINE, AbilityDef.Behavior.CONE, AbilityDef.Behavior.LEAP, AbilityDef.Behavior.BLINK, AbilityDef.Behavior.BOOMERANG, AbilityDef.Behavior.CHAIN, AbilityDef.Behavior.MARK, AbilityDef.Behavior.PUSH:
			_preview.set_line(global_position + Vector3(0.0, 0.1, 0.0), point, def.color)
			_preview.set_circle(point, maxf(def.radius, 0.65), def.color)
			return

	match def.cast_type:
		AbilityDef.CastType.PROJECTILE:
			_preview.set_line(global_position + Vector3(0.0, 0.1, 0.0), point, def.color)
			_preview.set_circle(point, 0.7, def.color)
		AbilityDef.CastType.GROUND_AOE:
			_preview.set_circle(point, def.radius, def.color)
		AbilityDef.CastType.DASH:
			_preview.set_line(global_position + Vector3(0.0, 0.1, 0.0), point, def.color)
			_preview.set_circle(point, 0.85, def.color)
		AbilityDef.CastType.SELF:
			_preview.set_circle(global_position, def.radius, def.color)
		AbilityDef.CastType.TEAM_HEAL:
			_preview.set_circle(global_position, def.radius, def.color)


func cast_ability(index: int, aim: Vector3) -> bool:
	if not alive or stun_t > 0.0 or index < 0 or index >= abilities.size():
		return false
	var rt := abilities[index]
	if level < rt.def.unlock_level:
		return false
	if not rt.is_ready() or mana < rt.def.mana_cost:
		return false

	var def := rt.def
	var point := _clamp_point(aim, def.cast_range)
	var power := def.damage * ability_power() * _passive_power_multiplier(index, def)
	_play_cast_anim(def)

	var handled := _execute_behavior(index, def, point, power)
	if not handled:
		match def.cast_type:
			AbilityDef.CastType.PROJECTILE:
				_fire_projectile(point, def, power)
			AbilityDef.CastType.GROUND_AOE:
				_ground_aoe(point, def, power)
			AbilityDef.CastType.DASH:
				global_position = point
				if dash_damage > 0.0:
					for n in get_tree().get_nodes_in_group("units"):
						if n is Unit:
							var u := n as Unit
							if u.alive and u.team != team and u.global_position.distance_to(point) <= 3.0:
								u.take_damage(dash_damage, self)
					Fx.ring(get_parent(), point, 3.0, _vfx_color(Color(0.7, 0.85, 1.0)), 0.35)
			AbilityDef.CastType.SELF:
				_self_cast(def, power)
			AbilityDef.CastType.TEAM_HEAL:
				_team_heal(def, power)

	_consume_passive_after_cast(index, def)
	_hero_after_cast(index, def, point, power)
	# Лис: теневое эхо повторяет следующую способность в полсилы.
	if hero_def != null and hero_def.id == &"lis" and _clone_t > 0.0 and index != 2:
		_clone_t = 0.0
		_repeat_cast(index, def, point, power * 0.5)
		Fx.ring(get_parent(), point, 1.8, _vfx_color(def.color), 0.35)

	mana -= def.mana_cost
	rt.start()
	rt.cooldown_left *= cooldown_scale * item_cooldown * skill_cooldown
	Sfx.play("heal" if def.cast_type == AbilityDef.CastType.SELF else "cast")
	EventBus.ability_cast.emit(self, def.id)
	return true


## Отдельная каст-анимация: поза + скелетный UAL-клип + вспышка у руки.
func _play_cast_anim(def: AbilityDef) -> void:
	var kind := 0
	var duration := 0.45
	match def.cast_type:
		AbilityDef.CastType.GROUND_AOE, AbilityDef.CastType.TEAM_HEAL, AbilityDef.CastType.SELF:
			kind = 1
			duration = 0.52
		AbilityDef.CastType.DASH:
			kind = 3
			duration = 0.32
		_:
			kind = 0
			duration = 0.42
	play_cast_pose(kind, duration)
	var avatar := visual_root.find_child("HeroAvatar", true, false)
	if avatar != null and avatar.has_method("play_cast"):
		avatar.play_cast(kind)
	var fwd := Vector3(sin(_face_yaw), 0.0, cos(_face_yaw))
	Fx.flash(get_parent(), global_position + fwd * 0.55 + Vector3(0.0, 1.05, 0.0), _vfx_color(def.color))


# ---------------------------------------------------------------- поведения способностей

## Общий исполнитель: один код на все новые типы, без копипасты по героям.
## Возвращает false только для NONE — тогда работает старый путь по cast_type.
func _execute_behavior(_index: int, def: AbilityDef, point: Vector3, power: float) -> bool:
	match def.behavior:
		AbilityDef.Behavior.NONE:
			return false
		AbilityDef.Behavior.LINE:
			_cast_line(def, point, power)
		AbilityDef.Behavior.CONE:
			_cast_cone(def, point, power)
		AbilityDef.Behavior.ZONE:
			_cast_zone(def, point, power)
		AbilityDef.Behavior.PLACE:
			_cast_place(def, point, power)
		AbilityDef.Behavior.LEAP:
			_cast_leap(def, point, power)
		AbilityDef.Behavior.BLINK:
			_cast_blink(def, point, power)
		AbilityDef.Behavior.BOOMERANG:
			_cast_boomerang(def, point, power)
		AbilityDef.Behavior.CHAIN:
			_cast_chain(def, point, power)
		AbilityDef.Behavior.TAUNT:
			_cast_taunt(def, point, power)
		AbilityDef.Behavior.SHIELD:
			_cast_shield(def, point, power)
		AbilityDef.Behavior.PARRY:
			_cast_parry(def, point, power)
		AbilityDef.Behavior.DECOY:
			_cast_decoy(def, point, power)
		AbilityDef.Behavior.SUMMON:
			_cast_decoy(def, point, power)
		AbilityDef.Behavior.CLEANSE:
			_cast_cleanse(def, point, power)
		AbilityDef.Behavior.PULL:
			_cast_pull(def, point, power)
		AbilityDef.Behavior.EXECUTE:
			_cast_execute(def, point, power)
		AbilityDef.Behavior.MARK:
			_cast_mark(def, point, power)
		AbilityDef.Behavior.HEAL:
			_cast_heal(def, point, power)
		AbilityDef.Behavior.PUSH:
			if has_talent("atlas_jump"):
				_cast_atlas_jump(def, point, power)
			else:
				_cast_push(def, point, power)
		AbilityDef.Behavior.BURST:
			_cast_burst(def, point, power)
		AbilityDef.Behavior.TRANSFORM:
			_cast_transform(def, point, power)
		_:
			return false
	return true


func _update_atlas_passive() -> void:
	if hero_def == null or hero_def.id != &"atlas":
		return
	var stacks := clampf(_rage / 20.0, 0.0, 5.0)
	attack_interval = _base_attack_interval / (1.0 + 0.04 * stacks)
	damage_taken_mult = _base_damage_taken * (1.0 - 0.03 * stacks)
	if has_talent("atlas_shield") and stacks > 0.0:
		var want := stacks * 8.0
		if _shield < want:
			add_shield(want - _shield, 1.5)


func _passive_power_multiplier(_index: int, _def: AbilityDef) -> float:
	if hero_def == null:
		return 1.0
	match String(hero_def.id):
		"atlas":
			return 1.0 + 0.30 * clampf(_rage / _max_rage, 0.0, 1.0)
		"grom":
			return 1.0 + 0.05 * float(_grom_charges)
		_:
			return 1.0


func _consume_passive_after_cast(index: int, _def: AbilityDef) -> void:
	if hero_def == null:
		return
	match String(hero_def.id):
		"atlas":
			if index == 3:
				_rage = 0.0
				_update_atlas_passive()
		"grom":
			_grom_charges = 0


func _cast_line(def: AbilityDef, point: Vector3, power: float) -> void:
	var width := maxf(def.radius, 0.45)
	for u in _enemies_in_line(global_position, point, width):
		var dmg := power
		if def.isolated_bonus > 0.0 and _is_isolated(u, maxf(def.radius * 2.5, 3.0)):
			dmg *= 1.0 + def.isolated_bonus
		_damage_unit(u, dmg, def)
	Fx.ring(get_parent(), point, width, _vfx_color(def.color), 0.25)
	Fx.flash(get_parent(), point + Vector3(0.0, 0.6, 0.0), _vfx_color(def.color))


func _cast_cone(def: AbilityDef, point: Vector3, power: float) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	for u in _enemies_in_cone(global_position, dir, maxf(def.cast_range, def.radius), def.angle):
		_damage_unit(u, power, def)
	Fx.ring(get_parent(), global_position + dir * maxf(def.radius, 1.0), maxf(def.radius, 1.0), _vfx_color(def.color), 0.4)


func _cast_zone(def: AbilityDef, point: Vector3, power: float) -> void:
	var center := global_position if def.cast_type == AbilityDef.CastType.SELF else point
	if power > 0.0:
		for u in _enemies_in_radius(center, def.radius):
			_damage_unit(u, power, def)
	var heal_amount := def.heal * heal_mult * item_heal
	if heal_amount > 0.0:
		_heal_area(center, def.radius, heal_amount)
	if def.shield > 0.0:
		add_shield(def.shield * (1.0 + 0.3 * clampf(_rage / _max_rage, 0.0, 1.0)), maxf(def.duration, 3.0))
	if def.duration > 0.0 and def.tick_interval > 0.0:
		_active_zones.append({
			"pos": center, "radius": def.radius, "damage": power * 0.18,
			"heal": heal_amount * 0.25, "tick": maxf(def.tick_interval, 0.2),
			"t": 0.0, "until": _behavior_time + def.duration, "follow": def.follow_self,
			"color": _vfx_color(def.color), "def": def,
		})
	Fx.ring(get_parent(), center, def.radius, _vfx_color(def.color), 0.45)


func _cast_place(def: AbilityDef, point: Vector3, power: float) -> void:
	_places.append({
		"pos": point, "radius": def.radius, "damage": power,
		"slow": def.slow_amount, "slow_duration": def.slow_duration,
		"arm": 0.45, "t": 0.0, "until": _behavior_time + maxf(def.duration, 3.0),
		"color": _vfx_color(def.color), "def": def,
	})
	Fx.ring(get_parent(), point, def.radius, _vfx_color(def.color), 0.35)


func _cast_leap(def: AbilityDef, point: Vector3, power: float) -> void:
	global_position = _clamp_point(point, 0.0)
	for u in _enemies_in_radius(global_position, def.radius):
		_damage_unit(u, power, def)
	if def.heal > 0.0:
		_heal_area(global_position, def.radius, def.heal * heal_mult * item_heal)
	Fx.impact_ring(get_parent(), global_position, def.radius, _vfx_color(def.color), 0.35)


func _cast_blink(def: AbilityDef, point: Vector3, power: float) -> void:
	var dest := point
	if def.behind_target:
		var victim := _nearest_enemy_to(point, maxf(def.radius, 3.5))
		if victim != null:
			var fwd := Vector3(sin(victim._face_yaw), 0.0, cos(victim._face_yaw))
			dest = victim.global_position - fwd * 1.35
	global_position = _clamp_point(dest, 0.0)
	if power > 0.0 or def.stun_duration > 0.0:
		for u in _enemies_in_radius(global_position, def.radius):
			_damage_unit(u, power, def)
	Fx.ring(get_parent(), global_position, maxf(def.radius, 1.0), _vfx_color(def.color), 0.4)


func _cast_boomerang(def: AbilityDef, point: Vector3, power: float) -> void:
	_boomerangs.append({
		"from": global_position, "target": point, "t": 0.0, "phase": 0,
		"power": power, "def": def, "radius": maxf(def.radius, 1.0),
	})
	Fx.ring(get_parent(), point, maxf(def.radius, 1.0), _vfx_color(def.color), 0.3)


func _cast_chain(def: AbilityDef, point: Vector3, power: float) -> void:
	var targets := _chain_targets(point, def)
	var dmg := power
	for u in targets:
		_damage_unit(u, dmg, def)
		Fx.hit_flash(get_parent(), u.global_position + Vector3(0.0, 0.8, 0.0), _vfx_color(def.color))
		dmg *= 0.75
	Fx.ring(get_parent(), point, maxf(def.radius, 1.0), _vfx_color(def.color), 0.3)


func _cast_taunt(def: AbilityDef, point: Vector3, power: float) -> void:
	var center := global_position if def.cast_type == AbilityDef.CastType.SELF else point
	for u in _enemies_in_radius(center, def.radius):
		u.target = self
		var remain := maxf(def.duration, 0.5)
		if u.get("_retarget") != null:
			u.set("_retarget", maxf(float(u.get("_retarget")), remain))
		_taunts.append({"unit": u, "until": _behavior_time + remain})
		_damage_unit(u, power, def)
	if def.shield > 0.0:
		add_shield(def.shield * (1.0 + 0.3 * clampf(_rage / _max_rage, 0.0, 1.0)), maxf(def.duration, 3.0))
	Fx.ring(get_parent(), center, def.radius, _vfx_color(def.color), 0.4)


func _cast_shield(_def: AbilityDef, point: Vector3, power: float) -> void:
	var target: Hero = self
	if _def.ally_target:
		target = _best_ally_target(point, _def.cast_range)
	if target == null or not target.alive:
		return
	var amount := _def.shield
	if amount <= 0.0:
		amount = power
	amount *= 1.0 + 0.3 * clampf(_rage / _max_rage, 0.0, 1.0)
	target.add_shield(amount, maxf(_def.duration, 3.0))
	if _def.speed_bonus > 0.0:
		target._apply_speed_buff(_def.speed_bonus, maxf(_def.duration, 1.0))
	if _def.heal > 0.0:
		_heal_unit(target, _def.heal * heal_mult * item_heal, true)
	Fx.ring(get_parent(), target.global_position, 1.8, _vfx_color(_def.color), 0.4)


func _cast_parry(def: AbilityDef, _point: Vector3, power: float) -> void:
	_parry_t = maxf(def.duration, 0.3) + (0.4 if has_talent("atlas_reflect") else 0.0)
	_parry_damage = power * (1.5 if has_talent("atlas_reflect") else 1.0)
	_parry_radius = maxf(def.radius, 1.0)
	if def.shield > 0.0:
		add_shield(def.shield * (1.0 + 0.3 * clampf(_rage / _max_rage, 0.0, 1.0)), maxf(def.duration, 1.0))
	Fx.ring(get_parent(), global_position, _parry_radius, _vfx_color(def.color), 0.35)


func _cast_decoy(def: AbilityDef, point: Vector3, _power: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var decoy := Unit.new()
	decoy.team = team
	decoy.max_hp = 140.0
	decoy.body_color = _vfx_color(def.color)
	decoy.body_height = 1.6
	decoy.body_radius = 0.42
	parent.add_child(decoy)
	decoy.global_position = _clamp_point(point, 0.0)
	decoy.hp = decoy.max_hp
	_decoys.append({"unit": decoy, "until": _behavior_time + maxf(def.duration, 1.0)})
	Fx.ring(get_parent(), decoy.global_position, 1.6, _vfx_color(def.color), 0.4)


func _cast_cleanse(def: AbilityDef, _point: Vector3, power: float) -> void:
	var amount := def.heal if def.heal > 0.0 else power
	amount *= heal_mult * item_heal
	for n in get_tree().get_nodes_in_group("units"):
		if n is Hero:
			var ally := n as Hero
			if not ally.alive or ally.team != team:
				continue
			if ally.global_position.distance_to(global_position) > def.radius:
				continue
			_heal_unit(ally, amount, true)
			ally.stun_t = 0.0
			_clear_slows_on(ally)
	Fx.ring(get_parent(), global_position, def.radius, _vfx_color(def.color), 0.5)


func _cast_pull(def: AbilityDef, point: Vector3, power: float) -> void:
	for u in _enemies_in_radius(point, def.radius):
		u.global_position = u.global_position.lerp(global_position, 0.45)
		u.stun(0.25)
		_damage_unit(u, power, def)
	Fx.ring(get_parent(), point, def.radius, _vfx_color(def.color), 0.35)


func _cast_execute(def: AbilityDef, _point: Vector3, power: float) -> void:
	var targets := _enemies_in_radius(global_position, maxf(def.radius, 3.0))
	targets.sort_custom(func(a: Unit, b: Unit) -> bool:
		return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position)
	)
	var strikes := maxi(def.charges, 1)
	for i in mini(strikes, targets.size()):
		var u: Unit = targets[i]
		var marked := u._mark_t > 0.0 and u._mark_source == self
		var dmg := power * (1.0 if i == 0 else 0.72)
		if marked:
			dmg *= 1.5
		if def.execute_threshold > 0.0 and u.hp / maxf(u.max_hp, 1.0) <= def.execute_threshold:
			dmg += def.execute_bonus * ability_power()
		_damage_unit(u, dmg, def)
		Fx.hit_flash(get_parent(), u.global_position + Vector3(0.0, 1.0, 0.0), _vfx_color(def.color))
	Fx.ring(get_parent(), global_position, maxf(def.radius, 1.0), _vfx_color(def.color), 0.4)


func _cast_mark(def: AbilityDef, point: Vector3, power: float) -> void:
	var victim := _nearest_enemy_to(point, maxf(def.radius, 3.5))
	if victim == null:
		victim = _nearest_enemy_to(global_position + (point - global_position).normalized() * maxf(def.cast_range, 1.0), 3.0)
	if victim == null:
		return
	_damage_unit(victim, power, def)
	victim.mark_by(self, maxf(def.mark_duration, 1.0), maxf(def.mark_bonus, 0.1))
	Fx.hit_flash(get_parent(), victim.global_position + Vector3(0.0, 1.0, 0.0), _vfx_color(def.color))


func _cast_heal(def: AbilityDef, point: Vector3, power: float) -> void:
	var target := _best_ally_target(point, maxf(def.cast_range, 1.0))
	var amount := def.heal if def.heal > 0.0 else power
	if target != null:
		_heal_unit(target, amount * heal_mult * item_heal, true)
		Fx.ring(get_parent(), target.global_position, 1.8, _vfx_color(def.color), 0.4)


func _cast_push(def: AbilityDef, point: Vector3, power: float) -> void:
	global_position = _clamp_point(point, 0.0)
	for u in _enemies_in_radius(global_position, def.radius):
		_damage_unit(u, power, def)
		var away: Vector3 = (u as Unit).global_position - global_position
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3.FORWARD
		u.global_position += away.normalized() * def.push_force
	Fx.impact_ring(get_parent(), global_position, maxf(def.radius, 1.0), _vfx_color(def.color), 0.35)


func _cast_atlas_jump(def: AbilityDef, point: Vector3, power: float) -> void:
	global_position = _clamp_point(point, 0.0)
	for u in _enemies_in_radius(global_position, maxf(def.radius, 2.0)):
		_damage_unit(u, power, def)
		u.stun(maxf(def.stun_duration, 0.7))
	Fx.impact_ring(get_parent(), global_position, maxf(def.radius, 2.0), _vfx_color(def.color), 0.4)


## Очередь выстрелов: первый — полный урон, следующие — дробь; третий
## взрывается по площади. Все попадания вешают метку.
func _cast_burst(def: AbilityDef, point: Vector3, power: float) -> void:
	var victim := _nearest_enemy_to(point, maxf(def.radius, 1.6))
	var shots := maxi(def.charges, 1)
	for i in shots:
		if victim == null or not is_instance_valid(victim) or not victim.alive:
			victim = _nearest_enemy_to(point, maxf(def.radius, 1.6))
		if victim == null:
			break
		var dmg := power * (1.0 if i == 0 else 0.55)
		if i == shots - 1 and has_talent("atlas_energon_edge"):
			dmg *= 1.3
		_damage_unit(victim, dmg, def)
		victim.mark_by(self, maxf(def.mark_duration, 0.5), maxf(def.mark_bonus, 0.0))
		Fx.hit_flash(get_parent(), victim.global_position + Vector3(0.0, 1.0, 0.0), _vfx_color(def.color))
		if has_talent("atlas_ricochet"):
			var bounced: Unit = null
			var best := 4.0
			for n in get_tree().get_nodes_in_group("units"):
				if not (n is Unit):
					continue
				var u := n as Unit
				if u == victim or not u.alive or u.team == team:
					continue
				var d := victim.global_position.distance_to(u.global_position)
				if d < best:
					best = d
					bounced = u
			if bounced != null:
				_damage_unit(bounced, power * 0.5, def)
				Fx.hit_flash(get_parent(), bounced.global_position + Vector3(0.0, 1.0, 0.0), _vfx_color(def.color))
		if i == shots - 1:
			var blast := maxf(def.radius, 1.6) + (1.2 if has_talent("atlas_energon_edge") else 0.0)
			for u in _enemies_in_radius(victim.global_position, blast):
				if u != victim:
					_damage_unit(u, power * 0.35, def)
			Fx.impact_ring(get_parent(), victim.global_position, blast, _vfx_color(def.color), 0.3)
	Fx.ring(get_parent(), point, 0.8, _vfx_color(def.color), 0.2)


func _cast_transform(def: AbilityDef, point: Vector3, power: float) -> void:
	if has_talent("atlas_artillery"):
		_spawn_atlas_turret(def, _clamp_point(point, def.cast_range), 1.6, 6.0)
		Fx.impact_ring(get_parent(), point, 2.2, _vfx_color(def.color), 0.4)
		return
	var dir := point - global_position
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3(sin(_face_yaw), 0.0, cos(_face_yaw))
	_transform_dir = dir.normalized()
	_transform_def = def
	_transform_power = power
	_transform_phase = 1
	_transform_t = 0.0
	_transform_tick = 0.0
	_transform_hits = {}
	lock_facing = true
	velocity = Vector3.ZERO
	has_move_target = false
	target = null
	Fx.ring(get_parent(), global_position, maxf(def.radius, 2.0), _vfx_color(def.color), 0.45)


func _tick_transform(delta: float) -> void:
	var def := _transform_def
	if def == null:
		_transform_phase = 0
		lock_facing = false
		return
	_transform_t += delta
	if _transform_phase == 1:
		velocity = Vector3.ZERO
		if _transform_t >= maxf(def.charge_time, 0.2):
			_transform_phase = 2
			_transform_t = 0.0
			_transform_tick = 0.0
			Fx.impact_ring(get_parent(), global_position, 2.2, _vfx_color(def.color), 0.35)
		return

	velocity = _transform_dir * maxf(def.run_speed, 6.0)
	global_position = _clamp_point(global_position + _transform_dir * maxf(def.run_speed, 6.0) * delta, 0.0)
	_transform_tick -= delta
	if _transform_tick <= 0.0:
		_transform_tick = 0.22
		for u in _enemies_in_radius(global_position, maxf(def.pull_radius, 2.0)):
			_damage_unit(u, _transform_power * 0.22, def)
			_transform_hits[u.get_instance_id()] = true
			var pull: Vector3 = global_position - u.global_position
			pull.y = 0.0
			if pull.length() > 0.1:
				u.global_position += pull.normalized() * 0.35
	var run_time := maxf(def.duration, 0.2) + (0.4 if has_talent("atlas_steer") else 0.0)
	if _transform_t >= run_time:
		_transform_phase = 0
		lock_facing = false
		velocity = Vector3.ZERO
		if has_talent("atlas_steer") and _transform_hits.size() >= 3 and abilities.size() > 3:
			abilities[3].cooldown_left *= 0.7
		_spawn_atlas_turret(def)
		Fx.impact_ring(get_parent(), global_position, 2.4, _vfx_color(def.color), 0.4)


func _spawn_atlas_turret(def: AbilityDef, at_pos := Vector3.INF, damage_boost := 1.0, life_override := -1.0) -> void:
	var turret := AtlasTurret.new()
	turret.team = team
	turret.lifetime = maxf(def.turret_lifetime if life_override < 0.0 else life_override, 1.0)
	turret.shot_damage = maxf(def.damage * ability_power() * 0.22 * damage_boost, 8.0)
	if has_talent("atlas_repair"):
		turret.heal_owner = self
	get_parent().add_child(turret)
	var base := global_position if at_pos == Vector3.INF else at_pos
	turret.global_position = base + Vector3(1.2, 0.0, 0.0)
	if has_talent("atlas_turret_shield"):
		add_shield(max_hp * 0.20, turret.lifetime)


# ---------------------------------------------------------------- выбор целей и эффекты

func _enemies_in_radius(center: Vector3, radius: float) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(center) <= radius:
				out.append(u)
	return out


func _allies_in_radius(center: Vector3, radius: float) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team == team and u.global_position.distance_to(center) <= radius:
				out.append(u)
	return out


func _enemies_in_cone(center: Vector3, dir: Vector3, radius: float, angle_deg: float) -> Array:
	var out: Array = []
	var half := cos(deg_to_rad(clampf(angle_deg, 1.0, 360.0) * 0.5))
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if not u.alive or u.team == team:
				continue
			var to := u.global_position - center
			to.y = 0.0
			if to.length() > radius or to.length() < 0.01:
				continue
			if dir.dot(to.normalized()) >= half:
				out.append(u)
	return out


func _enemies_in_line(from: Vector3, to: Vector3, width: float) -> Array:
	var out: Array = []
	var ab := to - from
	ab.y = 0.0
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return _enemies_in_radius(from, width)
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if not u.alive or u.team == team:
				continue
			var p := u.global_position - from
			p.y = 0.0
			var t := clampf(p.dot(ab) / len_sq, 0.0, 1.0)
			var closest := from + ab * t
			if p.distance_to(closest - from) <= width + u.body_radius:
				out.append(u)
	return out


func _nearest_enemy_to(point: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if not u.alive or u.team == team:
				continue
			var d := u.global_position.distance_to(point)
			if d <= best_d:
				best_d = d
				best = u
	return best


func _best_ally_target(point: Vector3, cast_range: float) -> Hero:
	var best: Hero = null
	var best_ratio := 2.0
	for n in get_tree().get_nodes_in_group("units"):
		if n is Hero:
			var ally := n as Hero
			if not ally.alive or ally.team != team:
				continue
			if ally.global_position.distance_to(global_position) > cast_range:
				continue
			var ratio := ally.hp / maxf(ally.max_hp, 1.0)
			if ratio < best_ratio:
				best_ratio = ratio
				best = ally
	if best == null and point.distance_to(global_position) <= cast_range:
		best = self
	return best


func _chain_targets(point: Vector3, def: AbilityDef) -> Array:
	var out: Array = []
	var current := _nearest_enemy_to(point, maxf(maxf(def.cast_range, def.chain_radius), 1.0))
	if current == null:
		return out
	out.append(current)
	var limit := maxi(def.chain_count, 1)
	while out.size() < limit:
		var next: Unit = null
		var best_d := maxf(def.chain_radius, 1.0)
		for n in get_tree().get_nodes_in_group("units"):
			if n is Unit:
				var u := n as Unit
				if not u.alive or u.team == team or out.has(u):
					continue
				var d := u.global_position.distance_to(current.global_position)
				if d <= best_d:
					best_d = d
					next = u
		if next == null:
			break
		out.append(next)
		current = next
	return out


func _is_isolated(u: Unit, radius: float) -> bool:
	var count := 0
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var other := n as Unit
			if other.alive and other.team == u.team and other.global_position.distance_to(u.global_position) <= radius:
				count += 1
	return count <= 1


func _damage_unit(u: Unit, dmg: float, def: AbilityDef) -> void:
	if u == null or not u.alive or u.team == team:
		return
	u.take_damage(dmg, self)
	if def != null:
		if def.stun_duration > 0.0:
			u.stun(def.stun_duration)
		if def.slow_amount > 0.0:
			_apply_slow(u, def.slow_amount, def.slow_duration)
		if def.mark_duration > 0.0:
			u.mark_by(self, def.mark_duration, def.mark_bonus)
	# take_damage мог убить цель — не трогаем мёртвую.
	if u.alive:
		Fx.hit_flash(get_parent(), u.global_position + Vector3(0.0, 0.7, 0.0), _vfx_color(def.color if def != null else Color.WHITE))


func _heal_area(center: Vector3, radius: float, amount: float) -> void:
	for u in _allies_in_radius(center, radius):
		_heal_unit(u, amount, true)


## Лечение с пассивкой Миры: избыток уходит в щит цели.
func _heal_unit(target: Unit, amount: float, overheal_shield: bool) -> void:
	if target == null or not target.alive or amount <= 0.0:
		return
	var before := target.hp
	target.set_hp(minf(target.hp + amount, target.max_hp))
	var healed := target.hp - before
	if healed > 0.5:
		Juice.heal_number(target.global_position + Vector3(0.0, 1.6, 0.0), healed)
	var excess := amount - healed
	if excess > 0.0 and overheal_shield and target is Hero:
		(target as Hero).add_shield(excess, 6.0)
		Fx.ring(get_parent(), target.global_position, 1.3, Color(0.7, 1.0, 0.85, 0.6), 0.3)


func add_shield(amount: float, duration: float) -> void:
	if amount <= 0.0:
		return
	_shield += amount
	_shield_t = maxf(_shield_t, duration)
	Fx.ring(get_parent(), global_position, 1.6, Color(0.75, 0.95, 1.0, 0.7), 0.35)


func _apply_speed_buff(mult: float, duration: float) -> void:
	if mult <= 0.0 or duration <= 0.0:
		return
	_speed_buff_mult = maxf(_speed_buff_mult, 1.0 + mult)
	_speed_buff_t = maxf(_speed_buff_t, duration)
	move_speed = _base_move_speed * _speed_buff_mult


func _apply_slow(u: Unit, amount: float, duration: float) -> void:
	if u == null or not u.alive or amount <= 0.0 or duration <= 0.0:
		return
	var mult := clampf(1.0 - amount, 0.1, 1.0)
	for entry in _slows:
		if entry.get("unit") == u:
			entry["until"] = maxf(float(entry.get("until", 0.0)), _behavior_time + duration)
			entry["mult"] = minf(float(entry.get("mult", 1.0)), mult)
			u.move_speed = float(entry.get("base", u.move_speed)) * float(entry["mult"])
			return
	var base := u.move_speed
	_slows.append({"unit": u, "base": base, "until": _behavior_time + duration, "mult": mult})
	u.move_speed = base * mult


func _clear_slows_on(u: Unit) -> void:
	for n in get_tree().get_nodes_in_group("units"):
		if n is Hero:
			var h := n as Hero
			for i in range(h._slows.size() - 1, -1, -1):
				if h._slows[i].get("unit") == u:
					u.move_speed = float(h._slows[i].get("base", u.move_speed))
					h._slows.remove_at(i)


func _is_behind(victim: Unit) -> bool:
	if victim == null:
		return false
	var to_attacker := global_position - victim.global_position
	to_attacker.y = 0.0
	if to_attacker.length() < 0.01:
		return false
	var fwd := Vector3(sin(victim._face_yaw), 0.0, cos(victim._face_yaw))
	return fwd.dot(to_attacker.normalized()) < -0.25


# ---------------------------------------------------------------- тик зон, мин, приманок

func _tick_behavior_state(delta: float) -> void:
	_behavior_time += delta
	if _shield_t > 0.0:
		_shield_t = maxf(_shield_t - delta, 0.0)
		if _shield_t <= 0.0:
			_shield = 0.0
	if _parry_t > 0.0:
		_parry_t = maxf(_parry_t - delta, 0.0)
	if _speed_buff_t > 0.0:
		_speed_buff_t = maxf(_speed_buff_t - delta, 0.0)
		if _speed_buff_t <= 0.0:
			_speed_buff_mult = 1.0
			move_speed = _base_move_speed

	for i in range(_taunts.size() - 1, -1, -1):
		var entry: Dictionary = _taunts[i]
		var u = entry.get("unit") as Unit
		if u == null or not is_instance_valid(u) or not u.alive or float(entry.get("until", 0.0)) <= _behavior_time:
			_taunts.remove_at(i)
			continue
		if u.team != team:
			u.target = self
			# Не даём крипу/боссу перецелиться на ближайшего, пока действует насмешка.
			var remaining := float(entry.get("until", 0.0)) - _behavior_time
			if u.get("_retarget") != null:
				u.set("_retarget", maxf(float(u.get("_retarget")), remaining))

	for i in range(_slows.size() - 1, -1, -1):
		var entry: Dictionary = _slows[i]
		var u = entry.get("unit") as Unit
		if u == null or not is_instance_valid(u) or not u.alive or float(entry.get("until", 0.0)) <= _behavior_time:
			if u != null and is_instance_valid(u):
				u.move_speed = float(entry.get("base", u.move_speed))
			_slows.remove_at(i)

	for i in range(_active_zones.size() - 1, -1, -1):
		var entry: Dictionary = _active_zones[i]
		if float(entry.get("until", 0.0)) <= _behavior_time:
			_active_zones.remove_at(i)
			continue
		if bool(entry.get("follow", false)):
			entry["pos"] = global_position
		var tick := float(entry.get("tick", 0.5))
		entry["t"] = float(entry.get("t", 0.0)) + delta
		if float(entry["t"]) < tick:
			continue
		entry["t"] = 0.0
		var center: Vector3 = entry.get("pos", global_position)
		var def = entry.get("def") as AbilityDef
		var dmg := float(entry.get("damage", 0.0))
		if dmg > 0.0:
			for u in _enemies_in_radius(center, float(entry.get("radius", 1.0))):
				u.take_damage(dmg, self)
				if def != null and def.slow_amount > 0.0:
					_apply_slow(u, def.slow_amount, def.slow_duration)
		var heal := float(entry.get("heal", 0.0))
		if heal > 0.0:
			_heal_area(center, float(entry.get("radius", 1.0)), heal)
		Fx.ring(get_parent(), center, float(entry.get("radius", 1.0)), entry.get("color", Color.WHITE), tick)

	for i in range(_places.size() - 1, -1, -1):
		var entry: Dictionary = _places[i]
		entry["t"] = float(entry.get("t", 0.0)) + delta
		if float(entry.get("until", 0.0)) <= _behavior_time:
			_places.remove_at(i)
			continue
		if float(entry["t"]) < float(entry.get("arm", 0.5)):
			continue
		var victim = _nearest_enemy_to(entry.get("pos", global_position), float(entry.get("radius", 2.0)))
		if victim == null:
			continue
		var def = entry.get("def") as AbilityDef
		for u in _enemies_in_radius(entry.get("pos", global_position), float(entry.get("radius", 2.0))):
			_damage_unit(u, float(entry.get("damage", 0.0)), def)
			if float(entry.get("slow", 0.0)) > 0.0:
				_apply_slow(u, float(entry.get("slow", 0.0)), float(entry.get("slow_duration", 1.0)))
		Fx.impact_ring(get_parent(), entry.get("pos", global_position), float(entry.get("radius", 2.0)), entry.get("color", Color.WHITE), 0.35)
		_places.remove_at(i)

	for i in range(_boomerangs.size() - 1, -1, -1):
		var entry: Dictionary = _boomerangs[i]
		entry["t"] = float(entry.get("t", 0.0)) + delta
		var def = entry.get("def") as AbilityDef
		var phase := int(entry.get("phase", 0))
		if phase == 0 and float(entry["t"]) >= 0.22:
			var target: Vector3 = entry.get("target", global_position)
			for u in _enemies_in_radius(target, float(entry.get("radius", 1.0))):
				_damage_unit(u, float(entry.get("power", 0.0)), def)
			Fx.ring(get_parent(), target, float(entry.get("radius", 1.0)), _vfx_color(def.color if def != null else Color.WHITE), 0.3)
			entry["phase"] = 1
			entry["t"] = 0.0
		elif phase == 1 and float(entry["t"]) >= 0.28:
			for u in _enemies_in_radius(global_position, float(entry.get("radius", 1.0))):
				_damage_unit(u, float(entry.get("power", 0.0)) * 0.5, def)
			Fx.ring(get_parent(), global_position, float(entry.get("radius", 1.0)), _vfx_color(def.color if def != null else Color.WHITE), 0.3)
			_boomerangs.remove_at(i)

	for i in range(_decoys.size() - 1, -1, -1):
		var entry: Dictionary = _decoys[i]
		var node = entry.get("unit")
		if node == null or not is_instance_valid(node) or float(entry.get("until", 0.0)) <= _behavior_time:
			if node != null and is_instance_valid(node):
				node.queue_free()
			_decoys.remove_at(i)


func _fire_projectile(point: Vector3, def: AbilityDef, dmg: float) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var p := Projectile.new()
	p.team = team
	p.damage = dmg
	p.speed = def.projectile_speed
	p.direction = dir
	p.owner_unit = self
	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.1, 0.0) + dir * 0.8


func _ground_aoe(point: Vector3, def: AbilityDef, dmg: float) -> void:
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(point) <= def.radius:
				u.take_damage(dmg, self)
	Fx.ring(get_parent(), point, def.radius, _vfx_color(def.color), 0.45)


func _self_cast(def: AbilityDef, dmg: float) -> void:
	hp = minf(hp + dmg * 3.0 * heal_mult * item_heal, max_hp)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(global_position) <= def.radius:
				u.take_damage(dmg, self)
	Fx.ring(get_parent(), global_position, def.radius, _vfx_color(def.color), 0.45)


func _vfx_color(base: Color) -> Color:
	return base.lerp(_skin_vfx, 0.55)


## Уникальные механики героев: метки, остановка времени, эхо, казнь, клон.
func _hero_after_cast(index: int, def: AbilityDef, point: Vector3, _power: float) -> void:
	if hero_def == null:
		return
	match String(hero_def.id):
		"tkach":
			if index == 0:
				for n in get_tree().get_nodes_in_group("units"):
					if n is Unit:
						var u := n as Unit
						if u.alive and u.team != team and u.global_position.distance_to(point) <= def.radius:
							u.mark_by(self, 3.0, 0.25)
				Fx.ring(get_parent(), point, def.radius, _vfx_color(def.color), 0.35)
			elif index == 3:
				for n in get_tree().get_nodes_in_group("units"):
					if n is Unit:
						var u := n as Unit
						if u.alive and u.team != team and u.global_position.distance_to(point) <= def.radius:
							u.stun(1.3)
				Fx.impact_ring(get_parent(), point, def.radius, Color(0.82, 0.92, 1.0), 0.4)
		"bagram":
			if index == 3:
				for n in get_tree().get_nodes_in_group("units"):
					if n is Unit:
						var u := n as Unit
						if u.alive and u.team != team and u.global_position.distance_to(global_position) <= def.radius:
							u.stun(1.3)
				Fx.impact_ring(get_parent(), global_position, def.radius, Color(1.0, 0.82, 0.4), 0.45)
		"zvezdny":
			if index == 3:
				_echo_t = 6.0
				Fx.ring(get_parent(), global_position, def.radius, Color(0.72, 0.5, 1.0), 0.45)
		"assassin":
			if index == 3:
				_execute_nearby(6.0, 0.35, 300.0)
		"lis":
			if index == 2:
				_clone_t = 5.0
				Fx.ring(get_parent(), global_position, 2.0, Color(0.6, 0.85, 1.0), 0.4)
		"zhalo":
			if index == 0:
				var pulled := 0
				for n in get_tree().get_nodes_in_group("units"):
					if n is Unit:
						var u := n as Unit
						if u.alive and u.team != team and u.global_position.distance_to(point) <= 2.6:
							u.global_position = u.global_position.lerp(global_position, 0.45)
							u.stun(0.25)
							pulled += 1
				if pulled > 0:
					Fx.ring(get_parent(), point, 2.6, Color(1.0, 0.65, 0.18), 0.35)
			elif index == 3:
				_execute_nearby(5.0, 0.30, 200.0)
		"milost":
			if index == 2:
				var best: Hero = null
				var best_ratio := 1.0
				for n in get_tree().get_nodes_in_group("units"):
					if n is Hero and n != self:
						var ally := n as Hero
						if not ally.alive or ally.team != team:
							continue
						var ratio := ally.hp / maxf(ally.max_hp, 1.0)
						if ratio < best_ratio and global_position.distance_to(ally.global_position) <= 9.0:
							best_ratio = ratio
							best = ally
				if best != null:
					var off := (global_position - best.global_position)
					off.y = 0.0
					if off.length() < 0.1:
						off = Vector3(0.0, 0.0, 1.0)
					global_position = best.global_position + off.normalized() * 1.6
					best.set_hp(minf(best.hp + 180.0, best.max_hp))
					Fx.ring(get_parent(), best.global_position, 2.2, Color(1.0, 0.92, 0.65), 0.5)
		"klinok":
			if index == 1:
				_dash_buff_t = 4.0
				Fx.ring(get_parent(), global_position, 2.2, Color(0.7, 0.95, 0.6), 0.35)


func _repeat_cast(index: int, def: AbilityDef, point: Vector3, dmg: float) -> void:
	match def.cast_type:
		AbilityDef.CastType.PROJECTILE:
			_fire_projectile(point, def, dmg)
		AbilityDef.CastType.GROUND_AOE:
			_ground_aoe(point, def, dmg)
		AbilityDef.CastType.SELF:
			_self_cast(def, dmg)
		AbilityDef.CastType.TEAM_HEAL:
			_team_heal(def, dmg)


func _execute_nearby(radius: float, threshold: float, bonus: float) -> bool:
	var best: Unit = null
	var best_d := 1e9
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if not u.alive or u.team == team:
				continue
			var d := global_position.distance_to(u.global_position)
			if d > radius or d >= best_d:
				continue
			if u.hp / maxf(u.max_hp, 1.0) > threshold:
				continue
			best = u
			best_d = d
	if best == null:
		return false
	best.take_damage(bonus, self)
	Fx.impact_ring(get_parent(), best.global_position, 2.2, Color(0.95, 0.2, 0.2), 0.4)
	return true


## Щит и парирование перехватывают урон до базовой логики Unit.
func take_damage(amount: float, source: Node = null) -> void:
	if Game.net_mode == "client":
		return
	if not alive or invulnerable:
		return
	if _parry_t > 0.0:
		_parry_t = 0.0
		_counter_parry(source)
		return
	var incoming := amount
	if _shield > 0.0:
		var absorbed := minf(_shield, incoming)
		_shield -= absorbed
		incoming -= absorbed
		if _shield <= 0.0:
			_shield = 0.0
			_shield_t = 0.0
		Fx.ring(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), 1.2, Color(0.75, 0.95, 1.0, 0.55), 0.25)
	if incoming <= 0.0:
		return
	super.take_damage(incoming, source)
	if hero_def != null and hero_def.id == &"atlas" and alive:
		_rage = minf(_rage + incoming * 0.6, _max_rage)
		_rage_idle = 0.0
		_update_atlas_passive()


func _counter_parry(source: Node) -> void:
	var attacker = source as Unit
	if attacker != null and is_instance_valid(attacker) and attacker.alive and attacker.team != team:
		attacker.take_damage(_parry_damage, self)
		Fx.impact_ring(get_parent(), attacker.global_position, _parry_radius, _vfx_color(Color(0.55, 0.65, 1.0)), 0.3)
	else:
		Fx.ring(get_parent(), global_position, _parry_radius, _vfx_color(Color(0.55, 0.65, 1.0)), 0.3)


func _perform_attack(victim: Unit) -> void:
	var damage := attack_damage * ability_power()
	if hero_def != null:
		match String(hero_def.id):
			"rin":
				if global_position.distance_to(victim.global_position) > 6.0:
					damage *= 1.25
			"ten":
				if _is_behind(victim):
					damage *= 1.30
			"varg":
				if hp / maxf(max_hp, 1.0) < 0.40:
					damage *= 1.10
			"pepel":
				if hp / maxf(max_hp, 1.0) < 0.50:
					damage *= 1.20
			"klinok":
				if _dash_buff_t > 0.0:
					damage *= 1.50
					_dash_buff_t = 0.0
		if hero_def.id == &"grom":
			# Пассивка Грома: заряды от атак усиливают следующую способность.
			_grom_charges = mini(_grom_charges + 1, 5)

	if hero_def != null and not hero_def.ranged:
		victim.take_damage(damage, self)
		if hero_def.id == &"kenta":
			victim.take_damage(damage * 0.45, self)
		if hero_def.id == &"varg":
			set_hp(minf(hp + damage * 0.12, max_hp))
		if hero_def.id == &"pepel":
			set_hp(minf(hp + damage * 0.10, max_hp))
		if _echo_t > 0.0:
			victim.take_damage(damage * 0.4, self)
			Fx.hit_flash(get_parent(), victim.global_position + Vector3(0.0, 0.9, 0.0), Color(0.76, 0.5, 1.0))
		if hero_def.id == &"bagram":
			set_hp(minf(hp + damage * 0.15, max_hp))
		Fx.hit_flash(get_parent(), victim.global_position + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.9, 0.6))
	else:
		var dir := victim.global_position - global_position
		dir.y = 0.0
		if dir.length() < 0.01:
			dir = Vector3.FORWARD
		dir = dir.normalized()

		var p := Projectile.new()
		p.team = team
		p.damage = damage
		p.speed = 22.0
		p.radius = 0.22
		p.direction = dir
		p.owner_unit = self
		get_parent().add_child(p)
		p.global_position = global_position + Vector3(0.0, 1.0, 0.0) + dir * 0.7


func apply_net_action(action: String, data: Array) -> bool:
	if not alive:
		return false
	match action:
		"move":
			if data.size() >= 1:
				move_target = data[0]
				has_move_target = true
				target = null
				return true
		"cast":
			if data.size() >= 2:
				return cast_ability(int(data[0]), data[1])
		"attack":
			if data.size() >= 1:
				var u := Net.unit_by_id(int(data[0]))
				if u != null and u.alive and u.team != team:
					target = u
					has_move_target = false
					return true
		"stop":
			has_move_target = false
			velocity = Vector3.ZERO
			return true
		"blink":
			if data.size() >= 1:
				return _try_blink(data[0])
		"ping":
			if data.size() >= 1:
				PingMarker.spawn(get_parent(), data[0], team)
				return true
	return false


## Ответ хоста на предсказанный каст клиента: кулдаун/мана откатываются или
## подтверждаются значениями хоста. Эффект уже предсказан локально.
func _on_cast_result(action_id: int, accepted: bool, host_mana: float, index: int, cooldown_left: float) -> void:
	if not _pending_casts.has(action_id):
		return
	var before: Dictionary = _pending_casts[action_id]
	_pending_casts.erase(action_id)
	if index < 0 or index >= abilities.size():
		return
	if accepted:
		mana = clampf(host_mana, 0.0, max_mana)
		abilities[index].cooldown_left = maxf(cooldown_left, 0.0)
	else:
		mana = clampf(float(before["mana"]), 0.0, max_mana)
		abilities[int(before["index"])].cooldown_left = float(before["cd"])


func _team_heal(def: AbilityDef, dmg: float) -> void:
	var amount := dmg * 2.0 * heal_mult * item_heal
	hp = minf(hp + amount, max_hp)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))
	for n in get_tree().get_nodes_in_group("units"):
		if n is Hero:
			var ally := n as Hero
			if ally.alive and ally.team == team and ally.global_position.distance_to(global_position) <= def.radius:
				ally.set_hp(minf(ally.hp + amount, ally.max_hp))
	Fx.ring(get_parent(), global_position, def.radius, _vfx_color(def.color), 0.45)


func _update_skin_ring() -> void:
	if Game.skin_index <= 0:
		if _skin_ring != null:
			_skin_ring.visible = false
		return
	if _skin_ring == null:
		_skin_ring = MeshInstance3D.new()
		_skin_ring.name = "SkinRing"
		_skin_ring.mesh = Fx.torus_mesh(1.0)
		_skin_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_skin_ring.position.y = 0.045
		_skin_ring.scale = Vector3(0.78, 0.02, 0.78)
		add_child(_skin_ring)
	_skin_ring.visible = true
	_skin_ring.material_override = Fx.ring_material(_skin_accent)


func _rebuild_hero_visual() -> void:
	if visual_root == null or hero_def == null:
		return
	var old := visual_root.find_child("Silhouette", true, false)
	if old != null:
		visual_root.remove_child(old)
		old.queue_free()
	Silhouette.build_hero(visual_root, body_color, String(hero_def.id), Game.skin_index)
	Silhouette.apply_skin(visual_root, body_color, _skin_accent, Game.skin_index)
	Silhouette.apply_outline(visual_root, 0.013)
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()


func _apply_skin_palette() -> void:
	if hero_def == null:
		return
	var pal := Catalog.skin_palette(hero_def.id, Game.skin_index)
	body_color = pal["body"]
	_skin_accent = pal["accent"]
	_skin_vfx = pal["vfx"]
	if visual_root:
		_rebuild_hero_visual()
	_update_skin_ring()


func refresh_skin() -> void:
	_apply_skin_palette()


func _cycle_skin() -> void:
	if hero_def == null:
		return
	Game.skin_index = (Game.skin_index + 1) % Catalog.skin_count()
	_apply_skin_palette()
	Progress.set_skin(hero_def.id, Game.skin_index)
	Sfx.play("click")


func _die(killer: Node) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	has_move_target = false
	target = null
	_preview_index = -1
	queued_index = -1
	_queue_left = 0.0
	if _preview:
		_preview.clear_shapes()
	if _target_ring:
		_target_ring.visible = false
	velocity = Vector3.ZERO
	_shield = 0.0
	_shield_t = 0.0
	_parry_t = 0.0
	_rage = 0.0
	_grom_charges = 0
	EventBus.unit_died.emit(self, killer)
	died.emit(self)
	Sfx.play("death")
	_begin_death_visual()
	_respawn_later()
	_hide_after_death()


func _hide_after_death() -> void:
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(DEATH_TIME + 0.06).timeout
	if is_inside_tree() and not alive:
		visible = false
		_dying = false


func _respawn_later() -> void:
	await get_tree().create_timer(6.0).timeout
	if not is_inside_tree():
		return
	hp = max_hp
	mana = max_mana
	alive = true
	visible = true
	_speed_buff_t = 0.0
	_speed_buff_mult = 1.0
	move_speed = _base_move_speed
	collision_layer = 1
	global_position = spawn_point
	_reset_visual_state()
	if _bar:
		_bar.set_ratio(1.0)
	call_deferred("_emit_spawn_ring")


func restore_state(pos: Vector3, hp_value: float, mana_value: float) -> void:
	global_position = pos
	hp = clampf(hp_value, 1.0, max_hp)
	mana = clampf(mana_value, 0.0, max_mana)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))
