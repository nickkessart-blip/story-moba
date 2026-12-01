extends Node3D
## QA-проверка контента катакомб: каталог, фабрика врагов, аватары, сундук.

var fails := 0


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame

	_check_catalog()
	_check_sunken_cave()
	_check_village()
	_check_citadel()
	await _check_units()
	await _check_chest()
	await _check_chest_unlock()
	await _check_chest_coop_open()
	await _check_rescue_quest()
	await _check_npc()
	await _check_builder()
	await _check_cave_builder()
	await _check_village_builder()
	await _check_citadel_builder()
	await _check_citadel_artifact()

	print("QA_DUNGEON %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_DUNGEON_FAIL ", name)


func _check_catalog() -> void:
	var e := Catalog.catacombs_mission()
	_check("catacombs stages", e != null and e.stages.size() == 3)
	_check("catacombs in list", Catalog.mission_list().has("catacombs"))
	_check("catacombs title", Catalog.mission_title("catacombs") == "Затонувшие катакомбы")
	if e == null or e.stages.size() < 3:
		return
	var kinds := {}
	for st in e.stages:
		for s in st.spawns:
			kinds[s.kind] = true
	_check("catacombs skeletons", kinds.has(SpawnDef.Kind.SKELETON))
	_check("catacombs zombies", kinds.has(SpawnDef.Kind.ZOMBIE))
	_check("catacombs vampire", kinds.has(SpawnDef.Kind.VAMPIRE))
	_check("catacombs keeper", kinds.has(SpawnDef.Kind.KEEPER))


func _check_sunken_cave() -> void:
	var e := Catalog.sunken_cave_mission()
	_check("cave stages", e != null and e.stages.size() == 3)
	_check("cave in list", Catalog.mission_list().has("sunken_cave"))
	_check("cave title", Catalog.mission_title("sunken_cave") == "Затопленная пещера")
	_check("cave reward", Catalog.mission_ember_reward("sunken_cave", 1) >= 8)
	if e == null or e.stages.size() < 3:
		return
	var tiers: Array[float] = []
	for st in e.stages:
		for s in st.spawns:
			_check("cave ghost kind", s.kind == SpawnDef.Kind.GHOST)
			tiers.append(s.tier)
	_check("cave elite tier", tiers.has(1.6))
	_check("cave boss tier", tiers.has(3.2))


func _check_village() -> void:
	var e := Catalog.ash_village_mission()
	_check("village stages", e != null and e.stages.size() == 3)
	_check("village in list", Catalog.mission_list().has("ash_village"))
	_check("village title", Catalog.mission_title("ash_village") == "Деревня под пеплом")
	_check("village reward", Catalog.mission_ember_reward("ash_village", 1) >= 6)
	_check("village intro", Catalog.dialogue_intro("ash_village").size() >= 2)
	if e == null or e.stages.size() < 3:
		return
	var kinds := {}
	var tiers: Array[float] = []
	for st in e.stages:
		for s in st.spawns:
			kinds[s.kind] = true
			tiers.append(s.tier)
	_check("village skeletons", kinds.has(SpawnDef.Kind.SKELETON))
	_check("village zombies", kinds.has(SpawnDef.Kind.ZOMBIE))
	_check("village vampires", kinds.has(SpawnDef.Kind.VAMPIRE))
	_check("village elite tier", tiers.has(1.5))
	_check("village vampire tier", tiers.has(1.2))
	_check("village boss tier", tiers.has(1.9))


## Миссия 13: каталог, этапы, тиры и финальный босс цитадели.
func _check_citadel() -> void:
	var e := Catalog.citadel_mission()
	_check("citadel stages", e != null and e.stages.size() == 3)
	_check("citadel in list", Catalog.mission_list().has("citadel"))
	_check("citadel list size", Catalog.mission_list().size() == 13)
	_check("citadel title", Catalog.mission_title("citadel") == "Павшая цитадель")
	_check("citadel reward", Catalog.mission_ember_reward("citadel", 1) >= 7)
	_check("citadel intro", Catalog.dialogue_intro("citadel").size() >= 2)
	_check("citadel by id", Catalog.mission_by_id("citadel") != null)
	if e == null or e.stages.size() < 3:
		return
	var kinds := {}
	var tiers: Array[float] = []
	for st in e.stages:
		for s in st.spawns:
			kinds[s.kind] = true
			tiers.append(s.tier)
	_check("citadel skeletons", kinds.has(SpawnDef.Kind.SKELETON))
	_check("citadel zombies", kinds.has(SpawnDef.Kind.ZOMBIE))
	_check("citadel vampires", kinds.has(SpawnDef.Kind.VAMPIRE))
	_check("citadel keepers", kinds.has(SpawnDef.Kind.KEEPER))
	_check("citadel vampire tier", tiers.has(1.3))
	_check("citadel keeper elite tier", tiers.has(1.2))
	_check("citadel boss tier", tiers.has(2.0))


