class_name QuestData
extends Resource
## 任务配置：标题、说明、目标列表与完成奖励。

@export var id: StringName = &""
@export var title: String = ""
@export_multiline var description: String = ""
@export var objectives: Array[QuestObjective] = []
## 完成后发放的物品 id 与数量（两个数组按相同下标一一对应）。
@export var reward_item_ids: Array[StringName] = []
@export var reward_counts: Array[int] = []
