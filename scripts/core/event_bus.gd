extends Node
## Глобальная шина событий. Автолоад: EventBus.

signal unit_damaged(unit: Node, amount: float, source: Node)
signal unit_died(unit: Node, killer: Node)
signal ability_cast(hero: Node, ability_id: StringName)
signal match_ended(winner_team: int)
signal encounter_stage(index: int, total: int, title: String)
signal encounter_hint(text: String)
signal stage_reward(index: int)
signal item_equipped(item: ItemDef)
signal encounter_finished
signal hero_leveled(hero: Node, level: int)
signal boss_engaged(boss_name: String)
signal artifact_charge(value: int, target: int, label: String)
signal villager_rescued(count: int)
