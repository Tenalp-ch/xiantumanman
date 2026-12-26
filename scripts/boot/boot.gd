extends Control
## 启动页（boot.tscn）脚本。
##
## 职责：让启动页展示一小段时间，然后通过事件总线通知 GameManager“启动页结束”。
## 具体跳到哪个场景由 GameManager 决定，启动页不直接操作场景切换。

## 启动页计时器（在 boot.tscn 中设置为自动启动、只触发一次）。
@onready var _boot_timer: Timer = %BootTimer

func _ready() -> void:
	# Timer 在场景里已经设为 autostart；这里只负责连接“计时结束”信号。
	_boot_timer.timeout.connect(_on_boot_timer_timeout)

func _on_boot_timer_timeout() -> void:
	# 只广播“启动页结束”，不关心后续流程。
	SignalBus.boot_finished.emit()
