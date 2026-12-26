extends Node
## 成就 UI 自检：ConfigDB 成就数据、解锁提示 Toast、成就列表与实时状态刷新。
## 运行方式：
## godot --headless --path . res://tests/achievement_ui_test.tscn

const TEST_STORAGE: String = "user://test_platform_achievement_ui"
const SETTINGS_TEST_PATH: String = "user://test_settings_achievement_ui.tres"

var _failed: bool = false

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	_remove_directory(TEST_STORAGE)
	Platform.use_local_storage(TEST_STORAGE)
	SettingsManager.settings_path = SETTINGS_TEST_PATH
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	SettingsManager.load_settings()

	# 数据层：3 个示例成就已由 ConfigDB 加载。
	_assert_eq(ConfigDB.get_all_achievements().size(), 3, "ConfigDB 加载 3 个成就")
	var first_plant_data: AchievementData = ConfigDB.get_achievement(&"first_plant")
	_assert_eq(first_plant_data != null, true, "可查询 first_plant 成就数据")
	if first_plant_data != null:
		_assert_eq(first_plant_data.title, "初入灵田", "成就标题")
		_assert_eq(first_plant_data.description != "", true, "成就有描述")

	# 提示 Toast：已解锁过的 first_plant 不会在 Toast 创建后再次触发；再解锁一个新的会显示。
	Platform.unlock_achievement(&"first_plant")
	var toast: AchievementToast = load("res://scenes/ui/achievement_toast.tscn").instantiate()
	toast.display_seconds = 0.05
	add_child(toast)
	await get_tree().process_frame
	_assert_eq(toast.visible, false, "成就 Toast 默认隐藏")
	Platform.unlock_achievement(&"first_harvest")
	_assert_eq(toast.visible, true, "解锁成就是显示 Toast")
	var toast_title := toast.get_node_or_null("Panel/Box/ToastTitle") as Label
	var toast_description := toast.get_node_or_null("Panel/Box/ToastDescription") as Label
	if toast_title != null:
		_assert_eq(toast_title.text, "初见收成", "Toast 显示成就标题")
	if toast_description != null:
		_assert_eq(toast_description.text, "第一次收获成熟的灵材。", "Toast 显示成就描述")
	await get_tree().create_timer(0.12).timeout
	_assert_eq(toast.visible, false, "Toast 显示时长结束后隐藏")

	# 成就列表：按数据顺序显示 3 行，并根据平台状态显示已解锁 / 未解锁。
	var panel: AchievementListPanel = load("res://scenes/ui/achievement_list_panel.tscn").instantiate()
	add_child(panel)
	await get_tree().process_frame
	_assert_eq(panel.visible, false, "成就列表默认隐藏")
	panel.open_panel()
	await get_tree().process_frame
	_assert_eq(panel.visible, true, "打开成就列表")
	var rows := panel.get_node_or_null("Center/Panel/Box/Rows") as VBoxContainer
	var progress_label := panel.get_node_or_null("Center/Panel/Box/ProgressLabel") as Label
	_assert_eq(rows != null, true, "成就列表含行容器")
	if rows != null:
		_assert_eq(rows.get_child_count(), 3, "成就列表显示 3 行")
		var row_0 := rows.get_child(0) as AchievementRow
		var row_1 := rows.get_child(1) as AchievementRow
		var row_2 := rows.get_child(2) as AchievementRow
		_assert_eq(row_0 != null and row_1 != null and row_2 != null, true, "成就行类型正确")
		if row_0 != null and row_1 != null and row_2 != null:
			_assert_eq(_row_title(row_0), "初入灵田", "第一行标题")
			_assert_eq(_row_status(row_0), "已解锁", "第一行解锁状态")
			_assert_eq(_row_title(row_1), "初见收成", "第二行标题")
			_assert_eq(_row_status(row_1), "已解锁", "第二行解锁状态")
			_assert_eq(_row_title(row_2), "得见真人", "第三行标题")
			_assert_eq(_row_status(row_2), "未解锁", "第三行解锁状态")
	if progress_label != null:
		_assert_eq(progress_label.text, "已解锁 2 / 3", "成就进度文字")

	# 列表打开时解锁第三个成就，行状态与进度应实时刷新。
	Platform.unlock_achievement(&"first_dialogue")
	await get_tree().process_frame
	if rows != null and rows.get_child_count() >= 3:
		var last_row := rows.get_child(2) as AchievementRow
		if last_row != null:
			_assert_eq(_row_status(last_row), "已解锁", "列表打开时实时刷新解锁状态")
	if progress_label != null:
		_assert_eq(progress_label.text, "已解锁 3 / 3", "成就进度实时刷新")

	var back_button := panel.get_node_or_null("Center/Panel/Box/BackButton") as Button
	if back_button != null:
		back_button.pressed.emit()
	_assert_eq(panel.visible, false, "关闭成就列表")

	panel.queue_free()
	toast.queue_free()
	await get_tree().process_frame
	AudioManager.stop_all()
	await get_tree().create_timer(0.2).timeout
	Platform.use_local_storage("user://platform")
	_remove_directory(TEST_STORAGE)
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	_finish()

func _row_title(row: AchievementRow) -> String:
	var label := row.get_node_or_null("RowBox/Info/TitleLabel") as Label
	return label.text if label != null else ""

func _row_status(row: AchievementRow) -> String:
	var label := row.get_node_or_null("RowBox/StatusLabel") as Label
	return label.text if label != null else ""

func _remove_directory(path: String) -> void:
	var absolute_path: String = ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(absolute_path):
		return
	var directory: DirAccess = DirAccess.open(absolute_path)
	if directory == null:
		return
	directory.include_hidden = true
	for file_name in directory.get_files():
		directory.remove(file_name)
	for child_name in directory.get_directories():
		_remove_directory(path.path_join(child_name))
	DirAccess.remove_absolute(absolute_path)

func _finish() -> void:
	if _failed:
		print("ACHIEVEMENT_UI_TEST_FAILED")
		get_tree().quit(1)
		return
	print("ACHIEVEMENT_UI_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("AchievementUiTest：" + message)
