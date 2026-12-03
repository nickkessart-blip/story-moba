extends Node3D
## Лагерь/руины между миссиями. Обелиски запускают миссии, ворота ведут в другой регион.
## Пробел — войти/поговорить, M — меню.

@export var region := "camp"

const CAMP_MISSIONS := ["prologue", "tutorial", "defense", "escort"]
const RUINS_MISSIONS := ["siege", "warden", "oracle", "ritual", "colossus", "catacombs", "sunken_cave", "ash_village", "citadel"]
const COLORS := [
	Color(0.45, 0.7, 1.0), Color(0.5, 1.0, 0.65), Color(0.9, 0.8, 0.4), Color(0.8, 0.5, 1.0),
]

var player: Hero
var camera: CameraRig
var _missions: Array[String] = []
var _pylons: Array[Dictionary] = []
var _near := ""
var _npc_pos := Vector3(-4.0, 0.0, 3.5)
var _gate_pos := Vector3(0.0, 0.0, -11.0)
var _vendor_pos := Vector3(5.4, 0.0, 6.6)
var _stash_pos := Vector3(-7.6, 0.0, 4.4)
var _prompt: Label
var _status: Label
var _prompt_panel: Panel
var _hero_button: Button
var _coop_label: Label
var _gate_marker: Label3D


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	_missions = []
	for id in (CAMP_MISSIONS if region == "camp" else RUINS_MISSIONS):
		_missions.append(str(id))
	_spawn_player()
	_build_environment()
	_spawn_pylons()
	_spawn_npc()
	_spawn_vendor()
	_spawn_stash()
	_spawn_gate()
	_build_ui()
	Quests.changed.connect(_refresh_quest)
	_refresh_quest()
	Music.play_hub(region == "ruins")
	Ambience.play_hub(region == "ruins")
	if OS.get_environment("SHOW_UI") == "shop":
		_open_shop.call_deferred()
	elif OS.get_environment("SHOW_UI") == "missions":
		_open_missions.call_deferred()
	elif OS.get_environment("SHOW_UI") == "character":
		_open_character.call_deferred()
	elif OS.get_environment("SHOW_UI") == "vendor":
		_open_vendor.call_deferred()
	elif OS.get_environment("SHOW_UI") == "stash":
		_open_stash.call_deferred()
	Net.connected.connect(_on_net_connected)
	Net.connection_failed.connect(_on_net_connection_failed)

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		var delay := 1.4
		var raw := OS.get_environment("CAPTURE_DELAY")
		if raw != "" and raw.is_valid_float():
			delay = maxf(raw.to_float(), 0.05)
		await get_tree().create_timer(delay).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()


## Окружение хаба: небо/туман по региону, камень и процедурный декор EnvKit.
## Лагерь тёплый (шатры, костёр, фонари), руины холодные (алтарь, обломки, руны).
func _build_environment() -> void:
	var arena := get_node_or_null("Arena")
	if arena != null:
		var world_env := arena.get_node_or_null("WorldEnvironment") as WorldEnvironment
		EnvKit.apply_environment(world_env, region)
		EnvKit.apply_base_style(arena, region)
	EnvKit.apply_lights(self, region)
	EnvKit.build_hub(self, region, _gate_pos)


func _spawn_player() -> void:
	player = Hero.new()
	player.hero_def = Catalog.hero_by_id(Game.selected_hero_id)
	player.team = 0
	player.is_player = true
	player.is_local = true
	add_child(player)
	player.global_position = Vector3(0.0, 0.0, 2.5)
	Inventory.apply_to(player)

	camera = CameraRig.new()
	camera.target = player
	camera.offset = Vector3(0.0, 14.0, 14.0)
	camera.pitch = -42.0
	add_child(camera)

	for cover in ["Cover1", "Cover2", "Cover3", "Cover4"]:
		var node := get_node_or_null("Arena/" + cover)
		if node != null:
			node.queue_free()


