class_name HitboxComponent
extends Area2D
## 攻击判定框组件（挂在角色或技能生成物上）。
##
## 工作方式：
## 1. 在场景里配置 collision_layer / collision_mask，让这个框能检测到目标的受击框；
## 2. 由角色脚本调用 start_hit() 开始检测、stop_hit() 结束检测；
## 3. 检测到 HurtboxComponent 时，把 damage / damage_type / source_id 传给它，并发出 hit_landed；
## 4. 同一轮攻击对同一目标默认只命中一次（hit_once_per_target）。
##
## 注意：本组件不做防御 / 暴击计算；角色应先用 DamageSystem 算出最终伤害，再写到 damage 上。

## 成功命中一个受击框时发出。
signal hit_landed(hurtbox: HurtboxComponent, info: Dictionary)

## 本次命中的伤害值（由角色脚本在命中前写入最终伤害）。
@export var damage: float = 0.0
@export var damage_type: GameEnums.DamageType = GameEnums.DamageType.PHYSICAL
## 攻击来源 id（可留空；用于伤害数字 / 任务统计等）。
@export var source_id: StringName = &""
## 当前是否处于攻击生效期间。
@export var active: bool = false
## 同一次攻击是否只对同一个受击框生效一次。
@export var hit_once_per_target: bool = true

var _hit_targets: Array[HurtboxComponent] = []

func _ready() -> void:
	# 攻击框需要主动检测受击框，且自己不需要被检测。
	input_pickable = false
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)

## 开始一次攻击：清空已命中记录，并尝试检测当前已经重叠的受击框。
func start_hit() -> void:
	active = true
	_hit_targets.clear()
	for area in get_overlapping_areas():
		if area is HurtboxComponent:
			_try_hit(area as HurtboxComponent)

## 结束攻击。
func stop_hit() -> void:
	active = false

## 清空已命中记录（如果希望一轮攻击可以重复命中同一目标，可在需要时调用）。
func reset_hit_targets() -> void:
	_hit_targets.clear()

## 对指定受击框尝试一次命中；返回是否真正命中。
## 供物理重叠回调和需要手动触发的场景共用（测试也可以直接调用）。
func try_hit(hurtbox: HurtboxComponent) -> bool:
	if not active:
		return false
	return _try_hit(hurtbox)

func _on_area_entered(area: Area2D) -> void:
	if not active or not (area is HurtboxComponent):
		return
	_try_hit(area as HurtboxComponent)

func _try_hit(hurtbox: HurtboxComponent) -> bool:
	if hurtbox == null:
		return false
	if hit_once_per_target and _hit_targets.has(hurtbox):
		return false
	_hit_targets.append(hurtbox)

	var info := {
		"damage": damage,
		"damage_type": damage_type,
		"source_id": source_id,
	}
	var actual_damage: float = hurtbox.receive_hit(info)
	info["actual_damage"] = actual_damage
	hit_landed.emit(hurtbox, info)
	return true
