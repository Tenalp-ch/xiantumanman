class_name StatBlock
extends Resource
## 一组基础数值配置（数据层，不写战斗规则）。
##
## 敌人 / NPC / 玩家等实体通过 EntityData.stats 引用一组数值；
## 最终数值由 StatSystem 在基础值上叠加装备与临时效果后计算，不修改这里的基础值。

@export var max_health: float = 100.0
@export var attack: float = 10.0
@export var defense: float = 0.0
@export var move_speed: float = 110.0
## 暴击率（0.0 ~ 1.0）与暴击倍率（1.5 表示 150% 伤害）。
@export var crit_chance: float = 0.05
@export var crit_multiplier: float = 1.5

## 复制一份数值，便于系统在不改动配置资源的前提下做临时调整。
func make_copy() -> StatBlock:
	var result := StatBlock.new()
	result.max_health = max_health
	result.attack = attack
	result.defense = defense
	result.move_speed = move_speed
	result.crit_chance = crit_chance
	result.crit_multiplier = crit_multiplier
	return result
