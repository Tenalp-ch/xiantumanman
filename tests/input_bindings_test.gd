extends Node
## 按键重绑定自检：默认键位、录制新键、冲突拒绝、Esc 取消、持久化、恢复默认。
## 运行方式：
## godot --headless --path . res://tests/input_bindings_test.tscn

const SETTINGS_TEST_PATH: String = "user://test_settings_input_bindings.tres"

var _failed: bool = false

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	SettingsManager.settings_path = SETTINGS_TEST_PATH
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	SettingsManager.load_settings()
	_assert_eq(SettingsManager.get_settings().input_bindings.is_empty(), true, "默认没有改键覆盖")
	_assert_eq(_primary_key(GameConstants.ACTION_MOVE_UP), KEY_W, "默认上移主键 W")
	_assert_eq(_has_key_event(GameConstants.ACTION_MOVE_UP, KEY_UP), true, "默认上移保留方向键")

	var panel: KeyBindingsPanel = load("res://scenes/ui/key_bindings_panel.tscn").instantiate()
	add_child(panel)
	await get_tree().process_frame
	panel.open_panel()
	await get_tree().process_frame
	_assert_eq(panel.visible, true, "打开按键设置面板")
	var up_button := panel.get_node_or_null("Center/Panel/Box/Rows/UpRow/UpKeyButton") as Button
	var down_button := panel.get_node_or_null("Center/Panel/Box/Rows/DownRow/DownKeyButton") as Button
	var right_button := panel.get_node_or_null("Center/Panel/Box/Rows/RightRow/RightKeyButton") as Button
	var status_label := panel.get_node_or_null("Center/Panel/Box/StatusLabel") as Label
	var reset_button := panel.get_node_or_null("Center/Panel/Box/Actions/ResetButton") as Button
	var back_button := panel.get_node_or_null("Center/Panel/Box/Actions/BackButton") as Button
	if up_button == null or down_button == null or right_button == null \
			or status_label == null or reset_button == null or back_button == null:
		_fail("按键设置面板缺少必要节点")
		_finish()
		return

	# 录制新键：点击上移按钮后按 I，应修改主键并保留默认的上方向键。
	up_button.pressed.emit()
	await get_tree().process_frame
	_assert_eq(up_button.text, "按下新按键…", "进入录制状态")
	await _push_key(KEY_I, true)
	await _push_key(KEY_I, false)
	_assert_eq(_saved_binding(GameConstants.ACTION_MOVE_UP), KEY_I, "上移改键保存为 I")
	_assert_eq(_primary_key(GameConstants.ACTION_MOVE_UP), KEY_I, "InputMap 上移主键变为 I")
	_assert_eq(_has_key_event(GameConstants.ACTION_MOVE_UP, KEY_UP), true, "改键后保留方向键")
	_assert_eq(up_button.text, OS.get_keycode_string(KEY_I), "按键按钮显示新键名")

	# 持久化：重新加载设置文件后改键仍生效。
	SettingsManager.load_settings()
	_assert_eq(_saved_binding(GameConstants.ACTION_MOVE_UP), KEY_I, "重载后改键仍在")
	_assert_eq(_primary_key(GameConstants.ACTION_MOVE_UP), KEY_I, "重载后 InputMap 仍生效")

	# 冲突：下移尝试绑定已被上移占用的 I，应被拒绝并保持原键。
	down_button.pressed.emit()
	await get_tree().process_frame
	await _push_key(KEY_I, true)
	await _push_key(KEY_I, false)
	_assert_eq(_saved_binding(GameConstants.ACTION_MOVE_DOWN), 0, "冲突按键不会写入下移绑定")
	_assert_eq(_primary_key(GameConstants.ACTION_MOVE_DOWN), KEY_S, "下移主键保持默认 S")
	_assert_eq(status_label.text != "", true, "冲突时显示提示")
	# 录制仍处于下移；按 Esc 取消录制，而不是关闭面板。
	await _push_key(KEY_ESCAPE, true)
	await _push_key(KEY_ESCAPE, false)
	_assert_eq(panel.visible, true, "Esc 取消录制但面板保持打开")
	_assert_eq(_saved_binding(GameConstants.ACTION_MOVE_DOWN), 0, "取消录制不写入绑定")

	# Esc 在非录制状态关闭面板。
	await _push_key(KEY_ESCAPE, true)
	await _push_key(KEY_ESCAPE, false)
	_assert_eq(panel.visible, false, "非录制状态 Esc 关闭面板")

	# Esc 在录制中取消，面板仍打开；按钮恢复显示原键。
	panel.open_panel()
	await get_tree().process_frame
	right_button.pressed.emit()
	await get_tree().process_frame
	await _push_key(KEY_ESCAPE, true)
	await _push_key(KEY_ESCAPE, false)
	_assert_eq(panel.visible, true, "录制中 Esc 不关闭面板")
	_assert_eq(_saved_binding(GameConstants.ACTION_MOVE_RIGHT), 0, "录制中 Esc 不写入绑定")
	_assert_eq(right_button.text, OS.get_keycode_string(KEY_D), "取消后右移显示默认 D")

	# 恢复默认：清空覆盖并还原项目默认键位。
	reset_button.pressed.emit()
	await get_tree().process_frame
	_assert_eq(SettingsManager.get_settings().input_bindings.is_empty(), true, "恢复默认清空改键")
	_assert_eq(_primary_key(GameConstants.ACTION_MOVE_UP), KEY_W, "恢复默认上移回到 W")
	_assert_eq(up_button.text, OS.get_keycode_string(KEY_W), "恢复默认后按钮显示 W")

	back_button.pressed.emit()
	await get_tree().process_frame
	_assert_eq(panel.visible, false, "关闭按键设置面板")
	panel.queue_free()
	await get_tree().process_frame
	AudioManager.stop_all()
	await get_tree().create_timer(0.2).timeout
	SettingsManager.settings_path = "user://settings.tres"
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))
	_finish()

func _push_key(keycode: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	await get_tree().process_frame

func _primary_key(action: StringName) -> int:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.physical_keycode != 0:
				return int(key_event.physical_keycode)
			if key_event.keycode != 0:
				return int(key_event.keycode)
	return 0

func _has_key_event(action: StringName, keycode: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if int(key_event.physical_keycode) == keycode or int(key_event.keycode) == keycode:
				return true
	return false

func _saved_binding(action: StringName) -> int:
	var bindings: Dictionary = SettingsManager.get_settings().input_bindings
	return int(bindings.get(action, 0))

func _finish() -> void:
	if _failed:
		print("INPUT_BINDINGS_TEST_FAILED")
		get_tree().quit(1)
		return
	print("INPUT_BINDINGS_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("InputBindingsTest：" + message)
