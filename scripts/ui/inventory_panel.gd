extends PanelContainer
## 背包面板（HUD 左下角）。
##
## 只监听 SignalBus.inventory_changed，把快照里的物品显示成一列按钮：
## - 种子按钮可点击，点击后发出 seed_selection_requested 切换当前播种种子；
## - 非种子物品与数量为 0 的种子显示为禁用状态（灰色）；
## - 当前选中的种子在文字前加 "▶ " 标记。
##
## 按钮由代码动态创建并加入 VBoxContainer，位置与大小全部交给容器布局，代码不写位置/尺寸。

@onready var _item_list_box: VBoxContainer = %ItemListBox

## 保存最近一次背包快照：语言切换时需要用同样的数据重建按钮文字。
var _last_items: Array = []
var _last_selected_seed_id: StringName = &""
var _has_inventory: bool = false

func _ready() -> void:
	SignalBus.inventory_changed.connect(_on_inventory_changed)
	SignalBus.language_changed.connect(_on_language_changed)

func _on_inventory_changed(items: Array, selected_seed_id: StringName) -> void:
	_last_items = items.duplicate()
	_last_selected_seed_id = selected_seed_id
	_has_inventory = true
	_rebuild_buttons()

func _on_language_changed(_language: String) -> void:
	if _has_inventory:
		_rebuild_buttons()

func _rebuild_buttons() -> void:
	# 清掉旧按钮：立刻从容器移除（布局马上更新），再延迟释放（避免在按钮自身的 pressed 回调里立刻销毁它）。
	for child in _item_list_box.get_children():
		_item_list_box.remove_child(child)
		child.queue_free()

	for entry in _last_items:
		var item_data: ItemData = entry["data"] as ItemData
		if item_data == null:
			continue
		var count: int = int(entry["count"])
		var is_seed: bool = item_data.category == GameEnums.ItemCategory.SEED
		var is_selected: bool = is_seed and item_data.id == _last_selected_seed_id

		var button := Button.new()
		var prefix: String = "▶ " if is_selected else ""
		button.text = "%s%s ×%d" % [prefix, Localization.t(item_data.display_name), count]
		button.icon = item_data.icon
		button.disabled = (not is_seed) or count <= 0
		if is_seed and count > 0:
			button.pressed.connect(_on_seed_button_pressed.bind(item_data.id))
		_item_list_box.add_child(button)

func _on_seed_button_pressed(seed_item_id: StringName) -> void:
	SignalBus.seed_selection_requested.emit(seed_item_id)