func _spawn_pylons() -> void:
	var count := _missions.size()
	var center := Vector3(0.0, 0.0, -4.5)
	# Угол смещён так, чтобы обелиски не вставали в проход к воротам.
	var angle_offset := PI * 0.25 if region == "camp" else PI * 0.5
	for i in count:
		var id: String = _missions[i]
		var angle := TAU * float(i) / float(count) + angle_offset
		var pos := center + Vector3(cos(angle) * 7.0, 0.0, sin(angle) * 7.0)
		var color: Color = COLORS[i % COLORS.size()]

		var base := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.45
		bm.bottom_radius = 0.75
		bm.height = 1.2
		base.mesh = bm
		base.material_override = EnvKit.rock_material(region)
		add_child(base)
		base.global_position = pos + Vector3(0.0, 0.6, 0.0)

		var base_ring := Fx.ring_node(0.95, Color(color.r, color.g, color.b, 0.32))
		add_child(base_ring)
		base_ring.global_position = pos + Vector3(0.0, 0.035, 0.0)

		var crystal := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.35
		cm.height = 0.9
		crystal.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.8
		crystal.material_override = mat
		add_child(crystal)
		crystal.global_position = pos + Vector3(0.0, 1.9, 0.0)

		var label := Label3D.new()
		label.text = Catalog.mission_title(id)
		label.font_size = 42
		label.outline_size = 10
		label.modulate = color
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.006
		add_child(label)
		label.global_position = pos + Vector3(0.0, 3.0, 0.0)

		_pylons.append({"id": id, "pos": pos, "label": label, "crystal": crystal, "color": color})

		var quest_ring := Fx.ring_node(1.2, Color(0.95, 0.8, 0.4, 0.6))
		add_child(quest_ring)
		quest_ring.global_position = pos + Vector3(0.0, 0.03, 0.0)
		quest_ring.visible = false
		_pylons[_pylons.size() - 1]["ring"] = quest_ring

		# Waypoint: тонкий луч и значок над обелиском выбранного/готового квеста.
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.035
		cyl.height = 4.6
		cyl.radial_segments = 6
		beam.mesh = cyl
		var beam_mat := StandardMaterial3D.new()
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.albedo_color = Color(1.0, 0.80, 0.34, 0.35)
		beam_mat.emission_enabled = true
		beam_mat.emission = Color(1.0, 0.80, 0.34)
		beam_mat.emission_energy_multiplier = 0.7
		beam.material_override = beam_mat
		beam.visible = false
		add_child(beam)
		beam.global_position = pos + Vector3(0.0, 3.3, 0.0)

		var marker := Label3D.new()
		marker.text = "!"
		marker.font_size = 72
		marker.outline_size = 16
		marker.modulate = Color(1.0, 0.84, 0.40)
		marker.outline_modulate = Color(0.02, 0.02, 0.03, 0.95)
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.pixel_size = 0.016
		marker.no_depth_test = true
		marker.visible = false
		add_child(marker)
		marker.global_position = pos + Vector3(0.0, 5.4, 0.0)

		_pylons[_pylons.size() - 1]["beam"] = beam
		_pylons[_pylons.size() - 1]["beam_mat"] = beam_mat
		_pylons[_pylons.size() - 1]["marker"] = marker


func _spawn_npc() -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = _npc_pos

	var bb := BBModel.load_model("res://assets_src/models/props/caretaker.bbmodel")
	if bb != null:
		var idle := Node3D.new()
		idle.name = "NpcIdle"
		idle.set_script(load("res://scripts/world/npc_idle.gd"))
		idle.add_child(bb)
		root.add_child(idle)
		# Фонарь в руке NPC: маленькое тёплое пятно, чтобы фигура читалась сверху.
		EnvKit.bb_glow(root, Vector3(-0.30, 0.0, 0.02), Color(1.0, 0.78, 0.42), 1.58, 0.30, 2.6, 0.35)
	else:
		_build_npc_fallback(root)

	var label := Label3D.new()
	label.text = "Смотритель"
	label.font_size = 40
	label.outline_size = 10
	label.modulate = Color(1.0, 0.85, 0.55)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	root.add_child(label)
	label.position = Vector3(0.0, 2.25, 0.0)


## Торговец у рынка: открывает вкладку «Лавка» по Пробелу.
func _spawn_vendor() -> void:
	var root := Node3D.new()
	root.name = "Vendor"
	add_child(root)
	root.global_position = _vendor_pos

	var avatar := NpcAvatar.new()
	root.add_child(avatar)
	if not avatar.setup("villager_f", {"tint": Color(1.0, 0.86, 0.64), "hair": Color(0.30, 0.20, 0.12)}):
		avatar.queue_free()

	EnvKit.bb_glow(root, Vector3.ZERO, Color(1.0, 0.70, 0.34), 1.35, 0.55, 4.4, 0.55)

	var ring := Fx.ring_node(0.95, Color(1.0, 0.78, 0.34, 0.38))
	ring.position.y = 0.03
	root.add_child(ring)

	var label := Label3D.new()
	label.text = "Торговец"
	label.font_size = 40
	label.outline_size = 10
	label.modulate = Color(1.0, 0.84, 0.48)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	root.add_child(label)
	label.position = Vector3(0.0, 2.15, 0.0)


