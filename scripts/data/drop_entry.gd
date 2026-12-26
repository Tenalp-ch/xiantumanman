class_name DropEntry
extends Resource
## 掉落表中的一条掉落项。

@export var item_id: StringName = &""
## 抽取权重；只有大于 0 的项会被抽取。
@export var weight: float = 1.0
@export var min_amount: int = 1
@export var max_amount: int = 1
