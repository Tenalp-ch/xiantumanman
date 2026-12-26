class_name FarmSystem
extends RefCounted
## 灵田逻辑系统（纯逻辑，不依赖场景节点）。
##
## 记录“哪个田块的哪个格子种了什么作物、是第几个时辰种下的、现在长到第几阶段”，
## 以及这株作物的照料状态：是否浇过水 / 施过肥、额外获得的生长时辰数。
## 田块数据用字典保存，不为每个田块创建场景节点；表现交给 FarmCropLayer（TileMapLayer）。
##
## 生长规则：
## - 使用“全局时辰计数”（从新游戏开始的第 0 个时辰起一直累加，跨日不清零）作为时间基准；
## - 作物在播种时记下当前时辰计数，之后每次跨时辰边界或打坐快进时调用 update()；
## - 实际生长时间 = 当前时辰 - 播种时辰 + growth_bonus_shichen；
## - 当实际生长时间 >= growth_shichen 时成熟；成熟时阶段为 stage_tiles 的最后一个；
## - 浇水 / 施肥每株各只能进行一次，由 GameManager 消耗 / 校验资源后调用这里。

## field_id -> { Vector2i 格子 -> {
##     crop: CropData, planted_at_shichen: int, stage: int,
##     watered: bool, fertilized: bool, growth_bonus_shichen: int
## } }
var _fields: Dictionary = {}

## 新游戏：清空所有田块。
func reset() -> void:
	_fields.clear()

## 在指定田块格子播种。调用前由 GameManager 确认格子为空、种子已扣除。
func plant(field_id: StringName, cell: Vector2i, crop_data: CropData, current_shichen: int) -> void:
	if crop_data == null:
		return
	if not _fields.has(field_id):
		_fields[field_id] = {}
	var field: Dictionary = _fields[field_id]
	field[cell] = {
		"crop": crop_data,
		"planted_at_shichen": current_shichen,
		"stage": 0,
		"watered": false,
		"fertilized": false,
		"growth_bonus_shichen": 0,
	}

## 读取某个格子的当前状态；空格子返回空字典 {}。
func get_plot_state(field_id: StringName, cell: Vector2i) -> Dictionary:
	if not _fields.has(field_id):
		return {}
	var field: Dictionary = _fields[field_id]
	var plot: Dictionary = field.get(cell, {})
	return plot

## 按当前时辰计数刷新所有作物的生长阶段。
## 返回发生阶段变化的格子列表（每项包含 field_id / cell / crop_id / stage / mature），
## 由 GameManager 转发给表现层更新图块。
func update(current_shichen: int) -> Array[Dictionary]:
	var changes: Array[Dictionary] = []
	for field_id in _fields.keys():
		var field: Dictionary = _fields[field_id]
		for cell in field.keys():
			var plot: Dictionary = field[cell]
			var crop: CropData = plot["crop"] as CropData
			if crop == null:
				continue
			var elapsed: int = _get_effective_elapsed(plot, current_shichen)
			var new_stage: int = _compute_stage(crop, elapsed)
			var mature: bool = elapsed >= crop.growth_shichen
			if new_stage != int(plot["stage"]):
				plot["stage"] = new_stage
				changes.append({
					"field_id": field_id,
					"cell": cell,
					"crop_id": crop.id,
					"stage": new_stage,
					"mature": mature,
				})
	return changes

## 尝试收获。只有成熟时才成功：移除田块作物并返回 {crop, quality, watered, fertilized}；
## 未成熟或格子为空时返回 {}，不发生任何修改。
func harvest(field_id: StringName, cell: Vector2i, current_shichen: int) -> Dictionary:
	if not _fields.has(field_id):
		return {}
	var field: Dictionary = _fields[field_id]
	if not field.has(cell):
		return {}
	var plot: Dictionary = field[cell]
	var crop: CropData = plot["crop"] as CropData
	if crop == null:
		return {}
	var elapsed: int = _get_effective_elapsed(plot, current_shichen)
	if elapsed < crop.growth_shichen:
		return {}
	var quality: int = get_plot_quality(plot)
	var watered: bool = bool(plot.get("watered", false))
	var fertilized: bool = bool(plot.get("fertilized", false))
	field.erase(cell)
	return {
		"crop": crop,
		"quality": quality,
		"watered": watered,
		"fertilized": fertilized,
	}

## 浇水：每株作物只能浇一次；成功后把 growth_bonus_shichen 加到该格的额外生长时间上。
## 返回 {"applied": bool, "reason": StringName}；调用方随后需要调用 update() 刷新阶段。
func water(field_id: StringName, cell: Vector2i, growth_bonus_shichen: int) -> Dictionary:
	var plot: Dictionary = get_plot_state(field_id, cell)
	if plot.is_empty():
		return {"applied": false, "reason": &"empty"}
	if bool(plot.get("watered", false)):
		return {"applied": false, "reason": &"already_watered"}
	plot["watered"] = true
	plot["growth_bonus_shichen"] = int(plot.get("growth_bonus_shichen", 0)) + maxi(0, growth_bonus_shichen)
	return {"applied": true, "reason": &"watered"}

## 施肥：每株作物只能施一次；成功后标记施肥并加入额外生长时间。
## 注意：灵肥库存的扣除由 GameManager 负责，本方法不接触背包。
func fertilize(field_id: StringName, cell: Vector2i, growth_bonus_shichen: int) -> Dictionary:
	var plot: Dictionary = get_plot_state(field_id, cell)
	if plot.is_empty():
		return {"applied": false, "reason": &"empty"}
	if bool(plot.get("fertilized", false)):
		return {"applied": false, "reason": &"already_fertilized"}
	plot["fertilized"] = true
	plot["growth_bonus_shichen"] = int(plot.get("growth_bonus_shichen", 0)) + maxi(0, growth_bonus_shichen)
	return {"applied": true, "reason": &"fertilized"}