func _check_units() -> void:
	for kind in ["skeleton", "zombie", "vampire", "keeper", "ghost"]:
		var u := UnitFactory.make(String(kind), 1)
		add_child(u)
		u.global_position = Vector3(0.0, 0.0, 0.0)
		await get_tree().process_frame
		_check("%s type" % kind, u is DungeonMinion)
		_check("%s hp" % kind, u.max_hp > 100.0)
		var avatar := u.find_child("NodeAvatar", true, false) as NodeAvatar
		_check("%s avatar" % kind, avatar != null)
		if avatar != null:
			_check("%s model" % kind, avatar.model != null)
			_check("%s animplayer" % kind, avatar.ap != null)
			if avatar.ap != null:
				var list := avatar.ap.get_animation_list()
				_check("%s idle anim" % kind, list.has("idle"))
				_check("%s die anim" % kind, list.has("die"))
		u.queue_free()
		await get_tree().process_frame


func _check_chest() -> void:
	var hero := Hero.new()
	hero.hero_def = Catalog.hero_by_id("kenta")
	hero.team = 0
	hero.is_player = true
	hero.is_local = true
	add_child(hero)
	hero.global_position = Vector3.ZERO
	await get_tree().process_frame

	var hud := Hud.new()
	hud.player = hero
	add_child(hud)
	await get_tree().process_frame

	var chest := LootChest.new()
	chest.unlocked = true
	add_child(chest)
	chest.global_position = Vector3(1.0, 0.0, 0.0)
	await get_tree().create_timer(0.1).timeout
	_check("chest hint", hud._interact.visible and hud._interact.text.contains("F"))

	var before := Progress.embers()
	var ev := InputEventKey.new()
	ev.keycode = KEY_F
	ev.pressed = true
	chest._unhandled_input(ev)
	await get_tree().create_timer(0.2).timeout
	_check("chest opened", chest.opened)
	_check("chest embers", Progress.embers() > before)
	_check("chest lid anim", chest._lid != null)
	hud.queue_free()
	chest.queue_free()
	await get_tree().process_frame


## Печать сундука снимается смертью keeper'а — проверяем связку через EventBus.
func _check_chest_unlock() -> void:
	var chest := LootChest.new()
	add_child(chest)
	chest.global_position = Vector3(6.0, 0.0, 0.0)
	var keeper := UnitFactory.make("keeper", 1)
	add_child(keeper)
	keeper.global_position = Vector3(6.0, 0.0, 0.0)
	await get_tree().process_frame
	_check("chest locked", not chest.unlocked)
	keeper.take_damage(999999.0, null)
	await get_tree().create_timer(0.15).timeout
	_check("chest unlocked by keeper", chest.unlocked)
	chest.queue_free()
	await get_tree().process_frame


## Кооп: событие открытия от другого игрока открывает локальную копию сундука.
func _check_chest_coop_open() -> void:
	var chest := LootChest.new()
	chest.name = "CoopTestChest"
	chest.unlocked = true
	add_child(chest)
	await get_tree().process_frame
	Net.chest_opened.emit("CoopTestChest")
	await get_tree().process_frame
	_check("chest coop opened", chest.opened)
	chest.queue_free()
	await get_tree().process_frame


