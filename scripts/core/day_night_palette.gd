class_name DayNightPalette
extends RefCounted
## 昼夜视觉表现的参数表（唯一真源）。
##
## 这里只放“画面表现”参数：环境色与玩家夜间光源的能量。
## 时间规则本身由 TimeSystem 负责；环境光脚本与玩家光源脚本都从这里取值，
## 以后想调整夜晚明暗，只需要改这一处。
##
## 注意：当前数值是可玩的占位参数，正式美术到位后可以再微调。

## 黎明：整体接近白天，带一点暖色。
const AMBIENT_DAWN: Color = Color(0.94, 0.88, 0.82, 1.0)
## 白昼：不加任何颜色（原色）。
const AMBIENT_DAY: Color = Color(1.0, 1.0, 1.0, 1.0)
## 黄昏：偏暖、偏暗，提示即将入夜。
const AMBIENT_DUSK: Color = Color(0.78, 0.64, 0.55, 1.0)
## 夜晚：深蓝环境色，配合玩家身上的光源形成有限视野。
const AMBIENT_NIGHT: Color = Color(0.22, 0.27, 0.45, 1.0)

## 玩家夜间光源的能量：白昼 / 黎明关闭，黄昏微亮，夜晚提高。
const LIGHT_ENERGY_DAWN: float = 0.0
const LIGHT_ENERGY_DAY: float = 0.0
const LIGHT_ENERGY_DUSK: float = 0.35
const LIGHT_ENERGY_NIGHT: float = 1.25

## 玩家夜间光源的颜色（暖白，避免夜晚偏蓝太冷）。
const LIGHT_COLOR: Color = Color(1.0, 0.95, 0.82, 1.0)

## 根据昼夜阶段取环境色。
static func get_ambient_color(day_phase: GameEnums.DayPhase) -> Color:
	if day_phase == GameEnums.DayPhase.DAWN:
		return AMBIENT_DAWN
	if day_phase == GameEnums.DayPhase.DUSK:
		return AMBIENT_DUSK
	if day_phase == GameEnums.DayPhase.NIGHT:
		return AMBIENT_NIGHT
	return AMBIENT_DAY

## 根据昼夜阶段取玩家光源能量。
static func get_night_light_energy(day_phase: GameEnums.DayPhase) -> float:
	if day_phase == GameEnums.DayPhase.DAWN:
		return LIGHT_ENERGY_DAWN
	if day_phase == GameEnums.DayPhase.DUSK:
		return LIGHT_ENERGY_DUSK
	if day_phase == GameEnums.DayPhase.NIGHT:
		return LIGHT_ENERGY_NIGHT
	return LIGHT_ENERGY_DAY

## 玩家光源颜色。
static func get_light_color() -> Color:
	return LIGHT_COLOR
