class_name KeyBindingsPanel
extends Control
## 按键重绑定弹窗（由设置界面打开）。
##
## 交互：
## - 点击某个动作右侧按钮开始录制；再按下一个新按键完成绑定；
## - 录制过程中按 Esc 取消；未录制时按 Esc 关闭面板；
## - 同一按键不能同时绑给两个动作（输入框会提示换一个）；
## - 「恢复默认」清空所有覆盖项，回到 project.godot 的默认键位。
##
## 本面板不直接写 settings 文件，只通过 SignalBus.setting_change_requested 请求 SettingsManager
## 保存并应用到 InputMap；面板只根据 InputMap 显示当前按键。

@onready var _up_key_button: Button = %UpKeyButton
@onready var _down_key_button: Button = %DownKeyButton
@onready var _left_key_button: Button = %LeftKeyButton
@onready var _right_key_button: Button = %RightKeyButton
@onready var _interact_key_button: Button = %InteractKeyButton
@onready var _pause_key_button: Button = %PauseKeyButton
@onready var _status_label: Label = %StatusLabel
@onready var _reset_button: Button = %ResetButton
@onready var _back_button: Button = %BackButton

var _buttons: Dictionary = {}
var _capturing_action: StringName = &""
var _status_key: String = ""

func _ready() -> void:
	visible = false
	_buttons = {
		GameConstants.ACTION_MOVE_UP: _up_key_button,
		GameConstants.ACTION_MOVE_DOWN: _down_key_button,
		GameConstants.ACTION_MOVE_LEFT: _left_key_button,
		GameConstants.ACTION_MOVE_RIGHT: _right_key_button,
		GameConstants.ACTION_INTERACT: _interact_key_button,
		GameConstants.ACTION_PAUSE: _pause_key_button,
	}
	for action in _buttons.keys():
		(_buttons[action] as Button).pressed.connect(_on_key_button_pressed.bind(action))
	_reset_button.pressed.connect(_on_reset_button_pressed)
	_back_button.pressed.connect(_on_back_button_pressed)
	SignalBus.language_changed.connect(_on_language_changed)
	_refresh_buttons()
	_refresh_status()

func open_panel() -> void:
	visible = true
	_capturing_action = &""
	_status_key = ""
	_refresh_buttons()
	_refresh_status()
	_up_key_button.grab_focus()

func close_panel() -> void:
	_capturing_action = &""
	visible = false

func _on_key_button_pressed(action: StringName) -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	_capturing_action = action
	_set_status("请按下新按键（Esc 取消）")
	_refresh_buttons()

func _on_reset_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	_capturing_action = &""
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_INPUT_BINDINGS, {})
	_set_status("已恢复默认按键")
	_refresh_buttons()

func _on_back_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	close_panel()

## 录制期间按键全部由本面板消费；未录制时只消费 Esc（关闭面板）。
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if _capturing_action == &"":
		if key_event.pressed and not key_event.echo and _event_keycode(key_event) == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_panel()
		return
	# 录制中：所有键盘事件都消耗掉，避免触发按钮或游戏操作。
	get_viewport().set_input_as_handled()
	if key_event.echo:
		return
	if not key_event.pressed:
		return
	var key_code: int = _event_keycode(key_event)
	if key_code == 0:
		return
	if key_code == KEY_ESCAPE:
		_capturing_action = &""
		_set_status("已取消")
		_refresh_buttons()
		return
	var conflict_action: StringName = _find_conflicting_action(key_code, _capturing_action)
	if conflict_action != &"":
		_set_status("该按键已被其他操作占用，请换一个。")
		return
	var bindings: Dictionary = (SettingsManager.get_settings().input_bindings as Dictionary).duplicate(true)
	bindings[_capturing_action] = key_code
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_INPUT_BINDINGS, bindings)
	_capturing_action = &""
	_set_status("按键已更新")
	_refresh_buttons()

## 从物理键（优先）或逻辑键取整数键码；忽略鼠标与空键。
func _event_keycode(event: InputEventKey) -> int:
	if event.physical_keycode != 0:
		return int(event.physical_keycode)
	return int(event.keycode)

## 检查这个按键是否已经被其他游戏动作使用（含默认的方向键副按键）。
func _find_conflicting_action(key_code: int, ignored_action: StringName) -> StringName:
	for action in GameConstants.ALL_INPUT_ACTIONS:
		if action == ignored_action:
			continue
		for event in InputMap.action_get_events(action):
			if not (event is InputEventKey):
				continue
			var key_event := event as InputEventKey
			if _event_keycode(key_event) == key_code:
				return action
	return &""

func _get_primary_keycode(action: StringName) -> int:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_code: int = _event_keycode(event as InputEventKey)
			if key_code != 0:
				return key_code
	return 0

func _refresh_buttons() -> void:
	for action in _buttons.keys():
		var button: Button = _buttons[action] as Button
		if action == _capturing_action:
			button.text = Localization.t("按下新按键…")
			continue
		var key_code: int = _get_primary_keycode(action)
		button.text = OS.get_keycode_string(key_code) if key_code != 0 else Localization.t("未绑定")

func _set_status(status_key: String) -> void:
	_status_key = status_key
	_refresh_status()

func _refresh_status() -> void:
	_status_label.text = Localization.t(_status_key) if _status_key != "" else ""

func _on_language_changed(_language: String) -> void:
	_refresh_buttons()
	_refresh_status()