## Деревенская цель: 3 разговора -> счётчик и дополнительный тайник.
func _check_rescue_quest() -> void:
	var quest := RescueQuest.new()
	add_child(quest)
	var npcs: Array = []
	for i in 3:
		var npc := DungeonNpc.new()
		npc.variant = "village"
		npc.spirit_name = "Житель%d" % i
		add_child(npc)
		npcs.append(npc)
	await get_tree().create_timer(0.35).timeout
	_check("rescue total", quest.total == 3)
	for npc in npcs:
		npc.talked.emit(npc)
	await get_tree().process_frame
	_check("rescue counted", quest.rescued == 3)
	_check("rescue done", quest.done)
	_check("rescue cache", quest._cache != null and quest._cache.unlocked)
	quest.queue_free()
	for npc in npcs:
		npc.queue_free()
	await get_tree().process_frame


## NPC: две реплики, пауза и подсказка про сундук.
func _check_npc() -> void:
	var npc := DungeonNpc.new()
	add_child(npc)
	await get_tree().process_frame
	npc._talk()
	_check("npc spoke", npc._spoke)
	_check("npc paused", get_tree().paused)
	get_tree().paused = false
	for c in get_children():
		if c is DialogueUI:
			c.queue_free()
	npc.queue_free()
	await get_tree().process_frame


func _check_builder() -> void:
	var root := Node3D.new()
	add_child(root)
	var built := DungeonBuilder.build(root)
	_check("dungeon built", built != null)
	_check("dungeon floor", root.find_child("DungeonFloor", true, false) != null)
	_check("dungeon walls", root.find_child("DungeonWalls", true, false) != null)
	_check("dungeon torches", root.find_child("DungeonTorches", true, false) != null)
	_check("dungeon chest node", root.find_child("BossLootChest", true, false) != null)
	_check("dungeon npc node", root.find_child("CaptiveSpirit", true, false) != null)
	var floor := root.find_child("DungeonFloor", true, false) as MeshInstance3D
	if floor != null and floor.mesh != null:
		_check("floor merged surfaces", floor.mesh.get_surface_count() == 1)
	var walls := root.find_child("DungeonWalls", true, false) as MeshInstance3D
	if walls != null and walls.mesh != null:
		_check("walls merged surfaces", walls.mesh.get_surface_count() == 1)
	root.queue_free()
	await get_tree().process_frame


func _check_cave_builder() -> void:
	var root := Node3D.new()
	add_child(root)
	var built := CaveBuilder.build(root)
	_check("cave built", built != null)
	_check("cave shell", root.find_child("CaveShell", true, false) != null)
	_check("cave rocks", root.find_child("CaveRocks", true, false) != null)
	_check("cave crystals", root.find_child("CaveCrystals", true, false) != null)
	_check("cave chest node", root.find_child("CaveLootChest", true, false) != null)
	_check("cave npc node", root.find_child("DrownedSpirit", true, false) != null)
	var shell := root.find_child("CaveShell", true, false) as MeshInstance3D
	if shell != null and shell.mesh != null:
		_check("cave shell merged surfaces", shell.mesh.get_surface_count() == 1)
	var crystals := root.find_child("CaveCrystals", true, false) as MeshInstance3D
	if crystals != null and crystals.mesh != null:
		_check("cave crystal surfaces", crystals.mesh.get_surface_count() == 1)
	root.queue_free()
	await get_tree().process_frame


## Деревня: 3 слитых ArrayMesh, сундук, жители и вампир-босс без нового kind.
func _check_village_builder() -> void:
	var root := Node3D.new()
	add_child(root)
	var built := VillageBuilder.build(root)
	_check("village built", built != null)
	var buildings := root.find_child("VillageBuildings", true, false) as MeshInstance3D
	var farm := root.find_child("VillageFarm", true, false) as MeshInstance3D
	var trees := root.find_child("VillageTrees", true, false) as MeshInstance3D
	_check("village buildings", buildings != null and buildings.mesh != null and buildings.mesh.get_surface_count() > 0)
	_check("village farm", farm != null and farm.mesh != null and farm.mesh.get_surface_count() > 0)
	_check("village trees", trees != null and trees.mesh != null and trees.mesh.get_surface_count() >= 2)
	_check("village chest node", root.find_child("VillageLootChest", true, false) != null)
	_check("village npcs", root.find_children("Villager*", "", true, false).size() == 3)
	_check("village collision", root.find_child("VillageCollision", true, false) != null)
	root.queue_free()
	await get_tree().process_frame

	var boss := UnitFactory.make("vampire", 1, 1.9)
	add_child(boss)
	boss.global_position = Vector3(4.0, 0.0, 0.0)
	await get_tree().process_frame
	_check("village boss kind", boss is DungeonMinion and (boss as DungeonMinion).kind == "vampire")
	_check("village boss name", (boss as DungeonMinion).display_name == "Пепельный барон")
	_check("village boss group", boss.is_in_group("boss"))
	_check("village boss hp", boss.max_hp >= 2000.0)
	boss.queue_free()
	await get_tree().process_frame

	var npc := DungeonNpc.new()
	npc.variant = "village"
	npc.spirit_name = "Тест-житель"
	npc.reward_embers = 3
	add_child(npc)
	await get_tree().process_frame
	var before := Progress.embers()
	npc._give_village_reward()
	_check("village npc reward", Progress.embers() == before + 3)
	npc.queue_free()
	await get_tree().process_frame


