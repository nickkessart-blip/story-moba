class_name EncounterDef
extends Resource
## Авторский энкаунтер: последовательность этапов вместо симметричной линии.

@export var id: StringName = &"encounter"
@export var display_name: String = "Encounter"
@export var stages: Array[EncounterStage] = []
