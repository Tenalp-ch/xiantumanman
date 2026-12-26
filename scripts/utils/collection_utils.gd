class_name CollectionUtils
extends RefCounted
## 无状态集合工具（全部为 static 函数）。
##
## 需要可复现的随机结果时，传入一个 RandomNumberGenerator；不传则使用引擎全局随机数。

## 按权重随机抽取一个下标；所有有效权重之和 <= 0 时返回 -1。
## 有效权重 = 大于 0 的权重。
static func weighted_pick_index(weights: Array, rng: RandomNumberGenerator = null) -> int:
	var total: float = 0.0
	for weight in weights:
		var value: float = float(weight)
		if value > 0.0:
			total += value
	if total <= 0.0:
		return -1

	var roll: float = rng.randf() if rng != null else randf()
	# 用“目标值落在哪个累计区间”来判断，避免浮点误差造成选到 0 权重的项。
	var target: float = roll * total
	var accumulated: float = 0.0
	for index in range(weights.size()):
		var value: float = float(weights[index])
		if value <= 0.0:
			continue
		accumulated += value
		if target < accumulated:
			return index
	# 理论上不会走到这里；作为浮点误差的兜底，返回最后一个有效项。
	for index in range(weights.size() - 1, -1, -1):
		if float(weights[index]) > 0.0:
			return index
	return -1

## 从 count 个元素中随机选一个下标；count <= 0 时返回 -1。
static func pick_random_index(count: int, rng: RandomNumberGenerator = null) -> int:
	if count <= 0:
		return -1
	if rng != null:
		return rng.randi_range(0, count - 1)
	return randi_range(0, count - 1)

## 返回打乱顺序后的新数组，不修改原数组。
static func shuffle_copy(values: Array, rng: RandomNumberGenerator = null) -> Array:
	var result: Array = values.duplicate()
	if rng != null:
		# 用传入的随机数生成器做 Fisher–Yates 洗牌，结果可复现。
		for index in range(result.size() - 1, 0, -1):
			var other: int = rng.randi_range(0, index)
			var temp: Variant = result[index]
			result[index] = result[other]
			result[other] = temp
	else:
		result.shuffle()
	return result

## 去重并保留第一次出现的顺序。
static func unique(values: Array) -> Array:
	var result: Array = []
	for value in values:
		if not result.has(value):
			result.append(value)
	return result

## 移除数组中的所有 null。
static func remove_nulls(values: Array) -> Array:
	var result: Array = []
	for value in values:
		if value != null:
			result.append(value)
	return result
