class_name MathUtils
extends RefCounted
## 无状态数学工具（全部为 static 函数，不保存任何数据）。
##
## 统一处理“除以 0”“小于 0 / 大于 1 的比例”“逐步靠近目标值”等常见边界情况，
## 避免在各系统里重复写容易出错的判断。

## 把数值限制在 0.0 ~ 1.0（常用于百分比、血量比例、进度）。
static func clamp01(value: float) -> float:
	return clampf(value, 0.0, 1.0)

## 安全除法：分母接近 0 时返回 fallback，而不是产生 inf / nan。
static func safe_divide(numerator: float, denominator: float, fallback: float = 0.0) -> float:
	if is_zero_approx(denominator):
		return fallback
	return numerator / denominator

## 让 current 每次最多变化 step（step 取绝对值），最终不会越过 target。
static func approach(current: float, target: float, step: float) -> float:
	var safe_step: float = absf(step)
	if current < target:
		return minf(current + safe_step, target)
	return maxf(current - safe_step, target)

## 计算 value 占 maximum 的比例（0.0 ~ 1.0）；maximum <= 0 时返回 0。
static func percentage(value: float, maximum: float) -> float:
	return clamp01(safe_divide(value, maximum, 0.0))

## 判断数值是否在闭区间 [minimum, maximum] 内。
static func is_between_inclusive(value: float, minimum: float, maximum: float) -> bool:
	return value >= minimum and value <= maximum
