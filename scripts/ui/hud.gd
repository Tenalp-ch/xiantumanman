extends Control
## P0 测试房间的 HUD 脚本。
##
## 目前包含：
## - 十二时辰时间显示（监听 SignalBus.time_changed，由 GameManager 提供时间数据）；
## - Esc 暂停的输入入口：只负责把“想暂停”的意图发给 GameManager。
##
## 后续阶段会由正式的 HUD（生命、修为、背包等）与暂停菜单继续扩展。
## 注意：HUD 不每帧读取时间，只等信号更新文字。

@onready var _time_label: Label = %TimeLabel

var _last_day: int = 1
var _last_shichen: int = 0
var _last_day_phase: GameEnums.DayPhase = GameEnums.DayPhase.DAWN
var _has_time_data: bool = false

func _ready() -> void:
	SignalBus.time_changed.connect(_on_time_changed)
	SignalBus.language_changed.connect(_on_language_changed)

## 按下 Esc（pause 动作）时请求暂停。暂停菜单出现后由暂停菜单接管输入。
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(GameConstants.ACTION_PAUSE):
		return
	if GameManager.get_phase() != GameEnums.GamePhase.PLAYING:
		return
	# 标记事件已处理，避免同一个 Esc 事件又在同一帧里触发其它节点。
	get_viewport().set_input_as_handled()
	SignalBus.pause_requested.emit()

## 收到时间变化信号后，刷新 HUD 上的日期 / 时辰 / 昼夜文字。
func _on_time_changed(day: int, shichen: int, day_phase: GameEnums.DayPhase) -> void:
	_last_day = day
	_last_shichen = shichen
	_last_day_phase = day_phase
	_has_time_data = true
	_refresh_time_text()

func _on_language_changed(_language: String) -> void:
	if _has_time_data:
		_refresh_time_text()

## 按当前语言拼接时间文字；中文源格式为“第 %d 日 · %s时 · %s”，英文为“Day %d · %s Hour · %s”。
func _refresh_time_text() -> void:
	var template: String = Localization.t("第 %d 日 · %s时 · %s")
	var shichen_name: String = Localization.t(TimeSystem.get_shichen_name(_last_shichen))
	var phase_name: String = Localization.t(TimeSystem.get_phase_name(_last_day_phase))
	_time_label.text = template % [_last_day, shichen_name, phase_name]
