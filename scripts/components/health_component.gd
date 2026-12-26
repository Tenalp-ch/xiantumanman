class_name HealthComponent
extends Node
## 生命值组件：挂在角色或可破坏物下面，负责当前生命值、扣血、治疗与死亡信号。
##
## 约定：
## - 初始最大生命值可在检查器里改；角色也可以在 _ready 中调用 configure() 用 StatSystem 的最终数值覆盖；
## - 生命值降到 0 后只发出一次 died 信号；死亡后默认不再接受治疗；
## - 本组件只维护生命值，不负责减伤公式（由 DamageSystem 计算后再调用 apply_damage）。

## 当前 / 最大生命值发生变化（包括初始化和死亡时）。
signal health_changed(current: float, maximum: float)
## 实际扣除了多少血。
signal damaged(amount: float)
## 实际恢复了多少血。
signal healed(amount: float)
## 生命值首次降到 0。
signal died

## 最大生命值（默认值；运行时可由 configure 覆盖）。
@export var max_health: float = 100.0

var _current_health: float = 0.0
var _dead: bool = false
var _initialized: bool = false

func _ready() -> void:
	# 如果调用方在加入场景树前 / _ready 前已经 configure 过，就不要用默认值覆盖。
	if not _initialized:
		configure(max_health)

## 设置初始 / 最大生命值与当前生命值（current_health < 0 表示直接回满）。
func configure(maximum_health: float, current_health: float = -1.0) -> void:
	var safe_max: float = maxf(1.0, maximum_health)
	var safe_current: float = safe_max if current_health < 0.0 else clampf(current_health, 0.0, safe_max)
	max_health = safe_max
	_current_health = safe_current
	_dead = _current_health <= 0.0
	_initialized = true
	health_changed.emit(_current_health, max_health)

## 受到伤害，返回实际扣除的血量（已经过“不能超过当前血量”的限制）。
## 已死亡或 amount <= 0 时返回 0。
func apply_damage(amount: float) -> float:
	if _dead or amount <= 0.0:
		return 0.0
	var actual: float = minf(amount, _current_health)
	if actual <= 0.0:
		return 0.0
	_current_health -= actual
	health_changed.emit(_current_health, max_health)
	damaged.emit(actual)
	if _current_health <= 0.0 and not _dead:
		_dead = true
		died.emit()
	return actual

## 治疗，返回实际恢复的血量。已死亡或 amount <= 0 时返回 0。
func heal(amount: float) -> float:
	if _dead or amount <= 0.0:
		return 0.0
	var actual: float = minf(amount, max_health - _current_health)
	if actual <= 0.0:
		return 0.0
	_current_health += actual
	health_changed.emit(_current_health, max_health)
	healed.emit(actual)
	return actual

func get_health() -> float:
	return _current_health

func get_max_health() -> float:
	return max_health

## 当前生命值占最大生命值的比例（0.0 ~ 1.0）。
func get_health_ratio() -> float:
	return MathUtils.percentage(_current_health, max_health)

func is_dead() -> bool:
	return _dead
