class_name PopupBase
extends Control
## 弹窗公共基类（不负责具体布局与按钮内容）。
##
## 提供统一的“打开 / 关闭 / 请求关闭”接口：
## - open_popup()：显示自己并发出 opened；
## - close_popup()：隐藏自己并发出 closed；
## - request_close()：只发出 close_requested，真正关闭由监听者决定；
## - 默认支持按 Esc（引擎内置的 ui_cancel）发出关闭请求。
##
## 使用约定：
## - 子类如果重写 _ready，请先连接好自身按钮，再调用 super._ready()；
## - 子类如果要自定义关闭逻辑，可以监听 close_requested，而不是直接改 visible；
## - 布局、尺寸、位置全部在 .tscn 中配置，本类不写任何布局代码。

## 弹窗打开时发出。
signal opened
## 弹窗关闭时发出。
signal closed
## 请求关闭（例如按 Esc 或点击右上角关闭按钮）；监听者决定是否真正关闭。
signal close_requested

## 是否允许按 Esc（ui_cancel）发出关闭请求。
@export var close_on_cancel: bool = true
## 场景实例化后是否立刻打开；默认弹窗先隐藏，等流程信号再打开。
@export var open_on_ready: bool = false

func _ready() -> void:
	if open_on_ready:
		open_popup()
	else:
		visible = false

## 当前是否处于打开状态。
func is_open() -> bool:
	return visible

## 打开弹窗。已经打开时不做任何事，避免重复发信号。
func open_popup() -> void:
	if visible:
		return
	visible = true
	opened.emit()

## 关闭弹窗。已经关闭时不做任何事。
func close_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

## 只发出关闭请求，不自行隐藏；由外部监听 close_requested 后决定调用 close_popup() 还是执行其他逻辑。
func request_close() -> void:
	close_requested.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not close_on_cancel:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		request_close()
