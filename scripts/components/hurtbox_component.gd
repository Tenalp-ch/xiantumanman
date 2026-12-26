class_name HurtboxComponent
extends Area2D
## 受击判定框组件（挂在角色上，用来被别人攻击命中）。
##
## 约定：
## - 需要与 HealthComponent 关联（在场景检查器里把 health_component 指到同一角色的生命组件）；
## - 受击时收到一个 Dictionary：{"damage": float, "damage_type": 伤害类型, "source_id": 攻击来源 id}；
## - 本组件不负责防御 / 暴击等公式（由 DamageSystem 先算好最终伤害）；
## - 碰撞层在场景里配置：角色的受击框沿用角色所在物理层，攻击框的 mask 指向这些层。

## 收到一次命中（无论是否真的扣血）。
signal hit_received(info: Dictionary)
## 实际扣除的生命值。
signal damage_applied(actual_damage: float, info: Dictionary)

## 关联的生命值组件（同一角色内，在检查器里拖入）。
@export var health_component: HealthComponent = null
## 伤害数字显示锚点（角色场景里预置的 Marker2D，例如 DamageAnchor）。
## 受击后会把实际伤害发到 SignalBus.damage_number_requested，由 VfxSpawner 在该锚点上创建数字。
## 使用场景里预置的锚点，不需要在代码里给任何节点设置 position。
@export var damage_anchor: Node2D = null

func _ready() -> void:
	# 受击框只需要被别人检测，不需要主动检测别人。
	input_pickable = false
	monitorable = true
	monitoring = false

## 接受一次命中；返回实际扣血量（没有关联生命组件时返回 0，但仍会发出 hit_received）。
func receive_hit(info: Dictionary) -> float:
	var amount: float = maxf(0.0, float(info.get("damage", 0.0)))
	var actual_damage: float = 0.0
	if health_component != null:
		actual_damage = health_component.apply_damage(amount)
	hit_received.emit(info)
	damage_applied.emit(actual_damage, info)
	if actual_damage > 0.0 and damage_anchor != null and is_instance_valid(damage_anchor):
		SignalBus.damage_number_requested.emit(damage_anchor, actual_damage)
	return actual_damage
