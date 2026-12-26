class_name ItemPickup
extends PickupComponent
## 地面可拾取物品。
##
## 在 PickupComponent（检测玩家进入范围）的基础上增加：
## - 根据 item_id 从 ConfigDB 取物品图标，显示在地上；
## - 收到拾取请求后通过 SignalBus.item_pickup_requested 通知 GameManager 入包，
##   然后把自己从场景中移除（当前版本背包没有容量限制，拾取必定成功）。
##
## 场景里只需配置 item_id / amount；图标会在 _ready 时自动换成对应物品图标。

@onready var _icon_sprite: Sprite2D = %ItemIcon

func _ready() -> void:
	super._ready()
	_refresh_visual()
	pickup_requested.connect(_on_pickup_requested_forward)
	if item_id == &"":
		push_warning("ItemPickup：没有配置 item_id。")

## 根据物品数据刷新地面图标。
func _refresh_visual() -> void:
	if _icon_sprite == null:
		return
	var item_data: ItemData = ConfigDB.get_item(item_id)
	if item_data == null or item_data.icon == null:
		return
	_icon_sprite.texture = item_data.icon

func _on_pickup_requested_forward(picked_item_id: StringName, picked_amount: int) -> void:
	SignalBus.item_pickup_requested.emit(picked_item_id, picked_amount)
	queue_free()
