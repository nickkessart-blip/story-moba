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
var _skin_accent := Color.WHITE
var _skin_vfx := Color.WHITE
var _skin_ring: MeshInstance3D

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
var skill_damage := 1.0
var skill_hp := 1.0
var skill_cooldown := 1.0

const MANA_REGEN := 10.0
const MAX_LEVEL := 15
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
		for a in hero_def.abilities:
			abilities.append(AbilityRuntime.new(a))
	visual_scene = VISUAL
	super._ready()
	xp_reward = 100.0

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
	_echo_t = maxf(_echo_t - delta, 0.0)
	_clone_t = maxf(_clone_t - delta, 0.0)
	_dash_buff_t = maxf(_dash_buff_t - delta, 0.0)
	mana = minf(mana + MANA_REGEN * delta, max_mana)
	for a in abilities:
		a.tick(delta)
	if is_player:
		_player_tick()
	else:
		_bot_tick(delta)


func gain_xp(amount: float) -> void:
	if level >= MAX_LEVEL or amount <= 0.0:
		return
	xp += amount
	while xp >= xp_to_next and level < MAX_LEVEL:
		xp -= xp_to_next
		level += 1
		xp_to_next = 60.0 + float(level - 1) * 20.0
		skill_points += 1
		EventBus.hero_leveled.emit(self, level)
		Sfx.play("level")
		if hero_def:
			print("LEVEL %d %s" % [level, hero_def.display_name])
	if level >= MAX_LEVEL:
		xp = 0.0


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
	return true


func _recalc_skills() -> void:
	skill_damage = 1.0 + 0.08 * float(skill_counts.get("power", 0))
	skill_hp = 1.0 + 0.08 * float(skill_counts.get("guard", 0))
	skill_cooldown = maxf(0.7, 1.0 - 0.06 * float(skill_counts.get("focus", 0)))
	if hero_def != null:
		max_hp = hero_def.max_hp * modifier_hp * skill_hp + item_hp
		hp = minf(hp, max_hp)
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


func apply_item(item: ItemDef) -> void:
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
		hp = minf(hp, max_hp)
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
			_pick_target(event.position)
		return

	if event is InputEventKey and not event.echo:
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
			KEY_F4:
				if event.pressed:
					_cycle_skin()
				return

		if index < 0:
			return

		if event.pressed:
			if index < abilities.size() and is_ability_unlocked(index) and abilities[index].is_ready() and mana >= abilities[index].def.mana_cost:
				_preview_index = index
				_update_preview()
		elif _preview_index == index:
			var aim := _aim_point()
			cast_ability(index, aim)
			Net.broadcast_action("cast", [index, aim])
			_preview_index = -1
			if _preview:
				_preview.clear_shapes()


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


func cast_ability(index: int, aim: Vector3) -> void:
	if not alive or stun_t > 0.0 or index < 0 or index >= abilities.size():
		return
	var rt := abilities[index]
	if level < rt.def.unlock_level:
		return
	if not rt.is_ready() or mana < rt.def.mana_cost:
		return

	var def := rt.def
	var point := _clamp_point(aim, def.cast_range)
	var power := def.damage * ability_power()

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
	_play_attack_anim()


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


func _perform_attack(victim: Unit) -> void:
	var damage := attack_damage * ability_power()
	if hero_def != null:
		match String(hero_def.id):
			"rin":
				if global_position.distance_to(victim.global_position) > 6.0:
					damage *= 1.25
			"ten":
				if victim.hp / maxf(victim.max_hp, 1.0) < 0.30:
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


func apply_net_action(action: String, data: Array) -> void:
	if not alive:
		return
	match action:
		"move":
			if data.size() >= 1:
				move_target = data[0]
				has_move_target = true
				target = null
		"cast":
			if data.size() >= 2:
				cast_ability(int(data[0]), data[1])
		"attack":
			if data.size() >= 1:
				var u := Net.unit_by_id(int(data[0]))
				if u != null and u.alive and u.team != team:
					target = u
					has_move_target = false
		"stop":
			has_move_target = false
			velocity = Vector3.ZERO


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
	if _preview:
		_preview.clear_shapes()
	if _target_ring:
		_target_ring.visible = false
	velocity = Vector3.ZERO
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
