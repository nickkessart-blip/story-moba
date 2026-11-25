class_name EncounterStage
extends Resource
## Этап энкаунтера: заголовок для HUD, задержка, группы спавна.
## requires_tower_death = true — этап завершается смертью башни, а не зачисткой.

@export var title: String = "Stage"
@export var delay: float = 1.0
@export var spawns: Array[SpawnDef] = []
@export var requires_tower_death: bool = false
