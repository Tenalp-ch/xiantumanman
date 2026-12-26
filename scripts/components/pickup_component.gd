class_name PickupComponent
extends Area2D
## 拾取组件：挂在地上物品 / 掉落物上，检测到玩家进入范围时发出拾取请求。
##
## 约定：
## - 场景里配置碰撞层；默认检测 group 为 "player" 的物理体；
## - 本组件只负责发出 pickup_requested，不直接往背包里加东西；
## - one_shot 为 true 时只发出一次请求，然后把检测关掉；
##   是否真的被拾取由上层根据请求结果决定（后续可加失败恢复）。

## 请求拾取（游戏流程监听后决定是否加入背包）。
signal pickup_requested(item_id: StringName, amount: int)

@export var item_id: StringName = &""
@export var amount: int = 1
## 只有属于这个 group 的物理体会触发拾取。
@export var pickup_group: StringName = &"player"
## 是否只触发一次。
@export var one_shot: bool = true

var _consumed: bool = false

func _ready() -> void:
	input_pickable = false
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

## 手动重新启用一次拾取（例如玩家取消选择或背包满时）。
func reset_pickup() -> void:
	_consumed = false
	monitoring = true

func _on_body_entered(body: Node2D) -> void:
	if _consumed or body == null or not body.is_in_group(pickup_group):
		return
	if item_id == &"" or amount <= 0:
		return
	_consumed = true
	# 不能在物理回调中直接改 monitoring，用 set_deferred 放到帧末。
	if one_shot:
		set_deferred("monitoring", false)
	pickup_requested.emit(item_id, amount)
