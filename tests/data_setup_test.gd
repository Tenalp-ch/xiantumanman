extends Node
## 调参 / 新游戏模板自检：资源存在、字段合理，并与 ConfigDB 中的物品 / 房间 / 作物对应。
## 运行方式：
## godot --headless --path . res://tests/data_setup_test.tscn

var _failed: bool = false

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	var tuning_from_disk: BalanceTuning = load("res://data/tuning/balance_tuning.tres") as BalanceTuning
	var template_from_disk: NewGameTemplate = load("res://data/templates/new_game_template.tres") as NewGameTemplate
	_assert_eq(tuning_from_disk != null, true, "数值调参资源存在")
	_assert_eq(template_from_disk != null, true, "新游戏模板资源存在")
	if tuning_from_disk != null:
		_assert_eq(tuning_from_disk.meditation_skip_shichen, 6, "默认打坐快进 6 个时辰")
		_assert_eq(tuning_from_disk.starting_seeds_per_crop, 4, "兜底初始种子为 4")
		_assert_eq(tuning_from_disk.water_growth_bonus_shichen, 1, "默认浇水推进 1 个时辰")
		_assert_eq(tuning_from_disk.quality_harvest_bonus_per_tier, 1, "品质每级增加 1 份收获")
	var tuning_used: BalanceTuning = GameManager.get_balance_tuning()
	var template_used: NewGameTemplate = GameManager.get_new_game_template()
	_assert_eq(tuning_used != null, true, "GameManager 已读取调参资源")
	_assert_eq(template_used != null, true, "GameManager 已读取新游戏模板")
	if tuning_used != null:
		_assert_eq(tuning_used.meditation_skip_shichen > 0, true, "打坐快进时辰数为正")
	if template_used != null:
		_assert_eq(template_used.room_id != &"", true, "模板指定了初始房间")
		_assert_eq(ConfigDB.get_room(template_used.room_id) != null, true, "模板初始房间存在于 ConfigDB")
		_assert_eq(template_used.inventory_counts.is_empty(), false, "模板包含初始物品")
		_assert_eq(
			ConfigDB.get_crop_by_seed(template_used.selected_seed_id) != null, true,
			"模板默认选中有效种子"
		)
		for item_key in template_used.inventory_counts.keys():
			var item_id: StringName = StringName(item_key)
			var count: int = int(template_used.inventory_counts[item_key])
			_assert_eq(ConfigDB.get_item(item_id) != null, true, "模板物品存在：%s" % item_id)
			_assert_eq(count > 0, true, "模板物品数量为正：%s" % item_id)
		_assert_eq(
			int(template_used.inventory_counts.get(GameConstants.ITEM_SPIRIT_FERTILIZER, 0)) > 0,
			true, "模板包含灵肥"
		)
		# 当前所有作物的种子都应由模板提供初始数量。
		for crop in ConfigDB.get_all_crops():
			if crop == null:
				continue
			_assert_eq(
				int(template_used.inventory_counts.get(crop.seed_item_id, 0)) > 0, true,
				"模板包含作物种子：%s" % crop.seed_item_id
			)
			_assert_eq(
				ConfigDB.get_item(crop.harvest_item_id) != null, true,
				"作物收获物配置存在：%s" % crop.harvest_item_id
			)
	_finish()

func _finish() -> void:
	if _failed:
		print("DATA_SETUP_TEST_FAILED")
		get_tree().quit(1)
		return
	print("DATA_SETUP_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("DataSetupTest：" + message)
