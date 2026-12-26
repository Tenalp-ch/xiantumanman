extends Control
## 设置界面（settings_screen.tscn）脚本。
##
## 只负责把控件变化转换成 setting_change_requested 请求，并把当前设置显示出来；
## 不直接读写设置文件、不直接修改音频总线或窗口，全部交给 SettingsManager。

@onready var _master_slider: HSlider = %MasterSlider
@onready var _music_slider: HSlider = %MusicSlider
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _master_value: Label = %MasterValue
@onready var _music_value: Label = %MusicValue
@onready var _sfx_value: Label = %SfxValue
@onready var _fullscreen_check: CheckButton = %FullscreenCheck
@onready var _language_option: OptionButton = %LanguageOption
@onready var _key_bindings_button: Button = %KeyBindingsButton
@onready var _back_button: Button = %BackButton
@onready var _key_bindings_panel: KeyBindingsPanel = %KeyBindingsPanel

## 程序同步控件时置为 true，避免 set_value / button_pressed 触发请求信号造成循环。
var _syncing: bool = false

func _ready() -> void:
	_master_slider.value_changed.connect(_on_master_slider_value_changed)
	_music_slider.value_changed.connect(_on_music_slider_value_changed)
	_sfx_slider.value_changed.connect(_on_sfx_slider_value_changed)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	# 语言选项固定使用“各语言自己的名字”，方便切到看不懂的界面语言时找回来。
	_language_option.add_item("简体中文")
	_language_option.add_item("English")
	_language_option.item_selected.connect(_on_language_option_selected)
	_key_bindings_button.pressed.connect(_on_key_bindings_button_pressed)
	_back_button.pressed.connect(_on_back_button_pressed)
	SignalBus.settings_changed.connect(_on_settings_changed)
	# 打开界面时读取当前设置（SettingsManager 是公开的只读服务查询）。
	_apply_settings(SettingsManager.get_settings())
	_back_button.grab_focus()

func _on_settings_changed(settings: SettingsData) -> void:
	_apply_settings(settings)

func _apply_settings(settings: SettingsData) -> void:
	if settings == null:
		return
	_syncing = true
	_master_slider.value = settings.master_volume
	_music_slider.value = settings.music_volume
	_sfx_slider.value = settings.sfx_volume
	_fullscreen_check.button_pressed = settings.fullscreen
	_master_value.text = _format_percent(settings.master_volume)
	_music_value.text = _format_percent(settings.music_volume)
	_sfx_value.text = _format_percent(settings.sfx_volume)
	_language_option.select(0 if settings.language == Localization.LANGUAGE_ZH else 1)
	_syncing = false

func _format_percent(value: float) -> String:
	return "%d%%" % int(round(clampf(value, 0.0, 1.0) * 100.0))

func _on_master_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_MASTER_VOLUME, value)

func _on_music_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_MUSIC_VOLUME, value)

func _on_sfx_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_SFX_VOLUME, value)

func _on_fullscreen_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_FULLSCREEN, pressed)

func _on_language_option_selected(index: int) -> void:
	if _syncing:
		return
	var language: String = Localization.LANGUAGE_ZH if index == 0 else Localization.LANGUAGE_EN
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_LANGUAGE, language)

func _on_key_bindings_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	_key_bindings_panel.open_panel()

func _on_back_button_pressed() -> void:
	_leave_to_main_menu()

## 按 Esc 也返回主菜单。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave_to_main_menu()

func _leave_to_main_menu() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.return_to_menu_requested.emit()
