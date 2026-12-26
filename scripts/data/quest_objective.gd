class_name QuestObjective
extends Resource
## 任务中的一个目标（例如“收集 2 份灵草”）。
##
## 当前版本由 QuestSystem 统一记录进度；target_id 指向的物品 / NPC / 敌人 / 地点 id
## 由调用方根据 objective_type 解释。

@export var id: StringName = &""
@export var description: String = ""
@export var objective_type: GameEnums.QuestObjectiveType = GameEnums.QuestObjectiveType.COLLECT_ITEM
@export var target_id: StringName = &""
@export var required_amount: int = 1
