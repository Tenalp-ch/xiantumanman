class_name ConfirmDialog
extends PopupBase
## 通用确认弹窗。
##
## 用法（由调用方脚本执行）：
##   dialog.confirmed.connect(...)
##   dialog.canceled.connect(...)
##   dialog.open_confirm("提示标题", "提示内容", "确定", "取消")
##
## 确定 / 取消按钮与 Esc 都会关闭弹窗；Esc 视为取消。
## 弹窗在场景里设置了 process_mode = ALWAYS，所以即使游戏暂停也能确认。

## 点击「确定」。
signal confirmed
## 点击「取消」或按 Esc。
signal canceled

@onready var _title_label: Label = %TitleLabel
@onready var _message_label: Label = %MessageLabel
@onready var _confirm_button: Button = %ConfirmButton
@onready var _cancel_button: Button = %CancelButton

var _title_source: String = "确认操作"
var _message_source: String = "确定要继续吗？"
var _confirm_source: String = "确定"
var _cancel_source: String = "取消"
var _has_config: bool = false

func _ready() -> void:
	super._ready()
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_cancel_button.pressed.connect(_on_cancel_pressed)
	close_requested.connect(_on_close_requested)
	SignalBus.language_changed.connect(_on_language_changed)

## 设置标题 / 内容 / 按钮文字（不打开弹窗）。
func configure(
	title_text: String, message_text: String,
	confirm_text: String = "确定", cancel_text: String = "取消"
) -> void:
	_title_source = title_text
	_message_source = message_text
	_confirm_source = confirm_text
	_cancel_source = cancel_text
	_has_config = true
	_apply_sources()

## 按当前语言套用已配置的标题 / 内容 / 按钮文字。
func _apply_sources() -> void:
	_title_label.text = Localization.t(_title_source)
	_message_label.text = Localization.t(_message_source)
	_confirm_button.text = Localization.t(_confirm_source)
	_cancel_button.text = Localization.t(_cancel_source)

func _on_language_changed(_language: String) -> void:
	if _has_config:
		_apply_sources()

## 设置内容后立即打开。
func open_confirm(
	title_text: String, message_text: String,
	confirm_text: String = "确定", cancel_text: String = "取消"
) -> void:
	configure(title_text, message_text, confirm_text, cancel_text)
	open_popup()

func _on_confirm_pressed() -> void:
	confirmed.emit()
	close_popup()

func _on_cancel_pressed() -> void:
	canceled.emit()
	close_popup()

## 按 Esc / 调用 request_close 时视为取消。
func _on_close_requested() -> void:
	canceled.emit()
	close_popup()
