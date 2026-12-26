class_name BalanceTuning
extends Resource
## 可调数值参数（数据驱动）。
##
## 当前 GameManager 使用的参数：
## - starting_seeds_per_crop：当新游戏模板缺失时，兜底给每种作物发放的种子数量；
## - meditation_skip_shichen：在洞天打坐 / 休息时快进的时辰数量。
## - water_growth_bonus_shichen：浇水后额外推进的生长时辰数（每株只能浇一次）；
## - fertilizer_growth_bonus_shichen：施肥额外推进的生长时辰数；
## - quality_harvest_bonus_per_tier：每提升一级作物品质，收获时额外增加的产物数量。
##
## 后续数值曲线、难度倍率等可以继续加在这里，避免把魔法数字散落在脚本里。

## 新游戏模板缺失时，每种作物发放的初始种子数量。
@export_range(0, 99) var starting_seeds_per_crop: int = 4
## 打坐一次快进的时辰数。
@export_range(1, 12) var meditation_skip_shichen: int = 6
## 浇水一次额外推进的生长时辰数。
@export_range(0, 5) var water_growth_bonus_shichen: int = 1
## 施肥一次额外推进的生长时辰数（一般只提升品质；保留为可调参数）。
@export_range(0, 5) var fertilizer_growth_bonus_shichen: int = 0
## 每提升一级品质，收获时额外增加的产物数量。
@export_range(0, 10) var quality_harvest_bonus_per_tier: int = 1
