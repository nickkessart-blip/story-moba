class_name Hero
extends Unit
## Герой: управление мышью/клавиатурой, мана, способности, респавн.
## is_player = true — ввод с клавиатуры; false — простой бот.

var hero_def: HeroDef
var abilities: Array[AbilityRuntime] = []
var is_player := false
var spawn_point := Vector3.ZERO

var move_target := Vector3.ZERO
var has_move_target := false

var _retarget := 0.0

const MANA_REGEN := 10.0
const ARENA_LIMIT := Vector3(19.0, 0.0, 11.0)


func _ready() -> void:
	if hero_def:
		max_hp = hero_def.max_hp
		max_mana = hero_def.max_mana
		move_speed = hero_def.move_speed
		attack_range = hero_def.attack_range
		attack_damage = hero_def.attack_damage
		attack_interval = hero_def.attack_interval
		body_color = hero_def.body_color
		for a in hero_def.abilities:
			abilities.append(AbilityRuntime.new(a))
	super._ready()


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = maxf(body_height, body_radius * 2.0)
	shape.shape = cap
	shape.position.y = body_height * 0.5
	add_child(shape)

	var torso := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.85, 0.42)
	torso.mesh = bm
	torso.position.y = 0.85
	torso.material_override = MatLib.solid(body_color)
	add_child(torso)

	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.52
	head.mesh = sm
	head.position.y = 1.5
	head.material_override = MatLib.solid(body_color.lightened(0.25))
	add_child(head)

	var cloak := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.92, 0.16, 0.56)
	cloak.mesh = cm
	cloak.position.y = 1.24
	cloak.material_override = MatLib.solid(body_color.darkened(0.4))
	add_child(cloak)


func _tick_ai(delta: float) -> void:
	mana = minf(mana + MANA_REGEN * delta, max_mana)
	for a in abilities:
		a.tick(delta)
	if is_player:
		_player_tick()
	else:
		_bot_tick(delta)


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
	if _retarget <= 0.0:
		_retarget = 0.3
		target = Targeting.nearest_enemy(self, team, 11.0)

	if target != null and is_instance_valid(target) and target.alive:
		if global_position.distance_to(target.global_position) > attack_range:
			_move_toward(target.global_position)
		else:
			velocity = Vector3.ZERO
			do_attack()
			if abilities.size() > 0 and abilities[0].is_ready() and randf() < delta * 0.7:
				cast_ability(0, target.global_position)
	else:
		_move_toward(Vector3.ZERO)


func _unhandled_input(event: InputEvent) -> void:
	if not is_player or not alive:
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			var p = _screen_to_ground(event.position)
			if p != null:
				move_target = p
				has_move_target = true
				target = null
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_pick_target(event.position)
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_Q:
				cast_ability(0, _aim_point())
			KEY_W:
				cast_ability(1, _aim_point())
			KEY_E:
				cast_ability(2, _aim_point())
			KEY_R:
				cast_ability(3, _aim_point())
			KEY_S:
				has_move_target = false
				velocity = Vector3.ZERO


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


func _pick_target(screen_pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var body = hit.get("collider")
	if body is Unit and body.team != team and body.alive:
		target = body
		has_move_target = false


func cast_ability(index: int, aim: Vector3) -> void:
	if not alive or index < 0 or index >= abilities.size():
		return
	var rt := abilities[index]
	if not rt.is_ready() or mana < rt.def.mana_cost:
		return

	var def := rt.def
	var point := aim
	var offset := point - global_position
	offset.y = 0.0
	if def.cast_range > 0.01 and offset.length() > def.cast_range:
		point = global_position + offset.normalized() * def.cast_range
	point.y = 0.0
	point.x = clampf(point.x, -ARENA_LIMIT.x, ARENA_LIMIT.x)
	point.z = clampf(point.z, -ARENA_LIMIT.z, ARENA_LIMIT.z)

	match def.cast_type:
		AbilityDef.CastType.PROJECTILE:
			_fire_projectile(point, def)
		AbilityDef.CastType.GROUND_AOE:
			_ground_aoe(point, def)
		AbilityDef.CastType.DASH:
			global_position = point
		AbilityDef.CastType.SELF:
			_self_cast(def)

	mana -= def.mana_cost
	rt.start()
	EventBus.ability_cast.emit(self, def.id)


func _fire_projectile(point: Vector3, def: AbilityDef) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var p := Projectile.new()
	p.team = team
	p.damage = def.damage
	p.speed = def.projectile_speed
	p.direction = dir
	p.owner_unit = self
	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.1, 0.0) + dir * 0.8


func _ground_aoe(point: Vector3, def: AbilityDef) -> void:
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(point) <= def.radius:
				u.take_damage(def.damage, self)
	_spawn_ring(point, def.radius, def.color)


func _self_cast(def: AbilityDef) -> void:
	hp = minf(hp + def.damage * 3.0, max_hp)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(global_position) <= def.radius:
				u.take_damage(def.damage, self)
	_spawn_ring(global_position, def.radius, def.color)


func _spawn_ring(point: Vector3, radius: float, color: Color) -> void:
	Fx.ring(get_parent(), point, radius, color)


func _die(killer: Node) -> void:
	if not alive:
		return
	alive = false
	visible = false
	collision_layer = 0
	has_move_target = false
	target = null
	velocity = Vector3.ZERO
	EventBus.unit_died.emit(self, killer)
	died.emit(self)
	_respawn_later()


func restore_state(pos: Vector3, hp_value: float, mana_value: float) -> void:
	global_position = pos
	hp = clampf(hp_value, 1.0, max_hp)
	mana = clampf(mana_value, 0.0, max_mana)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))


func _respawn_later() -> void:
	await get_tree().create_timer(4.0).timeout
	if not is_inside_tree():
		return
	hp = max_hp
	mana = max_mana
	alive = true
	visible = true
	collision_layer = 1
	global_position = spawn_point
	if _bar:
		_bar.set_ratio(1.0)
