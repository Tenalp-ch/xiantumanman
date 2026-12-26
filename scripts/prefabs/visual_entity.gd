class_name VisualEntity
extends Node2D
## 数据驱动的纯表现实体：用来显示宝箱、机关、资源点等外观，不负责玩法逻辑。
##
## 优先使用 item_id 对应物品的图标；如果没有配置物品图标，则使用外部指定的 texture。
## 如果以后要换成独立美术资源，只需在场景里给出 texture 或不设置 item_id。

## 外部指定的占位 / 正式贴图。
@export var texture: Texture2D
## 使用某个物品的图标作为外观（例如宝箱打开前的外观资源 id）。
@export var item_id: StringName = &""

@onready var _sprite: Sprite2D = %Sprite

func _ready() -> void:
	_refresh_visual()

## 重新应用外观；可在运行时改了 item_id / texture 后调用。
func refresh_visual() -> void:
	_refresh_visual()

func _refresh_visual() -> void:
	if _sprite == null:
		return
	if item_id != &"":
		var item_data: ItemData = ConfigDB.get_item(item_id)
		if item_data != null and item_data.icon != null:
			_sprite.texture = item_data.icon
			return
	if texture != null:
		_sprite.texture = texture
