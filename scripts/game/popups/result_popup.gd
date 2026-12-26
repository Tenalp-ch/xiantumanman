extends PopupBase
## 结算弹窗：显示一段结算标题与内容，并提供「返回主菜单」。
##
## 监听 SignalBus.result_requested(title, message) 后自动打开；
## 之后的战斗 / 洞天结算系统只需要广播这个信号，不需要直接操作本弹窗。
## 本弹窗自身不改游戏阶段、不清空数据；返回主菜单通过 SignalBus 交给 GameManager。

@onready var _title_label: Label = %ResultTitleLabel
@onready var _message_label: Label = %ResultMessageLabel
@onready var _return_button: Button = %ReturnButton

var _title_source: String = "结算"
var _message_source: String = "……"

func _ready() -> void:
	super._ready()
	close_on_cancel = false
	_return_button.pressed.connect(_on_return_button_pressed)
	SignalBus.result_requested.connect(_on_result_requested)
	SignalBus.language_changed.connect(_on_language_changed)

func _on_result_requested(title_text: String, message_text: String) -> void:
	if title_text != "":
		_title_source = title_text
	if message_text != "":
		_message_source = message_text
	_apply_sources()
	open_popup()

func _apply_sources() -> void:
	_title_label.text = Localization.t(_title_source)
	_message_label.text = Localization.t(_message_source)

func _on_language_changed(_language: String) -> void:
	_apply_sources()

func _on_return_button_pressed() -> void:
	close_popup()
	SignalBus.return_to_menu_requested.emit()
