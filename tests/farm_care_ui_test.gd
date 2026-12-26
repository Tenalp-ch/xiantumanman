extends Node
## 灵田照料面板自检：模式按钮、灵肥数量、反馈文字、语言切换与请求信号。
## 运行方式：
## godot --headless --path . res://tests/farm_care_ui_test.tscn

const SETTINGS_TEST_PATH: String = "user://test_settings_farm_care_ui.tres"

var _failed: bool = false
var _requested_modes: Array[int] = []

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	SettingsManager.settings_path = SETTINGS_TEST_PATH
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	SettingsManager.load_settings()
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_LANGUAGE, "zh_CN")
	await get_tree().process_frame

	SignalBus.farm_care_mode_requested.connect(_on_mode_requested)
	var hud: Control = load("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	await get_tree().process_frame
	var panel := hud.get_node_or_null("FarmCarePanel") as FarmCarePanel
	if panel == null:
		_fail("HUD 中找不到 FarmCarePanel")
		_finish()
		return
	var normal_button := panel.get_node_or_null("VBox/ModeRow/ModeNormal") as Button
	var water_button := panel.get_node_or_null("VBox/ModeRow/ModeWater") as Button
	var fertilize_button := panel.get_node_or_null("VBox/ModeRow/ModeFertilize") as Button
	var mode_hint := panel.get_node_or_null("VBox/ModeHintLabel") as Label
	var feedback_label := panel.get_node_or_null("VBox/FeedbackLabel") as Label
	_assert_eq(normal_button != null, true, "含常规按钮")
	_assert_eq(water_button != null, true, "含浇水按钮")
	_assert_eq(fertilize_button != null, true, "含施肥按钮")
	_assert_eq(mode_hint != null, true, "含模式提示标签")
	_assert_eq(feedback_label != null, true, "含反馈标签")
	if normal_button == null or water_button == null or fertilize_button == null \
			or mode_hint == null or feedback_label == null:
		_finish()
		return

	# 默认模式为常规；背包信号提供灵肥数量
	_assert_eq(normal_button.text, "▶ 常规", "默认选中常规模式")
	_assert_eq(water_button.text, "浇水", "浇水按钮文字")
	_assert_eq(fertilize_button.text, "施肥 ×0", "未收到背包时灵肥为 0")
	_assert_eq(mode_hint.text, "点击灵田：播种 / 收获", "常规模式提示")
	_assert_eq(feedback_label.text, "点击灵田开始照料。", "初始反馈")
	SignalBus.inventory_changed.emit([
		{"id": &"spirit_fertilizer", "count": 5, "data": ConfigDB.get_item(&"spirit_fertilizer")},
	], &"spirit_grass_seed")
	await get_tree().process_frame
	_assert_eq(fertilize_button.text, "施肥 ×5", "背包信号更新灵肥数量")

	# 模式切换广播 → 面板选中标记与提示更新
	SignalBus.farm_care_mode_changed.emit(GameEnums.FarmCareMode.WATER)
	await get_tree().process_frame
	_assert_eq(normal_button.text, "常规", "切到浇水后常规取消选中")
	_assert_eq(water_button.text, "▶ 浇水", "浇水按钮选中")
	_assert_eq(mode_hint.text, "点击灵田：浇水（每株一次）", "浇水模式提示")
	fertilize_button.pressed.emit()
	normal_button.pressed.emit()
	await get_tree().process_frame
	_assert_eq(_requested_modes.size(), 2, "按钮发出两次模式请求")
	if _requested_modes.size() >= 2:
		_assert_eq(_requested_modes[0], GameEnums.FarmCareMode.FERTILIZE, "施肥按钮请求")
		_assert_eq(_requested_modes[1], GameEnums.FarmCareMode.NORMAL, "常规按钮请求")

	SignalBus.farm_care_mode_changed.emit(GameEnums.FarmCareMode.FERTILIZE)
	await get_tree().process_frame
	_assert_eq(fertilize_button.text, "▶ 施肥 ×5", "施肥模式选中并显示数量")
	_assert_eq(mode_hint.text, "点击灵田：施肥（消耗灵肥）", "施肥模式提示")

	# 反馈文字：浇水、收获、缺灵肥、生长中
	SignalBus.farm_care_feedback.emit({
		"action": GameConstants.FARM_FEEDBACK_WATERED,
		"crop_id": &"golden_dew_grass",
		"quality": 1,
		"watered": true,
		"fertilized": false,
	})
	await get_tree().process_frame
	_assert_eq(feedback_label.text, "已浇水：金露草 · 良品", "浇水反馈文字")
	SignalBus.farm_care_feedback.emit({
		"action": GameConstants.FARM_FEEDBACK_HARVESTED,
		"crop_id": &"golden_dew_grass",
		"quality": 1,
		"amount": 3,
	})
	await get_tree().process_frame
	_assert_eq(feedback_label.text, "收获：金露草 ×3 · 良品", "收获反馈文字")
	SignalBus.farm_care_feedback.emit({"action": GameConstants.FARM_FEEDBACK_NO_FERTILIZER})
	await get_tree().process_frame
	_assert_eq(feedback_label.text, "灵肥不足。", "缺灵肥反馈")
	SignalBus.farm_care_feedback.emit({
		"action": GameConstants.FARM_FEEDBACK_GROWING,
		"crop_id": &"moonlight_lotus",
		"quality": 0,
	})
	await get_tree().process_frame
	_assert_eq(feedback_label.text, "生长中：月华莲 · 凡品", "生长中反馈")

	# 语言切换：按钮、模式提示与最近反馈都应重建为英文，再切回中文。
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_LANGUAGE, "en")
	await get_tree().process_frame
	_assert_eq(fertilize_button.text, "▶ Fertilize ×5", "英文施肥模式按钮")
	_assert_eq(mode_hint.text, "Click a field cell: fertilize (uses Spirit Fertilizer)", "英文模式提示")
	_assert_eq(feedback_label.text, "Growing: Moonlight Lotus · Common", "英文反馈文字")
	_assert_eq(normal_button.text, "Normal", "英文常规按钮")
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_LANGUAGE, "zh_CN")
	await get_tree().process_frame
	_assert_eq(feedback_label.text, "生长中：月华莲 · 凡品", "切回中文后的反馈文字")
	_assert_eq(mode_hint.text, "点击灵田：施肥（消耗灵肥）", "切回中文后的模式提示")

	SignalBus.farm_care_mode_requested.disconnect(_on_mode_requested)
	hud.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	_finish()

func _on_mode_requested(mode: int) -> void:
	_requested_modes.append(mode)

func _finish() -> void:
	if _failed:
		print("FARM_CARE_UI_TEST_FAILED")
		get_tree().quit(1)
		return
	print("FARM_CARE_UI_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("FarmCareUiTest：" + message)
