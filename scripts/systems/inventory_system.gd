class_name InventorySystem
extends RefCounted
## 背包逻辑系统（纯逻辑，不依赖场景节点，不保存任何节点引用）。
##
## 只负责记录“某个物品 id 现在有多少个”以及“当前选中的种子 id”。
## 物品的名字、图标、类别都来自 ItemData 配置，不在这里重复保存。
## 所有修改仍然由 GameManager 统一调用，再由它广播 SignalBus.inventory_changed。

## 物品 id -> 数量。数量减到 0 时保留条目（界面会显示 ×0 且按钮禁用），方便玩家看到状态。
var _counts: Dictionary = {}
## 当前选中的种子物品 id；播种时使用它。
var _selected_seed: StringName = &""

## 新游戏：清空背包与选中的种子。
func reset() -> void:
	_counts.clear()
	_selected_seed = &""

## 增加物品。amount <= 0 时忽略。
func add_item(item_id: StringName, amount: int) -> void:
	if amount <= 0 or item_id == &"":
		return
	_counts[item_id] = get_count(item_id) + amount

## 消耗物品。数量不足或参数非法时返回 false，并且不修改任何数据。
func remove_item(item_id: StringName, amount: int) -> bool:
	if amount <= 0 or item_id == &"":
		return false
	var current: int = get_count(item_id)
	if current < amount:
		return false
	_counts[item_id] = current - amount
	return true

## 查询某个物品的数量（没有记录时视为 0）。
func get_count(item_id: StringName) -> int:
	return int(_counts.get(item_id, 0))

## 是否至少拥有 amount 个。
func has_item(item_id: StringName, amount: int) -> bool:
	return get_count(item_id) >= amount

## 返回一份副本，外部修改不会影响背包内部数据。
func get_all_counts() -> Dictionary:
	return _counts.duplicate()

## 设置当前选中的种子 id（合法性由 GameManager 根据配置校验）。
func set_selected_seed(seed_item_id: StringName) -> void:
	_selected_seed = seed_item_id

## 当前选中的种子 id。
func get_selected_seed() -> StringName:
	return _selected_seed

## 导出背包状态（给 SaveData 使用）。返回字典副本，不改动内部数据。
## 键：&"counts" -> {物品 id: 数量}，&"selected_seed" -> 当前选中种子 id。
func export_state() -> Dictionary:
	return {
		"counts": _counts.duplicate(),
		"selected_seed": _selected_seed,
	}

## 从存档恢复背包状态（先清空现有内容）。
## counts 中数量为 0 的物品也会保留，保证选中种子 / 界面状态与存档一致。
func import_state(state: Dictionary) -> void:
	reset()
	var saved_counts: Variant = state.get("counts", {})
	if typeof(saved_counts) == TYPE_DICTIONARY:
		for raw_item_id in saved_counts.keys():
			var item_id: StringName = StringName(str(raw_item_id))
			if item_id == &"":
				continue
			var count: int = maxi(0, int(saved_counts[raw_item_id]))
			_counts[item_id] = count
	_selected_seed = StringName(str(state.get("selected_seed", "")))
