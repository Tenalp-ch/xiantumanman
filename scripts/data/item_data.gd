class_name ItemData
extends Resource
## 物品配置（静态数据，运行时只读）。
##
## 一件物品对应一个 `.tres` 文件，在检查器里填写：
## - id：全局唯一标识，代码和大数据库都用它来查物品；
## - display_name / description：界面文字；
## - icon：物品图标；
## - category：物品类别（种子、材料、丹药、工具……）；
## - max_stack：单个格子的堆叠上限（当前版本先记录，后续背包分格时使用）。

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var category: GameEnums.ItemCategory = GameEnums.ItemCategory.MATERIAL
@export var max_stack: int = 99
## 使用物品时触发的效果 id（对应 EffectData，后续接入丹药/道具时使用）。
@export var use_effect_id: StringName = &""
## 出售价格（留作后续炼丹 / 出售经济系统使用，当前未接入交易流程）。
@export var sell_price: int = 1
