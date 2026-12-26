extends PointLight2D
## 玩家身边的夜间光源。
##
## 作用：在夜晚由这个光源照亮玩家周围的一小圈区域，使“夜晚视野受限”。
## 只监听 SignalBus.time_changed，根据昼夜阶段调整 energy（白昼为 0）。
## 光源贴图与照亮半径是场景配置，本脚本不修改位置、大小等布局属性。

func _ready() -> void:
	color = DayNightPalette.get_light_color()
	energy = 0.0
	SignalBus.time_changed.connect(_on_time_changed)

func _on_time_changed(_day: int, _shichen_index: int, day_phase: GameEnums.DayPhase) -> void:
	energy = DayNightPalette.get_night_light_energy(day_phase)
