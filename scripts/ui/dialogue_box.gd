extends Control
## 对话框（dialogue_box.tscn）脚本。
##
## 对话框显示在 HUD 上方，监听 SignalBus 的对话信号：
## - dialogue_started：显示对话框；
## - dialogue_line_changed：更新说话人、台词与“继续 / 结束”提示；
## - dialogue_finished：隐藏对话框。
##
## 交互：鼠标左键点击对话框任意位置、或按空格 / 回车，会发出 dialogue_advance_requested；
## 真正的推进由 GameManager 调用 DialogueSystem 完成。
## 当对话框显示时，根节点是全屏且会拦截鼠标的 Control，避免误点下面的灵田 / 按钮。

@onready var _speaker_label: Label = %SpeakerLabel
@onready var _line_label: Label = %LineLabel
@onready var _hint_label: Label = %HintLabel

var _speaker_source: String = ""
var _line_source: String = ""
var _line_index: int = 0
var _line_count: int = 0
var _has_line: bool = false

func _ready() -> void:
	visible = false
	SignalBus.dialogue_started.connect(_on_dialogue_started)
	SignalBus.dialogue_line_changed.connect(_on_dialogue_line_changed)
	SignalBus.dialogue_finished.connect(_on_dialogue_finished)
	SignalBus.language_changed.connect(_on_language_changed)

func _on_dialogue_started(_dialogue_id: StringName) -> void:
	visible = true

func _on_dialogue_line_changed(
	speaker_name: String, line: String, line_index: int, line_count: int
) -> void:
	_speaker_source = speaker_name
	_line_source = line
	_line_index = line_index
	_line_count = line_count
	_has_line = true
	_refresh_line()
	visible = true

func _on_language_changed(_language: String) -> void:
	if _has_line:
		_refresh_line()

## 说话人 / 台词 / 提示都按当前语言刷新；数据里的中文源文本交给 Localization 翻译。
func _refresh_line() -> void:
	_speaker_label.text = Localization.t(_speaker_source)
	_line_label.text = Localization.t(_line_source)
	if _line_index + 1 < _line_count:
		_hint_label.text = Localization.t("点击或按空格继续")
	else:
		_hint_label.text = Localization.t("点击或按空格结束")

func _on_dialogue_finished(_dialogue_id: StringName) -> void:
	visible = false

## 鼠标左键点击对话框任意位置 → 推进一句。
## 对话框的子控件全部设置为忽略鼠标，因此点击会落到这个全屏根节点上。
func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			SignalBus.dialogue_advance_requested.emit()

## 空格 / 回车（引擎内置 ui_accept）→ 推进一句。
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		SignalBus.dialogue_advance_requested.emit()
