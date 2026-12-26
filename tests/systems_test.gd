extends Node
## 纯逻辑系统自检：数值、伤害、掉落、任务、对话。
## 运行方式：
## godot --headless --path . res://tests/systems_test.tscn

var _failed: bool = false

var _stats_changed_count: int = 0
var _damage_resolved_count: int = 0
var _heal_resolved_count: int = 0
var _last_resolved_damage: Dictionary = {}

var _quest_started_count: int = 0
var _quest_progress_count: int = 0
var _quest_completed_count: int = 0
var _quest_restored_count: int = 0

var _dialogue_started_ids: Array[StringName] = []
var _dialogue_finished_ids: Array[StringName] = []
var _dialogue_line_changes: int = 0
var _last_dialogue_line: String = ""
var _dialogue_lookup_table: Dictionary = {}

func _ready() -> void:
	_test_stat_system()
	_test_damage_system()
	_test_loot_system()
	_test_quest_system()
	_test_dialogue_system()
	_finish()

func _test_stat_system() -> void:
	_stats_changed_count = 0
	var stat_system := StatSystem.new()
	stat_system.stats_changed.connect(_on_stats_changed)
	var base := StatBlock.new()
	base.max_health = 100.0
	base.attack = 10.0
	base.defense = 5.0
	base.move_speed = 100.0
	base.crit_chance = 0.1
	base.crit_multiplier = 2.0
	stat_system.set_base_stats(base)
	_assert_approx(stat_system.get_stat(&"attack"), 10.0, "基础攻击")
	_assert_approx(stat_system.get_stat(&"max_health"), 100.0, "基础生命")
	_assert_eq(_stats_changed_count, 1, "设置基础数值后发出信号")

	stat_system.add_modifier(&"buff", {&"attack": 0.1, "defense": 0.2, &"max_health": -0.1})
	_assert_approx(stat_system.get_stat(&"attack"), 11.0, "攻击比例修正")
	_assert_approx(stat_system.get_stat(&"defense"), 6.0, "防御比例修正（字符串键）")
	_assert_approx(stat_system.get_stat(&"max_health"), 90.0, "生命比例修正")
	_assert_eq(_stats_changed_count, 2, "添加修正后重算并发出信号")
	_assert_eq(stat_system.has_modifier(&"buff"), true, "已添加修正")

	stat_system.add_modifier(&"buff", {&"attack": 0.2})
	_assert_approx(stat_system.get_stat(&"attack"), 12.0, "同来源覆盖修正")
	_assert_approx(stat_system.get_stat(&"defense"), 5.0, "覆盖修正后旧防御加成消失")
	stat_system.remove_modifier(&"buff")
	_assert_approx(stat_system.get_stat(&"attack"), 10.0, "移除修正后恢复基础攻击")
	_assert_eq(stat_system.has_modifier(&"buff"), false, "修正已移除")
	_assert_eq(stat_system.get_stat(&"nonexistent"), 0.0, "未知属性返回 0")

func _test_damage_system() -> void:
	_damage_resolved_count = 0
	_heal_resolved_count = 0
	var damage_system := DamageSystem.new()
	damage_system.damage_resolved.connect(_on_damage_resolved)
	damage_system.heal_resolved.connect(_on_heal_resolved)

	var attacker := StatBlock.new()
	attacker.attack = 10.0
	attacker.crit_chance = 0.0
	attacker.crit_multiplier = 2.0
	var defender := StatBlock.new()
	defender.defense = 10.0
	var skill := SkillData.new()
	skill.id = &"test_skill"
	skill.damage = 5.0
	skill.attack_scale = 1.0
	skill.damage_type = GameEnums.DamageType.PHYSICAL

	var normal_result: Dictionary = damage_system.calculate_damage(attacker, defender, skill)
	_assert_approx(float(normal_result["raw_damage"]), 15.0, "原始伤害 = 技能伤害 + 攻击力")
	_assert_approx(float(normal_result["final_damage"]), 15.0 * 100.0 / 110.0, "防御减伤公式")
	_assert_eq(bool(normal_result["critical"]), false, "暴击率为 0 时不暴击")

	attacker.crit_chance = 1.0
	attacker.crit_multiplier = 2.0
	defender.defense = 0.0
	var crit_result: Dictionary = damage_system.resolve_damage(attacker, defender, skill)
	_assert_eq(bool(crit_result["critical"]), true, "暴击率 100% 时暴击")
	_assert_approx(float(crit_result["final_damage"]), 30.0, "暴击倍率生效")
	_assert_eq(_damage_resolved_count, 1, "resolve_damage 发出信号")

	attacker.crit_chance = 0.0
	skill.damage_type = GameEnums.DamageType.TRUE
	defender.defense = 1000.0
	var true_result: Dictionary = damage_system.calculate_damage(attacker, defender, skill)
	_assert_approx(float(true_result["final_damage"]), 15.0, "真实伤害无视防御")
	_assert_approx(float(true_result["defense_mitigation"]), 1.0, "真实伤害减伤系数为 1")

	var heal_value: float = damage_system.resolve_heal(-5.0)
	_assert_approx(heal_value, 0.0, "负数治疗按 0 处理")
	_assert_eq(_heal_resolved_count, 1, "resolve_heal 发出信号")