## Сундук отряда: открывает вкладку «Сундук» по Пробелу.
func _spawn_stash() -> void:
	var root := Node3D.new()
	root.name = "Stash"
	add_child(root)
	root.global_position = _stash_pos

	var ps := load("res://assets_src/thirdparty/dungeon/chest_gold.gltf") as PackedScene
	if ps != null:
		var model := ps.instantiate() as Node3D
		if model != null:
			root.add_child(model)
			NodeAvatar.dress_meshes(model, Color(1.0, 0.94, 0.82))
			model.scale = Vector3.ONE * 1.1
			for n in model.find_children("*", "MeshInstance3D", true, false):
				(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	EnvKit.bb_glow(root, Vector3.ZERO, Color(0.46, 0.78, 1.0), 0.9, 0.45, 3.8, 0.45)

	var ring := Fx.ring_node(1.05, Color(0.55, 0.82, 1.0, 0.36))
	ring.position.y = 0.03
	root.add_child(ring)

	var label := Label3D.new()
	label.text = "Сундук отряда"
	label.font_size = 38
	label.outline_size = 10
	label.modulate = Color(0.66, 0.86, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	root.add_child(label)
	label.position = Vector3(0.0, 1.75, 0.0)


## Запасной вариант, если .bbmodel ещё не собран/не читается: три примитива.
func _build_npc_fallback(root: Node3D) -> void:
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 0.9, 0.38)
	body.mesh = bm
	body.position.y = 0.45
	body.material_override = MatLib.solid(Color(0.55, 0.45, 0.3))
	root.add_child(body)

	var cloak := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.8, 0.2, 0.5)
	cloak.mesh = cm
	cloak.position.y = 0.9
	cloak.material_override = MatLib.solid(Color(0.25, 0.2, 0.15))
	root.add_child(cloak)

	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.21
	sm.height = 0.42
	head.mesh = sm
	head.position.y = 1.15
	head.material_override = MatLib.solid(Color(0.72, 0.55, 0.4))
	root.add_child(head)


func _spawn_gate() -> void:
	var gate_mat := EnvKit.cover_material(region)
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.6, 3.0, 0.6)
		pillar.mesh = pm
		pillar.material_override = gate_mat
		add_child(pillar)
		pillar.global_position = _gate_pos + Vector3(1.7 * side, 1.5, 0.0)

	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(4.2, 0.5, 0.7)
	lintel.mesh = lm
	lintel.material_override = gate_mat
	add_child(lintel)
	lintel.global_position = _gate_pos + Vector3(0.0, 3.0, 0.0)

	# Мягкое свечение портала: emissive-квад, без источника света.
	var portal_color := Color(0.95, 0.72, 0.30) if region == "camp" else Color(0.66, 0.42, 1.0)
	EnvKit.add_portal(self, _gate_pos, portal_color, 2.7, 2.4)

	var label := Label3D.new()
	label.text = "В РУИНЫ" if region == "camp" else "В ЛАГЕРЬ"
	label.font_size = 38
	label.outline_size = 10
	label.modulate = Color(0.85, 0.75, 0.45)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	add_child(label)
	label.global_position = _gate_pos + Vector3(0.0, 3.7, 0.0)

	_gate_marker = Label3D.new()
	_gate_marker.text = "◆"
	_gate_marker.font_size = 64
	_gate_marker.outline_size = 14
	_gate_marker.modulate = Color(0.50, 0.84, 0.88)
	_gate_marker.outline_modulate = Color(0.02, 0.02, 0.03, 0.95)
	_gate_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_gate_marker.pixel_size = 0.014
	_gate_marker.no_depth_test = true
	_gate_marker.visible = false
	add_child(_gate_marker)
	_gate_marker.global_position = _gate_pos + Vector3(0.0, 5.0, 0.0)


func _gate_unlocked() -> bool:
	return region != "camp" or Progress.completed_count() >= 4


