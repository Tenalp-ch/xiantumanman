class_name DamageNumber
extends Node2D
## 伤害数字（纯表现节点）。
##
## 由 VfxSpawner 通过每个角色锚点下的 ObjectPool 复用；实例作为池的子节点存在，
## 池与锚点都在场景预先配置的位置，所以代码不需要、也不会给节点设置 position。
## 显示数值并淡出后发出 animation_finished，由 VfxSpawner 归还给池；不做伤害规则计算。

## 从出现到完全淡出的总时长（秒）。
@export var lifetime: float = 0.65

## 动画结束（或提前停止）时发出，让 VfxSpawner 把本实例归还对象池。
signal animation_finished(number: Node2D)

@onready var _label: Label = %DamageLabel

var _tween: Tween = null

func _ready() -> void:
	_reset_visual()

## 开始显示一个伤害数值（池每次复用时调用）。
func show_damage(amount: float) -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_reset_visual()
	_label.text = str(int(round(maxf(amount, 0.0))))
	# 先停留一小段时间，再淡出；结束后发信号归还对象池，不自动销毁节点。
	_tween = create_tween()
	_tween.tween_interval(lifetime * 0.35)
	_tween.tween_property(self, "modulate:a", 0.0, lifetime * 0.65)
	_tween.tween_callback(_finish_animation)

func _finish_animation() -> void:
	_tween = null
	animation_finished.emit(self)

## ObjectPool 归还实例时会调用这个钩子：停止动画并恢复透明度。
func on_pool_released() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_reset_visual()

func _reset_visual() -> void:
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	if _label != null:
		_label.text = "0"
