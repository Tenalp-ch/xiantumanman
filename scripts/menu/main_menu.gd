extends Control
## 主菜单（main_menu.tscn）脚本。
##
## 只负责把玩家的点击转换成“意图信号”，不直接切换场景、不直接退出游戏。

@onready var _new_game_button: Button = %NewGameButton
@onready var _continue_button: Button = %ContinueButton
@onready var _load_game_button: Button = %LoadGameButton
@onready var _settings_button: Button = %SettingsButton
@onready var _credits_button: Button = %CreditsButton
@onready var _achievements_button: Button = %AchievementsButton
@onready var _quit_button: Button = %QuitButton
@onready var _save_load_panel: SaveLoadPanel = %SaveLoadPanel
@onready var _achievement_list_panel: AchievementListPanel = %AchievementListPanel

func _ready() -> void:
	_new_game_button.pressed.connect(_on_new_game_button_pressed)
	_continue_button.pressed.connect(_on_continue_button_pressed)
	_load_game_button.pressed.connect(_on_load_game_button_pressed)
	_settings_button.pressed.connect(_on_settings_button_pressed)
	_credits_button.pressed.connect(_on_credits_button_pressed)
	_achievements_button.pressed.connect(_on_achievements_button_pressed)
	_quit_button.pressed.connect(_on_quit_button_pressed)
	_save_load_panel.configure_mode(false, true, true)
	SignalBus.save_slots_changed.connect(_refresh_save_buttons)
	# 有存档时才显示「继续游戏」和「读取存档」。
	_refresh_save_buttons()
	# 有可继续的存档时优先聚焦「继续游戏」，否则聚焦「开始新游戏」。
	if _continue_button.visible:
		_continue_button.grab_focus()
	else:
		_new_game_button.grab_focus()

func _refresh_save_buttons() -> void:
	var has_save: bool = SaveManager.has_any_save()
	_continue_button.visible = has_save
	_load_game_button.visible = has_save

func _on_new_game_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.new_game_requested.emit()

func _on_continue_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.continue_game_requested.emit()

func _on_load_game_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	_achievement_list_panel.close_panel()
	_save_load_panel.open_panel()

func _on_achievements_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	_save_load_panel.close_panel()
	_achievement_list_panel.open_panel()

func _on_settings_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.settings_requested.emit()

func _on_credits_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.credits_requested.emit()

func _on_quit_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.quit_requested.emit()
