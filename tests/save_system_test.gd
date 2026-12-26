extends Node
## 存档系统自检：系统快照、SaveManager 文件读写、自动 / 手动槽位、继续游戏用的最近存档。
## 使用独立测试存档目录，避免污染真实存档。
## 运行方式：
## godot --headless --path . res://tests/save_system_test.tscn

const TEST_SAVE_ROOT: String = "user://test_saves_save_system"

var _failed: bool = false

func _ready() -> void:
	SaveManager.save_root = TEST_SAVE_ROOT
	SaveManager.delete_all_slots()
	_test_time_snapshot()
	_test_inventory_snapshot()
	_test_farm_snapshot()
	_test_save_manager()
	SaveManager.delete_all_slots()
	_finish()

func _test_time_snapshot() -> void:
	var time_system := TimeSystem.new()
	time_system.start_new_game()
	var advance_seconds: float = TimeSystem.SECONDS_PER_DAY + 3.0 * TimeSystem.SECONDS_PER_SHICHEN + 12.5
	time_system.advance(advance_seconds)
	_assert_eq(time_system.get_day(), 2, "时间推进后的日期")
	_assert_eq(time_system.get_shichen_index(), 3, "时间推进后的时辰")
	_assert_eq(time_system.get_total_shichen_count(), 15, "时间推进后的累计时辰")
	var elapsed: float = time_system.get_elapsed_seconds()
	_assert_approx(elapsed, advance_seconds, "累计时间")

	var restored := TimeSystem.new()
	restored.restore_elapsed_seconds(elapsed)
	_assert_eq(restored.get_day(), 2, "恢复后的日期")
	_assert_eq(restored.get_shichen_index(), 3, "恢复后的时辰")
	_assert_eq(restored.get_day_phase(), GameEnums.DayPhase.DAY, "恢复后的昼夜阶段")
	_assert_approx(restored.get_time_in_day(), 3.0 * TimeSystem.SECONDS_PER_SHICHEN + 12.5, "恢复后当天时间")
	_assert_approx(restored.get_elapsed_seconds(), elapsed, "恢复后的累计时间")
	_assert_eq(restored.get_total_shichen_count(), 15, "恢复后的累计时辰")

func _test_inventory_snapshot() -> void:
	var inventory := InventorySystem.new()
	inventory.add_item(&"spirit_grass_seed", 4)
	inventory.add_item(&"clear_heart_grass_seed", 1)
	inventory.remove_item(&"clear_heart_grass_seed", 1)
	inventory.add_item(&"spirit_grass", 2)
	inventory.set_selected_seed(&"spirit_grass_seed")
	var state: Dictionary = inventory.export_state()

	var restored := InventorySystem.new()
	restored.import_state(state)
	_assert_eq(restored.get_count(&"spirit_grass_seed"), 4, "背包恢复种子数量")
	_assert_eq(restored.get_count(&"spirit_grass"), 2, "背包恢复材料数量")
	_assert_eq(restored.get_count(&"clear_heart_grass_seed"), 0, "背包恢复数量为 0 的条目")
	_assert_eq(restored.get_all_counts().has(&"clear_heart_grass_seed"), true, "数量为 0 的物品条目被保留")
	_assert_eq(restored.get_selected_seed(), &"spirit_grass_seed", "背包恢复选中的种子")

func _test_farm_snapshot() -> void:
	var spirit_crop: CropData = ConfigDB.get_crop(&"spirit_grass")
	var clear_crop: CropData = ConfigDB.get_crop(&"clear_heart_grass")
	if spirit_crop == null or clear_crop == null:
		_fail("缺少示例作物配置")
		return
	var farm := FarmSystem.new()
	farm.plant(&"courtyard", Vector2i(5, 5), spirit_crop, 3)
	farm.plant(&"courtyard", Vector2i(6, 5), clear_crop, 2)
	farm.update(4)
	var plots: Array[Dictionary] = farm.export_plots()
	_assert_eq(plots.size(), 2, "灵田导出地块数量")

	var restored := FarmSystem.new()
	restored.import_plots(plots, Callable(ConfigDB, "get_crop"))
	var first_plot: Dictionary = restored.get_plot_state(&"courtyard", Vector2i(5, 5))
	var second_plot: Dictionary = restored.get_plot_state(&"courtyard", Vector2i(6, 5))
	_assert_eq(first_plot.is_empty(), false, "恢复灵草地块")
	_assert_eq(second_plot.is_empty(), false, "恢复清心草地块")
	if not first_plot.is_empty():
		_assert_eq((first_plot["crop"] as CropData).id, &"spirit_grass", "恢复地块的作物种类")
		_assert_eq(int(first_plot["planted_at_shichen"]), 3, "恢复地块的播种时辰")
	var visuals: Array[Dictionary] = restored.get_plot_visuals(4)
	_assert_eq(visuals.size(), 2, "恢复后的作物显示数据数量")
	restored.update(4)
	_assert_eq(restored.get_plot_state(&"courtyard", Vector2i(5, 5)).is_empty(), false, "恢复后作物仍在田里")

