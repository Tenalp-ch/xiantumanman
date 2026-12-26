extends Node
## 通用 UI 控件自检：ItemIcon、HudSlot、ConfirmDialog、ResultPopup。
## 运行方式：
## godot --headless --path . res://tests/ui_widgets_test.tscn

var _failed: bool = false
var _slot_activated_count: int = 0
var _slot_activated_index: int = -1
var _confirm_count: int = 0
var _cancel_count: int = 0
var _return_to_menu_count: int = 0

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	await _test_item_icon()
	await _test_hud_slot()
	await _test_confirm_dialog()
	await _test_result_popup()
	_finish()

func _test_item_icon() -> void:
	var icon: ItemIcon = load("res://scenes/ui/item_icon.tscn").instantiate()
	add_child(icon)
	await get_tree().process_frame
	var item_data: ItemData = ConfigDB.get_item(&"spirit_grass")
	icon.set_item(&"spirit_grass", 3)
	var texture_rect := icon.get_node_or_null("IconTexture") as TextureRect
	var count_label := icon.get_node_or_null("CountLabel") as Label
	_assert_eq(texture_rect != null, true, "ItemIcon 含图标节点")
	_assert_eq(count_label != null, true, "ItemIcon 含数量标签")
	if texture_rect != null and item_data != null:
		_assert_eq(texture_rect.texture == item_data.icon, true, "ItemIcon 显示物品图标")
	if count_label != null:
		_assert_eq(count_label.visible, true, "ItemIcon 显示数量")
		_assert_eq(count_label.text, "3", "ItemIcon 数量文字")
	icon.set_item(&"spirit_grass", -1)
	if count_label != null:
		_assert_eq(count_label.visible, false, "不传数量时隐藏数量")
	icon.clear()
	if texture_rect != null:
		_assert_eq(texture_rect.texture == null, true, "ItemIcon 清空图标")
	icon.queue_free()
	await get_tree().process_frame

func _test_hud_slot() -> void:
	_slot_activated_count = 0
	_slot_activated_index = -1
	var slot: HudSlot = load("res://scenes/ui/hud_slot.tscn").instantiate()
	slot.slot_index = 2
	add_child(slot)
	await get_tree().process_frame
	slot.slot_activated.connect(_on_slot_activated)
	slot.set_item(&"spirit_grass_seed", 4)
	var texture_rect := slot.get_node_or_null("SlotCenter/ItemIcon/IconTexture") as TextureRect
	_assert_eq(texture_rect != null, true, "HudSlot 内部含 ItemIcon")
	var seed_data: ItemData = ConfigDB.get_item(&"spirit_grass_seed")
	if texture_rect != null and seed_data != null:
		_assert_eq(texture_rect.texture == seed_data.icon, true, "HudSlot 显示物品图标")
	slot.pressed.emit()
	_assert_eq(_slot_activated_count, 1, "HudSlot 点击发出激活信号")
	_assert_eq(_slot_activated_index, 2, "HudSlot 激活信号带槽位编号")
	slot.clear_slot()
	if texture_rect != null:
		_assert_eq(texture_rect.texture == null, true, "HudSlot 清空")
	slot.queue_free()
	await get_tree().process_frame

func _test_confirm_dialog() -> void:
	_confirm_count = 0
	_cancel_count = 0
	var dialog: Control = load("res://scenes/ui/popups/confirm_dialog.tscn").instantiate()
	add_child(dialog)
	await get_tree().process_frame
	dialog.confirmed.connect(_on_confirmed)
	dialog.canceled.connect(_on_canceled)
	_assert_eq(dialog.visible, false, "确认弹窗默认隐藏")
	dialog.call("open_confirm", "测试标题", "测试内容", "确定", "取消")
	_assert_eq(dialog.visible, true, "open_confirm 打开弹窗")
	var title_label := dialog.get_node_or_null("Center/Panel/Box/TitleLabel") as Label
	var message_label := dialog.get_node_or_null("Center/Panel/Box/MessageLabel") as Label
	if title_label != null:
		_assert_eq(title_label.text, "测试标题", "确认弹窗标题")
	if message_label != null:
		_assert_eq(message_label.text, "测试内容", "确认弹窗内容")
	var confirm_button := dialog.get_node_or_null("Center/Panel/Box/Buttons/ConfirmButton") as Button
	var cancel_button := dialog.get_node_or_null("Center/Panel/Box/Buttons/CancelButton") as Button
	_assert_eq(confirm_button != null, true, "确认弹窗含确定按钮")
	_assert_eq(cancel_button != null, true, "确认弹窗含取消按钮")
	if confirm_button != null:
		confirm_button.pressed.emit()
		_assert_eq(_confirm_count, 1, "确定按钮发出 confirmed")
		_assert_eq(dialog.visible, false, "确认后弹窗关闭")
	dialog.call("open_confirm", "标题二", "内容二")
	if cancel_button != null:
		cancel_button.pressed.emit()
		_assert_eq(_cancel_count, 1, "取消按钮发出 canceled")
		_assert_eq(dialog.visible, false, "取消后弹窗关闭")
	dialog.call("open_confirm", "标题三", "内容三")
	dialog.call("request_close")
	_assert_eq(_cancel_count, 2, "request_close 视为取消")
	_assert_eq(dialog.visible, false, "取消后弹窗关闭（request_close）")
	dialog.queue_free()
	await get_tree().process_frame

func _test_result_popup() -> void:
	_return_to_menu_count = 0
	SignalBus.return_to_menu_requested.connect(_on_return_to_menu_requested)
	var popup: Control = load("res://scenes/game/popups/result_popup.tscn").instantiate()
	add_child(popup)
	await get_tree().process_frame
	_assert_eq(popup.visible, false, "结算弹窗默认隐藏")
	SignalBus.result_requested.emit("试炼结束", "获得灵草 ×2")
	await get_tree().process_frame
	_assert_eq(popup.visible, true, "result_requested 打开结算弹窗")
	var title_label := popup.get_node_or_null("Center/Panel/Box/ResultTitleLabel") as Label
	var message_label := popup.get_node_or_null("Center/Panel/Box/ResultMessageLabel") as Label
	if title_label != null:
		_assert_eq(title_label.text, "试炼结束", "结算弹窗标题")
	if message_label != null:
		_assert_eq(message_label.text, "获得灵草 ×2", "结算弹窗内容")
	var return_button := popup.get_node_or_null("Center/Panel/Box/ReturnButton") as Button
	if return_button != null:
		return_button.pressed.emit()
		_assert_eq(popup.visible, false, "返回主菜单后弹窗关闭")
		_assert_eq(_return_to_menu_count, 1, "返回主菜单按钮发出返回信号")
	SignalBus.return_to_menu_requested.disconnect(_on_return_to_menu_requested)
	popup.queue_free()
	await get_tree().process_frame

func _on_slot_activated(slot_index: int) -> void:
	_slot_activated_count += 1
	_slot_activated_index = slot_index

func _on_confirmed() -> void:
	_confirm_count += 1

func _on_canceled() -> void:
	_cancel_count += 1

func _on_return_to_menu_requested() -> void:
	_return_to_menu_count += 1

func _finish() -> void:
	if _failed:
		print("UI_WIDGETS_TEST_FAILED")
		get_tree().quit(1)
		return
	print("UI_WIDGETS_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("UiWidgetsTest：" + message)
