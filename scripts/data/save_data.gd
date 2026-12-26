class_name SaveData
extends Resource
## 存档数据结构（带版本号）。
##
## 只保存“可序列化的数据”，不保存节点引用、临时节点路径；
## 所有运行期系统通过自己的 snapshot / restore 方法读写这里的数据。

## 存档版本号。格式变化时由 SaveManager 做迁移。
@export var version: int = 1
## 保存时的现实时间（Unix 毫秒），用于“继续游戏”选择最近存档与存档列表显示。
@export var saved_at_unix_ms: int = 0
## 从新游戏开始累计的游戏时间（秒，含跨日）；由 TimeSystem 换算天数 / 时辰。
@export var elapsed_seconds: float = 0.0
## 当前房间 id。
@export var room_id: StringName = &""
## 出生点 id（对应房间的出生点；当前房间只有默认出生点 "default"）。
## 玩家不保存任意世界坐标，而是按“房间 id + 出生点 id”在世界里恢复位置，
## 这样恢复位置由场景里配置好的出生点决定，不需要在代码里给 position 赋值。
@export var spawn_id: StringName = &""
## 背包：物品 id -> 数量。
@export var inventory_counts: Dictionary = {}
@export var selected_seed_id: StringName = &""
## 灵田地块：每项 {field_id: String, cell: Vector2i, crop_id: String, planted_at: int, stage: int,
## watered: bool, fertilized: bool, growth_bonus_shichen: int}。
## 旧存档没有照料字段时会按“未浇水 / 未施肥 / 无额外生长”恢复。
@export var farm_plots: Array[Dictionary] = []
## 任务状态快照，具体结构由 QuestSystem 定义。
@export var quest_states: Dictionary = {}
## 一些简单的剧情 / 流程标记（例如是否看过开场）。
@export var flags: Dictionary = {}