func _gate_target() -> String:
	return "res://scenes/world/hub_ruins.tscn" if region == "camp" else "res://scenes/world/hub.tscn"


func _next_mission() -> String:
	for id in _missions:
		if not Progress.completed(id):
			return id
	return _missions[0]


func _talk() -> void:
	var dlg := DialogueUI.new()
	add_child(dlg)
	get_tree().paused = true
	dlg.finished.connect(func() -> void:
		get_tree().paused = false
		Game.quest_mission = _next_mission()
		_refresh_quest()
		_update_status()
	)
	dlg.play(Catalog.dialogue_npc(_next_mission()))


func _build_ui() -> void:
	if Overtips.is_enabled():
		var bars_layer := CanvasLayer.new()
		bars_layer.layer = 8
		add_child(bars_layer)
		var model := HudModel.new()
		bars_layer.add_child(model)
		var overtips := Overtips.new()
		overtips.model = model
		overtips.player = player
		bars_layer.add_child(overtips)

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var top_panel := Panel.new()
	top_panel.position = Vector2(14, 10)
	top_panel.size = Vector2(600, 94)
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.015, 0.025, 0.038, 0.50)
	top_style.border_color = Color(0.42, 0.52, 0.62, 0.24)
	top_style.set_border_width_all(1)
	top_style.set_corner_radius_all(10)
	top_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	top_style.shadow_size = 8
	top_panel.add_theme_stylebox_override("panel", top_style)
	root.add_child(top_panel)

	var title := Label.new()
	title.text = "ЛАГЕРЬ" if region == "camp" else "РУИНЫ"
	title.position = Vector2(24, 18)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	root.add_child(title)

	_status = Label.new()
	_status.position = Vector2(24, 54)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	root.add_child(_status)
	_update_status()

	var hint := Label.new()
	hint.text = "ПКМ — идти · Пробел — войти · C — персонаж · T — таланты · I — инвентарь · J — журнал · K — скины · M — меню"
	hint.position = Vector2(24, 78)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.65))
	root.add_child(hint)

	_build_hub_menu(root)

	_prompt_panel = Panel.new()
	_prompt_panel.position = Vector2(330, 630)
	_prompt_panel.size = Vector2(620, 54)
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prompt_style := StyleBoxFlat.new()
	prompt_style.bg_color = Color(0.02, 0.03, 0.045, 0.72)
	prompt_style.border_color = Color(0.88, 0.70, 0.34, 0.55)
	prompt_style.set_border_width_all(1)
	prompt_style.set_corner_radius_all(10)
	prompt_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	prompt_style.shadow_size = 8
	_prompt_panel.add_theme_stylebox_override("panel", prompt_style)
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)

	_prompt = Label.new()
	_prompt.position = Vector2(340, 640)
	_prompt.size = Vector2(600, 36)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("shadow_offset_x", 1)
	_prompt.add_theme_constant_override("shadow_offset_y", 1)
	_prompt.visible = false
	root.add_child(_prompt)


## Правая панель хаба: карта миссий, герой, кооп, магазин и выход в меню.
## Пилоны в мире остаются основным способом входа в миссию.
func _build_hub_menu(root: Control) -> void:
	var panel := Panel.new()
	panel.position = Vector2(1008, 10)
	panel.size = Vector2(258, 366)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.apply_panel(panel, "menu")
	root.add_child(panel)

	var box := VBoxContainer.new()
	box.position = Vector2(12, 12)
	box.size = Vector2(234, 342)
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)

	_hero_button = _hub_button("Герой: %s" % Catalog.hero_by_id(Game.selected_hero_id).display_name)
	_hero_button.pressed.connect(_cycle_hero)
	box.add_child(_hero_button)

	var mission_button := _hub_button("Миссии / карта", true)
	mission_button.pressed.connect(_open_missions)
	box.add_child(mission_button)

	var character_button := _hub_button("Персонаж (C)", true)
	character_button.pressed.connect(_open_character)
	box.add_child(character_button)

	var inventory_button := _hub_button("Инвентарь (I)")
	inventory_button.pressed.connect(_open_inventory)
	box.add_child(inventory_button)

	var journal_button := _hub_button("Журнал квестов (J)")
	journal_button.pressed.connect(_open_journal)
	box.add_child(journal_button)

	var host_button := _hub_button("Кооп: хост")
	host_button.pressed.connect(_on_coop_host)
	box.add_child(host_button)

	var join_button := _hub_button("Кооп: присоединиться")
	join_button.pressed.connect(_on_coop_join)
	box.add_child(join_button)

	var shop_button := _hub_button("Магазин скинов")
	shop_button.pressed.connect(_open_shop)
	box.add_child(shop_button)

	var menu_button := _hub_button("В главное меню")
	menu_button.pressed.connect(_to_menu)
	box.add_child(menu_button)

	_coop_label = Label.new()
	_coop_label.text = "соло · %s" % Catalog.mission_title(Game.selected_mission_id)
	_coop_label.add_theme_font_size_override("font_size", 11)
	_coop_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_coop_label, "muted")
	box.add_child(_coop_label)


