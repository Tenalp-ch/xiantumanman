extends CanvasLayer
## 加载页（loading_screen.tscn）脚本。
##
## 由 SceneRouter 在切换场景时创建并挂在自己名下，因此它会覆盖在所有场景之上，
## 并在场景切换完成后由 SceneRouter 销毁。
## 本脚本只监听加载进度信号来更新进度条，不主动查询加载状态。

@onready var _progress_bar: ProgressBar = %LoadProgress
@onready var _percent_label: Label = %PercentLabel

func _ready() -> void:
	# 刚显示时先重置界面。
	_progress_bar.value = 0.0
	_percent_label.text = "0%"
	SignalBus.scene_load_progress_changed.connect(_on_scene_load_progress_changed)

func _on_scene_load_progress_changed(progress: float) -> void:
	var percent: float = clampf(progress, 0.0, 1.0) * 100.0
	_progress_bar.value = percent
	_percent_label.text = "%d%%" % int(percent)
