class_name PrefabInteractable
extends InteractableBase
## 通用可交互物预制体脚本。
##
## 在 InteractableBase（左键点击 → interact_requested）的基础上，增加：
## - 可选的物品图标显示（把 item_id 对应 ItemData.icon 设到子节点 Sprite2D）；
## - 可选的 display_name，供后续提示框 / 任务文本使用。
##
## 真正的交互规则仍由 GameManager 根据 interaction_id 决定，本脚本不直接改游戏状态。

## 显示用名称（可留空）。
@export var display_name: String = ""
## 用于显示图标的物品 id（可留空）。
@export var item_id: StringName = &""

@onready var _sprite: Sprite2D = %Sprite

func _ready() -> void:
	super._ready()
	_refresh_visual()

## 根据 item_id 刷新图标。
func _refresh_visual() -> void:
	if _sprite == null or item_id == &"":
		return
	var item_data: ItemData = ConfigDB.get_item(item_id)
	if item_data != null and item_data.icon != null:
		_sprite.texture = item_data.icon
