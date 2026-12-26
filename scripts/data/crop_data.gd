class_name CropData
extends Resource
## 作物配置（灵材）——描述“种什么种子、长多久、收获什么”。
##
## 生长按“时辰”计算：每跨过一个时辰边界，FarmSystem 会重新计算一次生长阶段。
## stage_tiles 是作物在共享 TileSet（source 0）里的图块坐标序列：
## 第一个是幼苗，最后一个是成熟；成熟后可点击收获。

@export var id: StringName = &""
@export var display_name: String = ""
## 播种时消耗的种子物品 id。
@export var seed_item_id: StringName = &""
## 收获时得到的物品 id 与数量。
@export var harvest_item_id: StringName = &""
@export var harvest_count: int = 2
## 收获时返还的种子数量（保证“种子→作物→种子”的循环能持续）。
@export var seed_return_count: int = 1
## 从播种到成熟需要的时辰数（1 时辰 = 现实 60 秒）。
@export var growth_shichen: int = 2
## 生长阶段图块坐标（TileSet source 0 中的 atlas 坐标），至少 1 个。
@export var stage_tiles: Array[Vector2i] = []