## Цитадель: 4 слитых ArrayMesh, коллизии, сундук, дух у ворот и финальный босс.
func _check_citadel_builder() -> void:
	var root := Node3D.new()
	add_child(root)
	var built := CitadelBuilder.build(root)
	_check("citadel built", built != null)
	var stone := root.find_child("CitadelStone", true, false) as MeshInstance3D
	var wood := root.find_child("CitadelWood", true, false) as MeshInstance3D
	var nature := root.find_child("CitadelNature", true, false) as MeshInstance3D
	var rubble := root.find_child("CitadelRubble", true, false) as MeshInstance3D
	_check("citadel stone mesh", stone != null and stone.mesh != null and stone.mesh.get_surface_count() > 0)
	_check("citadel wood mesh", wood != null and wood.mesh != null and wood.mesh.get_surface_count() > 0)
	_check("citadel nature mesh", nature != null and nature.mesh != null and nature.mesh.get_surface_count() >= 2)
	_check("citadel rubble mesh", rubble != null and rubble.mesh != null and rubble.mesh.get_surface_count() > 0)
	_check("citadel collision", root.find_child("CitadelCollision", true, false) != null)
	_check("citadel braziers", root.find_child("CitadelBraziers", true, false) != null)
	_check("citadel chest node", root.find_child("CitadelLootChest", true, false) != null)
	_check("citadel npc node", root.find_child("CitadelGhost", true, false) != null)
	root.queue_free()
	await get_tree().process_frame

	var boss := UnitFactory.make("keeper", 1, 2.0)
	add_child(boss)
	boss.global_position = Vector3(4.0, 0.0, 0.0)
	await get_tree().process_frame
	_check("citadel boss kind", boss is DungeonMinion and (boss as DungeonMinion).kind == "keeper")
	_check("citadel boss name", (boss as DungeonMinion).display_name == "Хранитель цитадели")
	_check("citadel boss group", boss.is_in_group("boss"))
	_check("citadel boss hp", boss.max_hp >= 4200.0)
	boss.queue_free()
	await get_tree().process_frame


## Заряд-цель «Печати»: тайник появляется по полному заряду у стены.
func _check_citadel_artifact() -> void:
	var enc := EncounterRunner.new()
	enc.encounter = Catalog.citadel_mission()
	add_child(enc)
	await get_tree().process_frame
	_check("citadel artifact active", enc._artifact_active)
	_check("citadel artifact label", enc._artifact_label == "Печати")
	_check("citadel artifact cache pos", absf(enc._artifact_cache_pos.x) < 19.0 and absf(enc._artifact_cache_pos.z) < 11.0)
	enc._artifact = 90
	var u := UnitFactory.make("skeleton", 1)
	add_child(u)
	u.set_meta("encounter_id", enc._encounter_id)
	u.set_meta("stage_id", enc._stage_id)
	u.global_position = Vector3(4.0, 0.0, 0.0)
	await get_tree().process_frame
	enc._on_died(u)
	await get_tree().process_frame
	_check("citadel artifact charge", enc._artifact >= enc._artifact_target)
	_check("citadel artifact cache", enc._artifact_cache_spawned and enc.find_child("ArtifactCache", true, false) != null)
	u.queue_free()
	enc.queue_free()
	await get_tree().process_frame
