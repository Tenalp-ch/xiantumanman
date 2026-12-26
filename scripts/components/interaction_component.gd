class_name InteractionComponent
extends Area2D
## 交互检测组件（通常挂在玩家身上）。
##
## 检测范围内的 InteractableBase（它们本身是 Area2D），按距离选出最近的一个作为当前交互目标；
## 角色脚本在按下交互键时调用 trigger_interact()，由目标自己发出 interact_requested。
## 本组件不修改任何游戏数据，也不直接切换场景。

## 当前交互目标变化时发出（没有目标时为 null）。
signal target_changed(target: InteractableBase)

var _targets: Array[InteractableBase] = []
var _current_target: InteractableBase = null

func _ready() -> void:
	# 交互检测框只需要检测别人；受击 / 拾取等由其他组件负责。
	input_pickable = false
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)

## 当前交互目标（可能为 null）。
func get_current_target() -> InteractableBase:
	if _current_target != null and not is_instance_valid(_current_target):
		_current_target = null
	return _current_target

## 触发一次交互；成功后返回 true，由目标发出 SignalBus.interact_requested。
func trigger_interact() -> bool:
	var target: InteractableBase = get_current_target()
	if target == null or target.interaction_id == &"":
		return false
	target.interact()
	return true

func _on_area_entered(area: Area2D) -> void:
	if not (area is InteractableBase):
		return
	var target: InteractableBase = area as InteractableBase
	if not _targets.has(target):
		_targets.append(target)
	_refresh_target()

func _on_area_exited(area: Area2D) -> void:
	if not (area is InteractableBase):
		return
	_targets.erase(area as InteractableBase)
	_refresh_target()

## 从当前仍在范围内的目标里挑选离自己最近的一个。
func _refresh_target() -> void:
	# 清理已经被销毁的目标。
	for index in range(_targets.size() - 1, -1, -1):
		if not is_instance_valid(_targets[index]):
			_targets.remove_at(index)

	var nearest: InteractableBase = null
	var nearest_distance_squared: float = INF
	for target in _targets:
		var distance_squared: float = global_position.distance_squared_to(target.global_position)
		if distance_squared < nearest_distance_squared:
			nearest = target
			nearest_distance_squared = distance_squared
	if nearest != _current_target:
		_current_target = nearest
		target_changed.emit(_current_target)
