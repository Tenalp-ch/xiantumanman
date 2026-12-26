class_name RoomPortal
extends InteractableBase
## 房间传送点（示例）：点击后请求切换到另一个房间。
##
## 交互 id 根据 target_room_id 自动生成：`room:<target_room_id>`；
## GameManager 收到后请求 WorldManager 切换房间。传送到哪里完全由场景实例的
## target_room_id 决定，本脚本不写任何房间路径。

## 目标房间 id（对应 RoomData.id）。
@export var target_room_id: StringName = &""
## 悬浮在传送门上方的提示文字（中文源文本，会随语言切换刷新）。
@export var portal_title: String = "试炼入口"

@onready var _title_label: Label = %PortalTitle

func _ready() -> void:
	super._ready()
	if target_room_id == &"":
		push_warning("RoomPortal：%s 没有填写 target_room_id。" % name)
	else:
		interaction_id = StringName(GameConstants.INTERACTION_ROOM_PREFIX + String(target_room_id))
	SignalBus.language_changed.connect(_on_language_changed)
	_refresh_title()

func _refresh_title() -> void:
	if _title_label != null:
		_title_label.text = Localization.t(portal_title)

func _on_language_changed(_language: String) -> void:
	_refresh_title()
