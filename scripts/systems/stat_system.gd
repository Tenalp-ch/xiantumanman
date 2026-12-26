class_name StatSystem
extends RefCounted
## 数值系统（纯逻辑）：在基础数值上叠加临时 / 装备带来的比例修正，并缓存最终结果。
##
## 使用方式：
## - set_base_stats(base) 设置基础数值；
## - add_modifier(source_id, {&"attack": 0.1}) 添加一个来源的修正；
## - remove_modifier(source_id) 移除该来源；改动后自动重算并缓存；
## - get_final_stats() 返回当前最终数值（只读使用，不要直接修改它）；
## - get_stat(&"attack") 取某个最终属性。
##
## 当前支持的比例修正字段：max_health、attack、defense、move_speed、crit_chance、crit_multiplier。
## 修正值为“比例增量”：0.1 表示 +10%，-0.2 表示 -20%。

## 最终数值重算完成后发出（便于界面 / 组件刷新）。
signal stats_changed(final_stats: StatBlock)

## 支持参与比例修正的属性名（与 StatBlock 字段对应）。
const STAT_NAMES: Array = [
	&"max_health", &"attack", &"defense", &"move_speed", &"crit_chance", &"crit_multiplier",
]

## 基础数值（配置副本，不直接引用外部资源）。
var _base_stats: StatBlock = StatBlock.new()
## 来源 id -> 该来源的修正字典。
var _modifiers_by_source: Dictionary = {}
## 当前最终数值缓存。
var _final_stats: StatBlock = StatBlock.new()

func _init() -> void:
	_final_stats = _base_stats.make_copy()

## 设置基础数值并重新计算。
func set_base_stats(base: StatBlock) -> void:
	_base_stats = base.make_copy() if base != null else StatBlock.new()
	recalculate()

## 基础数值（只读使用）。
func get_base_stats() -> StatBlock:
	return _base_stats

## 添加 / 覆盖某个来源的修正字典。
func add_modifier(source_id: StringName, stat_modifiers: Dictionary) -> void:
	if source_id == &"":
		push_warning("StatSystem：modifier 来源 id 不能为空。")
		return
	_modifiers_by_source[source_id] = stat_modifiers.duplicate()
	recalculate()

## 移除某个来源的全部修正。
func remove_modifier(source_id: StringName) -> void:
	if _modifiers_by_source.erase(source_id):
		recalculate()

## 清空所有临时修正。
func clear_modifiers() -> void:
	if _modifiers_by_source.is_empty():
		return
	_modifiers_by_source.clear()
	recalculate()

func has_modifier(source_id: StringName) -> bool:
	return _modifiers_by_source.has(source_id)

## 重新计算最终数值并更新缓存。
func recalculate() -> void:
	var sums: Dictionary = {}
	for stat_name in STAT_NAMES:
		sums[stat_name] = 0.0

	for source_id in _modifiers_by_source.keys():
		var modifiers: Dictionary = _modifiers_by_source[source_id]
		for stat_name in STAT_NAMES:
			var key_name: StringName = stat_name
			if modifiers.has(key_name):
				sums[key_name] = float(sums[key_name]) + float(modifiers[key_name])
			elif modifiers.has(String(stat_name)):
				sums[key_name] = float(sums[key_name]) + float(modifiers[String(stat_name)])

	var result: StatBlock = _base_stats.make_copy()
	result.max_health = maxf(1.0, _base_stats.max_health * (1.0 + float(sums[&"max_health"])))
	result.attack = maxf(0.0, _base_stats.attack * (1.0 + float(sums[&"attack"])))
	result.defense = maxf(0.0, _base_stats.defense * (1.0 + float(sums[&"defense"])))
	result.move_speed = maxf(0.0, _base_stats.move_speed * (1.0 + float(sums[&"move_speed"])))
	result.crit_chance = clampf(
		_base_stats.crit_chance * (1.0 + float(sums[&"crit_chance"])),
		0.0, 1.0
	)
	result.crit_multiplier = maxf(0.0, _base_stats.crit_multiplier * (1.0 + float(sums[&"crit_multiplier"])))
	_final_stats = result
	stats_changed.emit(_final_stats)

## 最终数值（只读使用；修改请通过 set_base_stats / 增删 modifier）。
func get_final_stats() -> StatBlock:
	return _final_stats

## 取一个最终属性的数值；未知属性返回 0。
func get_stat(stat_name: StringName) -> float:
	match stat_name:
		&"max_health":
			return _final_stats.max_health
		&"attack":
			return _final_stats.attack
		&"defense":
			return _final_stats.defense
		&"move_speed":
			return _final_stats.move_speed
		&"crit_chance":
			return _final_stats.crit_chance
		&"crit_multiplier":
			return _final_stats.crit_multiplier
		_:
			return 0.0
