class_name NewGameTemplate
extends Resource
## 新游戏初始状态模板（数据驱动）。
##
## GameManager 在“开始新游戏”时读取 data/templates/new_game_template.tres：
## - 用 inventory_counts 发放初始物品（当前为各种子）；
## - 用 selected_seed_id 指定默认选中的种子；
## - 用 room_id 指定初始房间（为空则使用游戏主场景默认房间）；
## - flags 会存入 SaveData，供后续剧情 / 流程标记使用。
##
## 新增作物时，如果希望新游戏自带它的种子，需要把对应种子 id 与数量加入模板。

## 初始房间 id；为空字符串时沿用游戏主场景默认房间。
@export var room_id: StringName = &"courtyard"
## 初始出生点 id（预留给后续出生点系统；当前只记录进存档）。
@export var spawn_id: StringName = &"default"
## 初始背包：物品 id(StringName) -> 数量(int)。
@export var inventory_counts: Dictionary = {}
## 默认选中的种子物品 id；为空时默认选第一个可用作物的种子。
@export var selected_seed_id: StringName = &""
## 初始剧情 / 流程标记，会写入 SaveData.flags。
@export var flags: Dictionary = {}
