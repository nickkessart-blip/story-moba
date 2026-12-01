class_name SpawnDef
extends Resource
## Одна группа спавна внутри этапа энкаунтера.

## Новые значения — только в конец: старые id/сейвы не должны смещаться.
enum Kind { MINION, ELITE, BOSS, DUMMY, ORACLE, COLOSSUS, SKELETON, ZOMBIE, VAMPIRE, KEEPER, GHOST }

@export var kind: Kind = Kind.MINION
@export var count: int = 1
@export var team: int = 1
@export var at: Vector3 = Vector3.ZERO
@export var spread: float = 1.5
## Масштаб элиты/босса для одного и того же kind (1.0 — обычный).
@export var tier: float = 1.0
