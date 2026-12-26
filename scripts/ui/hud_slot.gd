class_name HudSlot
extends Button
## HUD 槽位（物品槽 / 技能槽）。
##
## 槽位本身是一个 Button（可点击、可聚焦），内部放一个 ItemIcon 显示图标与数量。
## 点击后发出 slot_activated(slot_index)，由 HUD / 快捷栏脚本决定使用物品还是释放技能。
## 具体槽位数量、摆放位置全部在 .tscn 和容器布局里配置，本脚本不写位置 / 尺寸。

## 槽位被点击。
signal slot_activated(slot_index: int)

## 槽位编号（0 起）；由场景配置。
@export var slot_index: int = 0

@onready var _item_icon: ItemIcon = %ItemIcon

func _ready() -> void:
	pressed.connect(_on_pressed)
	clear_slot()

## 在槽位里显示一个物品（amount < 0 表示不显示数量）。
func set_item(item_id: StringName, amount: int = -1) -> void:
	_item_icon.set_item(item_id, amount)

## 在槽位里显示一个技能图标。
func set_skill(skill_id: StringName) -> void:
	var skill_data: SkillData = ConfigDB.get_skill(skill_id)
	if skill_data == null:
		clear_slot()
		return
	_item_icon.set_texture(skill_data.icon, -1)

## 清空槽位。
func clear_slot() -> void:
	_item_icon.clear()

func _on_pressed() -> void:
	slot_activated.emit(slot_index)
