extends Node
## 手动存档槽界面自检：空槽保存、摘要刷新、覆盖 / 读取 / 删除确认、主菜单只读模式。
## 运行方式：
## godot --headless --path . res://tests/save_ui_test.tscn

const TEST_SAVE_ROOT: String = "user://test_saves_ui"
const SETTINGS_TEST_PATH: String = "user://test_settings_save_ui.tres"

var _failed: bool = false
var _save_requests: int = 0
var _load_requests: int = 0
var _delete_requests: int = 0
var _last_slot_id: int = -1

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	SaveManager.save_root = TEST_SAVE_ROOT
	SaveManager.delete_all_slots()
	SettingsManager.settings_path = SETTINGS_TEST_PATH
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	SettingsManager.load_settings()
	SignalBus.save_slot_requested.connect(_on_save_requested)
	SignalBus.load_slot_requested.connect(_on_load_requested)
	SignalBus.delete_slot_requested.connect(_on_delete_requested)

	var panel: SaveLoadPanel = load("res://scenes/ui/save_load_panel.tscn").instantiate()
	add_child(panel)
	await get_tree().process_frame
	panel.configure_mode(true, true, true)
	panel.open_panel()
	await get_tree().process_frame
	_assert_eq(panel.visible, true, "打开存档面板")
	_assert_eq(panel.is_overlay_active(), true, "面板处于遮罩状态")

	var save_button_1 := panel.get_node_or_null("Center/Panel/Box/Slots/SlotRow1/RowBox/Actions/SaveButton") as Button
	var load_button_1 := panel.get_node_or_null("Center/Panel/Box/Slots/SlotRow1/RowBox/Actions/LoadButton") as Button
	var delete_button_1 := panel.get_node_or_null("Center/Panel/Box/Slots/SlotRow1/RowBox/Actions/DeleteButton") as Button
	var summary_1 := panel.get_node_or_null("Center/Panel/Box/Slots/SlotRow1/RowBox/Info/SummaryLabel") as Label
	var summary_2 := panel.get_node_or_null("Center/Panel/Box/Slots/SlotRow2/RowBox/Info/SummaryLabel") as Label
	var confirm_dialog := panel.get_node_or_null("ConfirmDialog") as ConfirmDialog
	var confirm_button := panel.get_node_or_null("ConfirmDialog/Center/Panel/Box/Buttons/ConfirmButton") as Button
	_assert_eq(save_button_1 != null, true, "存档行含保存按钮")
	_assert_eq(load_button_1 != null, true, "存档行含读取按钮")
	_assert_eq(delete_button_1 != null, true, "存档行含删除按钮")
	_assert_eq(confirm_dialog != null, true, "存档面板含确认弹窗")
	if save_button_1 == null or load_button_1 == null or delete_button_1 == null \
			or summary_1 == null or summary_2 == null or confirm_dialog == null or confirm_button == null:
		_finish()
		return

	# 空槽位：摘要为空，读取 / 删除禁用；保存可用。
	_assert_eq(summary_1.text, "空存档槽", "空槽摘要")
	_assert_eq(summary_2.text, "空存档槽", "第二个空槽摘要")
	_assert_eq(load_button_1.disabled, true, "空槽读取按钮禁用")
	_assert_eq(delete_button_1.disabled, true, "空槽删除按钮禁用")
	_assert_eq(save_button_1.disabled, false, "空槽保存按钮可用")

	# 空槽直接保存，不弹覆盖确认。
	save_button_1.pressed.emit()
	_assert_eq(_save_requests, 1, "空槽点击保存直接发出请求")
	_assert_eq(_last_slot_id, 1, "保存请求带槽位 1")
	_assert_eq(confirm_dialog.visible, false, "空槽保存不弹确认")

	# 写入一个手动槽，等待信号刷新摘要与按钮。
	var data := SaveData.new()
	data.elapsed_seconds = 360.0
	data.room_id = &"courtyard"
	data.spawn_id = &"default"
	SaveManager.save_manual(1, data)
	await get_tree().process_frame
	_assert_eq(summary_1.text, "第 1 日 · 酉时 · 洞天前庭", "存档摘要显示游戏时间与房间")
	_assert_eq(load_button_1.disabled, false, "有存档时读取按钮可用")
	_assert_eq(delete_button_1.disabled, false, "有存档时删除按钮可用")

	# 覆盖保存需要确认。
	save_button_1.pressed.emit()
	_assert_eq(confirm_dialog.visible, true, "覆盖已有存档需要确认")
	_assert_eq(_save_requests, 1, "确认前不发出覆盖保存请求")
	confirm_button.pressed.emit()
	await get_tree().process_frame
	_assert_eq(_save_requests, 2, "覆盖确认后发出保存请求")
	_assert_eq(confirm_dialog.visible, false, "确认后弹窗关闭")

	# 暂停模式读取需要确认（会放弃当前未保存进度）。
	load_button_1.pressed.emit()
	_assert_eq(confirm_dialog.visible, true, "游戏中读取需要确认")
	_assert_eq(_load_requests, 0, "确认前不发出读取请求")
	confirm_button.pressed.emit()
	await get_tree().process_frame
	_assert_eq(_load_requests, 1, "读取确认后发出读档请求")
	_assert_eq(_last_slot_id, 1, "读取请求带槽位 1")

	# 删除需要确认。
	delete_button_1.pressed.emit()
	_assert_eq(confirm_dialog.visible, true, "删除需要确认")
	_assert_eq(_delete_requests, 0, "确认前不发出删除请求")
	confirm_button.pressed.emit()
	await get_tree().process_frame
	_assert_eq(_delete_requests, 1, "删除确认后发出删除请求")

	# 主菜单只读模式：隐藏保存按钮，读取不弹确认。
	var back_button := panel.get_node_or_null("Center/Panel/Box/BackButton") as Button
	if back_button != null:
		back_button.pressed.emit()
	_assert_eq(panel.visible, false, "关闭面板")
	panel.configure_mode(false, true, true)
	panel.open_panel()
	await get_tree().process_frame
	_assert_eq(save_button_1.visible, false, "主菜单模式隐藏保存按钮")
	load_button_1.pressed.emit()
	_assert_eq(confirm_dialog.visible, false, "主菜单读取不需要确认")
	_assert_eq(_load_requests, 2, "主菜单读取发出请求")
	panel.close_panel()
	_assert_eq(panel.visible, false, "再次关闭面板")

	panel.queue_free()
	await get_tree().process_frame
	SignalBus.save_slot_requested.disconnect(_on_save_requested)
	SignalBus.load_slot_requested.disconnect(_on_load_requested)
	SignalBus.delete_slot_requested.disconnect(_on_delete_requested)
	SaveManager.delete_all_slots()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_ROOT))
	SaveManager.save_root = "user://saves"
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	AudioManager.stop_all()
	await get_tree().create_timer(0.2).timeout
	_finish()

func _on_save_requested(slot_id: int) -> void:
	_save_requests += 1
	_last_slot_id = slot_id

func _on_load_requested(slot_id: int) -> void:
	_load_requests += 1
	_last_slot_id = slot_id

func _on_delete_requested(slot_id: int) -> void:
	_delete_requests += 1
	_last_slot_id = slot_id

func _finish() -> void:
	if _failed:
		print("SAVE_UI_TEST_FAILED")
		get_tree().quit(1)
		return
	print("SAVE_UI_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("SaveUiTest：" + message)
