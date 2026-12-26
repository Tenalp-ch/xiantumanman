class_name SkillData
extends Resource
## 技能 / 招式配置。
##
## 伤害公式由 DamageSystem 统一处理：
##   final_damage = 基础伤害 + 攻击者攻击力 × attack_scale
## 实际数值还会按伤害类型、防御、暴击与目标身上的效果计算。

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
## 冷却时间（秒）。
@export var cooldown: float = 1.0
## 固定基础伤害。
@export var damage: float = 10.0
@export var damage_type: GameEnums.DamageType = GameEnums.DamageType.PHYSICAL
## 攻击力参与伤害计算的比例（1.0 = 100% 攻击力）。
@export var attack_scale: float = 1.0
## 有效距离（像素）。
@export var range: float = 32.0
@export var target: GameEnums.SkillTarget = GameEnums.SkillTarget.ENEMY
## 命中后附加的效果 id（对应 EffectData.id）。
@export var effect_ids: Array[StringName] = []
