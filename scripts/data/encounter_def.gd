class_name EncounterDef
extends Resource
## Авторская миссия: последовательность этапов вместо симметричной линии.

@export var id: StringName = &"encounter"
@export var display_name: String = "Encounter"
@export var mission_id: String = "prologue"
@export var title: String = "Миссия"
@export var stages: Array[EncounterStage] = []
