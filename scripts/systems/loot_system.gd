class_name LootSystem
extends RefCounted
## 掉落抽取系统（纯逻辑）：根据 DropTable 的权重与数量范围生成掉落结果。
##
## 规则：
## - 先随机决定结算次数（min_rolls ~ max_rolls）；
## - 每次按体重随机抽取一条 entry（可重复抽到同一项），再在 min_amount ~ max_amount 间随机数量；
## - 同一物品多次抽到会累加数量；返回 {StringName: int}，不直接改背包。

## 抽取一次掉落表，返回 {物品 id: 数量}。表格为空 / 没有有效权重时返回空字典。
func roll_drops(drop_table: DropTable, rng: RandomNumberGenerator = null) -> Dictionary:
	var result: Dictionary = {}
	if drop_table == null or drop_table.entries.is_empty():
		return result

	var min_rolls: int = maxi(0, drop_table.min_rolls)
	var max_rolls: int = maxi(min_rolls, drop_table.max_rolls)
	if max_rolls <= 0:
		return result

	var weights: Array = []
	for entry in drop_table.entries:
		weights.append(float(entry.weight) if entry != null else 0.0)

	var roll_count: int = rng.randi_range(min_rolls, max_rolls) if rng != null else randi_range(min_rolls, max_rolls)
	for _roll in range(roll_count):
		var entry_index: int = CollectionUtils.weighted_pick_index(weights, rng)
		if entry_index < 0:
			continue
		var entry: DropEntry = drop_table.entries[entry_index] as DropEntry
		if entry == null or entry.item_id == &"":
			continue
		var min_amount: int = maxi(1, entry.min_amount)
		var max_amount: int = maxi(min_amount, entry.max_amount)
		var amount: int = rng.randi_range(min_amount, max_amount) if rng != null else randi_range(min_amount, max_amount)
		result[entry.item_id] = int(result.get(entry.item_id, 0)) + amount
	return result
