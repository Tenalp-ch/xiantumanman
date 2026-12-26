extends Node
## 背包 / 灵田纯逻辑 + 配置数据自检（开发自检使用，不参与游戏逻辑）。
## 运行方式：
## godot --headless --path . res://tests/farm_system_test.tscn

var _failed: bool = false

func _ready() -> void:
	# ---------- 1. ConfigDB 数据检查 ----------
	var crops: Array[CropData] = ConfigDB.get_all_crops()
	_assert_eq(crops.size() >= 2, true, "至少配置了两个作物")
	var spirit_crop: CropData = ConfigDB.get_crop(&"spirit_grass")
	var clear_crop: CropData = ConfigDB.get_crop(&"clear_heart_grass")
	_assert_eq(spirit_crop != null, true, "读取灵草作物配置")
	_assert_eq(clear_crop != null, true, "读取清心草作物配置")
	if spirit_crop == null or clear_crop == null:
		_finish()
		return

	_assert_eq(ConfigDB.get_crop_by_seed(&"spirit_grass_seed") == spirit_crop, true, "种子→作物索引")
	var seed_item := ConfigDB.get_item(&"spirit_grass_seed")
	_assert_eq(seed_item != null, true, "读取种子物品配置")
	if seed_item != null:
		_assert_eq(seed_item.category, GameEnums.ItemCategory.SEED, "种子物品类别")
		_assert_eq(seed_item.display_name, "灵草种子", "种子物品名称")
		_assert_eq(seed_item.icon != null, true, "种子物品图标已配置")
	_assert_eq(spirit_crop.growth_shichen, 2, "灵草生长时辰")
	_assert_eq(clear_crop.growth_shichen, 3, "清心草生长时辰")
	_assert_eq(spirit_crop.stage_tiles.size(), 3, "灵草阶段图块数量")
	_assert_eq(clear_crop.stage_tiles.size(), 3, "清心草阶段图块数量")
	_assert_eq(spirit_crop.harvest_count, 2, "灵草收获数量")
	_assert_eq(spirit_crop.seed_return_count, 1, "灵草种子返还数量")

	# 新增灵材与灵肥配置
	var golden_crop: CropData = ConfigDB.get_crop(&"golden_dew_grass")
	var moon_crop: CropData = ConfigDB.get_crop(&"moonlight_lotus")
	_assert_eq(ConfigDB.get_all_crops().size(), 4, "当前配置 4 种作物")
	_assert_eq(golden_crop != null, true, "读取金露草配置")
	_assert_eq(moon_crop != null, true, "读取月华莲配置")
	if golden_crop == null or moon_crop == null:
		_finish()
		return
	_assert_eq(golden_crop.growth_shichen, 4, "金露草生长时辰")
	_assert_eq(moon_crop.growth_shichen, 5, "月华莲生长时辰")
	_assert_eq(golden_crop.stage_tiles.size(), 3, "金露草阶段图块数量")
	_assert_eq(moon_crop.stage_tiles.size(), 3, "月华莲阶段图块数量")
	_assert_eq(ConfigDB.get_item(golden_crop.seed_item_id) != null, true, "金露草种子物品")
	_assert_eq(ConfigDB.get_item(moon_crop.seed_item_id) != null, true, "月华莲种子物品")
	_assert_eq(ConfigDB.get_item(golden_crop.harvest_item_id) != null, true, "金露草收获物品")
	_assert_eq(ConfigDB.get_item(moon_crop.harvest_item_id) != null, true, "月华莲收获物品")
	_assert_eq(
		ConfigDB.get_item(GameConstants.ITEM_SPIRIT_FERTILIZER) != null, true,
		"灵肥物品配置存在"
	)

	# ---------- 2. 背包纯逻辑 ----------
	var inventory := InventorySystem.new()
	inventory.reset()
	inventory.add_item(&"spirit_grass_seed", 4)
	_assert_eq(inventory.get_count(&"spirit_grass_seed"), 4, "添加物品")
	_assert_eq(inventory.remove_item(&"spirit_grass_seed", 1), true, "消耗物品成功")
	_assert_eq(inventory.get_count(&"spirit_grass_seed"), 3, "消耗后数量")
	_assert_eq(inventory.remove_item(&"spirit_grass_seed", 99), false, "数量不足时消耗失败")
	_assert_eq(inventory.remove_item(&"spirit_grass_seed", 0), false, "消耗 0 个应失败")
	_assert_eq(inventory.get_count(&"spirit_grass_seed"), 3, "失败的消耗不改变数量")
	inventory.set_selected_seed(&"spirit_grass_seed")
	_assert_eq(inventory.get_selected_seed(), &"spirit_grass_seed", "选中种子 id")
	inventory.add_item(&"spirit_grass", 2)
	_assert_eq(inventory.get_count(&"spirit_grass"), 2, "添加第二种物品")

	# ---------- 3. 灵田纯逻辑 ----------
	var farm := FarmSystem.new()
	farm.reset()
	var field: StringName = &"test_field"
	var cell: Vector2i = Vector2i(2, 3)

	farm.plant(field, cell, spirit_crop, 10)
	_assert_eq(farm.get_plot_state(field, cell).is_empty(), false, "播种后格子有作物")
	var changes: Array[Dictionary] = farm.update(10)
	_assert_eq(changes.size(), 0, "同一时辰不产生阶段变化")

	changes = farm.update(11)
	_assert_eq(changes.size(), 1, "过 1 个时辰应产生 1 次阶段变化")
	if changes.size() == 1:
		_assert_eq(int(changes[0]["stage"]), 1, "1 个时辰后为第 1 阶段")
		_assert_eq(bool(changes[0]["mature"]), false, "1 个时辰后尚未成熟")

	changes = farm.update(12)
	_assert_eq(changes.size(), 1, "过 2 个时辰应进入成熟阶段")
	if changes.size() == 1:
		_assert_eq(int(changes[0]["stage"]), 2, "2 个时辰后为成熟阶段")
		_assert_eq(bool(changes[0]["mature"]), true, "2 个时辰后已经成熟")

	changes = farm.update(13)
	_assert_eq(changes.size(), 0, "成熟后不再产生阶段变化")

	# 未成熟的清心草不能收获；满 3 个时辰后可以收获
	var clear_cell := Vector2i(4, 4)
	farm.plant(field, clear_cell, clear_crop, 20)
	_assert_eq(farm.harvest(field, clear_cell, 22).is_empty(), true, "未成熟的作物不能被收获")
	var clear_harvest: Dictionary = farm.harvest(field, clear_cell, 23)
	_assert_eq(clear_harvest.is_empty(), false, "满 3 个时辰后清心草可以收获")
	_assert_eq(farm.get_plot_state(field, clear_cell).is_empty(), true, "收获后格子清空")

	# 已成熟的灵草可以收获，且只能收获一次
	var harvest_result: Dictionary = farm.harvest(field, cell, 12)
	_assert_eq(harvest_result.is_empty(), false, "成熟的灵草可以收获")
	if not harvest_result.is_empty():
		_assert_eq(harvest_result["crop"] == spirit_crop, true, "收获返回对应作物配置")
	_assert_eq(farm.harvest(field, cell, 12).is_empty(), true, "清空后的格子不能再次收获")

	# 浇水：每株一次，额外增加 1 个时辰生长；品质随照料提升
	var water_cell := Vector2i(6, 6)
	farm.plant(field, water_cell, spirit_crop, 30)
	var water_plot: Dictionary = farm.get_plot_state(field, water_cell)
	_assert_eq(bool(water_plot.get("watered", false)), false, "新作物默认未浇水")
	var water_result: Dictionary = farm.water(field, water_cell, 1)
	_assert_eq(bool(water_result.get("applied", false)), true, "浇水成功")
	water_plot = farm.get_plot_state(field, water_cell)
	_assert_eq(bool(water_plot.get("watered", false)), true, "浇水标记写入地块")
	_assert_eq(int(water_plot.get("growth_bonus_shichen", 0)), 1, "浇水增加生长时辰")
	var second_water: Dictionary = farm.water(field, water_cell, 1)
	_assert_eq(bool(second_water.get("applied", false)), false, "同一株不能重复浇水")
	_assert_eq(StringName(second_water.get("reason", &"")), &"already_watered", "重复浇水原因")
	var water_changes: Array[Dictionary] = farm.update(30)
	_assert_eq(water_changes.size(), 1, "浇水后同一时辰即可推进阶段")
	if water_changes.size() == 1:
		_assert_eq(int(water_changes[0]["stage"]), 1, "浇水后的生长阶段")
		_assert_eq(bool(water_changes[0]["mature"]), false, "浇水后仍未成熟")
	var water_harvest: Dictionary = farm.harvest(field, water_cell, 31)
	_assert_eq(int(water_harvest.get("quality", 0)), 1, "只浇水收获品质为 1")
	_assert_eq(bool(water_harvest.get("watered", false)), true, "收获结果保留浇水标记")

	# 施肥：每株一次，提升品质且不消耗生长加成（调参默认 0）
	var fertilize_cell := Vector2i(8, 8)
	farm.plant(field, fertilize_cell, clear_crop, 40)
	var fertilize_result: Dictionary = farm.fertilize(field, fertilize_cell, 0)
	_assert_eq(bool(fertilize_result.get("applied", false)), true, "施肥成功")
	var fertilize_plot: Dictionary = farm.get_plot_state(field, fertilize_cell)
	_assert_eq(bool(fertilize_plot.get("fertilized", false)), true, "施肥标记写入地块")
	_assert_eq(int(fertilize_plot.get("growth_bonus_shichen", 0)), 0, "施肥不改变默认生长加成")
	var second_fertilize: Dictionary = farm.fertilize(field, fertilize_cell, 0)
	_assert_eq(bool(second_fertilize.get("applied", false)), false, "同一株不能重复施肥")
	_assert_eq(
		StringName(second_fertilize.get("reason", &"")), &"already_fertilized", "重复施肥原因"
	)
	var water_after_fertilize: Dictionary = farm.water(field, fertilize_cell, 1)
	_assert_eq(bool(water_after_fertilize.get("applied", false)), true, "施肥后仍可浇水")
	_assert_eq(
		FarmSystem.get_plot_quality(farm.get_plot_state(field, fertilize_cell)), 2,
		"浇水 + 施肥的品质为 2"
	)
	var combined_changes: Array[Dictionary] = farm.update(41)
	_assert_eq(combined_changes.size(), 1, "浇水 + 施肥后阶段推进")

	# 照料状态可导出 / 导入（存档字段）
	var exported_plots: Array[Dictionary] = farm.export_plots()
	var restored_farm := FarmSystem.new()
	restored_farm.import_plots(exported_plots, Callable(ConfigDB, "get_crop"))
	var restored_plot: Dictionary = restored_farm.get_plot_state(field, fertilize_cell)
	_assert_eq(bool(restored_plot.get("watered", false)), true, "恢复后的浇水标记")
	_assert_eq(bool(restored_plot.get("fertilized", false)), true, "恢复后的施肥标记")
	_assert_eq(int(restored_plot.get("growth_bonus_shichen", 0)), 1, "恢复后的生长加成")
	var restored_harvest: Dictionary = restored_farm.harvest(field, fertilize_cell, 43)
	_assert_eq(int(restored_harvest.get("quality", 0)), 2, "恢复后收获品质为 2")

	# 空格子不能浇水 / 施肥
	var empty_care: Vector2i = Vector2i(9, 9)
	_assert_eq(
		bool(farm.water(field, empty_care, 1).get("applied", false)), false,
		"空格子不能浇水"
	)
	_assert_eq(
		bool(farm.fertilize(field, empty_care, 0).get("applied", false)), false,
		"空格子不能施肥"
	)

	# 品质对收获量的计算（GameManager 用它发放奖励）
	_assert_eq(FarmSystem.get_harvest_amount(spirit_crop, 0, 1), 2, "凡品收获为基础数量")
	_assert_eq(FarmSystem.get_harvest_amount(spirit_crop, 1, 1), 3, "良品多收获 1 份")
	_assert_eq(FarmSystem.get_harvest_amount(spirit_crop, 2, 1), 4, "上品多收获 2 份")
	_assert_eq(FarmSystem.get_harvest_amount(spirit_crop, 2, 2), 6, "每品质加成可调")

	_finish()

func _finish() -> void:
	if _failed:
		print("FARM_SYSTEM_TEST_FAILED")
		get_tree().quit(1)
		return
	print("FARM_SYSTEM_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_failed = true
		push_error("FarmSystemTest：%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])
