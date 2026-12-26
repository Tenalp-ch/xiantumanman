class_name AchievementToast
extends Control
## 成就解锁提示（HUD 右上角）。
##
## 监听 SignalBus.achievement_unlocked；一次只显示一个成就，显示时长结束后自动隐藏。
## 如果同一时间解锁多个成就，后到的成就进入队列，依次显示。
## 只负责展示：是否解锁由 Platform 决定，成就标题 / 描述来自 ConfigDB。

## 每个成就提示停留的秒数（测试时可调小）。
@export var display_seconds: float = 3.0

@onready var _toast_title: Label = %ToastTitle
@onready var _toast_description: Label = %ToastDescription
@onready var _hide_timer: Timer = %HideTimer

var _queue: Array[StringName] = []
var _showing: bool = false
var _current_achievement_id: StringName = &""

func _ready() -> void:
	visible = false
	_hide_timer.one_shot = true
	_hide_timer.timeout.connect(_on_hide_timer_timeout)
	SignalBus.achievement_unlocked.connect(_on_achievement_unlocked)
	SignalBus.language_changed.connect(_on_language_changed)

func _on_achievement_unlocked(achievement_id: StringName) -> void:
	if _showing:
		_queue.append(achievement_id)
		return
	_show_achievement(achievement_id)

func _show_achievement(achievement_id: StringName) -> void:
	_current_achievement_id = achievement_id
	_apply_achievement_text()
	visible = true
	_showing = true
	_hide_timer.start(maxf(display_seconds, 0.01))

func _on_hide_timer_timeout() -> void:
	_showing = false
	visible = false
	if not _queue.is_empty():
		var next_id: StringName = _queue.pop_front()
		_show_achievement(next_id)

func _apply_achievement_text() -> void:
	var data: AchievementData = ConfigDB.get_achievement(_current_achievement_id)
	if data != null:
		_toast_title.text = Localization.t(data.title)
		_toast_description.text = Localization.t(data.description)
	else:
		# 没配置 AchievementData 时不崩溃，至少把 id 显示出来，方便排查。
		_toast_title.text = String(_current_achievement_id)
		_toast_description.text = ""

func _on_language_changed(_language: String) -> void:
	if _showing and _current_achievement_id != &"":
		_apply_achievement_text()

## 离开场景树（切场景 / 退游戏）时停止计时并清空队列，避免悬挂的计时回调。
func _exit_tree() -> void:
	if _hide_timer != null:
		_hide_timer.stop()
	_queue.clear()
