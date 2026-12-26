extends Node
## 本地化自检：中英文切换、静态 / 动态界面刷新、数据翻译与翻译覆盖率。
## 运行方式：
## godot --headless --path . res://tests/localization_test.tscn

const SETTINGS_TEST_PATH: String = "user://test_settings_localization.tres"

var _failed: bool = false

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	SettingsManager.settings_path = SETTINGS_TEST_PATH
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	SettingsManager.load_settings()
	_assert_eq(Localization.get_language(), "zh_CN", "测试初始语言为简体中文")

	# 静态控件：节点加入场景树时登记源文本，切换语言后自动刷新。
	var static_label := Label.new()
	static_label.text = "设置"
	add_child(static_label)
	await get_tree().process_frame
	_assert_eq(static_label.text, "设置", "中文模式静态文字保持中文")
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_LANGUAGE, "en")
	await get_tree().process_frame
	_assert_eq(SettingsManager.get_settings().language, "en", "设置管理器保存英文")
	_assert_eq(Localization.get_language(), "en", "Localization 切入英文")
	_assert_eq(static_label.text, "Settings", "已存在控件切换为英文")

	var new_label := Label.new()
	new_label.text = "开始新游戏"
	add_child(new_label)
	await get_tree().process_frame
	_assert_eq(new_label.text, "Start New Game", "英文模式下新加入控件自动翻译")
	_assert_eq(Localization.t("灵草"), "Spirit Grass", "配置数据文本翻译")
	_assert_eq(
		Localization.t("第 %d 日 · %s时 · %s"), "Day %d · %s Hour · %s",
		"时间格式模板翻译"
	)
	var herb_data: ItemData = ConfigDB.get_item(&"spirit_grass")
	if herb_data != null:
		_assert_eq(herb_data.display_name, "灵草", "配置数据本身保持中文源文本")

	# HUD 动态文字：时间、对话、背包按钮在语言切换时都应刷新。
	var hud: Control = load("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	await get_tree().process_frame
	var time_label := hud.get_node_or_null("TopBarMargin/TopBar/TimePanel/TimeLabel") as Label
	if time_label == null:
		_fail("HUD 中找不到时间标签")
	else:
		SignalBus.time_changed.emit(2, 1, GameEnums.DayPhase.DAY)
		await get_tree().process_frame
		_assert_eq(time_label.text, "Day 2 · Chen Hour · Daytime", "英文 HUD 时间")

	var dialogue_box := hud.get_node_or_null("DialogueBox") as Control
	if dialogue_box == null:
		_fail("HUD 中找不到对话框")
	else:
		SignalBus.dialogue_line_changed.emit(
			"大能元神", "洞天荒废已久，先从这前庭的灵田开始吧。", 0, 1
		)
		await get_tree().process_frame
		var speaker_label := dialogue_box.get_node_or_null("Panel/VBox/SpeakerLabel") as Label
		var line_label := dialogue_box.get_node_or_null("Panel/VBox/LineLabel") as Label
		var hint_label := dialogue_box.get_node_or_null("Panel/VBox/HintLabel") as Label
		if speaker_label != null:
			_assert_eq(speaker_label.text, "Great One's Spirit", "英文对话说话人")
		if line_label != null:
			_assert_eq(
				line_label.text,
				"This Grotto-Heaven has long fallen into ruin. Start with the spirit fields in this courtyard.",
				"英文对话台词"
			)
		if hint_label != null:
			_assert_eq(hint_label.text, "Click or press Space to finish", "英文对话提示")

	var inventory_panel := hud.get_node_or_null("InventoryPanel") as Control
	if inventory_panel == null:
		_fail("HUD 中找不到背包面板")
	else:
		SignalBus.inventory_changed.emit([{
			"id": &"spirit_grass",
			"count": 1,
			"data": ConfigDB.get_item(&"spirit_grass"),
		}], &"spirit_grass_seed")
		await get_tree().process_frame
		_assert_eq(
			_find_button_with_text(inventory_panel, "Spirit Grass ×1") != null, true,
			"英文背包按钮"
		)

	# 设置页语言选项：切回中文，所有静态 / 动态文字恢复中文。
	var settings_screen: Control = load("res://scenes/menu/settings_screen.tscn").instantiate()
	add_child(settings_screen)
	await get_tree().process_frame
	var language_option := settings_screen.get_node_or_null(
		"Center/Panel/Box/LanguageRow/LanguageOption"
	) as OptionButton
	if language_option == null:
		_fail("设置页中找不到语言选项")
	else:
		_assert_eq(language_option.item_count, 2, "语言选项有中文和英文两项")
		_assert_eq(language_option.selected, 1, "英文模式选中 English")
		language_option.item_selected.emit(0)
		await get_tree().process_frame
		_assert_eq(Localization.get_language(), "zh_CN", "通过设置页切换回中文")
		_assert_eq(static_label.text, "设置", "静态控件切回中文")
		if time_label != null:
			_assert_eq(time_label.text, "第 2 日 · 辰时 · 白昼", "中文 HUD 时间恢复")
		if inventory_panel != null:
			_assert_eq(
				_find_button_with_text(inventory_panel, "灵草 ×1") != null, true,
				"中文背包按钮恢复"
			)

	# 覆盖率：静态场景文字、配置文本、界面脚本里的中文字符串都应有英文翻译。
	_check_translation_coverage()

	hud.queue_free()
	settings_screen.queue_free()
	static_label.queue_free()
	new_label.queue_free()
	await get_tree().process_frame
	AudioManager.stop_all()
	await get_tree().create_timer(0.2).timeout
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	_finish()

func _find_button_with_text(root: Node, text: String) -> Button:
	for child in root.get_children():
		if child is Button and (child as Button).text == text:
			return child as Button
		var found: Button = _find_button_with_text(child, text)
		if found != null:
			return found
	return null

func _check_translation_coverage() -> void:
	# 1) 场景里的静态 text 属性。
	for path in _collect_files("res://scenes", ".tscn"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var stripped: String = line.strip_edges()
			if not stripped.begins_with("text = \""):
				continue
			var value: String = _quoted_content(stripped, 0)
			if _contains_cjk(value):
				_assert_eq(Localization.has_translation(value), true, "场景文字翻译缺失：%s" % value)
	# 2) 配置资源里的所有中文展示文本。
	for path in _collect_files("res://data", ".tres"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var stripped: String = line.strip_edges()
			if not stripped.begins_with("display_name") \
					and not stripped.begins_with("description") \
					and not stripped.begins_with("title") \
					and not stripped.begins_with("speaker_name") \
					and not stripped.begins_with("lines"):
				continue
			for value in _all_quoted_contents(stripped):
				if _contains_cjk(value):
					_assert_eq(Localization.has_translation(value), true, "配置文字翻译缺失：%s" % value)
	# 3) 界面脚本中用户可见的中文字符串（跳过注释与警告日志）。
	var ui_scripts: Array[String] = [
		"res://scripts/ui/hud.gd", "res://scripts/ui/inventory_panel.gd",
		"res://scripts/ui/dialogue_box.gd", "res://scripts/ui/save_slot_row.gd",
		"res://scripts/ui/save_load_panel.gd", "res://scripts/ui/achievement_toast.gd",
		"res://scripts/ui/achievement_row.gd", "res://scripts/ui/achievement_list_panel.gd",
		"res://scripts/ui/key_bindings_panel.gd",
		"res://scripts/ui/farm_care_panel.gd", "res://scripts/core/game_constants.gd",
		"res://scripts/world/room_portal.gd", "res://scripts/actors/player/player.gd",
		"res://scripts/ui/popups/confirm_dialog.gd",
		"res://scripts/menu/settings_screen.gd", "res://scripts/menu/main_menu.gd",
		"res://scripts/menu/credits.gd",
		"res://scripts/game/popups/result_popup.gd",
		"res://scripts/game/popups/pause_menu.gd",
		"res://scripts/boot/boot.gd", "res://scripts/boot/loading_screen.gd",
		"res://scripts/systems/time_system.gd",
	]
	for script_path in ui_scripts:
		for line in FileAccess.get_file_as_string(script_path).split("\n"):
			var stripped: String = line.strip_edges()
			if stripped.begins_with("#") or stripped.contains("push_warning(") \
					or stripped.contains("push_error("):
				continue
			for value in _all_quoted_contents(line):
				if _contains_cjk(value):
					_assert_eq(Localization.has_translation(value), true, "脚本文字翻译缺失：%s（%s）" % [value, script_path])

func _collect_files(root_path: String, extension: String) -> Array[String]:
	var result: Array[String] = []
	_collect_files_recursive(root_path, extension, result)
	return result

func _collect_files_recursive(root_path: String, extension: String, result: Array[String]) -> void:
	var directory: DirAccess = DirAccess.open(root_path)
	if directory == null:
		return
	for file_name in directory.get_files():
		if file_name.ends_with(extension):
			result.append(root_path.path_join(file_name))
	for child_name in directory.get_directories():
		_collect_files_recursive(root_path.path_join(child_name), extension, result)

func _quoted_content(line: String, start_index: int) -> String:
	var start: int = line.find("\"", start_index)
	if start < 0:
		return ""
	var end: int = line.find("\"", start + 1)
	if end < 0:
		return ""
	return line.substr(start + 1, end - start - 1)

func _all_quoted_contents(line: String) -> Array[String]:
	var result: Array[String] = []
	var index: int = 0
	while true:
		var start: int = line.find("\"", index)
		if start < 0:
			break
		var end: int = line.find("\"", start + 1)
		if end < 0:
			break
		result.append(line.substr(start + 1, end - start - 1))
		index = end + 1
	return result

func _contains_cjk(text: String) -> bool:
	for index in range(text.length()):
		var code: int = text.unicode_at(index)
		if (code >= 0x4E00 and code <= 0x9FFF) or (code >= 0x3400 and code <= 0x4DBF):
			return true
	return false

func _finish() -> void:
	if _failed:
		print("LOCALIZATION_TEST_FAILED")
		get_tree().quit(1)
		return
	print("LOCALIZATION_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("LocalizationTest：" + message)
