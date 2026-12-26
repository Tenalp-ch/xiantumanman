class_name EnemyData
extends EntityData
## 敌人配置：在 EntityData 基础上增加技能、经验奖励与战斗感知参数。

## 敌人会使用的技能 id（对应 SkillData.id）。
@export var skill_ids: Array[StringName] = []
## 击败后给予玩家的经验值（成长系统后续接入）。
@export var experience_reward: int = 0
## 发现玩家的距离（像素）。
@export var detect_range: float = 160.0
## 发动攻击的距离（像素）。
@export var attack_range: float = 24.0