func _test_save_manager() -> void:
	_assert_eq(SaveManager.has_any_save(), false, "测试目录初始没有存档")

	var auto_data := _make_sample_save(&"auto_room", &"default")
	_assert_eq(SaveManager.save_auto(auto_data), true, "保存自动存档")
	_assert_eq(SaveManager.has_any_save(), true, "存在自动存档后 has_any_save")
	_assert_eq(SaveManager.has_slot(SaveManager.AUTO_SLOT_ID), true, "自动槽位文件存在")
	_assert_eq(FileAccess.file_exists(SaveManager.get_slot_path(SaveManager.AUTO_SLOT_ID)), true, "自动存档文件路径")

	var loaded_auto: SaveData = SaveManager.load_slot(SaveManager.AUTO_SLOT_ID)
	if loaded_auto == null:
		_fail("无法读回自动存档")
		return
	_assert_eq(loaded_auto.version, SaveManager.CURRENT_SAVE_VERSION, "存档版本")
	_assert_eq(loaded_auto.room_id, &"auto_room", "存档房间 id")
	_assert_eq(loaded_auto.spawn_id, &"default", "存档出生点 id")
	_assert_approx(loaded_auto.elapsed_seconds, 912.5, "存档累计时间")
	_assert_eq(loaded_auto.selected_seed_id, &"spirit_grass_seed", "存档选中种子")
	_assert_eq(int(loaded_auto.inventory_counts.get(&"spirit_grass_seed", 0)), 5, "存档背包物品数量")
	_assert_eq(loaded_auto.farm_plots.size(), 1, "存档地块数量")
	if loaded_auto.farm_plots.size() > 0:
		_assert_eq(loaded_auto.farm_plots[0].get("crop_id", ""), "spirit_grass", "存档地块作物 id")
		_assert_eq(typeof(loaded_auto.farm_plots[0].get("cell", null)), TYPE_VECTOR2I, "存档地块坐标类型")
	_assert_eq(loaded_auto.flags.get("intro_seen", false), true, "存档标记数据")

	# 等待几毫秒，确保手动存档的时间戳严格晚于自动存档。
	OS.delay_msec(5)
	var manual_data := _make_sample_save(&"manual_room", &"spawn_b")
	_assert_eq(SaveManager.save_manual(2, manual_data), true, "保存手动槽位 2")
	_assert_eq(SaveManager.load_slot(2) != null, true, "手动槽位可读取")
	_assert_eq(SaveManager.get_latest_slot_id(), 2, "最近存档应指向最后保存的手动槽")
	var latest: SaveData = SaveManager.load_latest()
	_assert_eq(latest != null, true, "load_latest 返回存档")
	if latest != null:
		_assert_eq(latest.room_id, &"manual_room", "load_latest 读取的是最近存档")
	_assert_eq(SaveManager.load_slot(3), null, "未保存的槽位返回 null")

	_assert_eq(SaveManager.delete_slot(2), true, "删除手动槽位")
	_assert_eq(SaveManager.has_slot(2), false, "删除后槽位不存在")
	_assert_eq(SaveManager.get_latest_slot_id(), SaveManager.AUTO_SLOT_ID, "删除手动槽后最近存档回退到自动槽")

	SaveManager.delete_all_slots()
	_assert_eq(SaveManager.has_any_save(), false, "清空后没有任何存档")

func _make_sample_save(room_id: StringName, spawn_id: StringName) -> SaveData:
	var data := SaveData.new()
	data.elapsed_seconds = 912.5
	data.room_id = room_id
	data.spawn_id = spawn_id
	data.inventory_counts = {
		&"spirit_grass_seed": 5,
		&"spirit_grass": 2,
	}
	data.selected_seed_id = &"spirit_grass_seed"
	data.farm_plots = [{
		"field_id": "courtyard",
		"cell": Vector2i(5, 5),
		"crop_id": "spirit_grass",
		"planted_at": 3,
		"stage": 1,
	}]
	data.flags = {"intro_seen": true}
	return data

func _finish() -> void:
	if _failed:
		print("SAVE_SYSTEM_TEST_FAILED")
		get_tree().quit(1)
		return
	print("SAVE_SYSTEM_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _assert_approx(actual: float, expected: float, label: String, tolerance: float = 0.0001) -> void:
	if absf(actual - expected) > tolerance:
		_fail("%s 失败（期望≈%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("SaveSystemTest：" + message)