## 从地块状态计算品质等级：浇水 +1、施肥 +1（后续可加入基础品质与更多照料手段）。
static func get_plot_quality(plot: Dictionary) -> int:
	if plot.is_empty():
		return 0
	var quality: int = 0
	if bool(plot.get("watered", false)):
		quality += 1
	if bool(plot.get("fertilized", false)):
		quality += 1
	return quality

## 计算最终收获数量：基础收获量 + 品质等级 × 每级额外数量。
## 这是纯计算，供 GameManager 在收获时使用，也方便测试 / 后续炼丹等系统复用。
static func get_harvest_amount(crop: CropData, quality: int, bonus_per_tier: int) -> int:
	if crop == null:
		return 0
	return maxi(0, crop.harvest_count + maxi(0, quality) * maxi(0, bonus_per_tier))

## 导出灵田地块（给 SaveData 使用）。返回只包含可序列化数据的数组：
## {field_id, cell, crop_id, planted_at, stage, watered, fertilized, growth_bonus_shichen}。
func export_plots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for field_id in _fields.keys():
		var field: Dictionary = _fields[field_id]
		for cell in field.keys():
			var plot: Dictionary = field[cell]
			var crop: CropData = plot["crop"] as CropData
			if crop == null:
				continue
			result.append({
				"field_id": String(field_id),
				"cell": cell,
				"crop_id": String(crop.id),
				"planted_at": int(plot["planted_at_shichen"]),
				"stage": int(plot["stage"]),
				"watered": bool(plot.get("watered", false)),
				"fertilized": bool(plot.get("fertilized", false)),
				"growth_bonus_shichen": int(plot.get("growth_bonus_shichen", 0)),
			})
	return result

## 从存档地块恢复灵田（先清空现有内容）。
## crop_resolver 是 Callable：输入作物 id，返回对应 CropData（通常为 ConfigDB.get_crop）。
func import_plots(plots: Array, crop_resolver: Callable) -> void:
	reset()
	if not crop_resolver.is_valid():
		push_warning("FarmSystem：恢复灵田时没有提供有效的作物查询 Callable。")
		return
	for entry in plots:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var entry_data: Dictionary = entry
		var field_text: String = str(entry_data.get("field_id", ""))
		var crop_text: String = str(entry_data.get("crop_id", ""))
		var cell_value: Variant = entry_data.get("cell", Vector2i.ZERO)
		if field_text == "" or crop_text == "" or typeof(cell_value) != TYPE_VECTOR2I:
			continue
		var crop_id: StringName = StringName(crop_text)
		var crop: CropData = crop_resolver.call(crop_id) as CropData
		if crop == null:
			push_warning("FarmSystem：恢复灵田时找不到作物配置：%s" % crop_id)
			continue
		var field_id: StringName = StringName(field_text)
		var cell: Vector2i = cell_value
		var planted_at: int = int(entry_data.get("planted_at", 0))
		var saved_stage: int = int(entry_data.get("stage", 0))
		if not _fields.has(field_id):
			_fields[field_id] = {}
		_fields[field_id][cell] = {
			"crop": crop,
			"planted_at_shichen": planted_at,
			"stage": clampi(saved_stage, 0, maxi(0, crop.stage_tiles.size() - 1)),
			"watered": bool(entry_data.get("watered", false)),
			"fertilized": bool(entry_data.get("fertilized", false)),
			"growth_bonus_shichen": maxi(0, int(entry_data.get("growth_bonus_shichen", 0))),
		}

## 取所有田块当前的显示状态（用于新场景加载后，把已存档的作物重新画出来）。
## 每项包含 field_id / cell / crop_id / stage / mature；不修改内部记载的阶段。
func get_plot_visuals(current_shichen: int) -> Array[Dictionary]:
	var visuals: Array[Dictionary] = []
	for field_id in _fields.keys():
		var field: Dictionary = _fields[field_id]
		for cell in field.keys():
			var plot: Dictionary = field[cell]
			var crop: CropData = plot["crop"] as CropData
			if crop == null:
				continue
			var elapsed: int = _get_effective_elapsed(plot, current_shichen)
			visuals.append({
				"field_id": field_id,
				"cell": cell,
				"crop_id": crop.id,
				"stage": _compute_stage(crop, elapsed),
				"mature": elapsed >= crop.growth_shichen,
			})
	return visuals

## 计算该格作物的实际生长时间（时辰）：正常经过的时辰 + 照料获得的额外时辰。
func _get_effective_elapsed(plot: Dictionary, current_shichen: int) -> int:
	var elapsed: int = current_shichen - int(plot.get("planted_at_shichen", 0))
	elapsed += int(plot.get("growth_bonus_shichen", 0))
	return maxi(0, elapsed)

## 根据已经过去的时辰数和作物阶段图块数量，计算当前阶段下标（0 起）。
## 保证成熟时一定是最后一个阶段。
func _compute_stage(crop: CropData, elapsed: int) -> int:
	var stage_count: int = maxi(1, crop.stage_tiles.size())
	var growth: int = maxi(1, crop.growth_shichen)
	if elapsed >= growth:
		return stage_count - 1
	if stage_count <= 1:
		return 0
	var stage: int = int(float(elapsed) / float(growth) * float(stage_count - 1))
	return clampi(stage, 0, stage_count - 1)
