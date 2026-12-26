class_name AchievementRow
extends PanelContainer
## 成就列表中的一行：显示标题、描述和解锁状态。
## 数据来自 AchievementData；是否解锁由 Platform 查询，不由本控件维护。

@onready var _title_label: Label = %TitleLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _status_label: Label = %StatusLabel

var _achievement_id: StringName = &""
var _title_source: String = ""
var _description_source: String = ""
var _has_data: bool = false
var _unlocked: bool = false

func _ready() -> void:
	SignalBus.language_changed.connect(_on_language_changed)

## 设置成就数据与初始解锁状态。
func setup(data: AchievementData, unlocked: bool) -> void:
	if data == null:
		return
	_achievement_id = data.id
	_title_source = data.title
	_description_source = data.description
	_has_data = true
	_apply_text()
	set_unlocked(unlocked)

## 更新解锁状态文字。
func set_unlocked(unlocked: bool) -> void:
	_unlocked = unlocked
	_status_label.text = Localization.t("已解锁") if unlocked else Localization.t("未解锁")

func _apply_text() -> void:
	_title_label.text = Localization.t(_title_source)
	_description_label.text = Localization.t(_description_source)

func _on_language_changed(_language: String) -> void:
	if _has_data:
		_apply_text()
		_status_label.text = Localization.t("已解锁") if _unlocked else Localization.t("未解锁")

func get_achievement_id() -> StringName:
	return _achievement_id

## 预留：语言切换后可以根据 _title_source / _description_source 刷新文本。
func get_source_texts() -> Array[String]:
	return [_title_source, _description_source]
