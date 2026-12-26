class_name DropTable
extends Resource
## 掉落表配置。
##
## min_rolls / max_rolls：每次结算掉落时，从 entries 中抽取多少次（可重复抽到同一项）；
## 每次抽取的数量再按该项的 min_amount ~ max_amount 随机。具体结算由 LootSystem 负责。

@export var id: StringName = &""
@export var display_name: String = ""
@export var min_rolls: int = 1
@export var max_rolls: int = 1
@export var entries: Array[DropEntry] = []