func _test_loot_system() -> void:
	var loot_system := LootSystem.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215

	var entry_grass := DropEntry.new()
	entry_grass.item_id = &"spirit_grass"
	entry_grass.weight = 1.0
	entry_grass.min_amount = 2
	entry_grass.max_amount = 2
	var single_table := DropTable.new()
	single_table.id = &"test_single"
	single_table.min_rolls = 1
	single_table.max_rolls = 1
	single_table.entries = [entry_grass]
	var single_result: Dictionary = loot_system.roll_drops(single_table, rng)
	_assert_eq(int(single_result.get(&"spirit_grass", 0)), 2, "单条目掉落数量")

	var entry_zero := DropEntry.new()
	entry_zero.item_id = &"clear_heart_grass"
	entry_zero.weight = 0.0
	var zero_table := DropTable.new()
	zero_table.min_rolls = 1
	zero_table.max_rolls = 1
	zero_table.entries = [entry_zero]
	_assert_eq(loot_system.roll_drops(zero_table, rng).is_empty(), true, "权重全为 0 不掉落")

	var entry_other := DropEntry.new()
	entry_other.item_id = &"spirit_grass_seed"
	entry_other.weight = 0.0
	var accumulation_table := DropTable.new()
	accumulation_table.min_rolls = 2
	accumulation_table.max_rolls = 2
	accumulation_table.entries = [entry_grass, entry_other]
	var accumulation_result: Dictionary = loot_system.roll_drops(accumulation_table, rng)
	_assert_eq(int(accumulation_result.get(&"spirit_grass", 0)), 4, "多次抽取同一物品会累加")
	_assert_eq(accumulation_result.has(&"spirit_grass_seed"), false, "0 权重条目不会被抽中")
	_assert_eq(loot_system.roll_drops(null, rng).is_empty(), true, "空掉落表返回空结果")

func _test_quest_system() -> void:
	_quest_started_count = 0
	_quest_progress_count = 0
	_quest_completed_count = 0
	_quest_restored_count = 0
	var quest_system := QuestSystem.new()
	quest_system.quest_started.connect(_on_quest_started)
	quest_system.quest_progress_changed.connect(_on_quest_progress_changed)
	quest_system.quest_completed.connect(_on_quest_completed)
	quest_system.restored.connect(_on_quest_restored)
	var quest: QuestData = ConfigDB.get_quest(&"gather_spirit_grass")
	if quest == null:
		_fail("缺少示例任务 gather_spirit_grass")
		return
	_assert_eq(quest_system.start_quest(quest), true, "开始任务")
	_assert_eq(quest_system.is_active(quest.id), true, "任务进行中")
	_assert_eq(_quest_started_count, 1, "任务开始信号")
	_assert_eq(quest_system.start_quest(quest), false, "不能重复开始同一任务")
	_assert_eq(quest_system.advance_objective(quest.id, &"collect_spirit_grass", 1), true, "推进任务目标")
	_assert_approx(float(quest_system.get_objective_progress(quest.id, &"collect_spirit_grass")), 1.0, "任务目标进度")
	_assert_eq(_quest_progress_count, 1, "任务进度信号")
	_assert_eq(quest_system.is_active(quest.id), true, "目标未完成时任务仍进行中")
	_assert_eq(quest_system.advance_objective(quest.id, &"collect_spirit_grass", 1), true, "完成最后一个目标")
	_assert_eq(quest_system.is_completed(quest.id), true, "任务自动完成")
	_assert_eq(_quest_completed_count, 1, "任务完成信号")
	_assert_eq(quest_system.advance_objective(quest.id, &"collect_spirit_grass", 1), false, "完成后不能再推进")

	var exported: Dictionary = quest_system.export_state()
	_assert_eq(exported.has(quest.id), true, "导出任务状态")
	var restored_system := QuestSystem.new()
	restored_system.restored.connect(_on_quest_restored)
	restored_system.import_state(exported, Callable(self, "_resolve_quest_data"))
	_assert_eq(restored_system.is_completed(quest.id), true, "导入后任务状态恢复")
	_assert_eq(restored_system.get_objective_progress(quest.id, &"collect_spirit_grass"), 2, "导入后目标进度恢复")
	_assert_eq(_quest_restored_count, 1, "任务恢复信号")
	_assert_eq(restored_system.get_quest_status(&"missing_quest"), GameEnums.QuestStatus.NOT_STARTED, "未知任务状态")

