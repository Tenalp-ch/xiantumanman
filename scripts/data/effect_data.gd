class_name EffectData
extends Resource
## 持续时间效果配置：增益 / 减益 / 持续伤害 / 持续治疗。
##
## - stat_modifiers：属性修正，键为属性名（如 &"attack"），值为“比例增量”；
##   例如 {"attack": 0.1} 表示攻击力 +10%（由 StatSystem 处理）。
## - value_per_second：持续伤害 / 持续治疗每秒的数值。

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var effect_type: GameEnums.EffectType = GameEnums.EffectType.BUFF
## 效果持续时间（秒）；0 表示立即生效 / 永久，具体由使用方决定。
@export var duration: float = 5.0
## 持续伤害或持续治疗每秒的数值。
@export var value_per_second: float = 0.0
## 属性修正（比例增量），例如 {"attack": 0.1, "defense": -0.1}。
@export var stat_modifiers: Dictionary = {}
