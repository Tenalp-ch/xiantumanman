class_name AchievementListPanel
extends Control
## 成就列表弹窗（主菜单打开）。
##
## 在 _ready 时按 ConfigDB 的成就清单创建每一行；打开时向 Platform 查询解锁状态并刷新。
## 只负责展示：成就解锁仍由 Platform / 具体成就规则决定。

const ROW_SCENE: PackedScene = preload("res://scenes/ui/achievement_row.tscn")

@onready var _progress_label: Label = %ProgressLabel
@onready var _rows: VBoxContainer = %Rows
@onready var _back_button: Button = %BackButton

var _row_nodes: Array[AchievementRow] = []

func _ready() -> void:
	visible = false
	for data in ConfigDB.get_all_achievements():
		var row: AchievementRow = ROW_SCENE.instantiate() as AchievementRow
		_rows.add_child(row)
		row.setup(data, Platform.is_achievement_unlocked(data.id))
		_row_nodes.append(row)
	_back_button.pressed.connect(_on_back_button_pressed)
	SignalBus.achievement_unlocked.connect(_on_achievement_unlocked)
	SignalBus.language_changed.connect(_on_language_changed)
	_refresh_rows()

func open_panel() -> void:
	visible = true
	_refresh_rows()
	_back_button.grab_focus()

func close_panel() -> void:
	visible = false

func _refresh_rows() -> void:
	var unlocked_count: int = 0
	for row in _row_nodes:
		var unlocked: bool = Platform.is_achievement_unlocked(row.get_achievement_id())
		row.set_unlocked(unlocked)
		if unlocked:
			unlocked_count += 1
	_progress_label.text = Localization.t("已解锁 %d / %d") % [unlocked_count, _row_nodes.size()]

func _on_achievement_unlocked(_achievement_id: StringName) -> void:
	_refresh_rows()

func _on_language_changed(_language: String) -> void:
	_refresh_rows()

func _on_back_button_pressed() -> void:
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	close_panel()

## Esc 关闭列表面板。
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_panel()
