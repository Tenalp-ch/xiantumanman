class_name ItemIcon
extends Control
## 物品 / 技能图标控件：显示一张图标，右下角可显示数量。
##
## 由 ConfigDB 的物品配置取图标；也可用 set_texture 直接给技能等资源图标。
## 只负责显示，不处理点击；需要点击时把它放进 Button / HudSlot 等可交互控件里。
## 本控件把所有子控件的鼠标过滤设为 IGNORE，不挡住外层的点击。

@onready var _icon_texture: TextureRect = %IconTexture
@onready var _count_label: Label = %CountLabel

func _ready() -> void:
	clear()

## 按物品 id 显示图标与数量；amount < 0 表示不显示数量。
func set_item(item_id: StringName, amount: int = -1) -> void:
	var item_data: ItemData = ConfigDB.get_item(item_id)
	if item_data == null:
		clear()
		return
	set_texture(item_data.icon, amount)

## 直接使用贴图（例如技能图标）。
func set_texture(texture: Texture2D, amount: int = -1) -> void:
	_icon_texture.texture = texture
	if texture == null:
		_count_label.visible = false
		_count_label.text = ""
		return
	if amount >= 0:
		_count_label.text = str(amount)
		_count_label.visible = true
	else:
		_count_label.text = ""
		_count_label.visible = false

## 清空图标与数量。
func clear() -> void:
	_icon_texture.texture = null
	_count_label.text = ""
	_count_label.visible = false
