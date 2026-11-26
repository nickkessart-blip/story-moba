class_name SpawnDef
extends Resource
## Одна группа спавна внутри этапа энкаунтера.

enum Kind { MINION, ELITE, BOSS, DUMMY, ORACLE, COLOSSUS }

@export var kind: Kind = Kind.MINION
@export var count: int = 1
@export var team: int = 1
@export var at: Vector3 = Vector3.ZERO
@export var spread: float = 1.5
