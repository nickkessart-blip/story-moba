class_name AbilityDef
extends Resource
## Данные способности. Никакой логики — только описание.
## Создавать в редакторе как .tres или кодом через Catalog.
##
## behavior/поля ниже — опциональное расширение. У старых способностей
## behavior == NONE, поэтому hero.gd исполняет их прежним путём через cast_type.

enum CastType { PROJECTILE, GROUND_AOE, DASH, SELF, TEAM_HEAL }

## Механическое поведение. NONE = старое поведение по cast_type.
enum Behavior {
	NONE,
	LINE,        # пробивающая линия/выстрел
	CONE,        # конус перед героем
	ZONE,        # зона на земле или аура вокруг героя
	PLACE,       # мина/ловушка с срабатыванием
	LEAP,        # прыжок в точку с ударом при приземлении
	BLINK,       # телепорт (в т.ч. за спину)
	BOOMERANG,   # снаряд уходит и возвращается
	CHAIN,       # цепная молния по ближайшим целям
	TAUNT,       # принудительная цель
	SHIELD,      # щит (себе или союзнику)
	PARRY,       # стойка-парирование
	DECOY,       # иллюзия/приманка
	SUMMON,      # временный призыв
	CLEANSE,     # массовое лечение + очистка контроля
	PULL,        # стягивание врагов
	EXECUTE,     # казнь/серия ударов по помеченным
	MARK,        # метка на цели
	HEAL,        # направленное лечение
	PUSH,        # рывок с толчком врагов
	BURST,       # очередь из нескольких выстрелов/ударов
	TRANSFORM,   # подготовка + рывок в режиме + развёртывание
}

enum Shape { NONE, CIRCLE, LINE, CONE, RING }

@export var id: StringName = &"ability"
@export var display_name: String = "Ability"
@export var key_hint: String = "Q"
@export var cast_type: CastType = CastType.PROJECTILE
@export var cooldown: float = 6.0
@export var mana_cost: float = 25.0
@export var cast_range: float = 9.0
@export var damage: float = 40.0
@export var radius: float = 2.5
@export var projectile_speed: float = 18.0
@export var color: Color = Color(0.4, 0.8, 1.0)
@export var unlock_level: int = 1

# --- Расширение поведения (всё опционально, дефолты сохраняют старые киты) ---
@export var behavior: Behavior = Behavior.NONE
@export var shape: Shape = Shape.NONE
@export var angle: float = 90.0
@export var duration: float = 0.0
@export var tick_interval: float = 0.0
@export var charges: int = 0
@export var ally_target: bool = false
@export var behind_target: bool = false
@export var heal: float = 0.0
@export var shield: float = 0.0
@export var stun_duration: float = 0.0
@export var slow_amount: float = 0.0
@export var slow_duration: float = 0.0
@export var mark_duration: float = 0.0
@export var mark_bonus: float = 0.0
@export var execute_threshold: float = 0.0
@export var execute_bonus: float = 0.0
@export var chain_count: int = 0
@export var chain_radius: float = 0.0
@export var push_force: float = 0.0
@export var max_targets: int = 0
@export var isolated_bonus: float = 0.0
@export var speed_bonus: float = 0.0
@export var follow_self: bool = false
## BURST: сколько выстрелов в очереди; TRANSFORM: подготовка, скорость,
## радиус притяжения и время жизни турели.
@export var charge_time: float = 0.0
@export var run_speed: float = 0.0
@export var pull_radius: float = 0.0
@export var turret_lifetime: float = 0.0