func _hub_button(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 14)
	b.focus_mode = Control.FOCUS_ALL
	UiStyle.apply_button(b, primary)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


func _refresh_quest() -> void:
	var tracked: QuestDef = Quests.tracked_def()
	var tracked_mission := tracked.mission_id if tracked != null else ""
	var gold := Color(1.0, 0.80, 0.34)
	var cyan := Color(0.42, 0.80, 0.84)
	for pylon in _pylons:
		var id: String = pylon["id"]
		var active: bool = id == Game.quest_mission
		var qs := Quests.mission_quest_state(id)
		var claimable := int(qs["claimable"]) > 0
		var is_tracked := tracked_mission != "" and id == tracked_mission
		var crystal: MeshInstance3D = pylon["crystal"]
		var label: Label3D = pylon["label"]
		var ring: MeshInstance3D = pylon["ring"]
		crystal.scale = Vector3(1.4, 1.4, 1.4) if active else Vector3.ONE
		label.modulate = Color(1.0, 0.85, 0.4) if active else pylon["color"]
		ring.visible = active or is_tracked or claimable

		var marker: Label3D = pylon.get("marker")
		var beam: MeshInstance3D = pylon.get("beam")
		var beam_mat: StandardMaterial3D = pylon.get("beam_mat")
		if marker != null:
			marker.visible = claimable or is_tracked
			marker.text = "!" if claimable else "◆"
			marker.modulate = gold if claimable else cyan
		if beam != null:
			beam.visible = marker != null and marker.visible
			if beam_mat != null:
				var tint := gold if claimable else cyan
				beam_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.35)
				beam_mat.emission = tint
	if _gate_marker != null:
		_gate_marker.visible = tracked_mission != "" and not _missions.has(tracked_mission)


func _open_shop() -> void:
	var shop := SkinShopUI.new()
	add_child(shop)
	shop.closed.connect(func() -> void:
		if player != null:
			player.refresh_skin()
		_update_status()
	)


func _open_character() -> void:
	var ui := CharacterUI.new()
	ui.hero = player
	add_child(ui)
	ui.talents_requested.connect(func() -> void:
		_open_talents.call_deferred()
	)


func _open_talents() -> void:
	if player != null and player.hero_def != null and not Catalog.talents_for(String(player.hero_def.id)).is_empty():
		var ui := TalentUI.new()
		ui.hero = player
		add_child(ui)
	else:
		_open_character()


func _open_vendor() -> void:
	var ui := InventoryUI.new()
	ui.hero = player
	ui.allow_stash = false
	ui.allow_vendor = true
	ui.start_tab = InventoryUI.TAB_VENDOR
	add_child(ui)


func _open_stash() -> void:
	var ui := InventoryUI.new()
	ui.hero = player
	ui.allow_stash = true
	ui.allow_vendor = false
	ui.start_tab = InventoryUI.TAB_STASH
	add_child(ui)


func _open_inventory() -> void:
	var ui := InventoryUI.new()
	ui.hero = player
	ui.allow_stash = true
	ui.allow_vendor = true
	add_child(ui)


func _open_journal() -> void:
	add_child(QuestJournalUI.new())


func _open_missions() -> void:
	var select := MissionSelectUI.new()
	select.launch_on_select = true
	select.preserve_continue = true
	add_child(select)


func _cycle_hero() -> void:
	var ids := Catalog.hero_list()
	var index := ids.find(Game.selected_hero_id)
	index = (index + 1) % ids.size()
	Game.selected_hero_id = ids[index]
	Game.skin_index = Progress.skin_index(Game.selected_hero_id)
	if _hero_button != null:
		_hero_button.text = "Герой: %s" % Catalog.hero_by_id(Game.selected_hero_id).display_name
	_replace_player()


