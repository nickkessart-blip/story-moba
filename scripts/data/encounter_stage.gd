class_name EncounterStage
extends Resource
## Этап миссии. Тип определяет, чем этап завершается.

enum Kind { SPAWNS, HOLD, TOWER, ESCORT }

@export var title: String = "Stage"
@export var hint: String = ""
@export var delay: float = 1.0
@export var spawns: Array[SpawnDef] = []
@export var kind: Kind = Kind.SPAWNS
@export var hold_seconds: float = 50.0
@export var wave_interval: float = 10.0
@export var escort_path: Array[Vector3] = []
@export var ambush_interval: float = 8.0
