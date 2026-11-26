extends Node3D
## Лагерь/руины между миссиями. Обелиски запускают миссии, ворота ведут в другой регион.
## Пробел — войти/поговорить, M — меню.

@export var region := "camp"

const CAMP_MISSIONS := ["prologue", "tutorial", "defense", "escort"]
const RUINS_MISSIONS := ["siege", "warden", "oracle", "ritual", "colossus"]
const COLORS := [
	Color(0.45, 0.7, 1.0), Color(0.5, 1.0, 0.65), Color(0.9, 0.8, 0.4), Color(0.8, 0.5, 1.0),
]

var player: Hero
var camera: CameraRig
var _missions: Array[String] = []
var _pylons: Array[Dictionary] = []
var _near := ""
var _npc_pos := Vector3(-4.0, 0.0, 3.5)
var _gate_pos := Vector3(0.0, 0.0, -15.0)
var _prompt: Label
var _status: Label


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	_missions = []
	for id in (CAMP_MISSIONS if region == "camp" else RUINS_MISSIONS):
		_missions.append(str(id))
	_spawn_player()
	_spawn_pylons()
	_spawn_campfire()
	_spawn_props()
	_spawn_npc()
	_spawn_gate()
	_build_ui()
	Music.play_calm()

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()


func _spawn_player() -> void:
	player = Hero.new()
	player.hero_def = Catalog.hero_by_id(Game.selected_hero_id)
	player.team = 0
	player.is_player = true
	player.is_local = true
	add_child(player)
	player.global_position = Vector3(0.0, 0.0, 6.0)

	camera = CameraRig.new()
	camera.target = player
	camera.offset = Vector3(0.0, 12.0, 9.0)
	add_child(camera)

	for cover in ["Cover1", "Cover2", "Cover3", "Cover4"]:
		var node := get_node_or_null("Arena/" + cover)
		if node != null:
			node.queue_free()


func _spawn_pylons() -> void:
	var count := _missions.size()
	var center := Vector3(0.0, 0.0, -5.0)
	for i in count:
		var id: String = _missions[i]
		var angle := TAU * float(i) / float(count) + PI * 0.25
		var pos := center + Vector3(cos(angle) * 8.0, 0.0, sin(angle) * 8.0)
		var color: Color = COLORS[i % COLORS.size()]

		var base := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.45
		bm.bottom_radius = 0.75
		bm.height = 1.2
		base.mesh = bm
		base.material_override = MatLib.solid(Color(0.12, 0.14, 0.16))
		add_child(base)
		base.global_position = pos + Vector3(0.0, 0.6, 0.0)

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


func _spawn_campfire() -> void:
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.9
	bm.bottom_radius = 1.1
	bm.height = 0.2
	base.mesh = bm
	base.material_override = MatLib.solid(Color(0.1, 0.1, 0.11))
	add_child(base)
	base.global_position = Vector3(0.0, 0.1, 0.0)

	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.45
	fm.height = 0.9
	flame.mesh = fm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.1)
	mat.emission_energy_multiplier = 1.4
	flame.material_override = mat
	add_child(flame)
	flame.global_position = Vector3(0.0, 0.7, 0.0)
	flame.name = "Flame"


