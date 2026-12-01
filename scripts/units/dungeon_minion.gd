class_name DungeonMinion
extends Minion
## Подземный враг из Kenney Graveyard: skeleton / zombie / vampire / keeper.
## Свои HP/урон/скорость/размер; тело — NodeAvatar вместо процедурного Minion.

const DIR := "res://assets_src/thirdparty/dungeon/"
const MODELS := {
	"skeleton": DIR + "character-skeleton.glb",
	"zombie": DIR + "character-zombie.glb",
	"vampire": DIR + "character-vampire.glb",
	"keeper": DIR + "character-keeper.glb",
}
const TINTS := {
	"skeleton": Color(0.80, 0.82, 0.77),
	"zombie": Color(0.64, 0.78, 0.56),
	"vampire": Color(0.88, 0.62, 0.70),
	"keeper": Color(0.82, 0.78, 0.68),
}

var kind := "skeleton"
var display_name := ""
var _slam_cd := 3.0
var _slam_radius := 4.6
var _slam_damage := 95.0
var _slam_interval := 6.5
var _telegraph := 1.0


func _ready() -> void:
	use_custom_visual = true
	_apply_kind_stats()
	tier = 1.0
	body_color = Color.WHITE
	xp_reward = _xp
	super._ready()
	if kind == "keeper":
		add_to_group("boss")
		if EventBus.has_signal("boss_engaged"):
			EventBus.boss_engaged.emit(display_name)
		Sfx.play("roar")


## Статы до super._ready(): тело/коллизия/HP-бар строятся уже по ним.
var _xp := 30.0


func _apply_kind_stats() -> void:
	match kind:
		"zombie":
			display_name = "Утопленник"
			max_hp = 240.0
			move_speed = 2.5
			attack_range = 1.8
			attack_damage = 14.0
			attack_interval = 1.25
			body_height = 1.85
			body_radius = 0.34
			_xp = 45.0
		"vampire":
			display_name = "Кровавый вампир"
			max_hp = 720.0
			move_speed = 4.3
			attack_range = 2.1
			attack_damage = 24.0
			attack_interval = 0.9
			body_height = 2.05
			body_radius = 0.42
			_xp = 170.0
		"keeper":
			display_name = "Хранитель катакомб"
			max_hp = 2600.0
			move_speed = 2.6
			attack_range = 2.9
			attack_damage = 42.0
			attack_interval = 1.35
			body_height = 2.7
			body_radius = 0.82
			_xp = 620.0
		_:
			display_name = "Скелет"
			max_hp = 155.0
			move_speed = 3.2
			attack_range = 1.7
			attack_damage = 10.0
			attack_interval = 1.0
			body_height = 1.72
			body_radius = 0.30
			_xp = 34.0


## Никакого процедурного build_minion: только glTF-аватар.
func _build_visuals() -> void:
	var avatar := NodeAvatar.new()
	avatar.name = "NodeAvatar"
	avatar.model_path = String(MODELS.get(kind, MODELS["skeleton"]))
	avatar.target_height = body_height
	avatar.tint = TINTS.get(kind, Color.WHITE)
	avatar.autoplay = "idle"
	_pose_root.add_child(avatar)


func _tick_ai(delta: float) -> void:
	super._tick_ai(delta)
	if kind != "keeper" or not alive:
		return
	_slam_cd -= delta
	if _slam_cd <= 0.0:
		_slam_cd = _slam_interval
		_slam()


## Телеграф как у босса: кольцо, затем урон по площади.
func _slam() -> void:
	_play_slam_anim(_telegraph)
	Fx.ring(get_parent(), global_position, _slam_radius, Color(1.0, 0.28, 0.2), _telegraph)
	await get_tree().create_timer(_telegraph).timeout
	if not alive or not is_inside_tree():
		return
	Fx.impact_ring(get_parent(), global_position, _slam_radius * 0.85, Color(1.0, 0.42, 0.2), 0.32)
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(global_position) <= _slam_radius:
				u.take_damage(_slam_damage, self)
