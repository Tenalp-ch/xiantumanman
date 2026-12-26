class_name InteractableBase
extends Area2D
## 可点击交互物的公共基类。
##
## 运行机制：
## 1. 节点必须有 CollisionShape2D，并且 input_pickable 为 true（本脚本会在 _ready 中开启）；
## 2. 鼠标左键点击该形状时，发出 SignalBus.interact_requested(interaction_id)；
## 3. 具体发生什么由 GameManager / 对应系统根据 interaction_id 处理，本类不直接修改游戏状态。
##
## 约定：interaction_id 统一在 GameConstants 中登记，避免各处手写字符串。

## 交互标识。由场景中的交互物在检查器里填写，例如 "meditate"。
@export var interaction_id: StringName = &""

func _ready() -> void:
	input_pickable = true
	input_event.connect(_on_input_event)

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			interact()

## 发出交互请求。测试时也可以直接调用这个方法来模拟一次交互。
func interact() -> void:
	if interaction_id == &"":
		push_warning("InteractableBase：interaction_id 未设置，忽略本次交互。")
		return
	SignalBus.interact_requested.emit(interaction_id)