func _spawn_props() -> void:
	var crystal_color := Color(0.35, 0.9, 0.85) if region == "camp" else Color(0.75, 0.4, 1.0)
	var braziers := [
		Vector3(-7.0, 0.0, 0.0), Vector3(7.0, 0.0, 0.0),
		Vector3(-7.0, 0.0, -9.0), Vector3(7.0, 0.0, -9.0),
	]
	for pos in braziers:
		var base := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.35
		bm.bottom_radius = 0.5
		bm.height = 0.9
		base.mesh = bm
		base.material_override = MatLib.solid(Color(0.14, 0.13, 0.12))
		add_child(base)
		base.global_position = pos + Vector3(0.0, 0.45, 0.0)

		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.22
		fm.height = 0.44
		flame.mesh = fm
		var fm_mat := StandardMaterial3D.new()
		fm_mat.albedo_color = Color(1.0, 0.55, 0.2)
		fm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm_mat.emission_enabled = true
		fm_mat.emission = Color(1.0, 0.5, 0.15)
		fm_mat.emission_energy_multiplier = 1.0
		flame.material_override = fm_mat
		add_child(flame)
		flame.global_position = pos + Vector3(0.0, 1.05, 0.0)

	var shards := [
		Vector3(-13.0, 0.0, -4.0), Vector3(13.0, 0.0, -4.0),
		Vector3(-9.0, 0.0, -16.0), Vector3(9.0, 0.0, -16.0),
	]
	for i in shards.size():
		var pos: Vector3 = shards[i]
		var shard := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.5, 2.2, 0.5)
		shard.mesh = sm
		shard.rotation_degrees = Vector3(0.0, float(i) * 37.0, 12.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = crystal_color
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = crystal_color
		mat.emission_energy_multiplier = 0.6
		shard.material_override = mat
		add_child(shard)
		shard.global_position = pos + Vector3(0.0, 1.1, 0.0)


func _spawn_npc() -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = _npc_pos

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

	var label := Label3D.new()
	label.text = "Смотритель"
	label.font_size = 40
	label.outline_size = 10
	label.modulate = Color(1.0, 0.85, 0.55)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	root.add_child(label)
	label.position = Vector3(0.0, 1.8, 0.0)


func _spawn_gate() -> void:
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.6, 3.0, 0.6)
		pillar.mesh = pm
		pillar.material_override = MatLib.solid(Color(0.16, 0.18, 0.2))
		add_child(pillar)
		pillar.global_position = _gate_pos + Vector3(1.7 * side, 1.5, 0.0)

	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(4.2, 0.5, 0.7)
	lintel.mesh = lm
	lintel.material_override = MatLib.solid(Color(0.2, 0.22, 0.25))
	add_child(lintel)
	lintel.global_position = _gate_pos + Vector3(0.0, 3.0, 0.0)

	var label := Label3D.new()
	label.text = "В РУИНЫ" if region == "camp" else "В ЛАГЕРЬ"
	label.font_size = 38
	label.outline_size = 10
	label.modulate = Color(0.85, 0.75, 0.45)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	add_child(label)
	label.global_position = _gate_pos + Vector3(0.0, 3.7, 0.0)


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
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title := Label.new()
	title.text = "ЛАГЕРЬ" if region == "camp" else "РУИНЫ"
	title.position = Vector2(24, 18)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	root.add_child(title)

	_status = Label.new()
	_status.position = Vector2(24, 54)
	_status.add_theme_font_size_override("font_size", 14)
	_status.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	root.add_child(_status)
	_update_status()

	var hint := Label.new()
	hint.text = "ПКМ — идти · Пробел — войти · K — скины · M — меню"
	hint.position = Vector2(24, 78)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.65))
	root.add_child(hint)

	_prompt = Label.new()
	_prompt.position = Vector2(340, 640)
	_prompt.size = Vector2(600, 36)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("shadow_offset_x", 1)
	_prompt.add_theme_constant_override("shadow_offset_y", 1)
	_prompt.visible = false
	root.add_child(_prompt)


func _refresh_quest() -> void:
	for pylon in _pylons:
		var active: bool = pylon["id"] == Game.quest_mission
		var crystal: MeshInstance3D = pylon["crystal"]
		var label: Label3D = pylon["label"]
		var ring: MeshInstance3D = pylon["ring"]
		crystal.scale = Vector3(1.4, 1.4, 1.4) if active else Vector3.ONE
		label.modulate = Color(1.0, 0.85, 0.4) if active else pylon["color"]
		ring.visible = active


func _open_shop() -> void:
	var shop := SkinShopUI.new()
	add_child(shop)
	shop.closed.connect(func() -> void:
		if player != null:
			player.refresh_skin()
		_update_status()
	)


func _update_status() -> void:
	var done := 0
	for id in _missions:
		if Progress.completed(id):
			done += 1
	var text := "Пройдено миссий: %d / %d · всего %d · угли: %d" % [done, _missions.size(), Progress.completed_count(), Progress.embers()]
	if Game.quest_mission != "":
		text += " · задание: %s" % Catalog.mission_title(Game.quest_mission)
	_status.text = text


func _process(_delta: float) -> void:
	if player == null:
		return
	var flame := get_node_or_null("Flame")
	if flame != null:
		var s := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.08
		flame.scale = Vector3(s, s, s)

	var near := ""
	if player.global_position.distance_to(_gate_pos) < 3.0:
		near = "gate"
	elif player.global_position.distance_to(_npc_pos) < 3.0:
		near = "npc"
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
		match near:
			"gate":
				_prompt.text = "Пробел — в руины" if _gate_unlocked() else "Нужно пройти 4 миссии"
			"npc":
				_prompt.text = "Пробел — поговорить со Смотрителем"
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
			elif _near != "" and _near != "gate":
				Game.selected_mission_id = _near
				get_tree().change_scene_to_file("res://main.tscn")
		KEY_M:
			get_tree().change_scene_to_file("res://menu.tscn")
		KEY_K:
			_open_shop()
