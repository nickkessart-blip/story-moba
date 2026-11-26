class_name Unit
extends CharacterBody3D
## База для всех юнитов: HP, команда, атака, смерть.
## Визуал берётся из visual_scene (.tscn) либо строится примитивами как fallback.
## Коллизия всегда строится кодом: размеры зависят от статов.

signal died(unit: Unit)

@export var team: int = 0
@export var max_hp: float = 100.0
@export var max_mana: float = 0.0
@export var move_speed: float = 4.0
@export var attack_range: float = 1.8
@export var attack_damage: float = 10.0
@export var attack_interval: float = 1.0
@export var invulnerable: bool = false
@export var xp_reward: float = 0.0
@export var body_color: Color = Color.WHITE
@export var body_height: float = 1.6
@export var body_radius: float = 0.45
@export var visual_scene: PackedScene

var hp: float = 100.0
var mana: float = 0.0
var alive := true
var attack_cd := 0.0
var target: Unit = null
var visual_root: Node3D
var net_id := 0
var _anim_t := 0.0

var _bar: HealthBar3D


func _ready() -> void:
	if net_id == 0:
		net_id = Net.next_unit_id()
	Net.register_unit(self)
	hp = max_hp
	mana = max_mana
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("units")
	_build_collision()
	if visual_scene != null:
		var node := visual_scene.instantiate()
		if node is Node3D:
			visual_root = node
			add_child(visual_root)
			_apply_visual_tint(visual_root)
	if visual_root == null:
		_build_visuals()
	_add_team_ring()
	_bar = HealthBar3D.new()
	add_child(_bar)
	_bar.position = Vector3(0.0, body_height + 0.55, 0.0)
	_bar.set_team_color(team)
	_bar.set_ratio(1.0)


func _process(delta: float) -> void:
	if not alive or visual_root == null:
		return
	if self is Tower:
		return
	_anim_t += delta
	visual_root.position.y = sin(_anim_t * 2.6) * 0.03


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if Game.net_mode == "client":
		var h := self as Hero
		if h == null or not h.is_local:
			return
	attack_cd = maxf(attack_cd - delta, 0.0)
	_tick_ai(delta)


func _tick_ai(_delta: float) -> void:
	pass


## Коллизия зависит от body_height/body_radius; переопределяется в Tower.
func _build_collision() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = maxf(body_height, body_radius * 2.0)
	shape.shape = cap
	shape.position.y = body_height * 0.5
	add_child(shape)


## Fallback, если визуальной сцены нет.
func _build_visuals() -> void:
	var mi := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = body_radius
	mesh.height = maxf(body_height, body_radius * 2.0)
	mi.mesh = mesh
	mi.position.y = body_height * 0.5
	mi.material_override = MatLib.solid(body_color)
	add_child(mi)


## Красит меши сцены цветом команды. Метаданные tint: >1 светлее, <1 темнее.
func _apply_visual_tint(root: Node) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var tint := float(child.get_meta("tint", 1.0))
			var color := body_color
			if tint > 1.0:
				color = color.lightened(tint - 1.0)
			elif tint < 1.0:
				color = color.darkened(1.0 - tint)
			child.material_override = MatLib.solid(color)
		_apply_visual_tint(child)


## Цветное кольцо под юнитом: команда читается мгновенно, даже на примитивах.
func _add_team_ring() -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = Fx.torus_mesh(1.0)
	var color := Color(0.35, 0.55, 1.0, 0.55) if team == 0 else Color(1.0, 0.35, 0.3, 0.55)
	ring.material_override = Fx.ring_material(color)
	var r := body_radius * 1.7 + 0.25
	ring.scale = Vector3(r, 0.03, r)
	ring.position.y = 0.02
	add_child(ring)


func take_damage(amount: float, source: Node = null) -> void:
	if Game.net_mode == "client":
		return
	if not alive or invulnerable:
		return
	var damage := amount
	var crit := false
	if source is Hero:
		if Game.rng.randf() < 0.12:
			damage *= 1.5
			crit = true
		Juice.damage_number(global_position + Vector3(0.0, 1.5, 0.0), damage, crit)
		Juice.hitstop()
	hp = maxf(hp - damage, 0.0)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))
	EventBus.unit_damaged.emit(self, damage, source)
	if hp <= 0.0:
		_die(source)


func set_hp(value: float) -> void:
	hp = clampf(value, 0.0, max_hp)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))


func _exit_tree() -> void:
	Net.unregister_unit(self)


func _die(killer: Node) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	EventBus.unit_died.emit(self, killer)
	died.emit(self)
	Sfx.play("death")
	if Game.net_mode != "client" and (self is Boss or self is Oracle or self is Colossus or (self is Minion and (self as Minion).tier >= 4.0)):
		if not (self is Minion) or Game.rng.randf() < 0.5:
			var gear := ItemPickup.new()
			gear.item = Catalog.random_item()
			get_parent().add_child(gear)
			gear.global_position = global_position + Vector3(0.0, 0.3, 0.0)
		if self is Boss:
			var heal_drop := Pickup.new()
			heal_drop.heal = 250.0
			get_parent().add_child(heal_drop)
			heal_drop.global_position = global_position + Vector3(1.2, 0.3, 0.0)
	if Net.is_host and multiplayer.multiplayer_peer != null:
		Net.broadcast_despawn(net_id)
	queue_free()


func can_attack() -> bool:
	return alive and attack_cd <= 0.0 and target != null and is_instance_valid(target) and target.alive


func do_attack() -> void:
	if not can_attack():
		return
	if global_position.distance_to(target.global_position) > attack_range:
		return
	attack_cd = attack_interval
	_perform_attack(target)


func _perform_attack(victim: Unit) -> void:
	victim.take_damage(attack_damage, self)


func _move_toward(point: Vector3) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length() < 0.12:
		velocity = Vector3.ZERO
		return
	velocity = dir.normalized() * move_speed
	move_and_slide()
