class_name RelicDef
extends Resource

enum Kind { DAMAGE, COOLDOWN, HEAL, DASH_DAMAGE }

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var kind: Kind = Kind.DAMAGE
@export var value: float = 0.1
