class_name DungeonNpc
extends Node3D
## Дух-пленник у входа в катакомбы: две реплики и подсказка про сундук.
## Никакой боевой логики и коллизии — только взаимодействие по F.

const MODEL := "res://assets_src/thirdparty/dungeon/character-keeper.glb"
const REACH := 4.2

signal talked(npc: Node)

@export var model_path := MODEL
@export var npc_model := ""
@export var spirit_name := "Пленник"
@export var variant := "catacombs"
@export var tint := Color(0.62, 0.82, 1.0)
## Деревенские жители: реплики/подсказка/разовая награда задаются билдером.
@export var line_a := ""
@export var line_b := ""
@export var hint_text := ""
@export var repeat_text := "Спасибо, что не бросил деревню."
@export var reward_embers := 0

var _avatar: Node3D
var _ring: MeshInstance3D
var _near := false
var _spoke := false
var _last_hint := ""
var _t := 0.0


func _ready() -> void:
	if variant == "village":
		add_to_group("rescue_npc")
	var npc_avatar: NpcAvatar = null
	if variant == "village":
		npc_avatar = NpcAvatar.new()
		npc_avatar.name = "NpcAvatar"
		add_child(npc_avatar)
		var npc_id := npc_model if npc_model != "" else "villager_m"
		if not npc_avatar.setup(npc_id, {"tint": tint, "hair": tint.darkened(0.55)}):
			npc_avatar.queue_free()
			npc_avatar = null
	if npc_avatar != null:
		_avatar = npc_avatar
	else:
		var keeper := NodeAvatar.new()
		keeper.name = "NodeAvatar"
		keeper.model_path = model_path
		keeper.target_height = 1.55
		keeper.hover = 0.08
		keeper.autoplay = "idle"
		keeper.tint = tint
		add_child(keeper)
		_avatar = keeper

	var ring_tint := Color(1.0, 0.72, 0.38, 0.40) if variant == "village" else Color(0.55, 0.82, 1.0, 0.38)
	_ring = Fx.ring_node(1.0, ring_tint)
	_ring.position.y = 0.03
	add_child(_ring)

	var label := Label3D.new()
	label.text = spirit_name
	label.font_size = 36
	label.outline_size = 9
	label.modulate = Color(1.0, 0.88, 0.68) if variant == "village" else Color(0.72, 0.9, 1.0)
	if variant == "citadel":
		label.modulate = Color(0.62, 0.94, 0.90)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	add_child(label)
	label.position = Vector3(0.0, 1.85, 0.0)

func _process(delta: float) -> void:
	_t += delta
	if _avatar != null:
		_avatar.position.y = 0.08 + sin(_t * 1.7) * 0.06
	if _ring != null:
		var pulse := 1.0 + sin(_t * 1.9) * 0.05
		_ring.scale = Vector3(pulse, 1.0, pulse)
		_ring.rotation.y += delta * 0.22

	var hero := _local_hero()
	var near := hero != null and hero.global_position.distance_to(global_position) <= REACH
	_near = near
	var hint := ""
	if near:
		hint = "F — поговорить: %s" % spirit_name
	if hint != _last_hint:
		_set_hint(hint)


func _unhandled_input(event: InputEvent) -> void:
	if not _near:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode != KEY_F:
		return
	_talk()


func _talk() -> void:
	if _spoke:
		if variant == "village":
			_hud_toast("%s: «%s»" % [spirit_name, repeat_text])
		elif variant == "cave":
			_hud_toast("%s: «Патриарх не спит. Сундук ждёт за ним.»" % spirit_name)
		elif variant == "citadel":
			_hud_toast("%s: «Печати держат цитадель. Сундук ждёт за хранителем.»" % spirit_name)
		else:
			_hud_toast("Пленник: «Сундук за троном. Я предупредил.»")
		return
	_spoke = true
	_set_hint("")
	var dlg := DialogueUI.new()
	get_tree().current_scene.add_child(dlg)
	get_tree().paused = true
	var hud := _hud()
	dlg.finished.connect(func() -> void:
		get_tree().paused = false
		if variant == "village":
			_give_village_reward()
			talked.emit(self)
		elif variant == "cave":
			_hud_toast("Подсказка: сундук за патриархом. Открывается по F.")
		elif variant == "citadel":
			_hud_toast("Подсказка: сундук за Хранителем цитадели. Печати открывают тайник у стены.")
		else:
			_hud_toast("Подсказка: сундук за троном хранителя. Открывается по F.")
	)
	var lines: Array[DialogueLine] = []
	var a := DialogueLine.new()
	var b := DialogueLine.new()
	if variant == "village":
		a.speaker = spirit_name
		a.text = line_a if line_a != "" else "Пепел падает третий день. Мы уже не ждали живых."
		b.speaker = spirit_name
		b.text = line_b if line_b != "" else "Барон держит сундук на востоке. Сначала сними его свиту."
	elif variant == "cave":
		a.speaker = spirit_name
		a.text = "Я утонул здесь, когда вода ещё была тёплой. Теперь я считаю капли."
		b.speaker = spirit_name
		b.text = "Патриарх держит сундук на дне зала. Сними его — и печать спадёт."
	elif variant == "citadel":
		a.speaker = spirit_name
		a.text = "Я держал эти ворота, когда они ещё были живыми. Теперь держу только память."
		b.speaker = spirit_name
		b.text = "Кровавые стражи падут первыми. Хранитель цитадели стережёт сундук за двором."
	else:
		a.speaker = "Пленник"
		a.text = "Я слышал, как хранитель считает шаги. Он не любит, когда их сбивают."
		b.speaker = "Пленник"
		b.text = "Сундук за его троном. Крышка поддастся, когда кости утихнут."
	lines.append(a)
	lines.append(b)
	if hud != null:
		hud.set_interact_hint("")
	dlg.play(lines)


## Разовая награда спасённого жителя: угли + подсказка. Прохождение не блокирует.
func _give_village_reward() -> void:
	if reward_embers > 0:
		Progress.add_embers(reward_embers)
		Sfx.play("level")
		Fx.spark_burst(get_parent(), global_position + Vector3(0.0, 1.1, 0.0), Color(1.0, 0.72, 0.34), 14, 2.6)
		var hint := hint_text if hint_text != "" else "Сундук ждёт за боссом."
		_hud_toast("Житель спасён: +%d угля · %s" % [reward_embers, hint], 5.0)
	elif hint_text != "":
		_hud_toast(hint_text, 5.0)


func _local_hero() -> Hero:
	for n in get_tree().get_nodes_in_group("units"):
		if n is Hero:
			var h := n as Hero
			if h.is_player and h.is_local and h.alive:
				return h
	return null


func _set_hint(text: String) -> void:
	_last_hint = text
	var hud := _hud()
	if hud != null:
		hud.set_interact_hint(text)


func _hud_toast(text: String, seconds := 4.0) -> void:
	var hud := _hud()
	if hud != null:
		hud.toast(text, seconds)


func _hud() -> Hud:
	return get_tree().get_first_node_in_group("hud") as Hud


func _exit_tree() -> void:
	if _last_hint != "":
		_last_hint = ""
		var hud := _hud()
		if hud != null:
			hud.set_interact_hint("")


