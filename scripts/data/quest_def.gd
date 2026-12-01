class_name QuestDef
extends Resource

enum Category { MAIN, SIDE }
enum Objective { MISSION, KILL, TALK, CHARGE, COLLECT }

@export var id: String = ""
@export var title: String = ""
@export var summary: String = ""
@export var category: Category = Category.SIDE
@export var objective: Objective = Objective.KILL
@export var mission_id: String = ""
@export var target: int = 1
@export var reward_embers: int = 0
@export var reward_item: String = ""
