class_name SaveLoadPanel
extends Control
## 存档 / 读档弹窗（主菜单读取，暂停菜单存档 / 读取共用）。
##
## 只负责：
## - 显示 3 个手动存档槽摘要；
## - 把保存 / 读取 / 删除意图通过 SignalBus 发给 GameManager；
## - 覆盖存档、读档会放弃当前进度、删除存档时，用 ConfirmDialog 再确认一次。
## 不做读档场景切换、不直接修改存档文件。

## 主菜单模式为 false（只能读取 / 删除）；暂停菜单模式为 true（可保存）。
@export var allow_save: bool = false
@export var allow_load: bool = true
@export var allow_delete: bool = true

@onready var _title_label: Label = %TitleLabel
@onready var _slot_row_1: SaveSlotRow = %SlotRow1
@onready var _slot_row_2: SaveSlotRow = %SlotRow2
@onready var _slot_row_3: SaveSlotRow = %SlotRow3
@onready var _back_button: Button = %BackButton
@onready var _confirm_dialog: ConfirmDialog = %ConfirmDialog

const ACTION_NONE: StringName = &""
const ACTION_SAVE: StringName = &"save"
const ACTION_LOAD: StringName = &"load"
const ACTION_DELETE: StringName = &"delete"

var _pending_action: StringName = ACTION_NONE
var _pending_slot_id: int = -1

func _ready() -> void:
	visible = false
	_slot_row_1.save_requested.connect(_on_row_save_requested)
	_slot_row_2.save_requested.connect(_on_row_save_requested)
	_slot_row_3.save_requested.connect(_on_row_save_requested)
	_slot_row_1.load_requested.connect(_on_row_load_requested)
	_slot_row_2.load_requested.connect(_on_row_load_requested)
	_slot_row_3.load_requested.connect(_on_row_load_requested)
	_slot_row_1.delete_requested.connect(_on_row_delete_requested)
	_slot_row_2.delete_requested.connect(_on_row_delete_requested)
	_slot_row_3.delete_requested.connect(_on_row_delete_requested)
	_back_button.pressed.connect(_on_back_button_pressed)
	_confirm_dialog.confirmed.connect(_on_confirm_confirmed)
	_confirm_dialog.canceled.connect(_on_confirm_canceled)
	SignalBus.save_slots_changed.connect(_refresh_rows)
	SignalBus.language_changed.connect(_on_language_changed)
	_apply_mode_to_rows()

## 由主菜单 / 暂停菜单在 _ready 中配置：主菜单传 (false, true, true)，暂停菜单传 (true, true, true)。
func configure_mode(can_save: bool, can_load: bool, can_delete: bool) -> void:
	allow_save = can_save
	allow_load = can_load
	allow_delete = can_delete
	if is_node_ready():
		_apply_mode_to_rows()

## 打开面板并刷新全部槽位。
func open_panel() -> void:
	if _confirm_dialog.visible:
		_confirm_dialog.close_popup()
	_pending_action = ACTION_NONE
	_pending_slot_id = -1
	visible = true
	_refresh_title()
	_apply_mode_to_rows()
	_back_button.grab_focus()

## 关闭面板（不改变存档数据）。
func close_panel() -> void:
	if _confirm_dialog.visible:
		_confirm_dialog.close_popup()
	_pending_action = ACTION_NONE
	_pending_slot_id = -1
	visible = false

## 暂停菜单用：面板（或它上面的确认框）正在遮住暂停菜单时，不应把 Esc 当作“恢复游戏”。
func is_overlay_active() -> bool:
	return visible

## Esc 关闭面板；确认框打开时让确认框自己处理 Esc（取消）。
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _confirm_dialog.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed(GameConstants.ACTION_PAUSE):
		get_viewport().set_input_as_handled()
		close_panel()

func _apply_mode_to_rows() -> void:
	for row in _get_rows():
		row.set_actions_enabled(allow_save, allow_load, allow_delete)

func _refresh_rows() -> void:
	for row in _get_rows():
		row.refresh()

func _refresh_title() -> void:
	_title_label.text = Localization.t("存档 / 读档") if allow_save else Localization.t("读取手动存档")

func _on_language_changed(_language: String) -> void:
	if visible:
		_refresh_title()

func _get_rows() -> Array[SaveSlotRow]:
	return [_slot_row_1, _slot_row_2, _slot_row_3]

func _on_back_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	close_panel()

func _on_row_save_requested(slot_id: int) -> void:
	if not allow_save or _confirm_dialog.visible:
		return
	if SaveManager.has_slot(slot_id):
		_open_confirm(ACTION_SAVE, slot_id, "覆盖存档", "手动存档槽 %d 已有存档，确定要覆盖吗？" % slot_id, "覆盖")
	else:
		SignalBus.save_slot_requested.emit(slot_id)

func _on_row_load_requested(slot_id: int) -> void:
	if not allow_load or _confirm_dialog.visible:
		return
	# 主菜单读档不会丢失进度，直接进入；暂停中读档会放弃当前未保存进度，需要确认。
	if allow_save:
		_open_confirm(ACTION_LOAD, slot_id, "读取存档", "读取存档会放弃当前未保存的进度，确定读取手动存档槽 %d 吗？" % slot_id, "读取")
	else:
		SignalBus.load_slot_requested.emit(slot_id)

func _on_row_delete_requested(slot_id: int) -> void:
	if not allow_delete or _confirm_dialog.visible:
		return
	_open_confirm(ACTION_DELETE, slot_id, "删除存档", "确定要删除手动存档槽 %d 吗？删除后无法恢复。" % slot_id, "删除")

func _open_confirm(action: StringName, slot_id: int, title_text: String, message_text: String, confirm_text: String) -> void:
	_pending_action = action
	_pending_slot_id = slot_id
	_confirm_dialog.open_confirm(title_text, message_text, confirm_text, "取消")

func _on_confirm_confirmed() -> void:
	var action: StringName = _pending_action
	var slot_id: int = _pending_slot_id
	_pending_action = ACTION_NONE
	_pending_slot_id = -1
	if action == ACTION_SAVE:
		SignalBus.save_slot_requested.emit(slot_id)
	elif action == ACTION_LOAD:
		SignalBus.load_slot_requested.emit(slot_id)
	elif action == ACTION_DELETE:
		SignalBus.delete_slot_requested.emit(slot_id)

func _on_confirm_canceled() -> void:
	_pending_action = ACTION_NONE
	_pending_slot_id = -1
