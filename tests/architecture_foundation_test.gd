extends Node
## 架构基础自检：工具函数 + ConfigDB 全部数据库。
## 运行方式：
## godot --headless --path . res://tests/architecture_foundation_test.tscn

var _failed: bool = false

func _ready() -> void:
	_test_math_utils()
	_test_collection_utils()
	_test_grid_utils()
	_test_config_db()
	_finish()

func _test_math_utils() -> void:
	_assert_eq(MathUtils.clamp01(0.5), 0.5, "clamp01 保留区间内数值")
	_assert_eq(MathUtils.clamp01(-1.0), 0.0, "clamp01 下限")
	_assert_eq(MathUtils.clamp01(2.0), 1.0, "clamp01 上限")
	_assert_eq(MathUtils.safe_divide(10.0, 2.0), 5.0, "safe_divide 正常除法")
	_assert_eq(MathUtils.safe_divide(10.0, 0.0, 99.0), 99.0, "safe_divide 分母为 0")
	_assert_eq(MathUtils.approach(0.0, 10.0, 3.0), 3.0, "approach 正向")
	_assert_eq(MathUtils.approach(10.0, 0.0, 3.0), 7.0, "approach 反向")
	_assert_eq(MathUtils.approach(9.0, 10.0, 3.0), 10.0, "approach 不越过目标")
	_assert_eq(MathUtils.approach(0.0, 10.0, -3.0), 3.0, "approach 负步长按绝对值处理")
	_assert_eq(MathUtils.percentage(25.0, 100.0), 0.25, "percentage 正常")
	_assert_eq(MathUtils.percentage(25.0, 0.0), 0.0, "percentage 上限为 0")
	_assert_eq(MathUtils.is_between_inclusive(5.0, 5.0, 10.0), true, "闭区间下限")
	_assert_eq(MathUtils.is_between_inclusive(11.0, 5.0, 10.0), false, "闭区间外")

func _test_collection_utils() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215
	_assert_eq(CollectionUtils.weighted_pick_index([0.0, 0.0, 0.0]), -1, "权重全为 0 返回 -1")
	_assert_eq(CollectionUtils.weighted_pick_index([0.0, 3.0, 0.0], rng), 1, "只有一个有效权重")
	for _i in range(50):
		var index: int = CollectionUtils.weighted_pick_index([1.0, 0.0, 2.0], rng)
		if index != 0 and index != 2:
			_fail("weighted_pick_index 选到了 0 权重项：%d" % index)
			return
	_assert_eq(CollectionUtils.pick_random_index(0), -1, "空集合随机下标为 -1")
	_assert_eq(CollectionUtils.pick_random_index(1, rng), 0, "单元素集合随机下标为 0")
	var original: Array = [1, 2, 3, 4, 5]
	var shuffled: Array = CollectionUtils.shuffle_copy(original, rng)
	_assert_eq(shuffled.size(), original.size(), "洗牌后数量不变")
	_assert_eq(original, [1, 2, 3, 4, 5], "洗牌不修改原数组")
	_assert_eq(CollectionUtils.unique([1, 2, 2, 3, 1]), [1, 2, 3], "unique 去重保序")
	_assert_eq(CollectionUtils.remove_nulls([1, null, 2, null]), [1, 2], "remove_nulls")

func _test_grid_utils() -> void:
	_assert_eq(GridUtils.world_to_cell(Vector2(15.9, 0.0), 16), Vector2i(0, 0), "世界坐标到格子")
	_assert_eq(GridUtils.world_to_cell(Vector2(16.0, 32.0), 16), Vector2i(1, 2), "格子边界")
	_assert_eq(GridUtils.world_to_cell(Vector2(-1.0, -1.0), 16), Vector2i(-1, -1), "负坐标取整")
	_assert_eq(GridUtils.cell_to_world_top_left(Vector2i(2, 3), 16), Vector2(32.0, 48.0), "格子左上角")
	_assert_eq(GridUtils.cell_to_world_center(Vector2i(2, 3), 16), Vector2(40.0, 56.0), "格子中心")
	_assert_eq(GridUtils.is_cell_inside(Vector2i(0, 0), Vector2i(2, 3)), true, "网格内")
	_assert_eq(GridUtils.is_cell_inside(Vector2i(2, 1), Vector2i(2, 3)), false, "网格右边界外")
	_assert_eq(GridUtils.clamp_cell(Vector2i(-1, 99), Vector2i(4, 5)), Vector2i(0, 4), "格子夹取")

