extends Node3D
## Точка входа: арена, герои, башни, авторский энкаунтер, HUD.

var player: Hero
var enemy: Hero
var hud: Hud
var camera: CameraRig
var encounter: EncounterRunner
var enemy_tower: Tower
var start_stage := 0


func _ready() -> void:
	_build_world()
	_spawn_heroes()
	_spawn_towers()
	_load_checkpoint()
	EventBus.encounter_stage.connect(_on_stage_checkpoint)
	EventBus.encounter_finished.connect(_on_encounter_done)
	_spawn_encounter()
	_build_hud()
	Game.start_match()

	var bench := OS.get_environment("BENCH_UNITS")
	if bench != "":
		player.global_position = Vector3.ZERO
		player.max_hp = 1000000.0
		player.hp = 1000000.0
		_spawn_bench_units(int(bench))


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.09, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.75)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.09, 0.11)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	add_child(sun)

	var ground := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 24.0)
	mi.mesh = plane
	mi.material_override = MatLib.solid(Color(0.17, 0.22, 0.19))
	ground.add_child(mi)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 0.5, 24.0)
	col.shape = box
	col.position.y = -0.25
	ground.add_child(col)
	add_child(ground)

	_add_block(Vector3(0.0, 1.0, -12.5), Vector3(42.0, 2.0, 1.0))
	_add_block(Vector3(0.0, 1.0, 12.5), Vector3(42.0, 2.0, 1.0))
	_add_block(Vector3(-20.5, 1.0, 0.0), Vector3(1.0, 2.0, 25.0))
	_add_block(Vector3(20.5, 1.0, 0.0), Vector3(1.0, 2.0, 25.0))

	_add_block(Vector3(-6.0, 1.0, -6.0), Vector3(2.0, 2.0, 2.0))
	_add_block(Vector3(6.0, 1.0, 6.0), Vector3(2.0, 2.0, 2.0))
	_add_block(Vector3(-6.0, 1.0, 6.0), Vector3(2.0, 2.0, 2.0))
	_add_block(Vector3(6.0, 1.0, -6.0), Vector3(2.0, 2.0, 2.0))


func _add_block(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MatLib.solid(Color(0.12, 0.15, 0.14))
	body.add_child(mi)

	add_child(body)
	body.global_position = pos


func _spawn_heroes() -> void:
	player = Hero.new()
	player.hero_def = Catalog.hero(0)
	player.team = 0
	player.is_player = true
	player.spawn_point = Vector3(-15.0, 0.0, 0.0)
	add_child(player)
	player.global_position = player.spawn_point

	enemy = Hero.new()
	enemy.hero_def = Catalog.hero(1)
	enemy.team = 1
	enemy.is_player = false
	enemy.spawn_point = Vector3(15.0, 0.0, 0.0)
	add_child(enemy)
	enemy.global_position = enemy.spawn_point

	camera = CameraRig.new()
	camera.target = player
	add_child(camera)


func _spawn_towers() -> void:
	var blue := _spawn_tower(-13.0, 0)
	blue.invulnerable = true
	enemy_tower = _spawn_tower(13.0, 1)
	enemy_tower.invulnerable = true


func _spawn_tower(x: float, team: int) -> Tower:
	var t := Tower.new()
	t.team = team
	t.body_color = Color(0.3, 0.6, 1.0) if team == 0 else Color(1.0, 0.35, 0.3)
	add_child(t)
	t.global_position = Vector3(x, 0.0, 0.0)
	return t


func _spawn_encounter() -> void:
	encounter = EncounterRunner.new()
	encounter.encounter = Catalog.encounter_demo()
	encounter.tower = enemy_tower
	add_child(encounter)
	encounter.start(start_stage)


func _load_checkpoint() -> void:
	if not Game.continue_from_save:
		return
	var data := SaveGame.read()
	if data.is_empty():
		return

	start_stage = clampi(int(data.get("stage", 0)), 0, 3)
	var pos := player.spawn_point
	var raw = data.get("player_pos", [])
	if typeof(raw) == TYPE_ARRAY:
		var arr: Array = raw
		if arr.size() == 2:
			pos = Vector3(float(arr[0]), 0.0, float(arr[1]))

	player.restore_state(pos, float(data.get("hp", player.max_hp)), float(data.get("mana", player.max_mana)))


func _on_stage_checkpoint(index: int, _total: int, title: String) -> void:
	SaveGame.write({
		"stage": index,
		"player_pos": [player.global_position.x, player.global_position.z],
		"hp": player.hp,
		"mana": player.mana,
		"title": title,
	})


func _on_encounter_done() -> void:
	SaveGame.clear()
	Game.continue_from_save = false


func _build_hud() -> void:
	hud = Hud.new()
	hud.player = player
	add_child(hud)
	add_child(DebugOverlay.new())


func _spawn_bench_units(count: int) -> void:
	for i in count:
		var m := Minion.new()
		m.team = i % 2
		m.body_color = Color(0.35, 0.58, 1.0) if m.team == 0 else Color(1.0, 0.4, 0.33)
		m.path = [Vector3.ZERO]
		add_child(m)
		var angle := TAU * float(i) / maxf(float(count), 1.0)
		var radius := 3.5 + float(i % 5) * 1.1
		m.global_position = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		m.max_hp = 100000.0
		m.hp = 100000.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
		if Game.state == Game.State.ENDED:
			get_tree().reload_current_scene()