## Пересобрать героя в хабе при смене выбора (без входа в миссию).
func _replace_player() -> void:
	if player == null or not is_instance_valid(player):
		return
	var pos := player.global_position
	var old: Hero = player
	if camera != null:
		camera.target = null
	player = Hero.new()
	player.hero_def = Catalog.hero_by_id(Game.selected_hero_id)
	player.team = 0
	player.is_player = true
	player.is_local = true
	add_child(player)
	player.global_position = pos
	Inventory.apply_to(player)
	if camera != null:
		camera.target = player
	old.queue_free()


func _start_mission(id: String) -> void:
	Game.selected_mission_id = id
	var data := SaveGame.read()
	if data.is_empty() or str(data.get("mission", "")) != id:
		Game.continue_from_save = false
	Game.new_game_intro = false
	Game.after_tutorial = false
	get_tree().change_scene_to_file("res://main.tscn")


func _on_coop_host() -> void:
	if Net.host_game() != OK:
		if _coop_label != null:
			_coop_label.text = "не удалось открыть хост"
		return
	Game.net_mode = "host"
	Game.net_seed = randi()
	Game.host_hero = Game.selected_hero_id
	Game.client_hero = "rin" if Game.host_hero != "rin" else "atlas"
	Game.net_epoch = Net.epoch
	Game.continue_from_save = false
	get_tree().change_scene_to_file("res://main.tscn")


func _on_coop_join() -> void:
	if Net.join_game() != OK:
		if _coop_label != null:
			_coop_label.text = "не удалось подключиться"
		return
	if _coop_label != null:
		_coop_label.text = "подключение к хосту…"


func _on_net_connected() -> void:
	if _coop_label != null:
		_coop_label.text = "подключено · ждём старта хоста"


func _on_net_connection_failed() -> void:
	if _coop_label != null:
		_coop_label.text = "хост недоступен"


func _to_menu() -> void:
	Net.leave()
	get_tree().change_scene_to_file("res://menu.tscn")


func _update_status() -> void:
	var done := 0
	for id in _missions:
		if Progress.completed(id):
			done += 1
	var text := "Пройдено миссий: %d / %d · всего %d · угли: %d" % [done, _missions.size(), Progress.completed_count(), Progress.embers()]
	if Game.quest_mission != "":
		text += " · задание: %s" % Catalog.mission_title(Game.quest_mission)
	if Game.continue_from_save:
		text += " · сохранение загружено"
	_status.text = text


func _process(_delta: float) -> void:
	if player == null:
		return
	var near := ""
	if player.global_position.distance_to(_gate_pos) < 3.0:
		near = "gate"
	elif player.global_position.distance_to(_npc_pos) < 3.0:
		near = "npc"
	elif player.global_position.distance_to(_vendor_pos) < 3.0:
		near = "vendor"
	elif player.global_position.distance_to(_stash_pos) < 3.0:
		near = "stash"
	else:
		var best := 3.0
		for pylon in _pylons:
			var d: float = player.global_position.distance_to(pylon["pos"])
			if d < best:
				best = d
				near = pylon["id"]

	if near != _near:
		_near = near
		_prompt.visible = near != ""
		_prompt_panel.visible = near != ""
		match near:
			"gate":
				_prompt.text = "Пробел — в руины" if _gate_unlocked() else "Нужно пройти 4 миссии"
			"npc":
				_prompt.text = "Пробел — поговорить со Смотрителем"
			"vendor":
				_prompt.text = "Пробел — торговец: снаряжение и зелья"
			"stash":
				_prompt.text = "Пробел — сундук отряда"
			"":
				pass
			_:
				var title := Catalog.mission_title(near)
				if near == Game.quest_mission:
					title = "Задание: " + title
				_prompt.text = "Пробел — начать: %s" % title


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE:
			if _near == "gate" and _gate_unlocked():
				get_tree().change_scene_to_file(_gate_target())
			elif _near == "npc":
				_talk()
			elif _near == "vendor":
				_open_vendor()
			elif _near == "stash":
				_open_stash()
			elif _near != "" and _near != "gate":
				_start_mission(_near)
		KEY_M:
			_to_menu()
		KEY_K:
			_open_shop()
		KEY_C:
			_open_character()
		KEY_T:
			_open_talents()
		KEY_I:
			_open_inventory()
		KEY_J:
			_open_journal()
