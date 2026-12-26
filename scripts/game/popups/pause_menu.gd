extends Control
## 暂停菜单（PauseMenu）脚本。
##
## 显示规则：只监听 GameManager 广播的流程阶段信号——阶段为 PAUSED 时显示，其他阶段隐藏。
## 输入规则：
## - 暂停菜单所在节点在场景中被设置为 WHEN_PAUSED（只有暂停时才处理输入）；
## - 暂停时按 Esc 会发出 resume_requested，相当于点「继续游戏」；
## - 本脚本不直接修改游戏状态，也不直接暂停/恢复场景树。

@onready var _resume_button: Button = %ResumeButton
@onready var _save_load_button: Button = %SaveLoadButton
@onready var _return_to_menu_button: Button = %ReturnToMenuButton
@onready var _save_load_panel: SaveLoadPanel = %SaveLoadPanel

func _ready() -> void:
	visible = false
	_save_load_panel.configure_mode(true, true, true)
	_resume_button.pressed.connect(_on_resume_button_pressed)
	_save_load_button.pressed.connect(_on_save_load_button_pressed)
	_return_to_menu_button.pressed.connect(_on_return_to_menu_button_pressed)
	SignalBus.game_phase_changed.connect(_on_game_phase_changed)

## 根据当前流程阶段显示或隐藏暂停菜单。
func _on_game_phase_changed(phase: GameEnums.GamePhase) -> void:
	var should_show: bool = phase == GameEnums.GamePhase.PAUSED
	visible = should_show
	if should_show:
		# 默认聚焦「继续游戏」，方便直接按回车恢复。
		_resume_button.grab_focus()
	else:
		_save_load_panel.close_panel()

## 暂停时再次按 Esc：恢复游戏。
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# 存档 / 读档面板（或它的确认框）打开时，Esc 由面板自己处理，不能当成恢复游戏。
	if _save_load_panel.is_overlay_active():
		return
	if event.is_action_pressed(GameConstants.ACTION_PAUSE):
		get_viewport().set_input_as_handled()
		SignalBus.resume_requested.emit()

func _on_resume_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.resume_requested.emit()

func _on_save_load_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	_save_load_panel.open_panel()

func _on_return_to_menu_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.return_to_menu_requested.emit()