func _test_dialogue_system() -> void:
	var dialogue_system := DialogueSystem.new()
	dialogue_system.dialogue_started.connect(_on_dialogue_started)
	dialogue_system.dialogue_finished.connect(_on_dialogue_finished)
	dialogue_system.line_changed.connect(_on_dialogue_line_changed)

	var dialogue_a := DialogueData.new()
	dialogue_a.id = &"test_a"
	dialogue_a.speaker_name = "测试者"
	dialogue_a.lines = ["第一句", "第二句"]
	dialogue_a.next_dialogue_id = &"test_b"
	var dialogue_b := DialogueData.new()
	dialogue_b.id = &"test_b"
	dialogue_b.speaker_name = "测试者"
	dialogue_b.lines = ["第三句"]
	_dialogue_lookup_table = {&"test_a": dialogue_a, &"test_b": dialogue_b}
	dialogue_system.set_dialogue_lookup(Callable(self, "_resolve_test_dialogue"))

	_dialogue_started_ids.clear()
	_dialogue_finished_ids.clear()
	_dialogue_line_changes = 0
	_assert_eq(dialogue_system.start_dialogue(dialogue_a), true, "开始对话")
	_assert_eq(dialogue_system.get_current_line_text(), "第一句", "第一句")
	_assert_eq(dialogue_system.get_current_speaker_name(), "测试者", "说话人")
	_assert_eq(dialogue_system.get_current_line_index(), 0, "第一句下标")
	_assert_eq(_dialogue_started_ids, [&"test_a"], "对话开始信号")
	_assert_eq(dialogue_system.advance(), true, "推进到第二句")
	_assert_eq(dialogue_system.get_current_line_text(), "第二句", "第二句")
	_assert_eq(dialogue_system.get_current_line_index(), 1, "第二句下标")
	_assert_eq(_dialogue_line_changes, 2, "行变化信号次数")
	_assert_eq(dialogue_system.advance(), true, "最后一句后自动接续下一段")
	_assert_eq(dialogue_system.get_current_dialogue_id(), &"test_b", "接续到第二段对话")
	_assert_eq(dialogue_system.get_current_line_text(), "第三句", "第二段第一句")
	_assert_eq(_dialogue_finished_ids, [&"test_a"], "第一段结束信号")
	_assert_eq(_dialogue_started_ids, [&"test_a", &"test_b"], "第二段开始信号")
	_assert_eq(dialogue_system.advance(), false, "全部对话结束")
	_assert_eq(dialogue_system.is_active(), false, "结束后不再有对话")
	_assert_eq(_dialogue_finished_ids, [&"test_a", &"test_b"], "第二段结束信号")

	var empty_dialogue := DialogueData.new()
	empty_dialogue.id = &"empty"
	_assert_eq(dialogue_system.start_dialogue(empty_dialogue), false, "没有台词的对话不能开始")

func _resolve_quest_data(quest_id: StringName) -> QuestData:
	return ConfigDB.get_quest(quest_id)

func _resolve_test_dialogue(dialogue_id: StringName) -> DialogueData:
	return _dialogue_lookup_table.get(dialogue_id) as DialogueData

func _on_stats_changed(_final_stats: StatBlock) -> void:
	_stats_changed_count += 1

func _on_damage_resolved(result: Dictionary) -> void:
	_damage_resolved_count += 1
	_last_resolved_damage = result

func _on_heal_resolved(_amount: float) -> void:
	_heal_resolved_count += 1

func _on_quest_started(_quest_id: StringName) -> void:
	_quest_started_count += 1

func _on_quest_progress_changed(_quest_id: StringName, _objective_id: StringName, _progress: int, _required: int) -> void:
	_quest_progress_count += 1

func _on_quest_completed(_quest_id: StringName) -> void:
	_quest_completed_count += 1

func _on_quest_restored() -> void:
	_quest_restored_count += 1

func _on_dialogue_started(dialogue_id: StringName) -> void:
	_dialogue_started_ids.append(dialogue_id)

func _on_dialogue_finished(dialogue_id: StringName) -> void:
	_dialogue_finished_ids.append(dialogue_id)

func _on_dialogue_line_changed(_speaker: String, line: String, _index: int, _count: int) -> void:
	_dialogue_line_changes += 1
	_last_dialogue_line = line

func _finish() -> void:
	if _failed:
		print("SYSTEMS_TEST_FAILED")
		get_tree().quit(1)
		return
	print("SYSTEMS_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _assert_approx(actual: float, expected: float, label: String, tolerance: float = 0.0001) -> void:
	if absf(actual - expected) > tolerance:
		_fail("%s 失败（期望≈%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("SystemsTest：" + message)
