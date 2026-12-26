class_name SaveSlotRow
extends PanelContainer
## 存档槽列表中的一行（手动槽 1~3）。
##
## 只负责显示该槽位的摘要与动作按钮：
## - SaveButton / LoadButton / DeleteButton 的可用性由外部通过 set_actions_enabled 控制；
## - 玩家点击按钮时发出对应信号，真正的存档 / 读档 / 删除由 GameManager 处理；
## - 存档变化时自动刷新摘要，不轮询磁盘。

signal save_requested(slot_id: int)
signal load_requested(slot_id: int)
signal delete_requested(slot_id: int)

## 这个行代表的手动存档槽编号（1~3）。在场景实例上配置。
@export var slot_id: int = 1

@onready var _slot_title: Label = %SlotTitle
@onready var _summary_label: Label = %SummaryLabel
@onready var _save_button: Button = %SaveButton
@onready var _load_button: Button = %LoadButton
@onready var _delete_button: Button = %DeleteButton

var _allow_save: bool = false
var _allow_load: bool = true
var _allow_delete: bool = true

func _ready() -> void:
	SignalBus.save_slots_changed.connect(refresh)
	SignalBus.language_changed.connect(_on_language_changed)
	_save_button.pressed.connect(_on_save_pressed)
	_load_button.pressed.connect(_on_load_pressed)
	_delete_button.pressed.connect(_on_delete_pressed)
	refresh()

## 外部配置本槽位允许哪些动作（主菜单只读；暂停菜单可存可读可删）。
func set_actions_enabled(can_save: bool, can_load: bool, can_delete: bool) -> void:
	_allow_save = can_save
	_allow_load = can_load
	_allow_delete = can_delete
	_save_button.visible = can_save
	_load_button.visible = can_load
	_delete_button.visible = can_delete
	refresh()

## 重新读取该槽位并刷新摘要与按钮状态。
## 摘要包含游戏内日期 / 时辰与所在房间，便于玩家区分不同进度。
func refresh() -> void:
	if _slot_title == null:
		return
	_slot_title.text = Localization.t("存档槽 %d") % slot_id
	if not SaveManager.has_slot(slot_id):
		_summary_label.text = Localization.t("空存档槽")
		_save_button.disabled = not _allow_save
		_load_button.disabled = true
		_delete_button.disabled = true
		return
	var data: SaveData = SaveManager.load_slot(slot_id)
	if data == null:
		_summary_label.text = Localization.t("存档损坏或版本不兼容")
		_save_button.disabled = not _allow_save
		_load_button.disabled = true
		_delete_button.disabled = not _allow_delete
		return
	var summary_time: Dictionary = TimeSystem.evaluate_elapsed_seconds(data.elapsed_seconds)
	var summary_day: int = int(summary_time["day"])
	var summary_shichen: int = int(summary_time["shichen_index"])
	var room_name: String = String(data.room_id)
	var room_data: RoomData = ConfigDB.get_room(data.room_id)
	if room_data != null:
		room_name = room_data.display_name
	var template: String = Localization.t("第 %d 日 · %s时 · %s")
	_summary_label.text = template % [
		summary_day,
		Localization.t(TimeSystem.get_shichen_name(summary_shichen)),
		Localization.t(room_name),
	]
	_save_button.disabled = not _allow_save
	_load_button.disabled = not _allow_load
	_delete_button.disabled = not _allow_delete

func _on_language_changed(_language: String) -> void:
	refresh()

func _on_save_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	save_requested.emit(slot_id)

func _on_load_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	load_requested.emit(slot_id)

func _on_delete_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	delete_requested.emit(slot_id)
