extends CanvasModulate
## 房间环境光（CanvasModulate）。
##
## 作用：根据昼夜阶段给整张世界画布染上一层环境色，夜晚整体压暗。
## 只监听 SignalBus.time_changed，不参与时间计算，也不每帧轮询。
## 玩家附近的可视范围由玩家身上的 PointLight2D（scripts/effects/night_light.gd）提供。

func _ready() -> void:
	# 场景刚加载、还没收到时间快照前，先按白昼显示。
	color = DayNightPalette.get_ambient_color(GameEnums.DayPhase.DAY)
	SignalBus.time_changed.connect(_on_time_changed)

func _on_time_changed(_day: int, _shichen_index: int, day_phase: GameEnums.DayPhase) -> void:
	color = DayNightPalette.get_ambient_color(day_phase)
