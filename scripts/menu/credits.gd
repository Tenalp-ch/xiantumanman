extends Control
## 制作名单（credits.tscn）脚本：返回主菜单。

func _ready() -> void:
	var back_button := get_node_or_null("Center/Panel/Box/BackButton") as Button
	if back_button != null:
		back_button.pressed.connect(_leave_to_main_menu)
		back_button.grab_focus()

## 按 Esc 也返回主菜单。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave_to_main_menu()

func _leave_to_main_menu() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	SignalBus.return_to_menu_requested.emit()
