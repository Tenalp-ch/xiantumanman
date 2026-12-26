extends Node
## 十二时辰时间系统纯逻辑自检（开发自检使用，不参与游戏逻辑）。
## 运行方式：
## godot --headless --path . res://tests/time_system_test.tscn

var _failed: bool = false

func _ready() -> void:
	var time_system := TimeSystem.new()
	var events: Array = []
	time_system.time_changed.connect(
		func(day: int, shichen_index: int, day_phase: GameEnums.DayPhase) -> void:
			events.append({"day": day, "shichen": shichen_index, "phase": day_phase})
	)

	# 1. 初始状态：第 1 日卯时（黎明）
	time_system.start_new_game()
	_assert_eq(time_system.get_day(), 1, "初始日期")
	_assert_eq(time_system.get_shichen_index(), 0, "初始时辰序号")
	_assert_eq(time_system.get_total_shichen_count(), 0, "初始累计时辰数")
	_assert_eq(TimeSystem.get_shichen_name(0), "卯", "卯时名称")
	_assert_eq(time_system.get_day_phase(), GameEnums.DayPhase.DAWN, "初始昼夜阶段")

	# 2. 在同一时辰内推进 59 秒：不跨时辰，不应发信号
	time_system.advance(59.0)
	_assert_eq(events.size(), 0, "同一时辰内不应发时间变化信号")
	_assert_eq(time_system.get_shichen_index(), 0, "59 秒后仍在卯时")

	# 3. 再推进 1.5 秒：跨入辰时（序号 1，白昼）
	time_system.advance(1.5)
	_assert_eq(events.size(), 1, "跨入辰时应发一次信号")
	_assert_eq(events[0]["shichen"], 1, "辰时序号")
	_assert_eq(events[0]["phase"], GameEnums.DayPhase.DAY, "辰时为白昼")

	# 4. 从辰时（约 0.5 秒处）再走 300 秒 → 到达酉时（序号 6，黄昏）
	time_system.advance(300.0)
	_assert_eq(time_system.get_shichen_index(), 6, "酉时序号")
	_assert_eq(time_system.get_day_phase(), GameEnums.DayPhase.DUSK, "酉时为黄昏")

	# 5. 再走 60 秒 → 戌时（序号 7，夜晚）
	time_system.advance(60.0)
	_assert_eq(time_system.get_shichen_index(), 7, "戌时序号")
	_assert_eq(time_system.get_day_phase(), GameEnums.DayPhase.NIGHT, "戌时为夜晚")

	# 6. 再走 299.5 秒：总时间正好到 720 秒 → 第 2 日卯时（黎明）
	time_system.advance(299.5)
	_assert_eq(time_system.get_day(), 2, "跨日后应为第 2 日")
	_assert_eq(time_system.get_shichen_index(), 0, "跨日后应回到卯时")
	_assert_eq(time_system.get_day_phase(), GameEnums.DayPhase.DAWN, "跨日后应为黎明")
	_assert_eq(time_system.get_total_shichen_count(), 12, "跨日后累计时辰数")

	# 7. 打坐快进：从卯时快进 6 个时辰 → 酉时（黄昏），只应广播一次
	var skip_system := TimeSystem.new()
	var skip_events: Array = []
	skip_system.time_changed.connect(
		func(day: int, shichen_index: int, day_phase: GameEnums.DayPhase) -> void:
			skip_events.append({"day": day, "shichen": shichen_index, "phase": day_phase})
	)
	skip_system.start_new_game()
	skip_system.skip_shichen(6)
	_assert_eq(skip_system.get_day(), 1, "打坐 6 时辰后仍在第 1 日")
	_assert_eq(skip_system.get_shichen_index(), 6, "打坐 6 时辰后应为酉时")
	_assert_eq(skip_system.get_day_phase(), GameEnums.DayPhase.DUSK, "打坐 6 时辰后应为黄昏")
	_assert_eq(skip_system.get_total_shichen_count(), 6, "打坐 6 时辰后累计时辰数")
	_assert_eq(skip_events.size(), 1, "一次打坐只应广播一次时间变化")

	# 8. 再快进 6 个时辰 → 跨日回到第 2 日卯时（黎明）
	skip_system.skip_shichen(6)
	_assert_eq(skip_system.get_day(), 2, "两次打坐共 12 时辰后应到第 2 日")
	_assert_eq(skip_system.get_shichen_index(), 0, "两次打坐后应回到卯时")
	_assert_eq(skip_system.get_day_phase(), GameEnums.DayPhase.DAWN, "跨日后应为黎明")
	_assert_eq(skip_system.get_total_shichen_count(), 12, "两次打坐后累计时辰数")
	_assert_eq(skip_events.size(), 2, "两次打坐应广播两次时间变化")

	if _failed:
		print("TIME_SYSTEM_TEST_FAILED")
		get_tree().quit(1)
		return

	print("TIME_SYSTEM_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_failed = true
		push_error("TimeSystemTest：%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])