func _test_config_db() -> void:
	var seed_item: ItemData = ConfigDB.get_item(&"spirit_grass_seed")
	var herb_item: ItemData = ConfigDB.get_item(&"spirit_grass")
	_assert_eq(seed_item != null, true, "ConfigDB 读取种子物品")
	_assert_eq(herb_item != null, true, "ConfigDB 读取材料物品")
	if seed_item != null:
		_assert_eq(seed_item.category, GameEnums.ItemCategory.SEED, "种子类别")
		_assert_eq(seed_item.sell_price, 1, "种子出售价")
	if herb_item != null:
		_assert_eq(herb_item.category, GameEnums.ItemCategory.MATERIAL, "材料类别")
		_assert_eq(herb_item.sell_price, 6, "灵草出售价")

	var crops: Array[CropData] = ConfigDB.get_all_crops()
	_assert_eq(crops.size() >= 2, true, "ConfigDB 作物数量")
	var spirit_crop: CropData = ConfigDB.get_crop(&"spirit_grass")
	_assert_eq(spirit_crop != null, true, "ConfigDB 读取灵草")
	_assert_eq(ConfigDB.get_crop_by_seed(&"spirit_grass_seed") == spirit_crop, true, "种子 → 作物索引")

	var enemy: EnemyData = ConfigDB.get_enemy(&"spirit_rabbit")
	_assert_eq(enemy != null, true, "ConfigDB 读取敌人")
	if enemy != null:
		_assert_eq(enemy.display_name, "灵兔", "敌人名称")
		_assert_eq(enemy.faction, GameEnums.Faction.ENEMY, "敌人阵营")
		_assert_eq(enemy.has_tag(&"beast"), true, "敌人标签")
		_assert_eq(enemy.stats != null, true, "敌人数值配置")
		if enemy.stats != null:
			_assert_eq(enemy.stats.max_health, 30.0, "敌人生命值")
			_assert_eq(enemy.stats.attack, 5.0, "敌人攻击力")
		_assert_eq(enemy.skill_ids.has(&"basic_strike"), true, "敌人技能列表")
		_assert_eq(ConfigDB.get_skill(&"basic_strike") != null, true, "ConfigDB 读取技能")

	var effect: EffectData = ConfigDB.get_effect(&"spirit_focus")
	_assert_eq(effect != null, true, "ConfigDB 读取效果")
	if effect != null:
		_assert_eq(effect.effect_type, GameEnums.EffectType.BUFF, "效果类型")
		_assert_eq(effect.stat_modifiers.has(&"attack"), true, "效果属性修正")
	_assert_eq(ConfigDB.get_skill(&"spirit_focus").effect_ids.has(&"spirit_focus"), true, "技能引用效果")

	var drop_table: DropTable = ConfigDB.get_drop_table(&"spirit_rabbit_drops")
	_assert_eq(drop_table != null, true, "ConfigDB 读取掉落表")
	if drop_table != null:
		_assert_eq(drop_table.entries.size(), 2, "掉落表条目数量")
		if drop_table.entries.size() >= 1:
			_assert_eq(drop_table.entries[0].item_id, &"spirit_grass_seed", "掉落物品 id")
			_assert_eq(drop_table.entries[0].weight, 1.0, "掉落权重")

	var dialogue: DialogueData = ConfigDB.get_dialogue(&"mentor_intro")
	_assert_eq(dialogue != null, true, "ConfigDB 读取对话")
	if dialogue != null:
		_assert_eq(dialogue.speaker_name, "大能元神", "对话说话人")
		_assert_eq(dialogue.lines.size(), 3, "对话行数")

	var quest: QuestData = ConfigDB.get_quest(&"gather_spirit_grass")
	_assert_eq(quest != null, true, "ConfigDB 读取任务")
	if quest != null:
		_assert_eq(quest.objectives.size(), 1, "任务目标数量")
		if quest.objectives.size() == 1:
			_assert_eq(quest.objectives[0].target_id, &"spirit_grass", "任务目标物品")
			_assert_eq(quest.objectives[0].required_amount, 2, "任务目标数量")
		_assert_eq(quest.reward_item_ids.size(), quest.reward_counts.size(), "任务奖励数组对齐")

	var room: RoomData = ConfigDB.get_room(&"courtyard")
	_assert_eq(room != null, true, "ConfigDB 读取房间")
	if room != null:
		_assert_eq(room.display_name, "洞天前庭", "房间名称")
		_assert_eq(ResourceLoader.exists(room.scene_path, "PackedScene"), true, "房间场景存在")

	_assert_eq(ConfigDB.get_item(&"not_exists"), null, "查询不存在的物品返回 null")

func _finish() -> void:
	if _failed:
		print("ARCHITECTURE_FOUNDATION_TEST_FAILED")
		get_tree().quit(1)
		return
	print("ARCHITECTURE_FOUNDATION_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("ArchitectureFoundationTest：" + message)
